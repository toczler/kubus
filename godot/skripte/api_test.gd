extends SceneTree
## End-to-end test against a running Kubus leaderboard server: Godot replays runs and submits them, and the server
## must compute the same progress with its own (PHP) physics. The server is not part of this repository.
## Usage: KUBUS_API=http://localhost:8791/projekt/kubus/api/ godot --headless --path godot --script res://skripte/api_test.gd

func _initialize() -> void:
	_los()

func _los() -> void:
	await process_frame
	var api := KubusApi.new()
	root.add_child(api)
	api.basis = OS.get_environment("KUBUS_API")
	if api.basis == "":
		print("KUBUS_API nicht gesetzt")
		quit(2)
		return
	var fehler := 0
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	var name := "GodotTest%d" % (randi() % 100000)
	var j := await api.anfrage("name.php", {"aktion": "sichern", "name": name, "token": token})
	print("Name sichern: ", j)
	if not j.get("ok", false):
		quit(1)
		return
	var ld: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/level.json"))
	var faelle: Array = JSON.parse_string(FileAccess.get_file_as_string("res://testdaten/faelle.json"))
	var geprueft := {}
	for fall in faelle:
		var id: String = fall["level"]
		if geprueft.get(id, 0) >= 2:
			continue
		var w: Array = fall["wechsel"]
		var ints := []
		for t in w:
			ints.append(int(t))
		# random runs only (the server rejects pure bot timings)
		if ints.size() >= 6 and ints.all(func(t): return t % 6 == 0):
			continue
		var L := KubusLevel.aus_dict(id, ld[id])
		var s := KubusPhysik.start()
		var d := false
		var wi := 0
		var gespielt := []   # only the input changes that happened before the end (as recorded in the game)
		while not s.tot and not s.fertig and s.schritt < 30000:
			while wi < ints.size() and ints[wi] <= s.schritt:
				d = not d
				gespielt.append(s.schritt)
				wi += 1
			KubusPhysik.schritt(L, s, d)
		ints = gespielt
		var prozent := 100 if s.fertig else int(floorf(KubusPhysik.fortschritt(L, s) * 100.0))
		if prozent < 1:
			continue
		geprueft[id] = geprueft.get(id, 0) + 1
		var r := await api.anfrage("eintragen.php", {"level": id, "fassung": L.berechne_fassung(), "name": name, "token": token,
			"prozent": prozent, "versuche": 1, "wechsel": ints})
		var ok: bool = r.get("ok", false)
		print("%-16s Godot %3d %%  Server: %s" % [L.name, prozent, ("ok, Platz %d" % int(r["eigen"]["platz"])) if ok else r.get("fehler")])
		if not ok and not String(r.get("fehler", "")).contains("Begrenzung") and not String(r.get("fehler", "")).contains("zu viele"):
			fehler += 1
	# full runs: the bot's solution plus one input change behind the finish (changes nothing, so it does not look like the bot)
	var bot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/bot.json"))
	for id in ld:
		var L := KubusLevel.aus_dict(id, ld[id])
		var eing: Array = []
		for e in bot[id]["eingaben"]:
			eing.append(int(e) == 1)
		var lsg := {"eingaben": eing, "takt": int(bot[id]["takt"])}
		var s := KubusPhysik.start()
		while not s.tot and not s.fertig and s.schritt < 40000:
			KubusPhysik.schritt(L, s, KubusBot.eingabe(lsg, s.schritt))
		var w := KubusBot.wechsel(lsg)
		w.append(s.schritt + 1)
		var r := await api.anfrage("eintragen.php", {"level": id, "fassung": L.berechne_fassung(), "name": name, "token": token,
			"prozent": 100 if s.fertig else 0, "versuche": 1, "wechsel": w})
		var ok: bool = r.get("ok", false) and s.fertig
		print("%-16s Godot: %s, %d Schritte  Server: %s" % [L.name, "geschafft" if s.fertig else "tot", s.schritt, ("ok, 100 %") if r.get("ok", false) else r.get("fehler")])
		if not ok:
			fehler += 1
	var l := await api.anfrage("bestenliste.php?level=erste-schritte&limit=5")
	print("Bestenliste: ", (l["eintraege"] as Array).size(), " Einträge, ", l["anzahl"], " gesamt")
	print("%d Fehler" % fehler)
	quit(1 if fehler else 0)
