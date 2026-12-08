class_name SpielerZeichner
extends RefCounted
## Draws the cube (5 styles) and the ship onto a CanvasItem. Call only from inside _draw().
## The caller sets the transform (draw_set_transform_matrix); drawing is centred on (0, 0).

const STILE := [["klassik", "Klassik"], ["grinser", "Grinser"], ["zyklop", "Zyklop"], ["roboter", "Roboter"], ["muster", "Muster"]]
const FARBEN := ["#ff8a1f", "#ffffff", "#ffd23f", "#7dff4f", "#2ef2ff", "#ff3b6b", "#ff5fd2", "#a76bff", "#3f7bff", "#20242c"]

static func _quad(c: CanvasItem, r: Rect2, c0: Color, c1: Color, c2: Color, c3: Color) -> void:
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([c0, c1, c2, c3]))

static func _kante(c: CanvasItem, x: float, y: float, w: float, h: float, f: Color, lw: float) -> void:
	c.draw_rect(Rect2(x, y, w, h), f)
	c.draw_rect(Rect2(x, y, w, h), Color.BLACK, false, lw * 0.7, true)

static func _auge(c: CanvasItem, x: float, y: float, w: float, h: float) -> void:
	c.draw_rect(Rect2(x, y, w, h), Color.BLACK)
	c.draw_rect(Rect2(x + w * 0.15, y + h * 0.15, w * 0.35, h * 0.3), Color.WHITE)

static func _kreis(c: CanvasItem, p: Vector2, r: float, f: Color) -> void:
	c.draw_circle(p, r, f, true)

## cube with edge length g, centre (0, 0)
static func icon(c: CanvasItem, g: float, stil: String, f1: Color, f2: Color) -> void:
	var h := g / 2.0
	var lw := maxf(2.0, g * 0.085)
	var r := lw / 2.0
	_quad(c, Rect2(-h, -h, g, g), f1.lerp(Color.WHITE, 0.3), f1.lerp(Color.WHITE, 0.05), f1.lerp(Color.BLACK, 0.3), f1)
	match stil:
		"klassik":
			_kante(c, -g * 0.24, -g * 0.24, g * 0.48, g * 0.48, f2, lw)
			_auge(c, -g * 0.17, -g * 0.17, g * 0.12, g * 0.16)
			_auge(c, g * 0.05, -g * 0.17, g * 0.12, g * 0.16)
		"grinser":
			_auge(c, -g * 0.28, -g * 0.28, g * 0.16, g * 0.2)
			_auge(c, g * 0.12, -g * 0.28, g * 0.16, g * 0.2)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-g * 0.3, g * 0.04), Vector2(g * 0.3, g * 0.04),
				Vector2(g * 0.2, g * 0.3), Vector2(-g * 0.2, g * 0.3)]), Color.BLACK)
			c.draw_rect(Rect2(-g * 0.22, g * 0.08, g * 0.44, g * 0.07), f2)
		"zyklop":
			_kreis(c, Vector2(0, -g * 0.02), g * 0.27, Color.WHITE)
			c.draw_arc(Vector2(0, -g * 0.02), g * 0.27, 0, TAU, 32, Color.BLACK, lw * 0.7, true)
			_kreis(c, Vector2(g * 0.06, -g * 0.02), g * 0.15, f2)
			_kreis(c, Vector2(g * 0.09, -g * 0.02), g * 0.075, Color.BLACK)
			_kreis(c, Vector2(g * 0.03, -g * 0.08), g * 0.035, Color.WHITE)
		"roboter":
			_kante(c, -g * 0.34, -g * 0.2, g * 0.68, g * 0.24, Color("#10141b"), lw)
			var leuchte := Color(f2.r * 1.6, f2.g * 1.6, f2.b * 1.6)   # >1: glows through the glow effect
			c.draw_rect(Rect2(-g * 0.24, -g * 0.13, g * 0.13, g * 0.1), leuchte)
			c.draw_rect(Rect2(g * 0.11, -g * 0.13, g * 0.13, g * 0.1), leuchte)
			_kante(c, -g * 0.12, g * 0.16, g * 0.24, g * 0.12, f2, lw)
		_:
			c.draw_colored_polygon(PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h)]), f2)
			_kante(c, -g * 0.17, -g * 0.17, g * 0.34, g * 0.34, f1.lerp(Color.BLACK, 0.15), lw)
			c.draw_rect(Rect2(-g * 0.07, -g * 0.07, g * 0.14, g * 0.14), f2)
	# highlight top left
	c.draw_colored_polygon(PackedVector2Array([Vector2(-h, -h), Vector2(h * 0.6, -h), Vector2(-h, h * 0.6)]), Color(1, 1, 1, 0.18))
	# outline inset: the outer edge is exactly the player's edge
	c.draw_rect(Rect2(-h + r, -h + r, g - 2 * r, g - 2 * r), Color.BLACK, false, lw, true)

## ship with width g and centre (0, 0). xf = the caller's current transform.
static func schiff(c: CanvasItem, xf: Transform2D, g: float, flamme: bool, f1: Color, f2: Color, stil: String, zufall: float) -> void:
	c.draw_set_transform_matrix(xf)
	if flamme:
		var fl := g * (0.35 + zufall * 0.15)
		c.draw_polygon(PackedVector2Array([Vector2(-g * 0.45, g * 0.02), Vector2(-g * 0.45 - fl, g * 0.13), Vector2(-g * 0.45, g * 0.24)]),
			PackedColorArray([Color(2.0, 1.9, 1.4), Color(1.6, 0.7, 0.2, 0.0), Color(1.8, 1.2, 0.5)]))
	# hull
	var rumpf := PackedVector2Array([Vector2(-g * 0.5, -g * 0.04), Vector2(g * 0.1, -g * 0.04), Vector2(g * 0.5, g * 0.12),
		Vector2(g * 0.32, g * 0.3), Vector2(-g * 0.44, g * 0.3)])
	c.draw_polygon(rumpf, PackedColorArray([f1.lerp(Color.WHITE, 0.25), f1.lerp(Color.WHITE, 0.15), f1, f1.lerp(Color.BLACK, 0.3), f1.lerp(Color.BLACK, 0.3)]))
	var rand := rumpf.duplicate()
	rand.append(rumpf[0])
	c.draw_polyline(rand, Color.BLACK, maxf(2.0, g * 0.07), true)
	c.draw_rect(Rect2(-g * 0.34, g * 0.08, g * 0.5, g * 0.09), f2)
	# small cube in the cockpit (above the hull)
	c.draw_set_transform_matrix(xf.translated_local(Vector2(-g * 0.06, -g * 0.2)))
	icon(c, g * 0.48, stil, f1, f2)
	c.draw_set_transform_matrix(xf)
