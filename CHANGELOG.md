# Changelog

## 0.2.0 – 2026-12-08

- Desktop only: the web export is gone (it lagged in the browser), together with the bundled Noto fonts.
- Offline only: the "Rangliste & Name" menu is hidden unless a development server is given with `--server=<url>`
  or `KUBUS_API`; the stored server setting is no longer used.
- Fix: the finish screen said "Schon in der Rangliste mit 100 %" even when offline.

## 0.1.0 – 2026-12-08

First public release.

- Five levels, practice mode with checkpoints, bot demo, five player styles, music per level.
- Deterministic physics (1/240 s), checked against the JavaScript reference (110 runs, 0 errors).
- Own colour palette: orange/white default cube; portals violet (gravity flip), teal (normal gravity),
  red-orange (ship) and white (cube); jump pads and rings orange.
- Web export (single-threaded) with bundled Noto fonts as emoji/symbol fallback; no quit button in the browser.
- Export scripts find Godot via `$env:GODOT` or `PATH`.
- Code comments in English.
