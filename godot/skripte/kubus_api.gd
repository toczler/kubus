class_name KubusApi
extends Node
## Leaderboard client: speaks the HTTP API of the browser version (api/bestenliste.php, eintragen.php, name.php).
## `basis` = URL of the api folder with a trailing slash, empty = offline.

var basis := ""

func aktiv() -> bool:
	return basis != ""

## result: the response as a Dictionary, on errors {ok:false, fehler:"…"}
func anfrage(datei: String, daten = null) -> Dictionary:
	if basis == "":
		return {"ok": false, "fehler": "Kein Server eingestellt"}
	var h := HTTPRequest.new()
	h.timeout = 10.0
	add_child(h)
	var kopf := PackedStringArray(["Content-Type: application/json"])
	var err: int
	if daten == null:
		err = h.request(basis + datei)
	else:
		err = h.request(basis + datei, kopf, HTTPClient.METHOD_POST, JSON.stringify(daten))
	if err != OK:
		h.queue_free()
		return {"ok": false, "fehler": "Keine Verbindung"}
	var r: Array = await h.request_completed
	h.queue_free()
	var j = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if not (j is Dictionary):
		return {"ok": false, "fehler": "Server antwortet nicht"}
	if not j.get("ok", false):
		j["fehler"] = j.get("fehler", "Fehler %d" % r[1])
	return j
