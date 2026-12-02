# 接方块 (Cloud Catch)

A reflex game rendered on the device display with the plain `display` Lua module. A block bounces around the screen; tap it to score, and each hit plays a short tone.

## Requirements

- A display; brick size, travel speed and hit margins scale with the panel's smaller side.
- Touch input for tapping the block, pausing, and exiting.
- Optional on-board speaker output for the hit beep. Audio failures are ignored, so the game still runs without a speaker.

## Controls

- Tap inside or near the block to score.
- Bottom-right corner toggles pause; bottom-left corner exits to the Launcher.
- Frame rate is fixed at ~30 fps (`delay.periodic(33)`).

## Installation and launch

Install the complete `cloud_catch/` package under `apps/` in the device's DATA root, then publish it with `publish_app`. Resolve the DATA root through the device storage API rather than assuming `/fatfs`. Write scripts and assets first, then `launcher.json`.

`launcher.json` contains launch settings and an embedded `catalog` object for the site listing; the device ignores `catalog`.

## Implementation

`scripts/main.lua` opens the display, polls touch, moves the block with a simple bounce model, and redraws the whole frame each tick. It reads no other App's files and calls no capability; the only kernel dependencies are the `display`, `audio`, and `delay` Lua modules.
