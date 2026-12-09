extends Node
## Kubus: game flow, input, menus, music, leaderboard. The physics live in KubusPhysik (fixed step 1/240 s),
## drawing happens in Welt (interpolated between physics steps, so it stays smooth at 144 Hz).

const DT := KubusPhysik.DT
const AUTO_CP := 2.0          # practice: automatic checkpoint every 2 s
const TOT_PAUSE := 0.6

var spei := KubusSpeicher.new()
var api: KubusApi
var welt: Welt
var levels: Array[KubusLevel] = []
var defs: Array = []
var bot_loesungen: Dictionary = {}

# --- game state (read by Welt) ---
var phase := "demo"           # demo | spiel | tot | fertig | pause
var L: KubusLevel
var def: Dictionary = {}
var idx := 0
var s: KubusPhysik.Zustand = KubusPhysik.start()
var prev := Vector2.ZERO
var uebung := false
var bot = null
var versuch := 1
var checkpoints: Array = []
var letzter_cp := 0
var akku := 0.0
var tot_seit := 0.0
var fertig_seit := 0.0
var rot := 0.0
var cam := Vector2(0, -1.6)
var partikel: Array = []
var spur: Array = []
var spur_takt := 0.0
var quetsch := 0.0
var streck := 0.0
var wechsel: Array = []
var druck_vorher := false
var gedrueckt := false
var puls := 0.0
var shake := 0.0
var hitboxen := false
var demo_nr := 0
var online := false
var B := 60.0

var stil: String:
	get:
		return spei.einst["stil"]
var farbe1: String:
	get:
		return spei.einst["farbe1"]
var farbe2: String:
	get:
		return spei.einst["farbe2"]

# --- user interface ---
var ui: CanvasLayer
var menue: Control
var dim: ColorRect
var screens: Dictionary = {}
var aktueller_screen := "haupt"
var hud: Control
var hud_balken: ProgressBar
var hud_prozent: Label
var hud_modus: Label
var meldung_label: Label
var flash: ColorRect
var musik: AudioStreamPlayer
var fx: Array[AudioStreamPlayer] = []
var klang := {}
var gesamt_label: Label
var geschafft_titel: Label
var geschafft_werte: Label
var geschafft_rang: Label
var knopf_naechstes: Button
var pause_text: Label
var pause_uebung: Button
var rang_titel: Label
var rang_inhalt: VBoxContainer
var rang_nr := 0
var karten_box: HBoxContainer
var modus_normal: Button
var modus_uebung: Button
var modus_text: Label
var knopf_musik: Button
var knopf_effekte: Button
var name_info: Label
var name_timer: Timer
var stile_box: HBoxContainer
var farben1_box: HBoxContainer
var farben2_box: HBoxContainer
var spieler_vorschau: Control
var knopf_grafik: Button
var ui_root: Control
var grafik_test := -1
const GRAFIK := ["Niedrig", "Mittel", "Hoch"]

# --- self test from the command line: godot --path godot -- --level=2 --sek=6 --shot=bild.png ---
var shot_pfad := ""
var shot_sek := 0.0
var shot_start := 0.0

func _ready() -> void:
	spei.laden()
	var args := _argumente()
	api = KubusApi.new()
	add_child(api)
	if args.has("grafik"):
		grafik_test = int(args["grafik"])   # for measurements only, not saved
	api.basis = _server_adresse(args.get("server", OS.get_environment("KUBUS_API")))   # offline unless set for development
	_daten_laden()
	_welt_aufbauen()
	_audio_aufbauen()
	_ui_aufbauen()
	if spei.einst["vollbild"] or args.has("vollbild"):
		_vollbild.call_deferred(true)
	_ui_skalieren()
	_demo_starten()
	_zeige("haupt")
	_online_pruefen()
	if args.has("shot"):
		shot_pfad = args["shot"]
		shot_sek = float(args.get("sek", "4"))
		shot_start = Time.get_ticks_msec() / 1000.0
		if args.has("zeige"):
			_zeige(args["zeige"])
		else:
			var i := int(args.get("level", "1")) - 1
			if args.get("uebung", "0") == "1":
				uebung = true
			_starten(i, {"bot": null if args.has("ohnebot") else _bot_fuer(i)})

func _argumente() -> Dictionary:
	var d := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			d[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return d

func _server_adresse(a: String) -> String:
	a = a.strip_edges()
	if a == "":
		return ""
	return a if a.ends_with("/") else a + "/"

func _daten_laden() -> void:
	var ld: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://daten/level.json"))
	for id in ld:
		levels.append(KubusLevel.aus_dict(id, ld[id]))
		defs.append(ld[id])
	bot_loesungen = JSON.parse_string(FileAccess.get_file_as_string("res://daten/bot.json"))

# ===================================================================== setup

func _welt_aufbauen() -> void:
	# flat style: no HDR glow (it cost most of the frame time on integrated graphics)
	welt = Welt.new()
	welt.m = self
	add_child(welt)
	_grafik_anwenden()

func _audio_aufbauen() -> void:
	musik = AudioStreamPlayer.new()
	musik.volume_db = -7.0
	add_child(musik)
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.volume_db = -3.0
		add_child(p)
		fx.append(p)
	klang = {"tot": Klang.tot(), "cp": Klang.checkpoint(), "sprung": Klang.sprung()}

func _fx(name: String, ton := 45) -> void:
	if not spei.einst["effekte"]:
		return
	var st: AudioStream = Klang.geschafft(ton) if name == "geschafft" else klang[name]
	for p in fx:
		if not p.playing:
			p.stream = st
			p.play()
			return
	fx[0].stream = st
	fx[0].play()

func _musik_start() -> void:
	if not spei.einst["musik"]:
		return
	var pfad := "res://audio/%d-%s.ogg" % [idx + 1, L.id]
	var st := load(pfad) as AudioStreamOggVorbis
	if st == null:
		return
	st.loop = true
	musik.stream = st
	musik.play()

func _musik_stop() -> void:
	musik.stop()

func _ist_vollbild() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

## Exclusive fullscreen on the screen the window is on. The normal "fullscreen" mode
## cut the picture off with Windows scaling (125 %) and several monitors.
func _vollbild(an: bool) -> void:
	var w := get_window()
	if an:
		w.current_screen = DisplayServer.window_get_current_screen()
		w.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	else:
		w.mode = Window.MODE_WINDOWED
	spei.einst["vollbild"] = an
	spei.speichern()

## The UI is designed for 720 pixels height. If the graphics level renders smaller (540p), the UI is scaled down
## so nothing is cut off.
func _ui_skalieren() -> void:
	if ui_root == null:
		return
	var v := get_viewport().get_visible_rect().size
	var k := minf(1.0, v.y / 720.0)
	ui.scale = Vector2(k, k)
	ui_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	ui_root.position = Vector2.ZERO
	ui_root.size = v / k

## Graphics levels: 0 = 540p upscaled; 1 = 720p upscaled; 2 = native resolution.
## Fewer pixels = faster on weak GPUs. The project uses the Compatibility renderer (OpenGL): for this purely 2D game it
## held a steady 60 fps at 1080p on integrated Intel graphics, where Forward+ (Vulkan) only reached about 51.
## (OpenGL has no 2D MSAA; edges are smoothed by the antialiased outlines.)
func _grafik_anwenden() -> void:
	var q: int = grafik_test if grafik_test >= 0 else int(spei.einst["grafik"])
	var w := get_window()
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if q >= 2 else Window.CONTENT_SCALE_MODE_VIEWPORT
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.content_scale_size = Vector2i(960, 540) if q == 0 else Vector2i(1280, 720)
	_ui_skalieren.call_deferred()

# ===================================================================== input

func _input(e: InputEvent) -> void:
	# always track key release, even while a menu is open
	if e is InputEventKey and not e.pressed and _ist_sprungtaste(e):
		gedrueckt = false
	elif e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		gedrueckt = false
	elif e is InputEventJoypadButton and not e.pressed and e.button_index == JOY_BUTTON_A:
		gedrueckt = false

func _ist_sprungtaste(e: InputEventKey) -> bool:
	return e.keycode in [KEY_SPACE, KEY_UP, KEY_W]

func _unhandled_input(e: InputEvent) -> void:
	var spielt := phase == "spiel" or phase == "tot"
	if e is InputEventKey and e.pressed:
		if _ist_sprungtaste(e):
			if spielt:
				gedrueckt = true
				get_viewport().set_input_as_handled()
			return
		if e.echo:
			return
		match e.keycode:
			KEY_ESCAPE, KEY_P:
				if spielt:
					_pause()
				elif phase == "pause":
					_weiter()
				elif aktueller_screen == "rangliste":
					_zeige("level")
				elif aktueller_screen in ["level", "spieler", "konto"]:
					_zeige("haupt")
			KEY_R:
				if spielt or phase == "pause":
					_neu_start(true)
			KEY_H:
				hitboxen = not hitboxen
				_meldung("Hitboxen an" if hitboxen else "Hitboxen aus", 0.8)
			KEY_Z:
				if phase == "spiel" and uebung and bot == null:
					_checkpoint_setzen(true)
			KEY_X:
				if phase == "spiel" and uebung and bot == null:
					_checkpoint_loeschen()
			KEY_F11:
				_vollbild(not _ist_vollbild())
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and spielt:
		gedrueckt = true
	elif e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_A and spielt:
			gedrueckt = true
		elif e.button_index == JOY_BUTTON_START:
			if spielt:
				_pause()
			elif phase == "pause":
				_weiter()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		gedrueckt = false
		if phase == "spiel" and shot_pfad == "":   # no auto-pause during the screenshot self test
			_pause()

# ===================================================================== game flow

func _prozent() -> int:
	if L == null:
		return 0
	return int(floorf(KubusPhysik.fortschritt(L, s) * 100.0))

func druck_jetzt() -> bool:
	return KubusBot.eingabe(bot, s.schritt) if bot != null else gedrueckt

func _bot_fuer(i: int) -> Variant:
	var l: Dictionary = bot_loesungen.get(levels[i].id, {})
	if l.is_empty():
		return null
	var e: Array = []
	for x in l["eingaben"]:
		e.append(int(x) == 1)
	return {"ok": true, "eingaben": e, "takt": int(l["takt"])}

func _starten(i: int, opt := {}) -> void:
	idx = i
	def = defs[i]
	L = levels[i]
	uebung = opt.get("uebung", uebung) if opt.has("uebung") else uebung
	bot = opt.get("bot", null)
	versuch = 1
	checkpoints = []
	if bot == null:
		spei.fort(L.id)["versuche"] += 1
		spei.speichern()
	menue.visible = false
	hud.visible = true
	hud_modus.visible = uebung or bot != null
	hud_modus.text = "🤖 Bot spielt" if bot != null else "Übung  ·  Z Checkpoint  ·  X löschen"
	_neu_start(false)
	if uebung:
		_musik_start()

func _demo_starten() -> void:
	idx = demo_nr % levels.size()
	def = defs[idx]
	L = levels[idx]
	uebung = false
	bot = _bot_fuer(idx)
	checkpoints = []
	partikel = []
	spur = []
	s = KubusPhysik.start()
	prev = Vector2(s.x, s.y)
	rot = 0.0
	akku = 0.0
	phase = "demo"
	cam = Vector2(0, -1.6)
	_cam_schnell()
	if hud:
		hud.visible = false

func _neu_start(zaehlen: bool) -> void:
	if zaehlen:
		versuch += 1
		if bot == null:
			spei.fort(L.id)["versuche"] += 1
			spei.speichern()
	var cp = checkpoints[checkpoints.size() - 1] if (uebung and not checkpoints.is_empty()) else null
	s = cp["s"].kopie() if cp != null else KubusPhysik.start()
	rot = cp["rot"] if cp != null else 0.0
	prev = Vector2(s.x, s.y)
	letzter_cp = s.schritt
	akku = 0.0
	partikel = []
	spur = []
	wechsel = []
	druck_vorher = false
	phase = "spiel"
	menue.visible = false
	hud.visible = true
	_cam_schnell()
	if not uebung:
		_musik_start()
	if not spei.einst["musik"]:
		_musik_stop()

func _pause() -> void:
	if phase != "spiel" and phase != "tot":
		return
	phase = "pause"
	gedrueckt = false
	musik.stream_paused = true
	pause_text.text = "%s  ·  Versuch %d  ·  %d %%" % [def["name"], versuch, _prozent()]
	pause_uebung.text = "◇ Zum Normalmodus" if uebung else "◆ Zum Übungsmodus"
	pause_uebung.visible = bot == null
	_zeige("pause")

func _weiter() -> void:
	if phase != "pause":
		return
	menue.visible = false
	phase = "tot" if s.tot else "spiel"
	akku = 0.0
	musik.stream_paused = false

func _checkpoint_setzen(von_hand: bool) -> void:
	if phase != "spiel" or s.tot:
		return
	checkpoints.append({"s": s.kopie(), "rot": rot})
	letzter_cp = s.schritt
	if von_hand:
		_fx("cp")

func _checkpoint_loeschen() -> void:
	if not checkpoints.is_empty():
		checkpoints.pop_back()
	_meldung("Checkpoint gelöscht" if not checkpoints.is_empty() else "Keine Checkpoints mehr", 0.8)

func _physik_schritt() -> void:
	var spruenge := s.spruenge
	var war_boden := s.am_boden
	var d := druck_jetzt()
	if d != druck_vorher:
		wechsel.append(s.schritt)
		druck_vorher = d
	prev = Vector2(s.x, s.y)
	KubusPhysik.schritt(L, s, d)
	if s.modus == "wuerfel" and s.am_boden and not war_boden:
		quetsch = 1.0
	# rotation (visual only)
	if s.modus == "wuerfel":
		if s.am_boden:
			var ziel := roundf(rot / (PI / 2.0)) * (PI / 2.0)
			rot += (ziel - rot) * 0.35
		else:
			rot += 7.4 * DT
	else:
		rot = atan2(s.vy * s.grav, KubusPhysik.TEMPO) * 0.9
	if s.spruenge > spruenge:
		_staub(6)
		streck = 1.0
		if phase != "demo":
			_fx("sprung")
	if phase == "demo":
		if s.tot or s.fertig:
			if s.fertig:
				demo_nr += 1
			_demo_starten()
		return
	if s.tot:
		_sterben()
		return
	if s.fertig:
		_ziel()
		return
	if uebung and bot == null and (s.schritt - letzter_cp) * DT >= AUTO_CP and (s.am_boden or s.modus == "schiff"):
		_checkpoint_setzen(false)

func _sterben() -> void:
	phase = "tot"
	tot_seit = Time.get_ticks_msec() / 1000.0
	_explosion(Color(farbe1))
	shake = 1.0
	_blitz(0.35)
	_fx("tot")
	if not uebung:
		_musik_stop()
	if bot != null:
		return
	var p := _prozent()
	var f := spei.fort(L.id)
	if uebung:
		if p > f["best_uebung"]:
			f["best_uebung"] = p
			spei.speichern()
	elif p > f["best"]:
		f["best"] = p
		_lauf_merken(f)
		if p >= 5:
			_meldung("Neuer Rekord: %d %%" % p, 1.2)
		_einreichen(idx, p, true)

func _ziel() -> void:
	phase = "fertig"
	fertig_seit = Time.get_ticks_msec() / 1000.0
	_fx("geschafft", int(def["ton"]))
	_blitz(0.5)
	for f in [Color("#ffd23f"), Color(farbe1), Color(farbe2)]:
		_explosion(f)
	var f := spei.fort(L.id)
	var titel := "Level geschafft!"
	geschafft_rang.text = ""
	if bot != null:
		titel = "🤖 Bot: geschafft!"
	elif uebung:
		f["best_uebung"] = 100
		titel = "Übung geschafft!"
	else:
		var neu: bool = f["best"] < 100
		f["best"] = 100
		f["geschafft"] = true
		if neu:
			_lauf_merken(f)
			_einreichen(idx, 100, true)
		elif online:
			geschafft_rang.text = "Schon in der Rangliste mit 100 %"
	spei.speichern()
	geschafft_titel.text = titel
	var sek := s.schritt * DT
	var klicks := 0
	if bot != null:
		for e in bot["eingaben"]:
			if e:
				klicks += 1
	geschafft_werte.text = "%d %s   ·   %d Sprünge   ·   %.1f s%s" % [versuch, "Versuch" if versuch == 1 else "Versuche", s.spruenge, sek,
		("   ·   %d Checkpoints" % checkpoints.size()) if uebung else (("   ·   %d Bot-Klicks" % klicks) if bot != null else "")]
	if (uebung or bot != null) and online:
		geschafft_rang.text = "Rangliste: zählt nur im Normalmodus"
	elif online and spei.einst["name"] == "" and bot == null and not uebung:
		geschafft_rang.text = "Tipp: Mit einem Namen im Hauptmenü kommst du in die Rangliste"
	knopf_naechstes.visible = bot == null and idx < levels.size() - 1

func _zur_auswahl() -> void:
	_musik_stop()
	musik.stream_paused = false
	_demo_starten()
	_zeige("level")

# ===================================================================== particles and camera

func _explosion(farbe: Color) -> void:
	var cx := s.x + 0.5
	var cy := s.y + (1.0 if s.modus == "wuerfel" else 0.7) / 2.0
	for i in 44:
		var w := randf() * TAU
		var v := 3.0 + randf() * 10.0
		partikel.append({"x": cx, "y": cy, "vx": cos(w) * v, "vy": sin(w) * v, "g": 12.0, "t": 0.0, "dauer": 0.5 + randf() * 0.6,
			"gr": 0.1 + randf() * 0.24, "farbe": farbe, "spin": randf_range(-12.0, 12.0), "rot": randf() * TAU})
	partikel.append({"ring": true, "x": cx, "y": cy, "t": 0.0, "dauer": 0.45, "farbe": farbe})
	partikel.append({"ring": true, "x": cx, "y": cy, "t": 0.0, "dauer": 0.8, "farbe": Color.WHITE, "tempo": 12.0})

func _staub(n: int) -> void:
	for i in n:
		partikel.append({"x": s.x + 0.2, "y": s.y if s.grav > 0 else s.y + 1.0, "vx": -2.0 - randf() * 3.0, "vy": randf() * 3.0 * s.grav,
			"g": 0.0, "t": 0.0, "dauer": 0.3 + randf() * 0.2, "gr": 0.08 + randf() * 0.08, "farbe": Color(1, 1, 1, 0.8)})

func _partikel_bewegen(dt: float) -> void:
	quetsch *= exp(-dt * 14.0)
	streck *= exp(-dt * 10.0)
	shake *= exp(-dt * 7.0)
	var neu: Array = []
	for p in partikel:
		p["t"] += dt
		if not p.get("ring", false):
			p["x"] += p["vx"] * dt
			p["y"] += p["vy"] * dt
			p["vy"] -= p["g"] * dt
		if p["t"] < p["dauer"]:
			neu.append(p)
	partikel = neu
	if phase != "spiel" and phase != "demo":
		return
	var h := 1.0 if s.modus == "wuerfel" else 0.7
	spur.append(Vector2(s.x + 0.5, s.y + h / 2.0))
	if spur.size() > 14:
		spur.pop_front()
	spur_takt += dt
	if spur_takt > 0.03:
		spur_takt = 0.0
		if s.modus == "wuerfel" and s.am_boden:
			_staub(1)
		if s.modus == "schiff":
			var heiss := druck_jetzt()
			partikel.append({"x": s.x, "y": s.y + 0.3, "vx": -3.0 - randf() * 2.0, "vy": (randf() - 0.5) * 2.0, "g": 0.0, "t": 0.0,
				"dauer": 0.35, "gr": 0.1 + randf() * 0.1, "farbe": Color("#ffb347") if heiss else Color(1, 1, 1, 0.5)})

func spieler_anzeige() -> Vector2:
	if phase == "spiel" or phase == "demo":
		var a := clampf(akku / DT, 0.0, 1.0)
		return prev.lerp(Vector2(s.x, s.y), a)
	return Vector2(s.x, s.y)

func _sicht() -> Vector2:
	var v := get_viewport().get_visible_rect().size
	B = minf(v.y / 10.5, v.x / 15.0)
	return v / B

func _kamera_ziel() -> float:
	var vh := _sicht().y
	if def.get("decke", false) and (s.modus == "schiff" or s.grav < 0 or L.hoehe + 2 <= vh):
		return maxf(-1.6, (L.hoehe - vh) / 2.0)
	var y := -1.6
	if s.y + 2.5 > y + vh * 0.62:
		y = s.y + 2.5 - vh * 0.62
	return y

func _cam_schnell() -> void:
	cam = Vector2(s.x - _sicht().x * 0.28, _kamera_ziel())

func _kamera_bewegen(dt: float) -> void:
	if phase == "spiel" or phase == "demo":
		cam.x = spieler_anzeige().x - _sicht().x * 0.28
	cam.y += (_kamera_ziel() - cam.y) * (1.0 - exp(-dt * 4.0))

func cam_anzeige() -> Vector2:
	if shake < 0.01:
		return cam
	return cam + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.3

func _blitz(a: float) -> void:
	flash.color = Color(1, 1, 1, a)

# ===================================================================== main loop

func _process(dt: float) -> void:
	dt = minf(dt, 0.25)   # game speed stays real-time even at low frame rates (physics is cheap)
	if phase == "spiel" or phase == "demo":
		var ph := phase
		akku += dt
		while akku >= DT and phase == ph:
			_physik_schritt()
			akku -= DT
	var jetzt := Time.get_ticks_msec() / 1000.0
	_grafik_automatik(dt)
	if phase == "tot" and jetzt - tot_seit > TOT_PAUSE:
		_neu_start(true)
	if phase == "fertig" and jetzt - fertig_seit > 1.3 and not menue.visible:
		hud.visible = false
		_zeige("geschafft")
	if phase != "pause":
		_partikel_bewegen(dt)
		if L != null:
			_kamera_bewegen(dt)
	_puls_berechnen(jetzt)
	if flash.color.a > 0.0:
		flash.color.a = maxf(0.0, flash.color.a - dt * 2.5)
	if L != null:
		var p := _prozent() if phase != "fertig" else 100
		hud_balken.value = p
		hud_prozent.text = "%d %%" % p
	if shot_pfad != "" and jetzt - shot_start > shot_sek:
		print("FPS: ", Engine.get_frames_per_second(), "  _draw ms: ", welt.t_sum / maxi(1, welt.t_n) / 1000.0, "  Fenster: ", get_window().size, " Viewport: ", get_viewport().get_visible_rect().size)
		get_viewport().get_texture().get_image().save_png(shot_pfad)
		get_tree().quit()
	welt.queue_redraw()

## If the game runs too slowly at the current graphics level (below 48 fps for 3 s), it drops one level automatically,
## but only while the player has not chosen a level themselves.
var langsam_zeit := 0.0
func _grafik_automatik(dt: float) -> void:
	if grafik_test >= 0 or not spei.einst["grafik_auto"] or (phase != "spiel" and phase != "demo") or int(spei.einst["grafik"]) == 0:
		langsam_zeit = 0.0
		return
	if dt > 1.0 / 50.0:
		langsam_zeit += dt
	else:
		langsam_zeit = maxf(0.0, langsam_zeit - dt)
	if langsam_zeit > 1.2:
		langsam_zeit = 0.0
		spei.einst["grafik"] = int(spei.einst["grafik"]) - 1
		spei.speichern()
		_grafik_anwenden()
		if phase == "spiel":
			_meldung("Grafik: %s (automatisch)" % GRAFIK[int(spei.einst["grafik"])], 2.5)

func _puls_berechnen(_jetzt: float) -> void:
	# no rhythmic flashing (removed on purpose): background, floor, rings and glow stay calm.
	puls = 0.0

func _meldung(text: String, dauer := 1.2) -> void:
	meldung_label.text = text
	meldung_label.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(dauer)
	t.tween_property(meldung_label, "modulate:a", 0.0, 0.4)

# ===================================================================== leaderboard

func _online_pruefen() -> void:
	online = false
	if not api.aktiv():
		return
	var j := await api.anfrage("bestenliste.php?level=%s&limit=1" % levels[0].id)
	online = j.get("ok", false)
	if online:
		_nachreichen()
		if aktueller_screen == "level":
			_level_aufbauen()

func _lauf_merken(f: Dictionary) -> void:
	f["lauf"] = wechsel.duplicate()
	f["fassung"] = L.fassung
	spei.speichern()

func _einreichen(i: int, p: int, jetzt: bool) -> void:
	var l := levels[i]
	var f := spei.fort(l.id)
	if not online or spei.einst["name"] == "" or not f.has("lauf"):
		return
	var j := await api.anfrage("eintragen.php", {"level": l.id, "fassung": f["fassung"], "name": spei.einst["name"],
		"token": spei.token, "prozent": p, "versuche": int(f["versuche"]), "wechsel": f["lauf"]})
	if j.get("ok", false):
		f["eingereicht"] = {"name": j["name"], "prozent": j["eigen"]["prozent"]}
		spei.speichern()
		if jetzt:
			if p < 100:
				_meldung("🏆 Platz %d" % int(j["eigen"]["platz"]), 1.2)
			else:
				geschafft_rang.text = "Rangliste %s: Platz %d von %d" % [l.name, int(j["eigen"]["platz"]), int(j["anzahl"])]
	elif jetzt:
		if p >= 100:
			geschafft_rang.text = "Rangliste: " + String(j["fehler"])
		else:
			_meldung(String(j["fehler"]), 2.0)

func _nachreichen() -> void:
	if not online or spei.einst["name"] == "":
		return
	for i in levels.size():
		var f := spei.fort(levels[i].id)
		var schon: int = f["eingereicht"]["prozent"] if f.has("eingereicht") and f["eingereicht"]["name"] == spei.einst["name"] else 0
		if f.has("lauf") and f["best"] > schon and f.get("fassung", "") == levels[i].fassung:
			_einreichen(i, int(f["best"]), false)

func _rang_zeigen(i: int) -> void:
	rang_nr = i
	_zeige("rangliste")
	rang_titel.text = "🏆 " + levels[i].name
	for c in rang_inhalt.get_children():
		c.queue_free()
	_rang_text("Lädt …")
	var q := "bestenliste.php?level=%s&limit=50" % levels[i].id
	if spei.einst["name"] != "":
		q += "&name=" + String(spei.einst["name"]).uri_encode()
	var j := await api.anfrage(q)
	if rang_nr != i:
		return
	for c in rang_inhalt.get_children():
		c.queue_free()
	if not j.get("ok", false):
		_rang_text(String(j["fehler"]))
		return
	if (j["eintraege"] as Array).is_empty():
		_rang_text("Noch niemand eingetragen. Spiel im Normalmodus und sei der Erste!")
		return
	var gitter := GridContainer.new()
	gitter.columns = 5
	gitter.add_theme_constant_override("h_separation", 28)
	rang_inhalt.add_child(gitter)
	for k in ["", "Name", "Fortschritt", "Versuche", "Datum"]:
		var l := Label.new()
		l.text = k
		l.modulate = Color(1, 1, 1, 0.55)
		gitter.add_child(l)
	var zeilen: Array = (j["eintraege"] as Array).duplicate()
	var eigen = j.get("eigen")
	for e in zeilen:
		_rang_zeile(gitter, e)
	if eigen != null and int(eigen["platz"]) > zeilen.size():
		_rang_zeile(gitter, eigen)
	_rang_text("%d Einträge · Normalmodus · bei gleichem Fortschritt zählt, wer ihn früher erreicht hat" % int(j["anzahl"]), true)

func _rang_zeile(g: GridContainer, e: Dictionary) -> void:
	var ich: bool = spei.einst["name"] != "" and String(e["name"]).to_lower() == String(spei.einst["name"]).to_lower()
	var d := String(e["datum"]).split("-")
	d.reverse()
	for t in ["%d." % int(e["platz"]), e["name"], "✓ 100 %" if int(e["prozent"]) == 100 else "%d %%" % int(e["prozent"]), str(int(e["versuche"])), ".".join(d)]:
		var l := Label.new()
		l.text = t
		if ich:
			l.add_theme_color_override("font_color", Color("#ffd23f"))
		g.add_child(l)

func _rang_text(t: String, leise := false) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 600
	if leise:
		l.modulate = Color(1, 1, 1, 0.55)
	rang_inhalt.add_child(l)

# ===================================================================== user interface

## UI in the style of the playfield: dark, nearly opaque panels with a thin light frame, small corners,
## text with a dark outline, amber for focus and progress.
func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 22
	var u := Stimmung.UMRISS
	var amber := Color("#f2b84b")
	var box := func(bg: Color, rand: Color, r := 4, schatten := false) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = rand
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(r)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 9
		sb.content_margin_bottom = 9
		sb.anti_aliasing = true
		if schatten:
			sb.shadow_color = Color(0, 0, 0, 0.45)
			sb.shadow_size = 10
			sb.shadow_offset = Vector2(0, 5)
		return sb
	var knopf := Color("#2a2433")
	t.set_stylebox("normal", "Button", box.call(knopf, Color("#5b5068")))
	t.set_stylebox("hover", "Button", box.call(knopf.lerp(Color.WHITE, 0.1), Color("#c9b9a0")))
	t.set_stylebox("pressed", "Button", box.call(Color("#4a3a2a"), amber))
	t.set_stylebox("focus", "Button", box.call(Color(1, 1, 1, 0.04), amber))
	t.set_stylebox("disabled", "Button", box.call(Color("#1c1822"), Color("#3a3342")))
	# choice buttons (mode, player style): the chosen one is disabled, but must look selected, not switched off
	t.set_type_variation("Auswahl", "Button")
	t.set_stylebox("disabled", "Auswahl", box.call(Color("#4a3a2a"), amber))
	t.set_color("font_disabled_color", "Auswahl", Color("#ffe6b0"))
	t.set_stylebox("panel", "PopupPanel", box.call(Color("#15111b"), Color("#6b5e78")))
	t.set_stylebox("panel", "PanelContainer", box.call(Color(0.08, 0.065, 0.1, 0.94), Color("#6b5e78"), 6, true))
	t.set_stylebox("normal", "LineEdit", box.call(Color("#0f0c14"), Color("#5b5068")))
	t.set_stylebox("focus", "LineEdit", box.call(Color("#0f0c14"), amber))
	for k in ["Button", "Label"]:
		t.set_color("font_outline_color", k, u)
		t.set_constant("outline_size", k, 5)
	t.set_color("font_color", "Button", Color("#efe6d6"))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color("#ffe6b0"))
	t.set_color("font_color", "Label", Color("#efe6d6"))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.05, 0.08, 0.75)
	bg.border_color = u
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = amber
	fg.border_color = u
	fg.set_border_width_all(2)
	fg.set_corner_radius_all(3)
	t.set_stylebox("background", "ProgressBar", bg)
	t.set_stylebox("fill", "ProgressBar", fg)
	return t

func _ui_aufbauen() -> void:
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = _theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	ui_root = root
	get_viewport().size_changed.connect(_ui_skalieren)

	# HUD
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	hud_balken = ProgressBar.new()
	hud_balken.show_percentage = false
	hud_balken.custom_minimum_size = Vector2(0, 10)
	hud_balken.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_balken.offset_left = 120
	hud_balken.offset_right = -120
	hud_balken.offset_top = 16
	hud_balken.offset_bottom = 26
	hud_balken.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud_balken)
	hud_prozent = Label.new()
	hud_prozent.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud_prozent.offset_left = -110
	hud_prozent.offset_top = 6
	hud_prozent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud_prozent)
	hud_modus = Label.new()
	hud_modus.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud_modus.offset_left = 84
	hud_modus.offset_top = 36
	hud_modus.modulate = Color(1, 1, 1, 0.8)
	hud.add_child(hud_modus)
	var pk := Button.new()
	pk.text = "❚❚"
	pk.focus_mode = Control.FOCUS_NONE
	pk.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pk.offset_left = 16
	pk.offset_top = 4
	pk.pressed.connect(_pause)
	hud.add_child(pk)
	meldung_label = Label.new()
	meldung_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	meldung_label.offset_top = 90
	meldung_label.offset_left = -300
	meldung_label.offset_right = 300
	meldung_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meldung_label.add_theme_font_size_override("font_size", 34)
	meldung_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meldung_label.modulate.a = 0.0
	meldung_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(meldung_label)
	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)
	hud.visible = false

	# menu
	menue = Control.new()
	menue.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(menue)
	dim = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.03, 0.08, 0.5)
	menue.add_child(dim)
	_haupt_bauen()
	_level_bauen()
	_spieler_bauen()
	_pause_bauen()
	_geschafft_bauen()
	_rang_bauen()

func _screen(name: String, titel: String, breite := 560) -> VBoxContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	menue.add_child(c)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = breite
	c.add_child(p)
	var m := MarginContainer.new()
	for k in ["left", "right"]:
		m.add_theme_constant_override("margin_" + k, 34)
	for k in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 26)
	p.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	if titel != "":
		var l := Label.new()
		l.text = titel
		l.add_theme_font_size_override("font_size", 44 if name == "haupt" else 34)
		l.add_theme_color_override("font_color", Color("#f6e7c8"))
		l.add_theme_constant_override("outline_size", 8)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	screens[name] = c
	c.visible = false
	return v

func _knopf(parent: Node, text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(f)
	parent.add_child(b)
	return b

func _label(parent: Node, text: String, leise := false) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if leise:
		l.modulate = Color(1, 1, 1, 0.6)
	parent.add_child(l)
	return l

func _zeige(name: String) -> void:
	aktueller_screen = name
	menue.visible = true
	dim.color.a = 0.45 if name in ["haupt", "konto", "level", "spieler", "rangliste"] else 0.6
	for k in screens:
		screens[k].visible = k == name
	if name == "haupt":
		_haupt_auffrischen()
	elif name == "level":
		_level_aufbauen()
	elif name == "spieler":
		_spieler_auffrischen()
	# focus the first element (keyboard/gamepad)
	var b := _erster_knopf(screens[name])
	if b:
		b.grab_focus()

func _erster_knopf(n: Node) -> Button:
	if n is Button and (n as Button).visible:
		return n
	for c in n.get_children():
		var r := _erster_knopf(c)
		if r:
			return r
	return null

func _haupt_bauen() -> void:
	var v := _screen("haupt", "KUBUS", 520)
	_label(v, "Der Würfel läuft von selbst – du springst.", true)
	_knopf(v, "▶  Spielen", func(): _zeige("level"))
	_knopf(v, "🎨  Spieler", func(): _zeige("spieler"))
	var z1 := HBoxContainer.new()
	v.add_child(z1)
	knopf_musik = _knopf(z1, "", func():
		spei.einst["musik"] = not spei.einst["musik"]
		spei.speichern()
		_haupt_auffrischen())
	knopf_effekte = _knopf(z1, "", func():
		spei.einst["effekte"] = not spei.einst["effekte"]
		spei.speichern()
		_haupt_auffrischen())
	knopf_musik.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	knopf_effekte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var z2 := HBoxContainer.new()
	v.add_child(z2)
	var kv := _knopf(z2, "⛶  Vollbild", func():
		_vollbild(not _ist_vollbild()))
	kv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if api.aktiv():   # leaderboard only with a development server
		var kk := _knopf(z2, "🏆  Rangliste & Name", func(): _zeige("konto"))
		kk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	knopf_grafik = _knopf(v, "", func():
		spei.einst["grafik"] = (int(spei.einst["grafik"]) + 1) % 3
		spei.einst["grafik_auto"] = false
		spei.speichern()
		_grafik_anwenden()
		_haupt_auffrischen())
	gesamt_label = _label(v, "", true)
	_knopf(v, "Beenden", func(): get_tree().quit())
	_konto_bauen()

func _konto_bauen() -> void:
	var v := _screen("konto", "Rangliste & Name", 620)
	_label(v, "Die Rangliste prüft jeden Lauf auf dem Server mit derselben Physik nach.", true)
	var z := HBoxContainer.new()
	v.add_child(z)
	var nl := Label.new()
	nl.text = "Name"
	nl.custom_minimum_size.x = 80
	z.add_child(nl)
	var ne := LineEdit.new()
	ne.placeholder_text = "für die Rangliste (optional)"
	ne.max_length = 16
	ne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ne.text = spei.einst["name"]
	z.add_child(ne)
	name_info = _label(v, "", true)
	name_timer = Timer.new()
	name_timer.one_shot = true
	name_timer.wait_time = 0.4
	add_child(name_timer)
	name_timer.timeout.connect(func(): _name_pruefen(ne.text.strip_edges()))
	ne.text_changed.connect(func(_t): name_timer.start())
	ne.text_submitted.connect(func(t): _name_sichern(t.strip_edges()); ne.release_focus())
	ne.focus_exited.connect(func(): _name_sichern(ne.text.strip_edges()))
	var z2 := HBoxContainer.new()
	v.add_child(z2)
	var sl := Label.new()
	sl.text = "Server"
	sl.custom_minimum_size.x = 80
	z2.add_child(sl)
	var se := LineEdit.new()
	se.placeholder_text = "Adresse des api-Ordners (leer = offline)"
	se.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	se.text = api.basis
	z2.add_child(se)
	se.focus_exited.connect(func():
		spei.einst["server"] = se.text.strip_edges()
		spei.speichern()
		api.basis = _server_adresse(se.text)
		_online_pruefen())
	_knopf(v, "← Zurück", func(): _zeige("haupt"))

func _haupt_auffrischen() -> void:
	knopf_musik.text = "🎵  Musik an" if spei.einst["musik"] else "🎵  Musik aus"
	knopf_effekte.text = "🔊  Effekte an" if spei.einst["effekte"] else "🔇  Effekte aus"
	knopf_grafik.text = "✨  Grafik: " + GRAFIK[int(spei.einst["grafik"])]
	var ges := 0
	var vers := 0
	for l in levels:
		var f := spei.fort(l.id)
		if f["geschafft"]:
			ges += 1
		vers += int(f["versuche"])
	gesamt_label.text = "%d von %d Level geschafft · %d Versuche" % [ges, levels.size(), vers] if vers > 0 else ""
	gesamt_label.visible = vers > 0   # an empty label left a gap in the menu
	if name_info.text == "":
		_name_info_setzen("")

func _name_info_setzen(t: String, art := "") -> void:
	if t == "":
		if not api.aktiv() or not online:
			t = "Rangliste nicht verbunden – du spielst für dich."
		elif spei.einst["name"] != "":
			t = "Deine Ergebnisse im Normalmodus kommen in die Rangliste."
		else:
			t = "Ohne Namen spielst du nur für dich."
	name_info.text = t
	name_info.modulate = Color("#ff6b6b") if art == "fehler" else (Color("#7dff4f") if art == "gut" else Color(1, 1, 1, 0.6))

func _name_pruefen(n: String) -> void:
	if n == "" or not online:
		_name_info_setzen("")
		return
	var j := await api.anfrage("name.php", {"aktion": "pruefen", "name": n, "token": spei.token})
	if not j.get("ok", false):
		_name_info_setzen(String(j["fehler"]), "fehler")
		return
	var st: String = j["status"]
	_name_info_setzen({"frei": "✓ frei", "deins": "✓ dein Name", "vergeben": "✗ schon vergeben"}[st], "fehler" if st == "vergeben" else "gut")

func _name_sichern(n: String) -> void:
	if n == spei.einst["name"]:
		return
	if n == "":
		spei.einst["name"] = ""
		spei.speichern()
		_name_info_setzen("")
		return
	if not online:
		spei.einst["name"] = n
		spei.speichern()
		_name_info_setzen("")
		return
	var j := await api.anfrage("name.php", {"aktion": "sichern", "name": n, "token": spei.token})
	if j.get("ok", false):
		spei.einst["name"] = j["name"]
		spei.speichern()
		_name_info_setzen("✓ gespeichert: " + String(j["name"]), "gut")
		_nachreichen()
	else:
		_name_info_setzen(String(j["fehler"]), "fehler")

func _level_bauen() -> void:
	var v := _screen("level", "Level wählen", 1200)
	var z := HBoxContainer.new()
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(z)
	modus_normal = _knopf(z, "Normal", func():
		spei.einst["uebung"] = false
		spei.speichern()
		_level_aufbauen())
	modus_uebung = _knopf(z, "Übung", func():
		spei.einst["uebung"] = true
		spei.speichern()
		_level_aufbauen())
	modus_normal.theme_type_variation = "Auswahl"
	modus_uebung.theme_type_variation = "Auswahl"
	modus_text = _label(v, "", true)
	karten_box = HBoxContainer.new()
	karten_box.add_theme_constant_override("separation", 14)
	v.add_child(karten_box)
	_knopf(v, "← Zurück", func(): _zeige("haupt"))

func _level_aufbauen() -> void:
	var u: bool = spei.einst["uebung"]
	modus_normal.disabled = not u
	modus_uebung.disabled = u
	modus_text.text = "Übung: Nach einem Fehler geht es am letzten Checkpoint weiter (automatisch oder mit Z). Zählt nur für die Übungs-Bestmarke." if u \
		else "Normal: Ein Fehler, und es geht von vorn los."
	for c in karten_box.get_children():
		c.queue_free()
	for i in levels.size():
		var f := spei.fort(levels[i].id)
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ksb := StyleBoxFlat.new()
		ksb.bg_color = Color(1, 1, 1, 0.05)
		ksb.border_color = Color(1, 1, 1, 0.18)
		ksb.set_border_width_all(2)
		ksb.set_corner_radius_all(14)
		ksb.set_content_margin_all(10)
		p.add_theme_stylebox_override("panel", ksb)
		karten_box.add_child(p)
		var k := VBoxContainer.new()
		k.add_theme_constant_override("separation", 6)
		p.add_child(k)
		var vs := LevelVorschau.new()
		vs.custom_minimum_size = Vector2(180, 90)
		vs.setze(levels[i], Color(defs[i]["farbe"]))
		k.add_child(vs)
		var t := Label.new()
		t.text = levels[i].name
		t.add_theme_font_size_override("font_size", 19)
		k.add_child(t)
		var st := Label.new()
		st.text = "★".repeat(int(defs[i]["stufe"])) + "☆".repeat(5 - int(defs[i]["stufe"]))
		st.add_theme_font_size_override("font_size", 15)
		st.add_theme_color_override("font_color", Color("#ffd23f"))
		st.clip_text = true
		st.custom_minimum_size.y = 20
		k.add_child(st)
		for e in [["Normal", f["best"]], ["Übung", f["best_uebung"]]]:
			var r := HBoxContainer.new()
			var l := Label.new()
			l.text = e[0]
			l.custom_minimum_size.x = 62
			l.add_theme_font_size_override("font_size", 15)
			l.modulate = Color(1, 1, 1, 0.7)
			r.add_child(l)
			var b := ProgressBar.new()
			b.value = e[1]
			b.show_percentage = false
			b.custom_minimum_size = Vector2(60, 10)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(b)
			var pz := Label.new()
			pz.text = " %d %%" % int(e[1])
			pz.add_theme_font_size_override("font_size", 16)
			r.add_child(pz)
			k.add_child(r)
		var a := HBoxContainer.new()
		k.add_child(a)
		var sb := _knopf(a, "▶ Spielen", _starten.bind(i, {"uebung": u}))
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bb := _knopf(a, "🤖", _bot_starten.bind(i))
		bb.tooltip_text = "Der Bot spielt das Level vor"
		var kn: Array[Button] = [sb, bb]
		if online:
			kn.append(_knopf(a, "🏆", _rang_zeigen.bind(i)))
		for kb in kn:
			kb.add_theme_font_size_override("font_size", 18)
			kb.add_theme_stylebox_override("normal", kb.get_theme_stylebox("normal"))
		a.add_theme_constant_override("separation", 4)
		var vl := Label.new()
		vl.text = "%d Versuche" % int(f["versuche"])
		vl.modulate = Color(1, 1, 1, 0.5)
		vl.add_theme_font_size_override("font_size", 15)
		k.add_child(vl)

func _bot_starten(i: int) -> void:
	var b = _bot_fuer(i)
	if b == null:
		_meldung("Der Bot findet keinen Weg 🤔", 2.0)
		return
	_starten(i, {"bot": b, "uebung": false})

func _spieler_bauen() -> void:
	var v := _screen("spieler", "Spieler", 760)
	spieler_vorschau = Control.new()
	spieler_vorschau.custom_minimum_size = Vector2(0, 170)
	spieler_vorschau.draw.connect(_spieler_vorschau_zeichnen)
	v.add_child(spieler_vorschau)
	_label(v, "Stil", true)
	stile_box = HBoxContainer.new()
	stile_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(stile_box)
	_label(v, "Hauptfarbe", true)
	farben1_box = HBoxContainer.new()
	farben1_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(farben1_box)
	_label(v, "Zweitfarbe (Gesicht, Leuchtspur)", true)
	farben2_box = HBoxContainer.new()
	farben2_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(farben2_box)
	_knopf(v, "← Zurück", func(): _zeige("haupt"))

func _spieler_auffrischen() -> void:
	for c in stile_box.get_children():
		c.queue_free()
	for st in SpielerZeichner.STILE:
		var b := Button.new()
		b.text = st[1]
		b.disabled = st[0] == stil
		b.theme_type_variation = "Auswahl"
		b.pressed.connect(func():
			spei.einst["stil"] = st[0]
			spei.speichern()
			_spieler_auffrischen())
		stile_box.add_child(b)
	for e in [[farben1_box, "farbe1"], [farben2_box, "farbe2"]]:
		for c in (e[0] as Node).get_children():
			c.queue_free()
		for f in SpielerZeichner.FARBEN:
			var b := Button.new()
			b.custom_minimum_size = Vector2(42, 42)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(f)
			sb.set_corner_radius_all(8)
			sb.set_border_width_all(4 if spei.einst[e[1]] == f else 1)
			sb.border_color = Color.WHITE if spei.einst[e[1]] == f else Color(0, 0, 0, 0.5)
			for k in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(k, sb)
			b.pressed.connect(func():
				spei.einst[e[1]] = f
				spei.speichern()
				_spieler_auffrischen())
			(e[0] as Node).add_child(b)

func _spieler_vorschau_zeichnen() -> void:
	var c := spieler_vorschau
	var t := Time.get_ticks_msec()
	var g := 72.0
	var w := c.size.x
	c.draw_rect(Rect2(30, 140, w - 60, 2), Color(1, 1, 1, 0.5))
	var p := fmod(t / 700.0, 1.0)
	var hoch := sin(p * PI) * 60.0
	c.draw_set_transform_matrix(Transform2D(p * PI / 2.0, Vector2.ONE, 0.0, Vector2(w * 0.3, 140 - g / 2 - hoch)))
	SpielerZeichner.icon(c, g, stil, Color(farbe1), Color(farbe2))
	var xf := Transform2D(-cos(t / 400.0) * 0.2, Vector2.ONE, 0.0, Vector2(w * 0.7, 80 + sin(t / 400.0) * 12))
	SpielerZeichner.schiff(c, xf, g * 1.3, cos(t / 400.0) > 0, Color(farbe1), Color(farbe2), stil, randf())
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

func _pause_bauen() -> void:
	var v := _screen("pause", "Pause", 480)
	pause_text = _label(v, "", true)
	_knopf(v, "▶  Weiter", _weiter)
	_knopf(v, "↻  Neu starten", func():
		checkpoints = []
		menue.visible = false
		musik.stream_paused = false
		_neu_start(true))
	pause_uebung = _knopf(v, "", func():
		spei.einst["uebung"] = not uebung
		spei.speichern()
		musik.stream_paused = false
		_starten(idx, {"uebung": spei.einst["uebung"]}))
	_knopf(v, "☰  Zur Levelauswahl", func(): hud.visible = false; _zur_auswahl())

func _geschafft_bauen() -> void:
	var v := _screen("geschafft", "", 560)
	geschafft_titel = _label(v, "Level geschafft!")
	geschafft_titel.add_theme_font_size_override("font_size", 40)
	geschafft_titel.add_theme_color_override("font_color", Color("#ffcf5a"))
	geschafft_werte = _label(v, "")
	geschafft_rang = _label(v, "", true)
	_knopf(v, "↻  Nochmal", func(): _starten(idx, {"uebung": uebung, "bot": bot}))
	knopf_naechstes = _knopf(v, "▶  Nächstes Level", func(): _starten(idx + 1, {"uebung": uebung}))
	_knopf(v, "☰  Zur Levelauswahl", _zur_auswahl)

func _rang_bauen() -> void:
	var v := _screen("rangliste", "", 760)
	rang_titel = _label(v, "")
	rang_titel.add_theme_font_size_override("font_size", 34)
	rang_inhalt = VBoxContainer.new()
	v.add_child(rang_inhalt)
	_knopf(v, "← Zurück", func(): _zeige("level"))
