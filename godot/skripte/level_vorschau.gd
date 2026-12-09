class_name LevelVorschau
extends Control
## Small preview for the level card: the busiest part of the level (64 blocks wide).

var level: KubusLevel
var farbe := Color.WHITE
var _start := 0

func setze(l: KubusLevel, f: Color) -> void:
	level = l
	farbe = f
	var best := -1
	_start = KubusPhysik.ANLAUF
	var a := KubusPhysik.ANLAUF
	while a + 64 <= l.ende:
		var n := 0
		for x in range(a, a + 64):
			n += l.spalten[x].length() - l.spalten[x].count(" ")
		if n > best:
			best = n
			_start = a
		a += 4
	queue_redraw()

func _draw() -> void:
	if level == null:
		return
	var st := Stimmung.fuer(level.id, farbe)
	var u := Stimmung.UMRISS
	var w := size.x
	var h := size.y
	var b := w / 64.0
	var boden := h - b * 1.2
	var oben: Color = st["himmel_oben"]
	var unten: Color = st["himmel_unten"]
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([oben, oben, unten, unten]))
	var berge: Color = (st["berge"] as Color).lerp(unten, 0.3)
	var pts := PackedVector2Array()
	for i in 33:
		var x := w * i / 32.0
		pts.append(Vector2(x, boden - h * (0.22 + 0.1 * sin(i * 0.9 + 1.0) + 0.05 * sin(i * 2.3))))
	pts.append(Vector2(w, h))
	pts.append(Vector2(0, h))
	draw_colored_polygon(pts, berge)
	draw_rect(Rect2(0, boden, w, h - boden), st["fels"])
	draw_rect(Rect2(0, boden, w, maxf(1.0, b * 0.25)), st["oben"])
	draw_line(Vector2(0, boden), Vector2(w, boden), u, 1.0)
	var stachel: Color = st["stachel"]
	for i in 64:
		var sp: String = level.spalten[_start + i]
		for y in level.hoehe:
			var z := sp[y]
			if z == " ":
				continue
			var px := i * b
			var py := boden - (y + 1) * b
			if z == "#":
				draw_rect(Rect2(px, py, b, b), st["fels"])
				if y + 1 >= level.hoehe or sp[y + 1] != "#":
					draw_rect(Rect2(px, py, b, maxf(1.0, b * 0.25)), st["oben"])
				draw_rect(Rect2(px, py, b, b), u, false, 1.0)
			elif z == "^" or z == ".":
				var hh := b * (0.45 if z == "." else 0.9)
				var t := PackedVector2Array([Vector2(px, py + b), Vector2(px + b / 2, py + b - hh), Vector2(px + b, py + b)])
				draw_colored_polygon(t, stachel)
				t.append(t[0])
				draw_polyline(t, u, 1.0, true)
			elif z == "v" or z == "'":
				var hh := b * (0.45 if z == "'" else 0.9)
				var t := PackedVector2Array([Vector2(px, py), Vector2(px + b / 2, py + hh), Vector2(px + b, py)])
				draw_colored_polygon(t, stachel)
				t.append(t[0])
				draw_polyline(t, u, 1.0, true)
			elif z == "o":
				draw_arc(Vector2(px + b / 2, py + b / 2), b * 0.38, 0, TAU, 16, u, 3.0, true)
				draw_arc(Vector2(px + b / 2, py + b / 2), b * 0.38, 0, TAU, 16, Color(Welt.OBJ_FARBE["o"]), 1.8, true)
			elif z == "p" or z == "P":
				draw_rect(Rect2(px, py + b * 0.7 if z == "p" else py, b, b * 0.3), Color(Welt.OBJ_FARBE["p"]))
			else:
				var f := Color(Welt.OBJ_FARBE[z])
				draw_arc(Vector2(px + b / 2, py + b / 2), b * 0.6, 0, TAU, 16, u, 3.5, true)
				draw_arc(Vector2(px + b / 2, py + b / 2), b * 0.6, 0, TAU, 16, f, 2.0, true)
