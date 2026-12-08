class_name Klang
extends RefCounted
## Sound effects as synthetic AudioStreamWAV (like the WebAudio effects of the browser version): death, level done, checkpoint.

const RATE := 44100

static func _wav(daten: PackedFloat32Array) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(daten.size() * 2)
	for i in daten.size():
		b.encode_s16(i * 2, int(clampf(daten[i], -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = b
	return s

static func _hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)

## tone with envelope added into `daten` from time t0; f2 > 0: glides exponentially to f2
static func _note(daten: PackedFloat32Array, t0: float, f: float, dauer: float, typ: String, laut: float, f2 := 0.0) -> void:
	var n0 := int(t0 * RATE)
	var n := int(dauer * RATE)
	var ph := 0.0
	for i in n:
		if n0 + i >= daten.size():
			break
		var t := float(i) / RATE
		var fr := f if f2 <= 0.0 else f * pow(f2 / f, t / dauer)
		ph += fr / RATE
		var p := fmod(ph, 1.0)
		var o := 0.0
		match typ:
			"square": o = 1.0 if p < 0.5 else -1.0
			"triangle": o = 4.0 * absf(p - 0.5) - 1.0
			_: o = sin(p * TAU)
		var env := minf(t / 0.005, 1.0) * pow(1.0 - t / dauer, 2.0)
		daten[n0 + i] += o * laut * env

static func _rauschen(daten: PackedFloat32Array, dauer: float, laut: float, tief: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var y := 0.0
	var k := clampf(tief, 0.01, 1.0)
	for i in int(dauer * RATE):
		if i >= daten.size():
			break
		y += (rng.randf_range(-1.0, 1.0) - y) * k   # simple low-pass filter
		daten[i] += y * laut * pow(1.0 - float(i) / (dauer * RATE), 2.0)

static func tot() -> AudioStreamWAV:
	var d := PackedFloat32Array()
	d.resize(int(0.55 * RATE))
	_rauschen(d, 0.5, 1.4, 0.25)
	_note(d, 0.0, 420.0, 0.35, "square", 0.18, 60.0)
	_note(d, 0.0, 90.0, 0.4, "sine", 0.6, 35.0)
	return _wav(d)

static func geschafft(ton: int) -> AudioStreamWAV:
	var d := PackedFloat32Array()
	d.resize(int(1.2 * RATE))
	var i := 0
	for m in [0, 4, 7, 12, 16, 19, 24]:
		_note(d, i * 0.07, _hz(ton + 24 + m), 0.4, "square", 0.1)
		i += 1
	return _wav(d)

static func checkpoint() -> AudioStreamWAV:
	var d := PackedFloat32Array()
	d.resize(int(0.2 * RATE))
	_note(d, 0.0, 880.0, 0.12, "triangle", 0.3, 1320.0)
	return _wav(d)

static func sprung() -> AudioStreamWAV:
	var d := PackedFloat32Array()
	d.resize(int(0.1 * RATE))
	_note(d, 0.0, 300.0, 0.07, "sine", 0.18, 520.0)
	return _wav(d)
