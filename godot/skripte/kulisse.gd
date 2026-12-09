class_name Kulisse
extends Node2D
## Background: dusky sky with moon and stars, three layers of mountain silhouettes with parallax and haze.
## Every part is drawn once (Godot keeps the draw commands); per frame only the layer positions change.

const TIEFE := [0.06, 0.14, 0.26]       # parallax factor per layer (far to near)
const HORIZONT := [0.50, 0.60, 0.70]    # base line of the layer as a share of the screen height

var st: Dictionary = {}
var w := 1280.0
var h := 720.0
var himmel: Node2D
var ebenen: Array[Node2D] = []
var periode := 1920.0


func _init() -> void:
	himmel = Node2D.new()
	himmel.draw.connect(_himmel_zeichnen)
	add_child(himmel)
	for i in TIEFE.size():
		var e := Node2D.new()
		e.draw.connect(_ebene_zeichnen.bind(e, i))
		add_child(e)
		ebenen.append(e)


## new level or new window size: draw everything again (rare)
func einrichten(stimmung: Dictionary, breite: float, hoehe: float) -> void:
	st = stimmung
	w = breite
	h = hoehe
	periode = maxf(w * 1.5, 1200.0)
	himmel.queue_redraw()
	for e in ebenen:
		e.queue_redraw()


func bewegen(cam: Vector2, B: float) -> void:
	for i in ebenen.size():
		var t: float = TIEFE[i]
		ebenen[i].position = Vector2(-fposmod(cam.x * B * t, periode), (cam.y + 1.6) * B * t * 1.5)


func _himmel_zeichnen() -> void:
	if st.is_empty():
		return
	var oben: Color = st["himmel_oben"]
	var unten: Color = st["himmel_unten"]
	var mitte := oben.lerp(unten, 0.45)
	var hz := h * 0.72
	himmel.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, hz * 0.55), Vector2(0, hz * 0.55)]),
		PackedColorArray([oben, oben, mitte, mitte]))
	himmel.draw_polygon(PackedVector2Array([Vector2(0, hz * 0.55), Vector2(w, hz * 0.55), Vector2(w, hz), Vector2(0, hz)]),
		PackedColorArray([mitte, mitte, unten, unten]))
	himmel.draw_rect(Rect2(0, hz, w, h - hz + 2), unten)
	# stars in the dark upper part
	for i in 70:
		var x := Stimmung.zufall(i, 1) * w
		var y := Stimmung.zufall(i, 2) * hz * 0.5
		var a := (0.25 + 0.6 * Stimmung.zufall(i, 3)) * (1.0 - y / (hz * 0.5))
		var g := 1.0 + float(i % 7 == 0) * 1.0
		himmel.draw_rect(Rect2(x, y, g * h / 720.0, g * h / 720.0), Color(1, 1, 1, a))
	# moon with soft halo and a few darker spots
	var mond: Color = st["mond"]
	var mp := Vector2(w * 0.74, h * 0.2)
	var mr := h * 0.085
	for k in 3:
		himmel.draw_circle(mp, mr * (1.35 + k * 0.45), Color(mond.r, mond.g, mond.b, 0.035), true, -1.0, true)
	himmel.draw_circle(mp, mr, mond, true, -1.0, true)
	himmel.draw_circle(mp + Vector2(mr * 0.12, mr * 0.08), mr * 0.92, mond.lerp(unten, 0.18), true, -1.0, true)
	for k in 3:
		var p := mp + Vector2(cos(k * 2.1 + 0.4), sin(k * 2.1 + 0.4)) * mr * 0.45
		himmel.draw_circle(p, mr * (0.12 + 0.06 * k), mond.lerp(unten, 0.35), true, -1.0, true)
	# long flat cloud streaks
	for i in 6:
		var cx := Stimmung.zufall(i, 11) * w
		var cy := hz * (0.25 + 0.5 * Stimmung.zufall(i, 12))
		var cw := w * (0.15 + 0.2 * Stimmung.zufall(i, 13))
		var c := mitte.lerp(unten, 0.6)
		himmel.draw_rect(Rect2(cx, cy, cw, h * 0.012), Color(c.r, c.g, c.b, 0.55))
		himmel.draw_rect(Rect2(cx + cw * 0.2, cy + h * 0.012, cw * 0.6, h * 0.008), Color(c.r, c.g, c.b, 0.35))


## height of the silhouette at u (0..1 over one period); periodic, so the strip repeats without a seam
func _form(i: int, u: float) -> float:
	var s := TAU * u
	match i:
		0:   # far: jagged peaks
			var v := 0.45 * sin(s * 3.0 + 0.7) + 0.3 * sin(s * 7.0 + 2.1) + 0.25 * absf(sin(s * 13.0 + 0.3))
			return 0.13 + 0.09 * v
		1:   # middle: rock tables with flat tops and steep sides
			var v := 0.5 + 0.5 * sin(s * 4.0 + 1.3) + 0.3 * sin(s * 9.0 + 0.4)
			var tisch := smoothstep(0.42, 0.52, v) * 0.6 + smoothstep(0.95, 1.05, v) * 0.4
			return 0.035 + 0.12 * tisch + 0.006 * sin(s * 41.0)
		_:   # near: rolling hills
			return 0.05 + 0.035 * sin(s * 5.0 + 0.5) + 0.02 * sin(s * 11.0 + 1.7)


func _ebene_zeichnen(e: Node2D, i: int) -> void:
	if st.is_empty():
		return
	var berge: Color = st["berge"]
	var dunst: Color = st["himmel_unten"]
	var farbe: Color = [berge.lerp(dunst, 0.55), berge.lerp(dunst, 0.22), berge.lerp(st["fels_tief"], 0.45)][i]
	var basis: float = h * HORIZONT[i]
	var n := 240
	var pts := PackedVector2Array()
	var breite := periode * 2.0 + 4.0
	for k in n * 2 + 1:
		var u := float(k) / n
		var x := u * periode
		var y := basis - _form(i, fmod(u, 1.0)) * h
		pts.append(Vector2(x, y))
	var unten := h * 3.0
	pts.append(Vector2(breite, unten))
	pts.append(Vector2(0, unten))
	e.draw_colored_polygon(pts, farbe)
	# spires and thin trees on the near layer
	if i == 2:
		for k in 46:
			var u := (k + Stimmung.zufall(k, 21)) / 23.0
			var x := u * periode
			var y := basis - _form(2, fmod(u, 1.0)) * h + 2.0
			var hh := h * (0.03 + 0.05 * Stimmung.zufall(k, 22))
			var bb := hh * 0.28
			e.draw_colored_polygon(PackedVector2Array([Vector2(x - bb, y), Vector2(x, y - hh), Vector2(x + bb, y)]), farbe)
	# haze: the lower part fades into the horizon colour
	var dunst_a := Color(dunst.r, dunst.g, dunst.b, 0.0)
	var dunst_b := Color(dunst.r, dunst.g, dunst.b, [0.35, 0.3, 0.22][i])
	var y0 := basis - h * 0.02
	var y1 := basis + h * 0.22
	e.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(breite, y0), Vector2(breite, y1), Vector2(0, y1)]),
		PackedColorArray([dunst_a, dunst_a, dunst_b, dunst_b]))
	e.draw_rect(Rect2(0, y1, breite, unten - y1), dunst_b)
