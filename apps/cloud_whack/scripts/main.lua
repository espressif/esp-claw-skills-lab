-- Official ESP-Claw App entry: cloud_whack
local display = require("display")
local delay = require("delay")
local audio = require("audio")

local scr = display.open()
local info = scr:info()
local W, H = info.width, info.height

-- Keep the mole board proportional from 160x120 up to 800x480. Hole centers
-- are ratios, radii are derived from the panel and from the cell size so the
-- six holes never overlap on narrow screens.
local FIT = math.min(W / 320, H / 240)
if FIT < 0.75 then FIT = 0.75 elseif FIT > 1.5 then FIT = 1.5 end

local function scaled(value, lo, hi)
    local out = math.floor(value * FIT + 0.5)
    if out < lo then return lo end
    if out > hi then return hi end
    return out
end

local HOLE_R = scaled(52, 24, 96)
local CELL_R = math.floor(math.min(W * 0.11, H * 0.17))
if CELL_R < HOLE_R then HOLE_R = math.max(18, CELL_R) end
local MOLE_R = scaled(math.floor(HOLE_R * 0.77), 14, 78)
local HIT_R = math.floor(HOLE_R * 1.15)
local CORNER = scaled(60, 28, 96)
local FONT = scaled(20, 14, 32)

local audio_output = nil

local function open_audio()
    local ok, out = pcall(function() return audio.open_output() end)
    if not ok or not out then
        return
    end
    audio_output = out
end

local function beep(freq, ms)
    if audio_output then
        pcall(function() audio_output:play_tone(freq, ms) end)
    end
end

local function close_audio()
    if audio_output then
        pcall(function() audio_output:close() end)
        audio_output = nil
    end
end

open_audio()
beep(880, 100)
local holes = {
    {W * 0.25, H * 0.31}, {W * 0.50, H * 0.31}, {W * 0.75, H * 0.31},
    {W * 0.25, H * 0.69}, {W * 0.50, H * 0.69}, {W * 0.75, H * 0.69},
}
local cur, hit_t, score, paused, over = 1, 0, 0, false, false
local left, acc, pressed, running = 45, 1000, false, true

local function next_mole()
    cur = math.random(1, #holes)
    hit_t = 0
end

local function poll_touch()
    local ok, snapshot = pcall(function() return scr:touch() end)
    if not ok or not snapshot or not snapshot.points or not snapshot.points[1] then
        pressed = false
        return nil
    end
    local p = snapshot.points[1]
    local x, y = math.floor(p.x), math.floor(p.y)
    if x < CORNER and y > H - CORNER then
        running = false
        pressed = false
        return nil
    end
    if x > W - CORNER and y > H - CORNER then
        paused = not paused
        pressed = false
        beep(700, 60)
        return nil
    end
    if not pressed then
        pressed = true
        return x, y, 0
    end
    return nil
end

local function draw()
    scr:begin({ clear = 0xFF0B1220 })
    for i = 1, #holes do
        local hx, hy = math.floor(holes[i][1]), math.floor(holes[i][2])
        scr:fill_circle(hx, hy, HOLE_R, 0xFF1E293B)
        if i == cur and not over then
            scr:fill_circle(hx, hy, MOLE_R, 0xFFF59E0B)
            scr:fill_circle(hx - math.floor(MOLE_R * 0.3), hy - math.floor(MOLE_R * 0.25),
                math.max(2, math.floor(MOLE_R * 0.18)), 0xFFFFFFFF)
        end
    end
    scr:text(24, 18, "SCORE " .. score, { font_size = FONT, color = 0xFFFFFFFF })
    local tw = scr:measure_text("TIME " .. math.floor(left), { font_size = FONT })
    scr:text(math.max(24, W - tw - 24), 18, "TIME " .. math.floor(left),
        { font_size = FONT, color = 0xFFFFD166 })
    if paused then
        local pw, ph = scr:measure_text("PAUSED", { font_size = FONT })
        scr:text(math.floor((W - pw) / 2), math.floor((H - ph) / 2), "PAUSED",
            { font_size = FONT, color = 0xFFFFD166 })
    end
    if over then
        local gw, gh = scr:measure_text("GAME OVER", { font_size = FONT })
        scr:text(math.floor((W - gw) / 2), math.floor((H - gh) / 2), "GAME OVER",
            { font_size = FONT, color = 0xFFFF6B6B })
    end
    scr:present()
end

score, paused, over, left, acc = 0, false, false, 45, 1000
next_mole()
local ticker = delay.periodic(33)
while running do
    local x, y, e = poll_touch()
    if x and e == 0 and not paused and not over then
        local hx, hy = holes[cur][1], holes[cur][2]
        local dx, dy = x - hx, y - hy
        if dx * dx + dy * dy <= HIT_R * HIT_R then
            score = score + 1
            beep(1300, 45)
            next_mole()
        end
    end
    if not paused and not over then
        left = left - 33 / 1000
        hit_t = hit_t + 33
        if hit_t > 1200 then next_mole() end
        if left <= 0 then
            left = 0
            over = true
            beep(200, 400)
        end
    end
    acc = acc + 33
    if acc >= 33 then
        acc = 0
        draw()
    end
    ticker:wait()
end
close_audio()
pcall(function() scr:close() end)
