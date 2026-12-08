class_name KubusSpeicher
extends RefCounted
## Settings, leaderboard token and progress in user://kubus.json (local, never in the repository).

const PFAD := "user://kubus.json"

var einst := {"musik": true, "effekte": true, "uebung": false, "stil": "klassik", "farbe1": "#ff8a1f", "farbe2": "#ffffff",
	"name": "", "server": "", "vollbild": false, "grafik": 2, "grafik_auto": true}
var token := ""
var fortschritt := {}   # level-id -> {best, best_uebung, versuche, geschafft, lauf, fassung, eingereicht}

func laden() -> void:
	if FileAccess.file_exists(PFAD):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PFAD))
		if d is Dictionary:
			einst.merge(d.get("einst", {}), true)
			token = d.get("token", "")
			fortschritt = d.get("fortschritt", {})
	if token.length() != 32:
		token = Crypto.new().generate_random_bytes(16).hex_encode()
		speichern()

func speichern() -> void:
	var f := FileAccess.open(PFAD, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"einst": einst, "token": token, "fortschritt": fortschritt}))

func fort(id: String) -> Dictionary:
	if not fortschritt.has(id):
		fortschritt[id] = {"best": 0, "best_uebung": 0, "versuche": 0, "geschafft": false}
	return fortschritt[id]
