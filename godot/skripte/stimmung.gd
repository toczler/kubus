class_name Stimmung
extends RefCounted
## Colour mood of a level: dusky sky, silhouetted mountains, rock and the overgrown top of the terrain.
## Flat colours with dark outlines; no colours above 1.0 (no HDR glow needed).

const UMRISS := Color("#120e18")   # outline of everything in the playfield

const TABELLE := {
	# evening at the lake: blue dusk, warm horizon, mossy rock
	"erste-schritte": {"himmel_oben": "#1c2440", "himmel_unten": "#d58f6c", "mond": "#f4dcc0", "berge": "#4a4f78",
		"fels": "#3a3d55", "fels_tief": "#262838", "oben": "#78b05a", "oben_hell": "#a6d672", "stachel": "#e8dcc8"},
	# green valley in the fog
	"sprungbrett": {"himmel_oben": "#14302e", "himmel_unten": "#b9c98e", "mond": "#f2f0cf", "berge": "#3f6457",
		"fels": "#383a2c", "fels_tief": "#24261d", "oben": "#9cbf4a", "oben_hell": "#cbe27a", "stachel": "#efe6cf"},
	# violet planet with crystals
	"kopfueber": {"himmel_oben": "#1a1030", "himmel_unten": "#b479b8", "mond": "#f3d4ff", "berge": "#4d3670",
		"fels": "#33284a", "fels_tief": "#211a31", "oben": "#b583e8", "oben_hell": "#e0c2ff", "stachel": "#f1e4ff"},
	# red desert at sunset
	"duesenflug": {"himmel_oben": "#2a1024", "himmel_unten": "#e88a6a", "mond": "#ffe2c4", "berge": "#6b2e45",
		"fels": "#4a2a31", "fels_tief": "#2f1b21", "oben": "#d9824e", "oben_hell": "#f4b27a", "stachel": "#f6e3cf"},
	# volcanic night, glowing cracks
	"unmoeglich": {"himmel_oben": "#120909", "himmel_unten": "#a8401f", "mond": "#ffcf9a", "berge": "#4a1d16",
		"fels": "#2e2120", "fels_tief": "#1c1414", "oben": "#e4652a", "oben_hell": "#ffa24a", "stachel": "#f0ddc8"},
}

## Colours for level id; unknown levels get a mood derived from their main colour.
static func fuer(id: String, farbe: Color) -> Dictionary:
	var d := {}
	if TABELLE.has(id):
		for k in TABELLE[id]:
			d[k] = Color(TABELLE[id][k])
	else:
		d = {"himmel_oben": farbe.lerp(Color.BLACK, 0.8), "himmel_unten": farbe.lerp(Color("#e0a080"), 0.6),
			"mond": Color("#f4e8d8"), "berge": farbe.lerp(Color.BLACK, 0.55), "fels": farbe.lerp(Color.BLACK, 0.7),
			"fels_tief": farbe.lerp(Color.BLACK, 0.82), "oben": farbe.lerp(Color.WHITE, 0.2), "oben_hell": farbe.lerp(Color.WHITE, 0.5),
			"stachel": Color("#ece2d2")}
	return d

## small deterministic hash (0..1) for details that must look the same every time
static func zufall(x: int, y: int, k := 0) -> float:
	var h := (x * 374761393 + y * 668265263 + k * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0
