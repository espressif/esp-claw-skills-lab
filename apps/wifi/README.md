# Wi-Fi

Inspect and control the board's Wi-Fi from the device display: switch Wi-Fi on or off, scan nearby access points, show SSID / RSSI / security, and connect to an open or password-protected network. The UI and interaction logic live entirely in Lua; the App only calls the generic `wifi_control` capability.

## Requirements

- A display of at least 125×240.
- Touch input (for the on-screen keyboard and list taps) or an equivalent pointer input.
- The kernel registers the `wifi_control` capability.
- `lvgl`, `capability`, `json`, `storage`, and `delay` Lua modules.

The App loads a CJK-capable font through `lvgl.font_load()` and falls back to the DATA root's `fonts/NotoSansSC-CJK.ttf` when the default font has no Chinese glyphs.

## Controls

- The switch at the top right turns Wi-Fi on or off.
- `Scan` rescans access points and lists SSID, signal strength, and security type.
- Tap a network to connect. Open networks connect immediately; secured networks ask for the password in a modal with an on-screen keyboard.
- The status line refreshes every few seconds and reports `connected` (with IP), `configuration mode` (AP SSID), or `not connected`.

## Installation and launch

Install the complete `wifi/` package under `apps/` in the device's DATA root, then publish it with `publish_app`. Resolve the DATA root through the device storage API rather than assuming `/fatfs`. Write scripts and assets first, then `launcher.json`. Tap the App in the device Launcher to start it.

`launcher.json` contains launch settings and an embedded `catalog` object for the site listing; the device ignores `catalog`. The App does not need `SKILL.md`.

## Implementation

The App is a single Lua script (`scripts/main.lua`). It builds the screen with `lvgl`, calls `wifi_control` with `status`, `set_enabled`, `scan`, and `connect` actions, and marshals every response through `json`. It keeps no state outside its own package and never reads another App's or Skill's files.
