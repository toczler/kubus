# Changelog

## 0.3.0 – 2026-12-09

- New look: flat colours with dark outlines instead of neon glow. Each level has its own mood (evening lake,
  green valley, violet planet, red desert, volcanic night) with a dusky sky, moon, stars and three parallax
  mountain layers; rock terrain with an overgrown top edge; pale spikes; restyled player, ship, pads, rings,
  portals, particles, level cards and menus.
- Much faster: at 1920×1080 on integrated Intel graphics the default setting went from about 11 fps to a steady
  60 fps (VSync). The HDR glow and 4× MSAA are gone, static parts are drawn once (background at half resolution,
  level in pieces with one draw call each, about 440 → 115 draw calls), and the game uses the Compatibility
  renderer (OpenGL).
- Graphics levels are now 540p / 720p / native resolution.
- The automatic graphics message is shorter and wraps instead of running off the screen.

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
