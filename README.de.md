# Kubus

Rhythmus-Jump'n'Run mit Godot 4: Der Würfel läuft von selbst, du springst nur. Fünf Level mit Sprungpads,
Sprungringen, Schwerkraft-Portalen und Schiff-Abschnitten, Übungsmodus mit Checkpoints, ein Bot, der jedes Level
vorspielt, fünf Spielerstile mit freien Farben und Musik je Level.

**Im Browser spielen:** https://toczler.github.io/kubus/ · **Download** für Windows und Linux:
[neuestes Release](https://github.com/toczler/kubus/releases/latest)

**Steuerung:** Leertaste / Pfeil hoch / W / Maus / Gamepad A = springen (halten = weiter springen, als Schiff steigen),
Esc oder P = Pause, R = neu starten, Z/X = Checkpoint setzen/löschen (Übung), H = Hitboxen, F11 = Vollbild.

**Selbst starten:** Godot 4.7 installieren, dann `godot --path godot`. Tests und Export: siehe [README.md](README.md).

Spielstand und Einstellungen bleiben lokal (`user://kubus.json`). Die Rangliste ist optional und braucht einen
eigenen Server; ohne Server läuft alles offline.

Lizenz: MIT; Schriften in `godot/schrift/` unter SIL Open Font License 1.1.
