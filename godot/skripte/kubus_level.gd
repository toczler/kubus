class_name KubusLevel
extends RefCounted
## A fully built level (columns from bottom to top). Plain data, no scene tree.
## Loaded from godot/daten/level.json (generated from the JS reference), later from own level files.

var id: String
var name: String
var hoehe: int
var breite: int
var ende: int
var fassung: String
var spalten: Array = []          # Array[String], spalten[x][y]
var objekte: Array = []          # [{n, c, x, y}] ordered by x, then y
var objekt_in: Dictionary = {}   # "x,y" -> object

static func aus_dict(lid: String, d: Dictionary) -> KubusLevel:
	var L := KubusLevel.new()
	L.id = lid
	L.name = d["name"]
	L.hoehe = int(d["hoehe"])
	L.breite = int(d["breite"])
	L.ende = int(d["ende"])
	L.fassung = d["fassung"]
	L.spalten = d["spalten"]
	for x in L.spalten.size():
		for y in L.hoehe:
			var c: String = L.spalten[x][y]
			if "pPoGNSC".contains(c):
				var o := {"n": L.objekte.size(), "c": c, "x": x, "y": y}
				L.objekte.append(o)
				L.objekt_in["%d,%d" % [x, y]] = o
	return L

func zelle(x: int, y: int) -> String:
	if x < 0 or x >= breite or y < 0 or y >= hoehe:
		return " "
	return spalten[x][y]

## FNV-1a over the level geometry, as in the JS reference (the leaderboard uses it to compare level versions).
func berechne_fassung() -> String:
	var h := 0x811c9dc5
	var text := "%d:%s" % [hoehe, "|".join(spalten)]
	for i in text.length():
		h ^= text.unicode_at(i)
		h = (h * 0x01000193) & 0xFFFFFFFF
	return "%08x" % h
