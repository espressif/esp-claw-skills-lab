# Voice

A control surface for the on-device voice loop. The App draws a large TALK button and mirrors the state reported by the `voice_chat` capability: `idle`, `listening`, `thinking`, `speaking`, and `error`.

## Requirements

- A display; layout is computed from the panel width and height.
- Touch input for the TALK button, or the BOOT button where the board maps it.
- A kernel that registers the `voice_chat` capability, with ASR / TTS / LLM backends configured. Without them the App still starts but stays in `error`.
- `lvgl`, `capability`, `json`, and `delay` Lua modules.

## Controls

- Press and hold TALK to start listening; release to finish the utterance.
- While `speaking`, pressing the button sends `interrupt` to stop playback.
- The state line and button colour update automatically by polling `voice_chat` status every four ticks.

## Installation and launch

Install the complete `voice/` package under `apps/` in the device's DATA root, then publish it with `publish_app`. Resolve the DATA root through the device storage API rather than assuming `/fatfs`. Write scripts and assets first, then `launcher.json`.

`launcher.json` contains launch settings and an embedded `catalog` object for the site listing; the device ignores `catalog`.

## Implementation

`scripts/voice.lua` builds an LVGL screen (title, state line, hint, TALK button) and translates press/release into `voice_chat` actions (`begin`, `end`, `interrupt`, `status`). Using the widget stack instead of immediate-mode `display` keeps the system HUD and edge gestures available over this page. All audio capture, recognition, LLM, and playback stay in the capability; the App owns no voice logic and reads no other App's files.
