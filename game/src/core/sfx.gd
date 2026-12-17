extends Node
## Ses (autoload "Sfx"). Bütün sesler açılışta kodla üretilir (özgün, telifsiz, APK içinde).
## Ayrı ses kanalları: Tribün, Efekt, Arayüz.

const RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _crowd: AudioStreamPlayer
var _chant: AudioStreamPlayer
var _boost := 0.0
var _base_crowd_db := -14.0
var _rng := RandomNumberGenerator.new()
var _chant_t := 6.0
var active_match := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["Crowd", "SFX", "UI"]:
		if AudioServer.get_bus_index(n) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	_rng.seed = 12345
	_build()
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_crowd = AudioStreamPlayer.new()
	_crowd.bus = "Crowd"
	_crowd.stream = _streams["crowd"]
	add_child(_crowd)
	_chant = AudioStreamPlayer.new()
	_chant.bus = "Crowd"
	add_child(_chant)
	apply_volumes()


func apply_volumes() -> void:
	var s: Dictionary = App.settings
	_set_bus("Master", float(s.get("vol_master", 0.8)))
	_set_bus("Crowd", float(s.get("vol_crowd", 0.7)))
	_set_bus("SFX", float(s.get("vol_sfx", 0.9)))
	_set_bus("UI", float(s.get("vol_ui", 0.7)))


func _set_bus(n: String, v: float) -> void:
	var i := AudioServer.get_bus_index(n)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, v <= 0.01)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.01)))


func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _build() -> void:
	# topa vuruş: kısa alçak vuruntu + gürültü
	var n := int(RATE * 0.12)
	var a := PackedFloat32Array()
	a.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 38.0)
		ph += TAU * (170.0 - 900.0 * t) / RATE
		a[i] = (sin(ph) * 0.8 + _rng.randf_range(-1, 1) * 0.5 * exp(-t * 90.0)) * env
	_streams["kick"] = _wav(a)
	# yumuşak dokunuş
	n = int(RATE * 0.06)
	a = PackedFloat32Array()
	a.resize(n)
	ph = 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * 130.0 / RATE
		a[i] = sin(ph) * exp(-t * 70.0) * 0.6
	_streams["trap"] = _wav(a)
	_streams["bounce"] = _streams["trap"]
	# müdahale: hışırtı
	n = int(RATE * 0.16)
	a = PackedFloat32Array()
	a.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, _rng.randf_range(-1, 1), 0.35)
		a[i] = lp * exp(-t * 22.0) * 0.9
	_streams["tackle"] = _wav(a)
	_streams["save"] = _streams["tackle"]
	# direk: metalik
	n = int(RATE * 0.5)
	a = PackedFloat32Array()
	a.resize(n)
	for i in n:
		var t := float(i) / RATE
		a[i] = (sin(TAU * 620.0 * t) + 0.6 * sin(TAU * 1490.0 * t) + 0.4 * sin(TAU * 2310.0 * t)) * exp(-t * 9.0) * 0.4
	_streams["post"] = _wav(a)
	# düdük
	_streams["whistle"] = _whistle(0.35)
	_streams["whistle_long"] = _whistle(1.1)
	# arayüz tıklaması
	n = int(RATE * 0.04)
	a = PackedFloat32Array()
	a.resize(n)
	for i in n:
		var t := float(i) / RATE
		a[i] = sin(TAU * 880.0 * t) * exp(-t * 80.0) * 0.5
	_streams["click"] = _wav(a)
	# tribün uğultusu (döngü)
	n = RATE * 4
	a = PackedFloat32Array()
	a.resize(n)
	var l1 := 0.0
	var l2 := 0.0
	for i in n:
		var t := float(i) / RATE
		l1 = lerpf(l1, _rng.randf_range(-1, 1), 0.06)
		l2 = lerpf(l2, l1, 0.25)
		var m := 0.75 + 0.25 * sin(TAU * t / 4.0) * sin(TAU * t / 2.0)
		a[i] = l2 * 3.2 * m
	# döngü dikişini yumuşat
	var xf := int(RATE * 0.25)
	for i in xf:
		var f := float(i) / xf
		a[i] = a[i] * f + a[n - xf + i] * (1.0 - f)
	a.resize(n - xf)
	_streams["crowd"] = _wav(a, true)
	# gol coşkusu
	n = int(RATE * 3.2)
	a = PackedFloat32Array()
	a.resize(n)
	l1 = 0.0
	l2 = 0.0
	for i in n:
		var t := float(i) / RATE
		l1 = lerpf(l1, _rng.randf_range(-1, 1), 0.16)
		l2 = lerpf(l2, l1, 0.4)
		var env := minf(t * 6.0, 1.0) * exp(-maxf(0.0, t - 0.8) * 1.1)
		a[i] = l2 * 2.6 * env
	_streams["goal"] = _wav(a)
	# tezahürat: ritmik alkış + uğultu
	n = int(RATE * 2.4)
	a = PackedFloat32Array()
	a.resize(n)
	var beats := [0.0, 0.3, 0.6, 0.75, 0.9, 1.2, 1.5, 1.8, 1.95, 2.1]
	l1 = 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for bt in beats:
			var dt2: float = t - bt
			if dt2 >= 0.0 and dt2 < 0.09:
				v += _rng.randf_range(-1, 1) * exp(-dt2 * 55.0)
		l1 = lerpf(l1, v, 0.5)
		a[i] = l1 * 0.55
	_streams["chant"] = _wav(a)


func _whistle(dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var a := PackedFloat32Array()
	a.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(t * 60.0, 1.0) * minf((dur - t) * 30.0, 1.0)
		ph += TAU * (2850.0 + 90.0 * sin(TAU * 38.0 * t)) / RATE
		a[i] = (sin(ph) * 0.5 + sin(ph * 1.5) * 0.15) * env * 0.5
	return _wav(a)


func play(n: String, vol: float = 1.0, pitch: float = 1.0) -> void:
	if not _streams.has(n):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[n]
	p.volume_db = linear_to_db(clampf(vol, 0.02, 1.5))
	p.pitch_scale = pitch
	p.play()


func play_kick(v: float) -> void:
	play("kick", clampf(0.35 + v / 30.0, 0.3, 1.2), clampf(1.25 - v / 60.0, 0.8, 1.3))


func click() -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams["click"]
	p.volume_db = -6.0
	p.pitch_scale = 1.0
	p.bus = "UI"
	p.play()
	p.finished.connect(func() -> void: p.bus = "SFX", CONNECT_ONE_SHOT)


func crowd_boost(v: float) -> void:
	_boost = maxf(_boost, v)


func start_match_ambience() -> void:
	active_match = true
	_boost = 0.0
	_crowd.volume_db = _base_crowd_db
	_crowd.play()
	_chant_t = 5.0


func stop_match_ambience() -> void:
	active_match = false
	_crowd.stop()
	_chant.stop()


func _process(dt: float) -> void:
	if not active_match:
		return
	_boost = maxf(0.0, _boost - dt * 0.35)
	_crowd.volume_db = _base_crowd_db + 11.0 * _boost
	_crowd.pitch_scale = 1.0 + 0.12 * _boost
	_chant_t -= dt
	if _chant_t <= 0.0:
		_chant_t = _rng.randf_range(9.0, 20.0)
		_chant.stream = _streams["chant"]
		_chant.volume_db = -12.0
		_chant.pitch_scale = _rng.randf_range(0.9, 1.1)
		_chant.play()
