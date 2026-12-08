extends SceneTree
## Compares the GDScript physics with the runs of the JS reference (testdaten/faelle.json).
## Usage: godot --headless --path godot --script res://skripte/physik_test.gd

const TOL := 1e-9

func _init() -> void:
	var level := {}
	var ld: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/level.json"))
	var fehler := 0
	for id in ld:
		level[id] = KubusLevel.aus_dict(id, ld[id])
		var f: String = level[id].berechne_fassung()
		if f != ld[id]["fassung"]:
			print("FEHLER Fassung ", id, ": ", f, " statt ", ld[id]["fassung"])
			fehler += 1
	var faelle: Array = JSON.parse_string(FileAccess.get_file_as_string("res://testdaten/faelle.json"))
	var maxabw := 0.0
	var t0 := Time.get_ticks_msec()
	for i in faelle.size():
		var fall: Dictionary = faelle[i]
		var L: KubusLevel = level[fall["level"]]
		var w: Array = fall["wechsel"]
		var s := KubusPhysik.start()
		var d := false
		var wi := 0
		while not s.tot and not s.fertig and s.schritt < 30000:
			while wi < w.size() and w[wi] <= s.schritt:
				d = not d
				wi += 1
			KubusPhysik.schritt(L, s, d)
		var prozent := 100 if s.fertig else int(floorf(KubusPhysik.fortschritt(L, s) * 100.0))
		var e: Dictionary = fall["erwartet"]
		var abw := maxf(maxf(absf(s.x - e["x"]), absf(s.y - e["y"])), absf(s.vy - e["vy"]))
		maxabw = maxf(maxabw, abw)
		if abw > TOL or s.schritt != int(e["schritt"]) or s.tot != e["tot"] or s.fertig != e["fertig"] or prozent != int(e["prozent"]):
			fehler += 1
			print("FEHLER Lauf %d (%s): x=%s/%s y=%s/%s schritt=%d/%d tot=%s/%s fertig=%s/%s %%=%d/%d" % [
				i, fall["level"], s.x, e["x"], s.y, e["y"], s.schritt, int(e["schritt"]), s.tot, e["tot"], s.fertig, e["fertig"], prozent, int(e["prozent"])])
	print("%d Läufe, %d Fehler, größte Abweichung %s, %d ms" % [faelle.size(), fehler, maxabw, Time.get_ticks_msec() - t0])
	quit(1 if fehler else 0)
