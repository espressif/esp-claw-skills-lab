local lvgl = require("lvgl")
local capability = require("capability")
local json = require("json")
local storage = require("storage")
local delay = require("delay")

local C = {
    bg = "#0b0e10", panel = "#121619", surface = "#1b2025",
    text = "#f5f7f8", muted = "#929ba5", accent = "#43e98b",
    danger = "#ff5c65", line = "#2a3137"
}

local root = storage.get_root_dir()
local screen, width, height, font, title_font
local status_label, scan_button, ap_list, wifi_switch
local modal, password_input
local selected_ssid
local suppress_switch = false
local notice = "正在读取 Wi-Fi 状态"

local function request(action, payload)
    payload = payload or {}
    payload.action = action
    local ok, out, err = capability.call("wifi_control", payload, { source_cap = "lua_app" })
    if not ok then
        return nil, tostring(out or err or "capability failed")
    end
    local decoded, value = pcall(json.decode, out or "")
    if not decoded or type(value) ~= "table" then
        return nil, "invalid wifi response"
    end
    if value.ok == false then
        return nil, value.error or value.code or "wifi operation failed"
    end
    return value
end

local function set_status(text)
    notice = text or ""
    if status_label and status_label:is_valid() then
        status_label:set_text(notice)
    end
end

local function bool_value(value)
    return value == true or value == 1 or value == "1"
end

local function update_switch(enabled)
    if not wifi_switch or not wifi_switch:is_valid() then return end
    suppress_switch = true
    wifi_switch:set_value(enabled and 1 or 0)
    suppress_switch = false
end

local function refresh_status()
    local status, err = request("status")
    if not status then
        set_status("状态读取失败：" .. tostring(err))
        return
    end
    update_switch(status.enabled)
    if not status.enabled then
        set_status("Wi-Fi 已关闭")
    elseif status.connected then
        set_status("已连接  " .. (status.sta_ip or ""))
    elseif status.ap_active then
        set_status("配网模式  " .. (status.ap_ssid or ""))
    else
        set_status("未连接")
    end
end

local function close_modal()
    if modal and modal:is_valid() then modal:delete() end
    modal, password_input, selected_ssid = nil, nil, nil
end

local function connect_selected()
    if not selected_ssid then return end
    local ssid = selected_ssid
    local password = password_input and password_input:get_text() or ""
    close_modal()
    set_status("正在连接 " .. ssid .. " ...")
    local result, err = request("connect", { ssid = ssid, password = password })
    if not result then
        set_status("连接失败：" .. tostring(err))
    end
end

local function open_password_modal(ap)
    close_modal()
    selected_ssid = ap.ssid
    modal = lvgl.container(screen, {
        x = 0, y = 0, w = width, h = height,
        bg_color = C.bg, bg_opa = 255, pad = 0
    })
    modal:clear_flag("SCROLLABLE")

    lvgl.label(modal, {
        text = "连接到 " .. selected_ssid, x = 20, y = 24, w = width - 40, h = 30,
        text_color = C.text, font = title_font
    })
    password_input = lvgl.textarea(modal, {
        x = 20, y = 68, w = width - 40, h = 42,
        placeholder = "Wi-Fi 密码", password = true, one_line = true,
        max_length = 64, font = font, bg_color = C.surface,
        text_color = C.text, border_color = C.line, border_width = 1, radius = 8
    })
    local connect_button = lvgl.button(modal, {
        text = "连接", x = 20, y = 120, w = 100, h = 38,
        bg_color = C.accent, text_color = C.bg, font = font, radius = 8
    })
    connect_button:on("clicked", connect_selected)
    local cancel_button = lvgl.button(modal, {
        text = "取消", x = 132, y = 120, w = 100, h = 38,
        bg_color = C.surface, text_color = C.text, font = font, radius = 8
    })
    cancel_button:on("clicked", close_modal)

    local keyboard = lvgl.keyboard(modal, {
        x = 0, y = height - 190, w = width, h = 190,
        mode = "text_lower", textarea = password_input, font = font
    })
    keyboard:set_style({ bg_color = C.panel })
end

local function select_ap(ap)
    if not ap or not ap.ssid or ap.ssid == "" then return end
    if ap.auth == "open" then
        selected_ssid = ap.ssid
        connect_selected()
    else
        open_password_modal(ap)
    end
end

local function render_aps(aps)
    if not ap_list or not ap_list:is_valid() then return end
    ap_list:clean()
    if not aps or #aps == 0 then
        lvgl.label(ap_list, {
            text = "未发现 Wi-Fi 网络", w = width - 48, h = 30,
            text_color = C.muted, font = font
        })
        return
    end
    for _, ap in ipairs(aps) do
        local ssid = (ap.ssid and ap.ssid ~= "") and ap.ssid or "(隐藏网络)"
        local text = string.format("%s\n%d dBm   %s", ssid, ap.rssi or 0, ap.auth or "")
        local row = lvgl.button(ap_list, {
            text = text, w = width - 48, h = 54,
            bg_color = C.surface, text_color = C.text, font = font, radius = 8
        })
        row:on("clicked", function() select_ap(ap) end)
    end
end

local function scan()
    if scan_button then scan_button:set_text("扫描中...") end
    set_status("正在扫描 Wi-Fi ...")
    lvgl.process_events(0)
    local result, err = request("scan")
    if scan_button then scan_button:set_text("扫描") end
    if not result then
        set_status("扫描失败：" .. tostring(err))
        return
    end
    render_aps(result.aps)
    set_status(string.format("发现 %d 个网络", result.count or 0))
end

local function build_ui()
    screen = lvgl.create_screen()
    screen:set_style({ bg_color = C.bg, pad = 0 })
    screen:clear_flag("SCROLLABLE")
    width, height = screen:get_size()

    local cjk_path = storage.join_path(root, "fonts", "NotoSansSC-CJK.ttf")
    local function load_font(size, cache)
        local loaded_ok, loaded = pcall(lvgl.font_load, { size = size, cache_size = cache })
        if loaded_ok and loaded and loaded:is_valid() then
            return loaded
        end
        local cjk_ok, cjk_font = pcall(lvgl.font_load, cjk_path, { size = size, cache_size = cache })
        if cjk_ok and cjk_font and cjk_font:is_valid() then
            return cjk_font
        end
        return nil
    end
    font = load_font(18, 160)
    title_font = load_font(24, 48)
    if not font then
        error("no usable font")
    end
    lvgl.set_default_font(font)

    lvgl.label(screen, {
        text = "WIFI", x = 20, y = 12, w = width - 100, h = 34,
        text_color = C.text, font = title_font
    })
    status_label = lvgl.label(screen, {
        text = notice, x = 20, y = 52, w = width - 40, h = 24,
        text_color = C.muted, font = font
    })
    wifi_switch = lvgl.switch(screen, {
        x = width - 76, y = 20, w = 56, h = 30, checked = false
    })
    wifi_switch:on("value_changed", function()
        if suppress_switch then return end
        local enabled = bool_value(wifi_switch:get_value())
        local result, err = request("set_enabled", { enabled = enabled })
        if not result then
            set_status("Wi-Fi 开关失败：" .. tostring(err))
            update_switch(not enabled)
        else
            refresh_status()
        end
    end)

    scan_button = lvgl.button(screen, {
        text = "扫描", x = 20, y = 86, w = 110, h = 38,
        bg_color = C.surface, text_color = C.text, font = font, radius = 8
    })
    scan_button:on("clicked", scan)

    ap_list = lvgl.container(screen, {
        x = 20, y = 136, w = width - 40, h = height - 154,
        bg_color = C.panel, bg_opa = 0, pad = 0
    })
    ap_list:set_flex({
        flow = "column", main = "start", cross = "start", track = "start"
    })
    ap_list:set_style({ pad_row = 8 })
    ap_list:set_scroll({ dir = "ver", scrollbar = "auto" })

    screen:load()
    refresh_status()
    scan()
end

local ok, err = xpcall(function()
    lvgl.init({ buffer_lines = 40, tick_ms = 5, task_period_ms = 10 })
    build_ui()
    local ticks = 0
    while true do
        lvgl.process_events(30)
        ticks = ticks + 1
        if ticks % 60 == 0 then refresh_status() end
        delay.delay_ms(30)
    end
end, debug.traceback)

pcall(lvgl.deinit)
if not ok then error(err) end
