# Kubus

A rhythm platformer made with Godot 4: the cube runs on its own, you only jump. Five levels with jump pads, jump
rings, gravity flips and ship sections, a practice mode with checkpoints, a bot that can play every level for you,
five player styles with free colours, and music for each level.

**Download** for Windows and Linux: [latest release](https://github.com/toczler/kubus/releases/latest).
The game runs fully offline on the desktop; there is no browser version.

The interface is in **German** ("Kubus" means cube). Source code comments are in English; the identifiers are German.

![Main menu](docs/menu.png)

| | |
|---|---|
| ![Level 1](docs/level1.png) | ![Level 3, gravity portal](docs/level3.png) |
| ![Level 4, ship](docs/level4.png) | ![Level select](docs/levels.png) |

## Controls

| Key | Action |
|---|---|
| Space, Up, W, left mouse button, gamepad A | Jump (hold to keep jumping; as a ship: climb) |
| Esc, P, gamepad Start | Pause / back |
| R | Restart the level |
| Z / X | Practice mode: set / remove a checkpoint |
| H | Show hitboxes |
| F11 | Fullscreen |

## Levels

| Level | Stars | What is new |
|---|---|---|
| Erste Schritte | ★ | Jumping over spikes and blocks |
| Sprungbrett | ★★ | Jump pads and jump rings |
| Kopfüber | ★★★ | Gravity portals |
| Düsenflug | ★★★★ | Ship sections in narrow channels |
| Unmöglich | ★★★★★ | All of it, faster and tighter |

Progress, best results and settings are saved locally (`user://kubus.json`).

## How it works

- **Physics** (`godot/skripte/kubus_physik.gd`): deterministic, fixed step of 1/240 s, a plain class without Godot
  physics or randomness. Same inputs always give the same run, so runs can be replayed and checked.
- **Bot** (`kubus_bot.gd`): a depth-first search over the real physics finds an input sequence for each level. The
  solutions are stored in `godot/daten/bot.json` for the demo mode.
- **Drawing** (`welt.gd`, `kulisse.gd`, `level_teil.gd`, `spieler_zeichner.gd`, `stimmung.gd`): everything is drawn
  in code in a flat style with dark outlines: a dusky sky with moon and three mountain layers (parallax), rock terrain
  with an overgrown top, pale spikes. Each level has its own colour mood. Static parts are drawn once and only moved:
  the background is rendered at half resolution, the level in pieces of 16 columns, each piece as a single triangle
  list. Only the player, objects and particles are drawn every frame, interpolated between physics steps.
  The project uses the Compatibility renderer (OpenGL), which is faster than Forward+ for this 2D game on integrated
  graphics. Three graphics levels (540p, 720p, native); the game steps down by itself if the frame rate is too low.
- **Sound** (`klang.gd`): effects are synthesised at runtime. The level music (`godot/audio/*.ogg`) was generated
  by the game's own music code in an earlier browser version.
- **Reference** (`referenz/`): the original JavaScript physics, bot and levels the Godot port was built from.
  `werkzeuge/golden_export.js` turns them into `godot/daten/` and the test cases in `godot/testdaten/`.
- **Leaderboard** (`kubus_api.gd`, development only): with `--server=<url>` or `KUBUS_API` the game can submit runs
  to an HTTP leaderboard server that replays them with the same physics. No server is included; without one the
  leaderboard menu is hidden and the game is fully offline.

## Run, test, export

Needs [Godot 4.7](https://godotengine.org/) (standard build, no .NET).

```sh
godot --path godot                                                        # play
godot --headless --path godot --script res://skripte/physik_test.gd       # 110 runs against the JS reference: 0 errors
godot --headless --path godot --script res://skripte/pruefen_test.gd      # the bot solves all 5 levels
node werkzeuge/golden_export.js                                           # rebuild level data and test cases from referenz/
godot --path godot -- --level=2 --sek=6 --shot=shot.png                   # screenshot self test
```

Exports need the Godot export templates; set `$env:GODOT` if `godot` is not on your PATH:

```powershell
./export_windows.ps1   # export/windows/Kubus.exe (single file)
./export_linux.ps1     # export/linux/kubus.x86_64
```

## Files

| Path | What it is |
|---|---|
| `godot/` | The Godot project (`skripte/` scripts, `daten/` levels and bot solutions, `audio/` music, `testdaten/` test cases) |
| `referenz/` | JavaScript reference: physics, bot, levels |
| `werkzeuge/` | Tool that exports the reference data for Godot |
| `docs/` | Screenshots |

## Licence

MIT, see [LICENSE](LICENSE).
