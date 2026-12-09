class_name LevelTeil
extends Node2D
## One piece of the level (BREITE columns): ground, ceiling, rock blocks and spikes. Drawn once; the world only moves it.
## Local origin = left end of the piece at floor height (world y = 0); one cell = B pixels, y points up in the world.
## All shapes are collected into one triangle list and sent as a single draw command (many small draw_rect/
## draw_polygon calls cost one draw call each on the GPU side). Only the spike outlines are an extra antialiased call.

const BREITE := 16

var L: KubusLevel
var x0 := 0
var B := 60.0
var st: Dictionary
var decke := false

var _p := PackedVector2Array()
var _f := PackedColorArray()
var _stachel_rand := PackedVector2Array()   # members: packed arrays passed to functions are copies


func _init(level: KubusLevel, start: int, b: float, stimmung: Dictionary, mit_decke: bool) -> void:
	L = level
	x0 = start
	B = b
	st = stimmung
	decke = mit_decke


func _fest(x: int, y: int) -> bool:
	if y < 0:
		return true
	if y >= L.hoehe:
		return decke
	return L.zelle(x, y) == "#"


# --- triangle collector ---
func _dreieck(a: Vector2, b: Vector2, c: Vector2, f: Color) -> void:
	_p.append(a); _p.append(b); _p.append(c)
	_f.append(f); _f.append(f); _f.append(f)

func _viereck(a: Vector2, b: Vector2, c: Vector2, d: Vector2, fa: Color, fb: Color, fc: Color, fd: Color) -> void:
	_p.append(a); _p.append(b); _p.append(c)
	_p.append(a); _p.append(c); _p.append(d)
	_f.append(fa); _f.append(fb); _f.append(fc)
	_f.append(fa); _f.append(fc); _f.append(fd)

func _rechteck(r: Rect2, f: Color) -> void:
	_viereck(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), f, f, f, f)

## straight stroke of width w from a to b (ends extended by w/2, so corners close)
func _strich(a: Vector2, b: Vector2, w: float, f: Color) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * w / 2.0
	var a2 := a - d * w / 2.0
	var b2 := b + d * w / 2.0
	_viereck(a2 + n, b2 + n, b2 - n, a2 - n, f, f, f, f)


func _draw() -> void:
	_p = PackedVector2Array()
	_f = PackedColorArray()
	var x1 := mini(x0 + BREITE, L.breite)
	var fels: Color = st["fels"]
	var tief: Color = st["fels_tief"]
	var oben: Color = st["oben"]
	var oben_hell: Color = st["oben_hell"]
	var u := Stimmung.UMRISS
	var lw := maxf(2.0, B * 0.07)
	var X0 := 0.0
	var X1 := (x1 - x0) * B + 0.5   # slight overlap against hairline gaps between pieces
	var tiefe_boden := B * 14.0

	# ground: rock, darker further down
	_viereck(Vector2(X0, 0), Vector2(X1, 0), Vector2(X1, tiefe_boden), Vector2(X0, tiefe_boden), fels, fels, tief, tief)
	if decke:
		var yd := -L.hoehe * B
		_viereck(Vector2(X0, yd), Vector2(X1, yd), Vector2(X1, yd - tiefe_boden), Vector2(X0, yd - tiefe_boden), fels, fels, tief, tief)

	# blocks
	for x in range(x0, x1):
		var X := (x - x0) * B
		for y in L.hoehe:
			if L.spalten[x][y] != "#":
				continue
			var Y := -(y + 1) * B
			# darker the deeper the cell lies inside the rock
			var d := 0
			while d < 3 and _fest(x, y + d + 1) and y + d + 1 < L.hoehe:
				d += 1
			_rechteck(Rect2(X, Y, B + 0.5, B + 0.5), fels.lerp(tief, d / 3.0 * 0.8))
			_details(x, y, X, Y, fels.lerp(tief, 0.5 + d * 0.15))

	# rock details in ground and ceiling
	for x in range(x0, x1):
		var X := (x - x0) * B
		_details(x, -1, X, 0.0, fels.lerp(tief, 0.45))
		if decke:
			_details(x, L.hoehe, X, -(L.hoehe + 1) * B, fels.lerp(tief, 0.45))

	# overgrown top surface, darker bottom side, light/dark sides, then the outline on every free side
	var rand: Array[Vector2] = []
	for x in range(x0, x1):
		var X := (x - x0) * B
		for y in range(-1, L.hoehe + (1 if decke else 0)):
			if not _fest(x, y):
				continue
			var Y := -(y + 1) * B
			if not _fest(x, y + 1):
				_bewuchs(x, y, X, Y, oben, oben_hell)
				rand.append(Vector2(X, Y)); rand.append(Vector2(X + B, Y))
			if not _fest(x, y - 1):
				_rechteck(Rect2(X, Y + B * 0.84, B + 0.5, B * 0.16), tief)
				rand.append(Vector2(X, Y + B)); rand.append(Vector2(X + B, Y + B))
			if not _fest(x - 1, y) and x > 0:
				rand.append(Vector2(X, Y)); rand.append(Vector2(X, Y + B))
				_rechteck(Rect2(X, Y, B * 0.08, B), Color(1, 1, 1, 0.06))
			if not _fest(x + 1, y):
				rand.append(Vector2(X + B, Y)); rand.append(Vector2(X + B, Y + B))
				_rechteck(Rect2(X + B * 0.9, Y, B * 0.1, B), Color(0, 0, 0, 0.15))
	for i in range(0, rand.size(), 2):
		_strich(rand[i], rand[i + 1], lw, u)

	# spikes: fill into the triangle list, outlines antialiased in one extra call
	_stachel_rand = PackedVector2Array()
	for x in range(x0, x1):
		var X := (x - x0) * B
		for y in L.hoehe:
			var z: String = L.spalten[x][y]
			if z == "^" or z == "v" or z == "." or z == "'":
				_stachel(z, X, -(y + 1) * B)

	if _p.size() > 0:
		var idx := PackedInt32Array()
		idx.resize(_p.size())
		for i in _p.size():
			idx[i] = i
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, _p, _f)
	if _stachel_rand.size() > 0:
		draw_multiline(_stachel_rand, u, maxf(2.0, B * 0.06), true)
	_p = PackedVector2Array()
	_f = PackedColorArray()


## small stones and cracks; the same in every run (hash of the cell)
func _details(x: int, y: int, X: float, Y: float, c: Color) -> void:
	var r := Stimmung.zufall(x, y, 1)
	if r < 0.45:
		var px := X + B * (0.15 + 0.5 * Stimmung.zufall(x, y, 2))
		var py := Y + B * (0.3 + 0.45 * Stimmung.zufall(x, y, 3))
		_rechteck(Rect2(px, py, B * 0.22, B * 0.12), c)
		_rechteck(Rect2(px + B * 0.03, py - B * 0.03, B * 0.12, B * 0.04), Color(1, 1, 1, 0.07))
	if r > 0.8:
		var a := Vector2(X + B * 0.2, Y + B * 0.25)
		var k := c.darkened(0.2)
		var w := maxf(1.0, B * 0.035)
		_strich(a, a + Vector2(B * 0.18, B * 0.15), w, k)
		_strich(a + Vector2(B * 0.18, B * 0.15), a + Vector2(B * 0.12, B * 0.35), w, k)
		_strich(a + Vector2(B * 0.12, B * 0.35), a + Vector2(B * 0.3, B * 0.5), w, k)


## grass/moss band on top with a lighter edge, drips and short blades (no outline on the blades:
## dark-edged blades would read like small spikes)
func _bewuchs(x: int, y: int, X: float, Y: float, oben: Color, hell: Color) -> void:
	var dick := B * 0.2
	_rechteck(Rect2(X, Y, B + 0.5, dick), oben)
	_rechteck(Rect2(X, Y, B + 0.5, B * 0.05), hell)
	for k in 2:
		var r := Stimmung.zufall(x, y, 30 + k)
		if r < 0.55:
			var px := X + B * (0.1 + 0.4 * k + 0.3 * Stimmung.zufall(x, y, 40 + k))
			var lang := B * (0.08 + 0.16 * r)
			_dreieck(Vector2(px, Y + dick - 1), Vector2(px + B * 0.14, Y + dick - 1), Vector2(px + B * 0.07, Y + dick + lang), oben)
	for k in 3:
		var r := Stimmung.zufall(x, y, 50 + k)
		if r < 0.6:
			var px := X + B * (0.12 + 0.3 * k + 0.12 * r)
			var hh := B * (0.06 + 0.08 * r)
			_dreieck(Vector2(px - B * 0.035, Y + 1), Vector2(px + B * 0.015, Y - hh), Vector2(px + B * 0.04, Y + 1), oben)


## spikes as pale thorns with a shadowed half and a dark outline (they must stay easy to read)
func _stachel(z: String, X: float, Y: float) -> void:
	var klein := z == "." or z == "'"
	var unten := z == "^" or z == "."
	var hh := (0.45 if klein else 0.9) * B
	var basis := Y + B if unten else Y
	var spitze := Vector2(X + B / 2, basis - hh if unten else basis + hh)
	var a := Vector2(X + B * 0.1, basis)
	var c := Vector2(X + B * 0.9, basis)
	var m := Vector2(X + B * 0.5, basis)
	var hell: Color = st["stachel"]
	var dunkel: Color = hell.lerp(st["fels_tief"], 0.45)
	_dreieck(a, spitze, m, hell)
	_dreieck(m, spitze, c, dunkel)
	_stachel_rand.append_array(PackedVector2Array([a, spitze, spitze, c, c, a]))
