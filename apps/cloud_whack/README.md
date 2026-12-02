# Cloud Whack

A 45-second whack-a-mole game rendered on the device display with the plain `display` Lua module. Six holes are laid out in a 3×2 grid; one mole is raised at a time and moves on a timer or after a hit.

## Requirements

- A display; hole centres are ratios of the panel and the hole/mole radii scale with it, capped by the hole spacing so they never overlap on narrow screens.
- Touch input for hitting the mole, pausing, and exiting.
- Optional on-board speaker output for hit/pause/end tones. Audio failures are ignored.

## Controls

- Tap the raised mole to score; each hit immediately raises the next mole.
- The mole also relocates every ~1.2 s if it is not hit, and each hit resets that timer.
- Bottom-right corner toggles pause; bottom-left corner exits to the Launcher.
- The round ends at 0 s with a game-over banner and a low tone.

## Installation and launch

Install the complete `cloud_whack/` package under `apps/` in the device's DATA root, then publish it with `publish_app`. Resolve the DATA root through the device storage API rather than assuming `/fatfs`. Write scripts and assets first, then `launcher.json`.

`launcher.json` contains launch settings and an embedded `catalog` object for the site listing; the device ignores `catalog`.

## Implementation

`scripts/main.lua` opens the display, polls touch, tracks the active hole and countdown, and redraws the frame each tick. It reads no other App's files and calls no capability; the only kernel dependencies are the `display`, `audio`, and `delay` Lua modules.
