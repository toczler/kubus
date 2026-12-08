class_name Welt
extends Node2D
## Draws the game world at native resolution: gradient, parallax, blocks, spikes, objects, player, particles.
## The glow comes from the WorldEnvironment (colours above 1.0 glow) – no pre-rendered sprites needed.

var m: Node            # Main (state is read from here)
var glow_tex: GradientTexture2D
var B := 60.0          # pixels per block
var zeit := 0.0

# Kubus palette: jump pads/rings orange, gravity flip violet, normal gravity teal, ship red-orange, cube white
const OBJ_FARBE := {"p": "#ff9f1c", "P": "#ff9f1c", "o": "#ff9f1c", "G": "#b46bff", "N": "#2ee6b0", "S": "#ff5a36", "C": "#e8f0ff"}
const KANTE := Color(1.15, 1.2, 1.4)

func _ready() -> void:
	glow_tex = GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	glow_tex.gradient = g
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)
	glow_tex.width = 256
	glow_tex.height = 256

func _hell(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)

func _ell(cx: float, cy: float, rx: float, ry: float, a0: float, a1: float, n := 24) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		var a := a0 + (a1 - a0) * i / n
		p.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return p

var t_sum := 0.0
var t_n := 0
func _draw() -> void:
	if m == null or m.L == null:
		return
	var t0 := Time.get_ticks_usec()
	_zeichnen()
	t_sum += Time.get_ticks_usec() - t0
	t_n += 1

func _zeichnen() -> void:
	zeit = Time.get_ticks_msec() / 1000.0
	var v := get_viewport_rect().size
	var w := v.x
	var h := v.y
	B = minf(h / 10.5, w / 15.0)
	var L: KubusLevel = m.L
	var farbe := Color(m.def["farbe"])
	var puls: float = m.puls
	var cam: Vector2 = m.cam_anzeige()
	var sx := func(x: float) -> float: return (x - cam.x) * B
	var sy := func(y: float) -> float: return h - (y - cam.y) * B

	# background: gradient, slightly brighter on the beat
	var oben := farbe.lerp(Color.BLACK, 0.42).lerp(Color.WHITE, 0.05 * puls)
	var unten := farbe.lerp(Color.BLACK, 0.78)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([oben, oben, unten, unten]))
	# depth: two layers of squares with parallax
	for e in [[0.1, 6.0, 0.035], [0.25, 3.5, 0.06]]:
		var tiefe: float = e[0]
		var q: float = e[1]
		var a: float = e[2]
		var px := cam.x * tiefe
		var py := cam.y * tiefe
		var lw := maxf(1.0, B * 0.04)
		for gx in range(int(floor(px / q)) - 1, int(px / q + w / B / q) + 2):
			for gy in range(int(floor(py / q)) - 1, int(py / q + h / B / q) + 2):
				if ((gx * 7 + gy * 13 + (1 if tiefe > 0.2 else 0)) & 3) != 0:
					continue
				var X: float = (gx * q - px) * B
				var Y: float = h - (gy * q - py + q) * B
				var sz := q * B * 0.9
				draw_rect(Rect2(X, Y, sz, sz), Color(1, 1, 1, a * 0.5))
				draw_rect(Rect2(X, Y, sz, sz), Color(1, 1, 1, a), false, lw, true)
	# light rays on the beat
	for i in (3 if m.spei.einst["grafik"] >= 2 else 0):
		var bx := fmod(i * 0.37 + cam.x * 0.012, 1.0) * w
		draw_polygon(PackedVector2Array([Vector2(bx - 40, 0), Vector2(bx + 40, 0), Vector2(bx + 260, h), Vector2(bx - 160, h)]),
			PackedColorArray([Color(1, 1, 1, 0.025 + 0.03 * puls), Color(1, 1, 1, 0.025 + 0.03 * puls), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]))

	# floor and (with a fixed height) ceiling
	var y_boden: float = sy.call(0.0)
	_flaeche(y_boden, h, farbe, cam, w, sx)
	_linie(y_boden, 1.0, w, puls)
	if m.def.get("decke", false):
		var y_decke: float = sy.call(float(L.hoehe))
		if y_decke > 0:
			_flaeche(y_decke, 0.0, farbe, cam, w, sx)
			_linie(y_decke, -1.0, w, puls)

	# cells in the visible area
	var x0 := maxi(0, int(floor(cam.x)) - 1)
	var x1 := mini(L.breite - 1, int(ceil(cam.x + w / B)) + 1)
	var y0 := maxi(0, int(floor(cam.y)) - 1)
	var y1 := mini(L.hoehe - 1, int(ceil(cam.y + h / B)) + 1)
	var kanten := PackedVector2Array()
	var innen := PackedVector2Array()
	var lw := maxf(1.5, B * 0.06)
	var blk_hell := farbe.lerp(Color.BLACK, 0.55)
	var blk_dunkel := farbe.lerp(Color.BLACK, 0.85)
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			var z: String = L.spalten[x][y]
			if z == " ":
				continue
			var X: float = sx.call(float(x))
			var Y: float = sy.call(float(y + 1))
			if z == "#":
				var frei_oben := L.zelle(x, y + 1) != "#"
				var c0 := blk_hell if frei_oben else blk_dunkel
				draw_primitive(PackedVector2Array([Vector2(X, Y), Vector2(X + B + 0.5, Y), Vector2(X + B + 0.5, Y + B + 0.5), Vector2(X, Y + B + 0.5)]),
					PackedColorArray([c0, c0, blk_dunkel, blk_dunkel]), PackedVector2Array())
				var i0 := Vector2(X + B * 0.18, Y + B * 0.18)
				var i1 := Vector2(X + B * 0.82, Y + B * 0.82)
				innen.append_array(PackedVector2Array([i0, Vector2(i1.x, i0.y), Vector2(i1.x, i0.y), i1, i1, Vector2(i0.x, i1.y), Vector2(i0.x, i1.y), i0]))
				if frei_oben:
					kanten.append(Vector2(X, Y)); kanten.append(Vector2(X + B, Y))
				if L.zelle(x, y - 1) != "#" and y > 0:
					kanten.append(Vector2(X, Y + B)); kanten.append(Vector2(X + B, Y + B))
				if L.zelle(x - 1, y) != "#":
					kanten.append(Vector2(X, Y)); kanten.append(Vector2(X, Y + B))
				if L.zelle(x + 1, y) != "#":
					kanten.append(Vector2(X + B, Y)); kanten.append(Vector2(X + B, Y + B))
			elif z == "^" or z == "v" or z == "." or z == "'":
				_stachel(z, X, Y, kanten)
	# block edges: first wide and translucent, then sharp (glows through the glow effect as well)
	if innen.size() > 0:
		draw_multiline(innen, Color(1, 1, 1, 0.07), maxf(1.0, B * 0.03), true)
	if kanten.size() > 0:
		draw_multiline(kanten, Color(farbe.lerp(Color.WHITE, 0.6), 0.22), lw * 3.5, true)
		draw_multiline(kanten, KANTE, lw, true)
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			var z: String = L.spalten[x][y]
			if z != " " and "pPoGNSC".contains(z):
				_objekt(L, x, y, z, sx.call(float(x)), sy.call(float(y + 1)), puls)

	# finish: glowing wall
	var xz: float = sx.call(float(L.ende + 1))
	if xz < w + B:
		draw_polygon(PackedVector2Array([Vector2(xz - B * 3, 0), Vector2(xz, 0), Vector2(xz, h), Vector2(xz - B * 3, h)]),
			PackedColorArray([Color(1, 1, 1, 0), Color(1.4, 1.4, 1.4, 0.7), Color(1.4, 1.4, 1.4, 0.7), Color(1, 1, 1, 0)]))

	# attempt counter in the world
	if not m.uebung and m.phase != "demo":
		var text: String = "Bot-Vorführung" if m.bot != null else "Versuch %d" % m.versuch
		var fs := int(B * 0.75)
		draw_string(ThemeDB.fallback_font, Vector2(sx.call(3.0) + 2, sy.call(4.2) + 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(sx.call(3.0), sy.call(4.2)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

	# checkpoints (practice)
	for cp in m.checkpoints:
		var X: float = sx.call(cp["s"].x + 0.5)
		var Y: float = sy.call(cp["s"].y + 0.5)
		if X < -B or X > w + B:
			continue
		draw_colored_polygon(PackedVector2Array([Vector2(X, Y - B * 0.35), Vector2(X + B * 0.25, Y), Vector2(X, Y + B * 0.35), Vector2(X - B * 0.25, Y)]), Color(0.4, 2.0, 0.6))

	var s: KubusPhysik.Zustand = m.s
	if not s.tot and not s.fertig:
		_spur(sx, sy)
		_spieler(sx, sy)
	_partikel(sx, sy)
	if m.hitboxen:
		_hitboxen(sx, sy, x0, x1, y0, y1)

func _flaeche(y0: float, y1: float, farbe: Color, cam: Vector2, w: float, sx: Callable) -> void:
	var c0 := farbe.lerp(Color.BLACK, 0.3)
	var c1 := farbe.lerp(Color.BLACK, 0.6)
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]), PackedColorArray([c0, c0, c1, c1]))
	var x := floorf(cam.x / 2.0) * 2.0
	while x < cam.x + w / B + 2:
		draw_rect(Rect2(sx.call(x), minf(y0, y1), B, absf(y1 - y0)), Color(0, 0, 0, 0.14))
		x += 2.0

func _linie(y: float, a: float, w: float, puls: float) -> void:
	var lb := maxf(2.0, B * 0.05)
	var ly := y + a * lb / 2.0
	var pts := PackedVector2Array([Vector2(0, ly), Vector2(w * 0.2, ly), Vector2(w * 0.8, ly), Vector2(w, ly)])
	var glow := 0.15 + 0.2 * puls
	draw_polyline_colors(PackedVector2Array([Vector2(0, ly + a * lb), Vector2(w * 0.2, ly + a * lb), Vector2(w * 0.8, ly + a * lb), Vector2(w, ly + a * lb)]),
		PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, glow), Color(1, 1, 1, glow), Color(1, 1, 1, 0)]), lb * 4.0, true)
	var hl := 1.4 + 0.8 * puls
	draw_polyline_colors(pts, PackedColorArray([Color(hl, hl, hl, 0), Color(hl, hl, hl, 1), Color(hl, hl, hl, 1), Color(hl, hl, hl, 0)]), lb, true)

func _stachel(z: String, X: float, Y: float, kanten: PackedVector2Array) -> void:
	var klein := z == "." or z == "'"
	var unten := z == "^" or z == "."
	var hh := (0.45 if klein else 0.92) * B
	var a: Vector2
	var sp: Vector2
	var c: Vector2
	if unten:
		a = Vector2(X + B * 0.08, Y + B)
		sp = Vector2(X + B / 2, Y + B - hh)
		c = Vector2(X + B * 0.92, Y + B)
	else:
		a = Vector2(X + B * 0.08, Y)
		sp = Vector2(X + B / 2, Y + hh)
		c = Vector2(X + B * 0.92, Y)
	draw_primitive(PackedVector2Array([a, sp, c]), PackedColorArray([Color.BLACK, Color("#3a4252"), Color.BLACK]), PackedVector2Array())
	kanten.append_array(PackedVector2Array([a, sp, sp, c, c, a]))

func _objekt(L: KubusLevel, x: int, y: int, z: String, X: float, Y: float, puls: float) -> void:
	var o = L.objekt_in.get("%d,%d" % [x, y])
	var benutzt: bool = o != null and (m.s as KubusPhysik.Zustand).benutzt.has(o["n"])
	var f := Color(OBJ_FARBE[z])
	var hf := _hell(f, 1.15)
	if z == "p" or z == "P":
		var a := 0.5 if benutzt else 1.0
		var pts: PackedVector2Array = _ell(X + B / 2, Y if z == "P" else Y + B, B * 0.42, B * 0.2, 0.0, PI) if z == "P" else _ell(X + B / 2, Y + B, B * 0.42, B * 0.2, PI, TAU)
		draw_colored_polygon(pts, Color(hf.r, hf.g, hf.b, a))
	elif z == "o":
		var r := B * 0.36 * (1.0 + 0.12 * puls)
		var a := 0.35 if benutzt else 1.0
		draw_circle(Vector2(X + B / 2, Y + B / 2), r, Color(1.3, 0.7, 0.2, 0.3 * a), true)
		draw_arc(Vector2(X + B / 2, Y + B / 2), r, 0, TAU, 40, Color(hf.r, hf.g, hf.b, a), B * 0.1, true)
		draw_arc(Vector2(X + B / 2, Y + B / 2), r * 1.35, 0, TAU, 40, Color(f.r, f.g, f.b, 0.25 * a), B * 0.04, true)
	else:
		var cx := X + B / 2
		var cy := Y + B / 2
		var wob := 1.0 + 0.04 * sin(zeit * 5.0 + x)
		draw_polyline(_ell(cx, cy, B * 0.32 * wob, B * 1.45, 0, TAU, 40), Color(hf.r, hf.g, hf.b, 0.95), B * 0.14, true)
		draw_polyline(_ell(cx, cy, B * 0.2, B * 1.3, 0, TAU, 40), Color(1.3, 1.3, 1.3), B * 0.05, true)
		# sparks travelling along the portal
		for i in 6:
			var ph := fmod(zeit * 0.8 + i / 6.0, 1.0)
			var yy := cy + B * 1.3 * (1.0 - 2.0 * ph)
			var xx := cx + sin(zeit * 3.0 + i * 2.0) * B * 0.28
			draw_circle(Vector2(xx, yy), B * 0.045, Color(hf.r, hf.g, hf.b, 0.9 * sin(ph * PI)), true)
		_portal_zeichen(z, cx, cy)

func _portal_zeichen(z: String, cx: float, cy: float) -> void:
	var u := B * 0.2
	var w := Color(1.3, 1.3, 1.3)
	if z == "G" or z == "N":
		var d := -1.0 if z == "G" else 1.0   # arrow points to the new gravity direction (on screen: y points down)
		draw_colored_polygon(PackedVector2Array([Vector2(cx, cy + d * u * 1.3), Vector2(cx + u, cy - d * u * 0.1), Vector2(cx - u, cy - d * u * 0.1)]), w)
		var y_a := cy - d * u * 1.2
		var y_b := cy - d * u * 0.1
		draw_rect(Rect2(cx - u * 0.3, minf(y_a, y_b), u * 0.6, absf(y_b - y_a)), w)
	elif z == "S":
		draw_colored_polygon(PackedVector2Array([Vector2(cx - u, cy - u * 0.5), Vector2(cx + u * 1.2, cy), Vector2(cx - u, cy + u * 0.5)]), w)
	else:
		draw_rect(Rect2(cx - u * 0.8, cy - u * 0.8, u * 1.6, u * 1.6), w)

func _spur(sx: Callable, sy: Callable) -> void:
	var sp: Array = m.spur
	if sp.size() < 2:
		return
	var f2 := Color(m.farbe2)
	var s: KubusPhysik.Zustand = m.s
	for i in range(1, sp.size()):
		var a := float(i) / sp.size()
		var al := a * (0.25 if s.am_boden else 0.6)
		draw_line(Vector2(sx.call(sp[i - 1].x), sy.call(sp[i - 1].y)), Vector2(sx.call(sp[i].x), sy.call(sp[i].y)),
			Color(f2.r * 1.4, f2.g * 1.4, f2.b * 1.4, al), B * 0.42 * a, true)

func _spieler(sx: Callable, sy: Callable) -> void:
	var s: KubusPhysik.Zustand = m.s
	var p: Vector2 = m.spieler_anzeige()
	var hh := 1.0 if s.modus == "wuerfel" else 0.7
	var c := Vector2(sx.call(p.x + 0.5), sy.call(p.y + hh / 2.0))
	var f1 := Color(m.farbe1)
	var f2 := Color(m.farbe2)
	# glow behind the player (on the beat)
	var gr: float = B * (2.4 + 0.4 * m.puls)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_texture_rect(glow_tex, Rect2(c - Vector2(gr, gr) / 2.0, Vector2(gr, gr)), false, Color(f1.r * 1.2, f1.g * 1.2, f1.b * 1.2, 0.4))
	var sgn := -1.0 if s.grav < 0 else 1.0
	if s.modus == "wuerfel":
		var qx: float = 1.0 + 0.22 * m.quetsch - 0.12 * m.streck
		var qy: float = 1.0 - 0.22 * m.quetsch + 0.16 * m.streck
		var xf := Transform2D(m.rot, Vector2(qx, qy * sgn), 0.0, c + Vector2(0, sgn * B / 2.0 * (1.0 - qy)))
		draw_set_transform_matrix(xf)
		SpielerZeichner.icon(self, B, m.stil, f1, f2)
	else:
		var xf := Transform2D(-m.rot * sgn, Vector2(1.0, sgn), 0.0, c)
		SpielerZeichner.schiff(self, xf, B, m.druck_jetzt() and m.phase != "pause", f1, f2, m.stil, randf())
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _partikel(sx: Callable, sy: Callable) -> void:
	for p in m.partikel:
		var a: float = 1.0 - p["t"] / p["dauer"]
		var f: Color = p["farbe"]
		if p.get("ring", false):
			var r: float = B * (0.4 + p["t"] * (p.get("tempo", 6.0)))
			draw_arc(Vector2(sx.call(p["x"]), sy.call(p["y"])), r, 0, TAU, 48, Color(f.r * 1.5, f.g * 1.5, f.b * 1.5, a), B * 0.12 * a + 1.0, true)
		else:
			var g: float = p["gr"] * B
			var c := Vector2(sx.call(p["x"]), sy.call(p["y"]))
			draw_set_transform_matrix(Transform2D(p.get("rot", 0.0) + p["t"] * p.get("spin", 0.0), Vector2(1, 1), 0.0, c))
			draw_rect(Rect2(-g / 2, -g / 2, g, g), Color(f.r, f.g, f.b, f.a * a))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _hitboxen(sx: Callable, sy: Callable, x0: int, x1: int, y0: int, y1: int) -> void:
	var L: KubusLevel = m.L
	var s: KubusPhysik.Zustand = m.s
	var rect := func(a0: float, a1: float, b0: float, b1: float, f: Color) -> void:
		draw_rect(Rect2(sx.call(a0), sy.call(b1), (a1 - a0) * B, (b1 - b0) * B), f, false, maxf(1.5, B * 0.035))
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			var z: String = L.spalten[x][y]
			if KubusPhysik.GEFAHR.has(z):
				var g: Array = KubusPhysik.GEFAHR[z]
				rect.call(x + g[0], x + g[1], y + g[2], y + g[3], Color("#ff3030"))
			elif z == "#":
				rect.call(x, x + 1.0, y, y + 1.0, Color(0.31, 0.63, 1.0, 0.6))
			elif z == "p":
				rect.call(x, x + 1.0, y, y + 0.25, Color("#3dff6e"))
			elif z == "P":
				rect.call(x, x + 1.0, y + 0.75, y + 1.0, Color("#3dff6e"))
			elif z == "o":
				draw_arc(Vector2(sx.call(x + 0.5), sy.call(y + 0.5)), 0.6 * B, 0, TAU, 32, Color("#3dff6e"), 2.0)
			elif z != " " and "GNSC".contains(z):
				rect.call(x + 0.3, x + 0.7, y - 1.0, y + 2.0, Color("#3dff6e"))
	if not s.tot:
		var hh := 1.0 if s.modus == "wuerfel" else 0.7
		rect.call(s.x, s.x + 1.0, s.y, s.y + hh, Color("#ffd23f"))
		rect.call(s.x + KubusPhysik.INNEN, s.x + 1.0 - KubusPhysik.INNEN, s.y + KubusPhysik.INNEN * hh, s.y + hh - KubusPhysik.INNEN * hh, Color("#ff3030"))
