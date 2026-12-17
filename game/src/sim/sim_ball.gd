class_name SimBall
extends RefCounted
## Bağımsız top fiziği: yuvarlanma, sıçrama, havalanma, falso.
## pos = (x, y, yükseklik). Aynı adım fonksiyonu hem oyun hem tahmin için kullanılır.

const DT := 1.0 / 60.0
const PRED_STEP := 6          # her 0.1 sn'de bir örnek
const PRED_N := 36            # 3.6 sn ileri

var pos := Vector3.ZERO
var prev_pos := Vector3.ZERO
var vel := Vector3.ZERO
var spin := 0.0

var owner: SimPlayer = null
var last_touch: SimPlayer = null
var last_team := -1
var intended: SimPlayer = null
var kicker: SimPlayer = null
var kick_type := ""
var kick_id := 0
var is_shot := false
var flight_t := 0.0
var bounced_now := false
var held := false             # kalecinin elinde / duran topta sabit

var pred := PackedVector3Array()
var pred_dirty := true
var pred_age := 0

# parametreler
var g := 9.81
var c0 := 1.1
var c1 := 0.42
var air_drag := 0.28
var bounce := 0.56
var bounce_fr := 0.74
var magnus := 0.036
var spin_decay := 0.55

var _p := Vector3.ZERO
var _v := Vector3.ZERO
var _s := 0.0
var _b := false


func configure(b: Dictionary) -> void:
	g = b.gravity
	c0 = b.roll_c0
	c1 = b.roll_c1
	air_drag = b.air_drag
	bounce = b.bounce
	bounce_fr = b.bounce_friction
	magnus = b.magnus
	spin_decay = b.spin_decay


func xy() -> Vector2:
	return Vector2(pos.x, pos.y)


func vxy() -> Vector2:
	return Vector2(vel.x, vel.y)


func hspeed() -> float:
	return sqrt(vel.x * vel.x + vel.y * vel.y)


func _adv(dt: float) -> void:
	_b = false
	if _p.z > 0.02 or _v.z > 0.5:
		var sp := sqrt(_v.x * _v.x + _v.y * _v.y)
		if absf(_s) > 0.01 and sp > 1.0:
			var k := magnus * _s * dt
			var ax := -_v.y * k
			var ay := _v.x * k
			_v.x += ax
			_v.y += ay
		var dr := 1.0 - air_drag * dt
		_v.x *= dr
		_v.y *= dr
		_v.z -= g * dt
		_p += _v * dt
		if _p.z <= 0.0 and _v.z < 0.0:
			_p.z = 0.0
			if -_v.z > 1.3:
				_v.z = -_v.z * bounce
				_v.x *= bounce_fr
				_v.y *= bounce_fr
				_s *= 0.5
				_b = true
			else:
				_v.z = 0.0
	else:
		_p.z = 0.0
		_v.z = 0.0
		var sp2 := sqrt(_v.x * _v.x + _v.y * _v.y)
		if sp2 > 0.02:
			var nsp := maxf(0.0, sp2 - (c0 + c1 * sp2) * dt)
			var sc := nsp / sp2
			_v.x *= sc
			_v.y *= sc
			_p.x += _v.x * dt
			_p.y += _v.y * dt
		else:
			_v.x = 0.0
			_v.y = 0.0
	_s -= _s * spin_decay * dt


func step(dt: float) -> void:
	prev_pos = pos
	_p = pos
	_v = vel
	_s = spin
	_adv(dt)
	pos = _p
	vel = _v
	spin = _s
	bounced_now = _b
	flight_t += dt
	pred_age += 1
	if _b:
		pred_dirty = true


func touch() -> void:
	pred_dirty = true


## Top yolunun 0.1 sn aralıklı tahmini (saha dışına çıkış dikkate alınmaz).
func ensure_pred() -> void:
	if not pred_dirty and pred_age < PRED_STEP:
		return
	pred_dirty = false
	pred_age = 0
	pred.resize(PRED_N)
	_p = pos
	_v = vel
	_s = spin
	for i in PRED_N:
		for j in PRED_STEP:
			_adv(DT)
		pred[i] = _p


## Kalkış hızı v0 ile yerde D metre gitme süresi (ulaşamazsa INF).
func ground_time(v0: float, d: float) -> float:
	if d <= 0.0:
		return 0.0
	var k := c0 / c1
	var tstop := log((v0 + k) / k) / c1
	var smax := (v0 + k) * (1.0 - exp(-c1 * tstop)) / c1 - k * tstop
	if d >= smax - 0.01:
		return INF
	var t := d / v0
	for i in 5:
		var e := exp(-c1 * t)
		var s := (v0 + k) * (1.0 - e) / c1 - k * t
		var v := (v0 + k) * e - k
		if v < 0.3:
			v = 0.3
		t -= (s - d) / v
		if t < 0.0:
			t = 0.0
		if t > tstop:
			t = tstop
	return t


func ground_reach(v0: float) -> float:
	var k := c0 / c1
	var tstop := log((v0 + k) / k) / c1
	return (v0 + k) * (1.0 - exp(-c1 * tstop)) / c1 - k * tstop


## D metre sonra v_end hızında olacak kalkış hızı.
func ground_speed_for(d: float, v_end: float) -> float:
	# D = F(v0) - F(ve),  F(v) = v/c1 - (c0/c1^2) ln(c0 + c1 v)
	var fe := v_end / c1 - (c0 / (c1 * c1)) * log(c0 + c1 * v_end)
	var lo := v_end
	var hi := 45.0
	for i in 18:
		var mid := (lo + hi) * 0.5
		var f := mid / c1 - (c0 / (c1 * c1)) * log(c0 + c1 * mid) - fe
		if f < d:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## T sürede from -> to giden havadan vuruş hızı (hava direnci yatayda hesaba katılır).
func lob_velocity(from: Vector3, to: Vector3, t: float) -> Vector3:
	var dx := to.x - from.x
	var dy := to.y - from.y
	var f := air_drag / (1.0 - exp(-air_drag * t))
	var vz := (to.z - from.z + 0.5 * g * t * t) / t
	return Vector3(dx * f, dy * f, vz)
