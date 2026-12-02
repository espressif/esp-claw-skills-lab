-- Voice app: on-device voice loop control surface.
-- Widget UI (lvgl) so the system HUD and edge gestures keep working on top of
-- it. Press TALK (or hold BOOT) to talk; tap while speaking to stop playback.

local lvgl = require("lvgl")
local capability = require("capability")
local json = require("json")
local delay = require("delay")

local C = {
    bg = "#0a121e", card = "#1c3047", ink = "#f0f5fa",
    muted = "#96a8ba", accent = "#40c4ff", talk = "#2878dc",
    talk_down = "#1854a8", error = "#dc5050",
}

local STATE_LABELS = {
    idle = "READY",
    listening = "LISTENING",
    thinking = "THINKING",
    speaking = "SPEAKING",
    error = "ERROR",
}

local HINTS = {
    listening = "Speak now...",
    thinking = "Thinking...",
    speaking = "Tap screen to stop",
    error = "Check ASR/TTS/LLM keys",
    idle = "Press TALK to speak",
}

local screen, width, height
local status_label, hint_label, title_label, talk_button
local title_font, status_font, body_font, button_font
local status = "unknown"
local talk_down = false

local function load_font(size, cache_size)
    local ok, font = pcall(lvgl.font_load, { size = size, cache_size = cache_size })
    if ok and font and font:is_valid() then
        return font
    end
    return nil
end

local function status_color()
    if status == "error" then return C.error end
    if status == "listening" then return C.accent end
    if status == "speaking" then return C.talk end
    return C.ink
end

local function button_text()
    if status == "speaking" then return "STOP" end
    return "TALK"
end

local function button_color()
    if talk_down then return C.talk_down end
    if status == "speaking" then return C.accent end
    return C.talk
end

local function apply_state()
    if status_label and status_label:is_valid() then
        status_label:set_text(STATE_LABELS[status] or status)
        status_label:set_style({ text_color = status_color() })
    end
    if hint_label and hint_label:is_valid() then
        hint_label:set_text(HINTS[status] or "")
    end
    if talk_button and talk_button:is_valid() then
        talk_button:set_text(button_text())
        talk_button:set_style({ bg_color = button_color() })
    end
end

local function refresh_status()
    local ok, out = capability.call("voice_chat", { action = "status" })
    if not ok or type(out) ~= "string" then
        return
    end
    local decoded, data = pcall(json.decode, out)
    if decoded and type(data) == "table" and type(data.state) == "string" then
        if data.state ~= status then
            status = data.state
            apply_state()
        end
    end
end

local function begin_talk()
    if status == "speaking" then
        capability.call("voice_chat", { action = "interrupt" })
        return
    end
    if status ~= "idle" and status ~= "error" then
        return
    end
    if capability.call("voice_chat", { action = "begin" }) then
        talk_down = true
        apply_state()
    end
end

local function end_talk()
    talk_down = false
    capability.call("voice_chat", { action = "end" })
    apply_state()
end

local function build_ui()
    screen = lvgl.create_screen()
    screen:set_style({ bg_color = C.bg, pad = 0 })
    screen:clear_flag("SCROLLABLE")
    width, height = screen:get_size()

    title_font = load_font(24, 48)
    status_font = load_font(32, 64)
    body_font = load_font(20, 64)
    button_font = load_font(28, 48)
    if body_font then lvgl.set_default_font(body_font) end

    local button_x = math.floor(width * 0.12)
    local button_w = math.floor(width * 0.76)
    local button_y = math.floor(height * 0.66)
    local button_h = math.floor(height * 0.22)

    local title_opts = {
        text = "VOICE", x = 16, y = 10, w = width - 32, h = 32,
        text_color = C.accent,
    }
    if title_font then title_opts.font = title_font end
    title_label = lvgl.label(screen, title_opts)

    local status_opts = {
        text = STATE_LABELS[status] or "READY", x = 16, y = math.floor(height * 0.26),
        w = width - 32, h = 44, text_color = C.ink,
    }
    if status_font then status_opts.font = status_font end
    status_label = lvgl.label(screen, status_opts)

    local hint_opts = {
        text = HINTS[status] or HINTS.idle, x = 16, y = math.floor(height * 0.46),
        w = width - 32, h = 28, text_color = C.muted,
    }
    if body_font then hint_opts.font = body_font end
    hint_label = lvgl.label(screen, hint_opts)

    local button_opts = {
        text = button_text(), x = button_x, y = button_y, w = button_w, h = button_h,
        bg_color = button_color(), text_color = C.ink, radius = 12,
    }
    if button_font then button_opts.font = button_font end
    talk_button = lvgl.button(screen, button_opts)

    talk_button:on("pressed", begin_talk)
    talk_button:on("released", function()
        if talk_down then end_talk() end
    end)

    screen:load()
    apply_state()
    refresh_status()
    print(string.format("[voice] ready %dx%d ui=lvgl", width, height))
end

local ok, err = xpcall(function()
    lvgl.init({ buffer_lines = 40, tick_ms = 5, task_period_ms = 10 })
    build_ui()
    local ticks = 0
    while true do
        lvgl.process_events(30)
        ticks = ticks + 1
        if ticks % 4 == 0 then refresh_status() end
        delay.delay_ms(30)
    end
end, debug.traceback)

pcall(lvgl.deinit)
if not ok then error(err) end
