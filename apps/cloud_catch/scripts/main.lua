-- Official ESP-Claw App entry: cloud_catch
local display = require("display")
local delay = require("delay")
local audio = require("audio")

local scr = display.open()
local info = scr:info()
local W, H = info.width, info.height

-- Panels range from 160x120 up to 800x480. Every size is derived from the
-- smaller side so the same package plays the same on each board.
local FIT = math.min(W / 320, H / 240)
if FIT < 0.75 then FIT = 0.75 elseif FIT > 1.5 then FIT = 1.5 end

local function scaled(value, lo, hi)
    local out = math.floor(value * FIT + 0.5)
    if out < lo then return lo end
    if out > hi then return hi end
    return out
end

local BRICK = scaled(80, 36, 132)
local STEP = scaled(4, 2, 9)
local CORNER = scaled(60, 28, 96)
local HIT_PAD = scaled(40, 18, 72)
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
local bx, by, bw, bh = W / 2, H / 2, BRICK, BRICK
local vx, vy = STEP, math.max(2, STEP - 1)
local score, paused, over, pressed, running = 0, false, false, false, true
local acc = 1000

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

local ticker = delay.periodic(33)
while running do
    local x, y, e = poll_touch()
    if x and e == 0 and not paused and not over then
        if x > bx - HIT_PAD and x < bx + bw + HIT_PAD and y > by - HIT_PAD and y < by + bh + HIT_PAD then
            score = score + 1
            beep(1300, 50)
            vx = math.random(2, 5) * (math.random(0, 1) == 1 and 1 or -1)
            vy = math.random(2, 5) * (math.random(0, 1) == 1 and 1 or -1)
        end
    end
    if not paused and not over then
        bx = bx + vx
        by = by + vy
        if bx < 0 or bx > W - bw then vx = -vx end
        if by < 0 or by > H - bh then vy = -vy end
    end
    acc = acc + 33
    if acc >= 33 then
        acc = 0
        scr:begin({ clear = 0xFF0B1220 })
        scr:fill_rect(0, 0, W, H, 0xFF0B1220)
        scr:fill_rect(math.floor(bx), math.floor(by), bw, bh, 0xFF38BDF8)
        scr:text(24, 18, "SCORE " .. score, { font_size = FONT, color = 0xFFFFFFFF })
        if paused then
            local tw, th = scr:measure_text("PAUSED", { font_size = FONT })
            scr:text(math.floor((W - tw) / 2), math.floor((H - th) / 2), "PAUSED",
                { font_size = FONT, color = 0xFFFFD166 })
        end
        scr:present()
    end
    ticker:wait()
end
close_audio()
pcall(function() scr:close() end)
