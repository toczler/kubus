class_name KubusPhysik
extends RefCounted
## Deterministic fixed-step physics of Kubus (1/240 s). Ported from referenz/physik.js with identical arithmetic
## (GDScript uses 64-bit floats like JS). No scene tree, no Godot physics, no randomness.
## Units: 1 block = 1, y points up, floor at y = 0, ceiling at y = level.hoehe.

const DT := 1.0 / 240.0
const TEMPO := 10.4
const G := 97.6
const SPRUNG := 20.5
const PAD := 27.6
const MAX_FALL := 26.0
const SCHIFF_HOCH := 46.0
const SCHIFF_RUNTER := 40.0
const SCHIFF_MAX := 9.5
const KANTE := 0.35
const INNEN := 0.3
const ANLAUF := 14
const AUSLAUF := 14

# hazards as rectangles relative to the cell: [x0, x1, y0, y1]
const GEFAHR := {
	"^": [0.4, 0.6, 0.0, 0.45],
	"v": [0.4, 0.6, 0.55, 1.0],
	".": [0.38, 0.62, 0.0, 0.22],
	"'": [0.38, 0.62, 0.78, 1.0],
}

class Zustand:
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var vy := 0.0
	var grav := 1
	var modus := "wuerfel"   # "wuerfel" (cube) | "schiff" (ship)
	var am_boden := true
	var vorher := false
	var puffer := false
	var tot := false
	var fertig := false
	var schritt := 0
	var spruenge := 0
	var benutzt: Array = []

	func kopie() -> Zustand:
		var z := Zustand.new()
		z.x = x; z.y = y; z.vy = vy; z.grav = grav; z.modus = modus
		z.am_boden = am_boden; z.vorher = vorher; z.puffer = puffer
		z.tot = tot; z.fertig = fertig; z.schritt = schritt; z.spruenge = spruenge
		z.benutzt = benutzt.duplicate()
		return z

static func start() -> Zustand:
	return Zustand.new()

static func fortschritt(L: KubusLevel, s: Zustand) -> float:
	return clampf(s.x / L.ende, 0.0, 1.0)

static func _hoehe(s: Zustand) -> float:
	return 1.0 if s.modus == "wuerfel" else 0.7

static func _kasten(s: Zustand) -> Array:
	return [s.x, s.x + 1.0, s.y, s.y + _hoehe(s)]   # x0, x1, y0, y1

static func _ueberlapp(k: Array, x0: float, x1: float, y0: float, y1: float) -> bool:
	return k[0] < x1 and k[1] > x0 and k[2] < y1 and k[3] > y0

static func schritt(L: KubusLevel, s: Zustand, gedrueckt: bool) -> Zustand:
	if s.tot or s.fertig:
		return s
	if gedrueckt and not s.vorher:
		s.puffer = true
	if not gedrueckt:
		s.puffer = false
	s.vorher = gedrueckt
	var gr: float = float(s.grav)

	if s.modus == "wuerfel":
		if s.am_boden and gedrueckt:
			s.vy = SPRUNG * gr
			s.am_boden = false
			s.puffer = false
			s.spruenge += 1
		s.vy -= G * gr * DT
		if s.vy * gr < -MAX_FALL:
			s.vy = -MAX_FALL * gr
	else:
		s.vy += (SCHIFF_HOCH if gedrueckt else -SCHIFF_RUNTER) * gr * DT
		if s.vy > SCHIFF_MAX:
			s.vy = SCHIFF_MAX
		if s.vy < -SCHIFF_MAX:
			s.vy = -SCHIFF_MAX
	s.x += TEMPO * DT
	s.y += s.vy * DT
	s.am_boden = false
	s.schritt += 1

	_bloecke(L, s)
	if not s.tot:
		_gefahren(L, s)
	if not s.tot:
		_objekte(L, s)
	if not s.tot and s.x >= L.ende:
		s.fertig = true
	return s

static func _aufsetzen(s: Zustand, h: float, oben: float, unten: float) -> void:
	if s.grav > 0:
		s.y = oben
	else:
		s.y = unten - h
	s.vy = 0.0
	s.am_boden = true

static func _anstossen(s: Zustand, h: float, oben: float, unten: float) -> void:
	if s.grav > 0:
		s.y = unten - h
	else:
		s.y = oben
	s.vy = 0.0

static func _bloecke(L: KubusLevel, s: Zustand) -> void:
	var h := _hoehe(s)
	var gr := s.grav
	var schiff := s.modus == "schiff"
	if s.y < 0.0:
		if gr > 0:
			_aufsetzen(s, h, 0.0, 0.0)
		else:
			s.y = 0.0
			if s.vy < 0.0:
				s.vy = 0.0
	if s.y + h > L.hoehe:
		if gr < 0:
			_aufsetzen(s, h, float(L.hoehe), float(L.hoehe))
		else:
			s.y = L.hoehe - h
			if s.vy > 0.0:
				s.vy = 0.0

	# pass 1: land on blocks (or, as a ship, bump the top)
	var k := _kasten(s)
	var x := int(floorf(k[0]))
	while x < k[1]:
		var y := int(floorf(k[2]))
		while y < k[3]:
			if L.zelle(x, y) == "#" and _ueberlapp(k, x, x + 1, y, y + 1):
				var fuss: float = (y + 1) - k[2] if gr > 0 else k[3] - y
				var kopf: float = k[3] - y if gr > 0 else (y + 1) - k[2]
				var steigt := s.vy * gr > 0.0
				if not steigt and fuss <= KANTE:
					_aufsetzen(s, h, y + 1, y)
					k = _kasten(s)
				elif schiff and steigt and kopf <= KANTE:
					_anstossen(s, h, y + 1, y)
					k = _kasten(s)
			y += 1
		x += 1
	# pass 2: is the inner box inside a block? -> dead
	var i0: float = k[0] + INNEN
	var i1: float = k[1] - INNEN
	var j0: float = k[2] + INNEN * h
	var j1: float = k[3] - INNEN * h
	x = int(floorf(i0))
	while x < i1:
		var y2 := int(floorf(j0))
		while y2 < j1:
			if L.zelle(x, y2) == "#":
				s.tot = true
				return
			y2 += 1
		x += 1

static func _gefahren(L: KubusLevel, s: Zustand) -> void:
	var k := _kasten(s)
	var x := int(floorf(k[0]))
	while x < k[1]:
		var y := int(floorf(k[2]))
		while y < k[3]:
			var r = GEFAHR.get(L.zelle(x, y))
			if r != null and _ueberlapp(k, x + r[0], x + r[1], y + r[2], y + r[3]):
				s.tot = true
				return
			y += 1
		x += 1

static func _objekte(L: KubusLevel, s: Zustand) -> void:
	var k := _kasten(s)
	var xa := int(floorf(k[0])) - 1
	var xe := int(floorf(k[1]))
	var ya := int(floorf(k[2])) - 2
	var ye := int(floorf(k[3])) + 1
	for x in range(xa, xe + 1):
		for y in range(ya, ye + 1):
			var o = L.objekt_in.get("%d,%d" % [x, y])
			if o == null or s.benutzt.has(o["n"]):
				continue
			var c: String = o["c"]
			if c == "p" or c == "P":
				var y0: float = float(y) if c == "p" else y + 0.75
				var y1: float = y + 0.25 if c == "p" else float(y + 1)
				if not _ueberlapp(k, x, x + 1, y0, y1):
					continue
				s.vy = PAD * (1.0 if c == "p" else -1.0)
				s.am_boden = false
				s.benutzt.append(o["n"])
			elif c == "o":
				var dx := maxf(maxf(k[0] - (x + 0.5), 0.0), (x + 0.5) - k[1])
				var dy := maxf(maxf(k[2] - (y + 0.5), 0.0), (y + 0.5) - k[3])
				if dx * dx + dy * dy > 0.6 * 0.6 or not s.puffer:
					continue
				s.vy = SPRUNG * s.grav
				s.am_boden = false
				s.puffer = false
				s.spruenge += 1
				s.benutzt.append(o["n"])
			else:
				if not _ueberlapp(k, x + 0.3, x + 0.7, y - 1, y + 2):
					continue
				s.benutzt.append(o["n"])
				if c == "G" and s.grav > 0:
					s.grav = -1; s.vy *= 0.5; s.am_boden = false
				if c == "N" and s.grav < 0:
					s.grav = 1; s.vy *= 0.5; s.am_boden = false
				if c == "S" and s.modus != "schiff":
					s.modus = "schiff"; s.vy *= 0.5; s.am_boden = false
				if c == "C" and s.modus != "wuerfel":
					s.modus = "wuerfel"; s.vy *= 0.5
