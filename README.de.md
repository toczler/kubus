# Kubus

Rhythmus-Jump'n'Run mit Godot 4: Der Würfel läuft von selbst, du springst nur. Fünf Level mit Sprungpads,
Sprungringen, Schwerkraft-Portalen und Schiff-Abschnitten, Übungsmodus mit Checkpoints, ein Bot, der jedes Level
vorspielt, fünf Spielerstile mit freien Farben und Musik je Level.

**Download** für Windows und Linux: [neuestes Release](https://github.com/toczler/kubus/releases/latest).
Das Spiel läuft komplett offline auf dem Desktop; eine Browserfassung gibt es nicht.

**Steuerung:** Leertaste / Pfeil hoch / W / Maus / Gamepad A = springen (halten = weiter springen, als Schiff steigen),
Esc oder P = Pause, R = neu starten, Z/X = Checkpoint setzen/löschen (Übung), H = Hitboxen, F11 = Vollbild.

**Selbst starten:** Godot 4.7 installieren, dann `godot --path godot`. Tests und Export: siehe [README.md](README.md).

Spielstand und Einstellungen bleiben lokal (`user://kubus.json`). Ohne Server (nur für Entwicklung, `--server=<url>`)
ist das Ranglisten-Menü ausgeblendet.

Lizenz: MIT.
