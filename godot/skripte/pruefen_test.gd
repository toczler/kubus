extends SceneTree
## Level check: does the bot find a path with takt 6, and does that path hold when replayed
## with the physics? Usage: godot --headless --path godot --script res://skripte/pruefen_test.gd

func _init() -> void:
	var ld: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/level.json"))
	var fehler := 0
	for id in ld:
		var L := KubusLevel.aus_dict(id, ld[id])
		var t0 := Time.get_ticks_msec()
		var r := KubusBot.loesen(L, 6)
		var ms := Time.get_ticks_msec() - t0
		if not r["ok"]:
			print("FEHLER %s: Bot findet keinen Weg (bis %d %%)" % [L.name, int(r["weitest"] * 100)])
			fehler += 1
			continue
		# replay
		var s := KubusPhysik.start()
		while not s.tot and not s.fertig and s.schritt < 40000:
			KubusPhysik.schritt(L, s, KubusBot.eingabe(r, s.schritt))
		var ok := s.fertig and not s.tot
		print("%-16s Bot ok, %d Knoten, %d ms, Nachspielen %s" % [L.name, r["knoten"], ms, "ok" if ok else "FEHLER"])
		if not ok:
			fehler += 1
	print("%d Fehler" % fehler)
	quit(1 if fehler else 0)
