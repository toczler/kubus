class_name Welt
extends Node2D
## The game world at native resolution. Style: flat colours, dark outlines, dusky background with parallax.
## Static parts are drawn once and only moved: the background (Kulisse) and the level in pieces (LevelTeil).
## Only what moves is drawn every frame here: objects, finish, player, trail, particles, dust.

var m: Node            # Main (state is read from here)
var glow_tex: GradientTexture2D
var B := 60.0          # pixels per block
var zeit := 0.0
var st: Dictionary = {}

var kulisse: Kulisse
var kulisse_vp: SubViewport      # background is rendered at half resolution (it fills the whole screen several times)
var kulisse_bild: Sprite2D
var teile_knoten: Node2D
var teile: Array[LevelTeil] = []
var _gebaut_fuer := ""   # level id + size the pieces were drawn for

# object colours (gameplay meaning, the same in every level): jump pads/rings orange, gravity flip violet,
# normal gravity teal, ship red-orange, cube white
const OBJ_FARBE := {"p": "#ffb02e", "P": "#ffb02e", "o": "#ffb02e", "G": "#b77bff", "N": "#3ee0b0", "S": "#ff6a3d", "C": "#eef2ff"}
const U := Stimmung.UMRISS

func _ready() -> void:
	glow_tex = GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	glow_tex.gradient = g
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)
	glow_tex.width = 128
	glow_tex.height = 128
	kulisse_vp = SubViewport.new()
	kulisse_vp.disable_3d = true
	kulisse_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(kulisse_vp)
	kulisse = Kulisse.new()
	kulisse_vp.add_child(kulisse)
	kulisse_bild = Sprite2D.new()
	kulisse_bild.centered = false
	kulisse_bild.texture = kulisse_vp.get_texture()
	kulisse_bild.show_behind_parent = true
	add_child(kulisse_bild)
	teile_knoten = Node2D.new()
	teile_knoten.show_behind_parent = true
	add_child(teile_knoten)

func _ell(cx: float, cy: float, rx: float, ry: float, a0: float, a1: float, n := 24) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		var a := a0 + (a1 - a0) * i / n
		p.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return p

## (re)build background and level pieces when the level or the window size changes
func _aufbauen(L: KubusLevel, w: float, h: float) -> void:
	var echt := get_window().size
	var schluessel := "%s|%d|%d|%d" % [L.id, int(w), int(h), echt.y]
	if schluessel == _gebaut_fuer:
		return
	_gebaut_fuer = schluessel
	st = Stimmung.fuer(L.id, Color(m.def["farbe"]))
	# half the real pixel height, at least 360 lines; the sprite scales it back to the screen
	var k := maxf(360.0, echt.y * 0.5) / h
	kulisse_vp.size = Vector2i(ceili(w * k), ceili(h * k))
	kulisse.scale = Vector2(k, k)
	kulisse_bild.scale = Vector2(w / kulisse_vp.size.x, h / kulisse_vp.size.y)
	kulisse.einrichten(st, w, h)
	for t in teile:
		t.queue_free()
	teile.clear()
	var x := 0
	while x < L.breite:
		var t := LevelTeil.new(L, x, B, st, m.def.get("decke", false))
		t.visible = false
		teile_knoten.add_child(t)
		teile.append(t)
		x += LevelTeil.BREITE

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
	_aufbauen(L, w, h)
	var cam: Vector2 = m.cam_anzeige()
	var sx := func(x: float) -> float: return (x - cam.x) * B
	var sy := func(y: float) -> float: return h - (y - cam.y) * B

	# move the static parts
	kulisse.bewegen(cam, B)
	var y_boden: float = sy.call(0.0)
	for t in teile:
		var X: float = sx.call(float(t.x0))
		var sichtbar := X < w + 2.0 and X + LevelTeil.BREITE * B > -2.0
		t.visible = sichtbar
		if sichtbar:
			t.position = Vector2(X, y_boden)

	# objects in the visible area
	var x0 := maxi(0, int(floor(cam.x)) - 1)
	var x1 := mini(L.breite - 1, int(ceil(cam.x + w / B)) + 1)
	var y0 := maxi(0, int(floor(cam.y)) - 1)
	var y1 := mini(L.hoehe - 1, int(ceil(cam.y + h / B)) + 1)
	for o in L.objekte:
		if o["x"] < x0:
			continue
		if o["x"] > x1:
			break
		_objekt(o, o["x"], o["y"], o["c"], sx.call(float(o["x"])), sy.call(float(o["y"] + 1)))

	# finish: a band of warm light
	var xz: float = sx.call(float(L.ende + 1))
	if xz < w + B:
		var l0 := Color(1.0, 0.95, 0.8, 0.0)
		var l1 := Color(1.0, 0.95, 0.8, 0.55)
		draw_polygon(PackedVector2Array([Vector2(xz - B * 3, 0), Vector2(xz, 0), Vector2(xz, h), Vector2(xz - B * 3, h)]),
			PackedColorArray([l0, l1, l1, l0]))
		draw_rect(Rect2(xz - B * 0.12, 0, B * 0.12, h), Color(1, 0.97, 0.88, 0.9))

	# attempt counter in the world
	if not m.uebung and m.phase != "demo":
		var tx: float = sx.call(3.0)
		if tx > -B * 8 and tx < w:
			var text: String = "Bot-Vorführung" if m.bot != null else "Versuch %d" % m.versuch
			var fs := int(B * 0.75)
			var ty: float = sy.call(4.2)
			draw_string_outline(ThemeDB.fallback_font, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(B * 0.12), U)
			draw_string(ThemeDB.fallback_font, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#f6efe2"))

	# checkpoints (practice): green crystals
	for cp in m.checkpoints:
		var X: float = sx.call(cp["s"].x + 0.5)
		var Y: float = sy.call(cp["s"].y + 0.5)
		if X < -B or X > w + B:
			continue
		var pts := PackedVector2Array([Vector2(X, Y - B * 0.35), Vector2(X + B * 0.25, Y), Vector2(X, Y + B * 0.35), Vector2(X - B * 0.25, Y)])
		draw_colored_polygon(pts, Color("#5fe07a"))
		draw_colored_polygon(PackedVector2Array([pts[0], pts[1], Vector2(X, Y)]), Color("#b6ffb0"))
		pts.append(pts[0])
		draw_polyline(pts, U, maxf(2.0, B * 0.05), true)

	_staub_zeichnen(w, h, cam)
	var s: KubusPhysik.Zustand = m.s
	if not s.tot and not s.fertig:
		_spur(sx, sy)
		_spieler(sx, sy)
	_partikel(sx, sy)
	if m.hitboxen:
		_hitboxen(sx, sy, x0, x1, y0, y1)

## slow dust in the air (screen space, wraps around)
func _staub_zeichnen(w: float, h: float, cam: Vector2) -> void:
	var c: Color = st.get("oben_hell", Color.WHITE)
	for i in 22:
		var gx := Stimmung.zufall(i, 71)
		var gy := Stimmung.zufall(i, 72)
		var x := fposmod(gx * w * 1.2 - cam.x * B * (0.35 + 0.3 * gx) - zeit * 12.0, w * 1.2) - w * 0.1
		var y := fposmod(gy * h + sin(zeit * 0.7 + i) * 14.0 - zeit * 6.0, h)
		var g := B * (0.04 + 0.04 * Stimmung.zufall(i, 73))
		draw_rect(Rect2(x, y, g, g), Color(c.r, c.g, c.b, 0.35))

func _objekt(o: Dictionary, x: int, y: int, z: String, X: float, Y: float) -> void:
	var benutzt: bool = (m.s as KubusPhysik.Zustand).benutzt.has(o["n"])
	var f := Color(OBJ_FARBE[z])
	var lw := maxf(2.0, B * 0.06)
	if z == "p" or z == "P":
		# jump pad: a flat dome with a lighter top
		var a := 0.55 if benutzt else 1.0
		var unten := z == "p"
		var pts: PackedVector2Array = _ell(X + B / 2, Y + B if unten else Y, B * 0.42, B * 0.22, PI if unten else 0.0, TAU if unten else PI, 16)
		draw_colored_polygon(pts, Color(f.r, f.g, f.b, a))
		var innen: PackedVector2Array = _ell(X + B / 2, Y + B if unten else Y, B * 0.26, B * 0.11, PI if unten else 0.0, TAU if unten else PI, 12)
		draw_colored_polygon(innen, Color(1, 0.93, 0.7, a))
		pts.append(pts[0])
		draw_polyline(pts, U, lw, true)
	elif z == "o":
		# jump ring: soft halo, dark ring, coloured ring, light arc
		var c := Vector2(X + B / 2, Y + B / 2)
		var r := B * 0.36
		var a := 0.4 if benutzt else 1.0
		var r2 := r * (1.25 + 0.06 * sin(zeit * 4.0 + x))
		draw_circle(c, r2, Color(f.r, f.g, f.b, 0.18 * a), true, -1.0, true)
		draw_arc(c, r, 0, TAU, 32, Color(U.r, U.g, U.b, a), B * 0.18, true)
		draw_arc(c, r, 0, TAU, 32, Color(f.r, f.g, f.b, a), B * 0.1, true)
		draw_arc(c, r, PI * 1.1, PI * 1.6, 10, Color(1, 0.95, 0.8, 0.9 * a), B * 0.04, true)
	else:
		# portal: tall oval frame with a translucent inside, sparks travel along it
		var cx := X + B / 2
		var cy := Y + B / 2
		var wob := 1.0 + 0.04 * sin(zeit * 5.0 + x)
		var rand := _ell(cx, cy, B * 0.32 * wob, B * 1.45, 0, TAU, 32)
		draw_colored_polygon(rand, Color(f.r, f.g, f.b, 0.22))
		draw_polyline(rand, U, B * 0.24, true)
		draw_polyline(rand, f, B * 0.13, true)
		draw_polyline(_ell(cx, cy, B * 0.32 * wob, B * 1.45, PI * 1.05, PI * 1.45, 10), f.lerp(Color.WHITE, 0.6), B * 0.05, true)
		for i in 5:
			var ph := fmod(zeit * 0.8 + i / 5.0, 1.0)
			var yy := cy + B * 1.3 * (1.0 - 2.0 * ph)
			var xx := cx + sin(zeit * 3.0 + i * 2.0) * B * 0.26
			var g := B * 0.07
			draw_rect(Rect2(xx - g / 2, yy - g / 2, g, g), Color(f.lerp(Color.WHITE, 0.5), sin(ph * PI)))
		_portal_zeichen(z, cx, cy)

func _portal_zeichen(z: String, cx: float, cy: float) -> void:
	var u := B * 0.2
	var w := Color("#fbf6ec")
	var pts: PackedVector2Array
	if z == "G" or z == "N":
		var d := -1.0 if z == "G" else 1.0   # arrow points to the new gravity direction (on screen: y points down)
		var k := u * 0.3
		pts = PackedVector2Array([Vector2(cx, cy + d * u * 1.3), Vector2(cx + u, cy - d * u * 0.1), Vector2(cx + k, cy - d * u * 0.1),
			Vector2(cx + k, cy - d * u * 1.2), Vector2(cx - k, cy - d * u * 1.2), Vector2(cx - k, cy - d * u * 0.1), Vector2(cx - u, cy - d * u * 0.1)])
	elif z == "S":
		pts = PackedVector2Array([Vector2(cx - u, cy - u * 0.5), Vector2(cx + u * 1.2, cy), Vector2(cx - u, cy + u * 0.5)])
	else:
		pts = PackedVector2Array([Vector2(cx - u * 0.8, cy - u * 0.8), Vector2(cx + u * 0.8, cy - u * 0.8), Vector2(cx + u * 0.8, cy + u * 0.8), Vector2(cx - u * 0.8, cy + u * 0.8)])
	draw_colored_polygon(pts, w)
	pts.append(pts[0])
	draw_polyline(pts, U, maxf(2.0, B * 0.05), true)

func _spur(sx: Callable, sy: Callable) -> void:
	var sp: Array = m.spur
	if sp.size() < 2:
		return
	var f2 := Color(m.farbe2)
	var s: KubusPhysik.Zustand = m.s
	var pts := PackedVector2Array()
	var farben := PackedColorArray()
	for i in sp.size():
		var a := float(i) / sp.size()
		pts.append(Vector2(sx.call(sp[i].x), sy.call(sp[i].y)))
		farben.append(Color(f2.r, f2.g, f2.b, a * (0.2 if s.am_boden else 0.45)))
	draw_polyline_colors(pts, farben, B * 0.3, true)

func _spieler(sx: Callable, sy: Callable) -> void:
	var s: KubusPhysik.Zustand = m.s
	var p: Vector2 = m.spieler_anzeige()
	var hh := 1.0 if s.modus == "wuerfel" else 0.7
	var c := Vector2(sx.call(p.x + 0.5), sy.call(p.y + hh / 2.0))
	var f1 := Color(m.farbe1)
	var f2 := Color(m.farbe2)
	# soft light behind the player
	var gr: float = B * 2.2
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_texture_rect(glow_tex, Rect2(c - Vector2(gr, gr) / 2.0, Vector2(gr, gr)), false, Color(f1.r, f1.g, f1.b, 0.22))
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
			draw_arc(Vector2(sx.call(p["x"]), sy.call(p["y"])), r, 0, TAU, 32, Color(f.r, f.g, f.b, a), B * 0.12 * a + 1.0, true)
		else:
			var g: float = p["gr"] * B
			var c := Vector2(sx.call(p["x"]), sy.call(p["y"]))
			draw_set_transform_matrix(Transform2D(p.get("rot", 0.0) + p["t"] * p.get("spin", 0.0), Vector2(1, 1), 0.0, c))
			if g > B * 0.12:
				var k := maxf(1.5, B * 0.035)
				draw_rect(Rect2(-g / 2 - k, -g / 2 - k, g + 2 * k, g + 2 * k), Color(U.r, U.g, U.b, f.a * a))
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
