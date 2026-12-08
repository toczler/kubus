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
	var w := size.x
	var h := size.y
	var b := w / 64.0
	var boden := h - b * 1.2
	var oben := farbe.lerp(Color.BLACK, 0.45)
	var unten := farbe.lerp(Color.BLACK, 0.75)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([oben, oben, unten, unten]))
	draw_rect(Rect2(0, boden, w, h - boden), farbe.lerp(Color.BLACK, 0.35))
	draw_line(Vector2(0, boden), Vector2(w, boden), Color(1, 1, 1, 0.8), 1.5, true)
	var kante := Color("#f2f6ff")
	for i in 64:
		var sp: String = level.spalten[_start + i]
		for y in level.hoehe:
			var z := sp[y]
			if z == " ":
				continue
			var px := i * b
			var py := boden - (y + 1) * b
			if z == "#":
				draw_rect(Rect2(px, py, b, b), farbe.lerp(Color.BLACK, 0.7))
				draw_rect(Rect2(px + 0.5, py + 0.5, b - 1, b - 1), kante, false, 1.0)
			elif z == "^" or z == ".":
				var hh := b * (0.45 if z == "." else 0.9)
				draw_colored_polygon(PackedVector2Array([Vector2(px, py + b), Vector2(px + b / 2, py + b - hh), Vector2(px + b, py + b)]), kante)
			elif z == "v" or z == "'":
				var hh := b * (0.45 if z == "'" else 0.9)
				draw_colored_polygon(PackedVector2Array([Vector2(px, py), Vector2(px + b / 2, py + hh), Vector2(px + b, py)]), kante)
			elif z == "o":
				draw_arc(Vector2(px + b / 2, py + b / 2), b * 0.38, 0, TAU, 16, Color("#ff9f1c"), 2.0, true)
			elif z == "p" or z == "P":
				draw_rect(Rect2(px, py + b * 0.7 if z == "p" else py, b, b * 0.3), Color("#ff9f1c"))
			else:
				var f := {"G": Color("#b46bff"), "N": Color("#2ee6b0"), "S": Color("#ff5a36"), "C": Color("#e8f0ff")}[z] as Color
				draw_arc(Vector2(px + b / 2, py + b / 2), b * 0.6, 0, TAU, 16, f, 2.0, true)
