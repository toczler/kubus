class_name KubusBot
extends RefCounted
## Bot: depth-first search over the real physics (from referenz/bot.js). Returns an input sequence; each entry
## holds for `takt` physics steps. A level only counts as done as a cube with normal gravity.

## result: {ok, eingaben (inputs): Array[bool], takt, knoten (nodes), weitest (furthest x)}
static func loesen(L: KubusLevel, takt := 6, max_knoten := 400000, halten := false) -> Dictionary:
	var besucht := {}
	var pfad: Array = []
	var stapel: Array = [{"s": KubusPhysik.start(), "tiefe": 0, "a": null}]
	var knoten := 0
	var weitest := 0.0
	while not stapel.is_empty():
		var n: Dictionary = stapel.pop_back()
		var s: KubusPhysik.Zustand = n["s"]
		if n["a"] != null:
			pfad.resize(n["tiefe"] - 1)
			pfad.append(n["a"])
		if s.fertig:
			if s.grav == 1 and s.modus == "wuerfel":
				return {"ok": true, "eingaben": pfad.duplicate(), "takt": takt, "knoten": knoten}
			continue
		knoten += 1
		if knoten > max_knoten:
			break
		var optionen: Array = [not s.vorher, s.vorher] if halten else [true, false]
		for a in optionen:
			var c := s.kopie()
			var i := 0
			while i < takt and not c.tot and not c.fertig:
				KubusPhysik.schritt(L, c, a)
				i += 1
			if c.tot:
				continue
			weitest = maxf(weitest, c.x)
			# JS Math.round rounds .5 up: floor(x + 0.5)
			var key := "%d|%d|%d|%d%s%d%d|%d" % [c.schritt, int(floorf(c.y * 32.0 + 0.5)), int(floorf(c.vy * 4.0 + 0.5)),
				c.grav, c.modus, 1 if c.puffer else 0, 1 if c.vorher else 0, c.benutzt.size()]
			if besucht.has(key):
				continue
			besucht[key] = true
			stapel.append({"s": c, "tiefe": n["tiefe"] + 1, "a": a})
	return {"ok": false, "eingaben": null, "takt": takt, "knoten": knoten, "weitest": weitest / L.ende}

## input for physics step number `schritt`
static func eingabe(loesung: Dictionary, schritt: int) -> bool:
	var e: Array = loesung["eingaben"]
	var i: int = schritt / int(loesung["takt"])
	return i < e.size() and e[i]

## as a list of the steps where the key changes (leaderboard format)
static func wechsel(loesung: Dictionary) -> Array:
	var w := []
	var d := false
	var n: int = loesung["eingaben"].size() * int(loesung["takt"])
	for t in n:
		var e := eingabe(loesung, t)
		if e != d:
			w.append(t)
			d = e
	return w
