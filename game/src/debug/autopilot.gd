extends Node
## Hata ayıklama otomatik pilotu: gerçek dokunma olayları (InputEventScreenTouch/Drag)
## üreterek kontrol hattını uçtan uca dener. Joystick (parmak 0) ile düğmeler (parmak 1)
## aynı anda basılı tutulur; böylece eşzamanlı dokunma yolu da sınanır.

var screen: MatchScreen
var t := 0.0
var joy_down := false
var joy_base := Vector2(130, 400)
var btn_t := 1.0
var held := ""
var hold_left := 0.0
var rng := RandomNumberGenerator.new()
var multi_seen := 0


func _ready() -> void:
	rng.seed = 7


func _touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(idx: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	Input.parse_input_event(e)


func _press(n: String, dur: float) -> void:
	held = n
	hold_left = dur
	_touch(1, screen.controls._layout(n)[0], true)
	if joy_down:
		multi_seen += 1


## Düğmeye bas ve yukarı kaydır (iki / üç düğmeli düzenin ikinci eylemi). Düzende C yoksa
## C isteği "A ↑" (ara pası) ya da "B ↑" (orta / uzun) hareketine çevrilir.
func _swipe(n: String, dur: float) -> void:
	_press(n, dur)
	var c: Vector2 = screen.controls._layout(n)[0]
	_drag(1, c + Vector2(4, -TouchControls.SWIPE * screen.controls.scale_f * 1.6))


func _act(n: String, dur: float, swipe_alt: String = "") -> void:
	if screen.controls.buttons().has(n):
		_press(n, dur)
	else:
		_swipe(swipe_alt if swipe_alt != "" else "B", 0.08)


func _process(dt: float) -> void:
	t += dt
	var sim := screen.sim
	if sim == null or screen.paused or sim.user_team < 0:
		return
	if sim.phase == MatchSim.Ph.FULL_TIME or sim.phase == MatchSim.Ph.HALF_TIME:
		if joy_down:
			_touch(0, joy_base, false)
			joy_down = false
		return
	joy_base = Vector2(130, screen.controls.size.y - 130)
	if not joy_down:
		_touch(0, joy_base, true)
		joy_down = true
	var up := sim.user_player
	if up == null:
		return
	var ctx := sim.user_context()
	var goal := Vector2(sim.teams[sim.user_team].dir * Pitch.HL, 0)
	var dir := Vector2.ZERO
	var b := sim.ball
	if ctx == "attack" and b.owner == up:
		dir = (goal - up.pos).normalized()
		dir.y += sin(t * 1.3) * 0.45
	elif ctx == "restart":
		dir = (goal - up.pos).normalized()
	elif ctx == "attack":
		dir = Vector2.ZERO   # pas alırken yardıma bırak
	else:
		dir = (b.xy() + b.vxy() * 0.3 - up.pos).normalized()
	var mag := 0.97 if fmod(t, 6.0) < 4.0 else 0.6
	_drag(0, joy_base + dir.limit_length(1.0) * 62.0 * mag)
	if held != "":
		hold_left -= dt
		if hold_left <= 0.0:
			_touch(1, screen.controls._layout(held)[0], false)
			held = ""
		return
	btn_t -= dt
	if btn_t > 0.0:
		return
	if App.debug.has("dribble") and ctx == "attack" and b.owner == up and fmod(t, 8.0) < 6.0:
		return   # görsel deneme: topu daha uzun sür (pas alıcısı / ekran dışı oklar görünsün)
	btn_t = rng.randf_range(0.5, 1.5)
	if ctx == "attack" and b.owner == up:
		var dg := up.pos.distance_to(goal)
		if dg < 24.0:
			_press("B", 0.32)
		elif rng.randf() < 0.55:
			_press("A", 0.06)
		elif rng.randf() < 0.6:
			_act("C", 0.06, "A")
		elif screen.controls.scheme == "classic":
			_press("A", 0.5)
		else:
			_swipe("B", 0.1)
	elif ctx == "restart":
		btn_t = 0.8
		var rt: String = sim.restart.get("type", "")
		if rt == "penalty" or (rt == "free_kick" and up.pos.distance_to(goal) < 28.0):
			_press("B", 0.4)
		elif rt == "corner":
			_act("C", 0.5, "B")
		else:
			_press("A", 0.06)
	elif ctx == "defend":
		if up.pos.distance_to(b.xy()) < 1.6:
			if screen.controls.scheme != "classic" and rng.randf() < 0.25:
				_swipe("B", 0.08)
			else:
				_press("B", 0.05)
		elif rng.randf() < 0.25:
			_press("A", 0.05)
