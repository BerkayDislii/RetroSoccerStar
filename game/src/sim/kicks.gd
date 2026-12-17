class_name Kicks
extends RefCounted
## Vuruş hesapları: pas, ara pası, havadan pas, orta, şut, uzaklaştırma.
## Komut sözlüğünden top hızı üretir. Beceri etkileri burada gözlenebilir hâle gelir
## (isabet, güç, baskı altında kalite, denge, zayıf ayak).

var sim: MatchSim
var ball: SimBall
var bp: Dictionary
var bs: Dictionary


func _init(s: MatchSim) -> void:
	sim = s
	ball = s.ball
	bp = s.bal["pass"]
	bs = s.bal["shot"]


func gauss() -> float:
	return sim.rng.randfn(0.0, 1.0)


func contact_mode() -> String:
	var z := ball.pos.z
	if z < 0.55:
		return "foot"
	if z < 1.25:
		return "volley"
	return "header"


func build(p: SimPlayer, cmd: Dictionary, first_time: bool) -> Dictionary:
	var mode := contact_mode()
	match cmd.get("c", ""):
		"pass":
			return _pass(p, cmd, mode, first_time)
		"shot":
			return _shot(p, cmd, mode, first_time)
		"clear":
			return _clear(p, mode)
	return {}


# ---------------------------------------------------------------- alıcı seçimi

## Kullanıcının gösterdiği yöne göre alıcı seç. Yön önceliklidir; yardım yalnızca
## koni içindeki adaylar arasında karar verir.
func pick_receiver(p: SimPlayer, dir: Vector2, kind: String) -> SimPlayer:
	var team: SimTeam = sim.teams[p.team]
	var from := ball.xy()
	if dir.length() < 0.2:
		dir = p.facing
	dir = dir.normalized()
	var best: SimPlayer = null
	var best_s := 1e9
	var cone := 48.0 if kind != "cross" else 70.0
	for m in team.players:
		if m == p or not m.on_pitch:
			continue
		var ref := m.pos
		if kind == "through":
			ref = m.pos + Vector2(team.dir, 0) * 6.0 + m.vel * 0.5
		var to := ref - from
		var d := to.length()
		if d < 2.5:
			continue
		if kind == "ground" and d > 45.0:
			continue
		var ang := absf(rad_to_deg(dir.angle_to(to)))
		if ang > cone:
			continue
		var s := ang
		match kind:
			"ground":
				s += d * 0.22
			"through":
				s += d * 0.12 - (m.pos.x * team.dir) * 0.08
				if m.is_gk:
					s += 40.0
			"lob":
				s += absf(d - 32.0) * 0.25
			"cross":
				s = ang * 0.5 + (0.0 if Pitch.in_opp_box(m.pos, team.dir) else 25.0) + absf(d - 22.0) * 0.2
		if s < best_s:
			best_s = s
			best = m
	return best


func predict_pos(m: SimPlayer, t: float) -> Vector2:
	if m.run_t > 0.0:
		var to := m.run_target - m.pos
		var d := to.length()
		if d > 0.1:
			var sp := sim.max_speed(m, true) * 0.9
			return m.pos + to / d * minf(d, sp * t)
		return m.pos
	return m.pos + m.vel * minf(t, 1.3) * 0.8


func pressure(p: SimPlayer) -> float:
	var d := sim.nearest_opp_dist(p.pos, p.team)
	return clampf((4.5 - d) / 3.5, 0.0, 1.0)


func _ground_speed(d: float, v_end: float) -> float:
	return clampf(ball.ground_speed_for(d, v_end), bp.ground_speed_min, bp.ground_speed_max)


## Koşu yoluna yerden pas: topun ulaşım süresi ile alıcının koşusu birlikte çözülür.
func lead_ground(to: SimPlayer, from: Vector2, v_end: float) -> Array:
	var tp := to.pos
	var v0 := 10.0
	var t := 1.0
	for i in 4:
		var d := from.distance_to(tp)
		v0 = _ground_speed(d, v_end)
		t = ball.ground_time(v0, d)
		if t == INF:
			t = d / maxf(v0 * 0.5, 1.0)
		tp = predict_pos(to, t)
	return [tp, v0, t]


## Ara pası hedefi: alıcının önündeki boş alan. Alıcıyı koşuya da çıkarır.
func through_point(p: SimPlayer, to: SimPlayer) -> Array:
	var team: SimTeam = sim.teams[p.team]
	var from := ball.xy()
	var fwd := Vector2(team.dir, 0)
	var rd := fwd
	if to.run_t > 0.0 and to.run_target.distance_to(to.pos) > 2.0:
		rd = (to.run_target - to.pos).normalized()
	elif to.vel.length() > 2.0 and to.vel.normalized().dot(fwd) > 0.2:
		rd = (to.vel.normalized() + fwd).normalized()
	else:
		# kaleye doğru hafif içe
		var goal := Vector2(team.dir * Pitch.HL, 0)
		rd = (fwd * 2.0 + (goal - to.pos).normalized()).normalized()
	var sp := sim.max_speed(to, true) * 0.92
	var d0 := from.distance_to(to.pos)
	var lead := clampf(5.0 + d0 * 0.22, 6.0, 15.0)
	var tp := to.pos + rd * lead
	# sahada kal: kale çizgisine çok yakın hedefleme
	var a := tp.x * team.dir
	var max_a := Pitch.HL - (5.0 if absf(tp.y) < Pitch.BOX_HW else 3.0)
	if a > max_a:
		tp.x = max_a * team.dir
	tp.y = clampf(tp.y, -Pitch.HW + 2.5, Pitch.HW - 2.5)
	var run_d := to.pos.distance_to(tp)
	var tr := run_d / sp + 0.25
	var d := from.distance_to(tp)
	# top alıcıdan az önce varsın ve yavaşlamış olsun
	var v0 := _ground_speed(d, 3.2)
	var tb := ball.ground_time(v0, d)
	if tb == INF or tb > tr:
		# daha sert vur
		for i in 6:
			v0 = minf(v0 * 1.12, bp.ground_speed_max)
			tb = ball.ground_time(v0, d)
			if tb != INF and tb <= tr:
				break
	to.run_t = maxf(to.run_t, minf(tr + 1.0, 4.0))
	to.run_target = tp + rd * 2.0
	return [tp, v0, tb]


# ---------------------------------------------------------------- pas

func _pass(p: SimPlayer, cmd: Dictionary, mode: String, first_time: bool) -> Dictionary:
	var kind: String = cmd.get("kind", "ground")
	var team: SimTeam = sim.teams[p.team]
	var from3 := ball.pos
	var from := ball.xy()
	var to: SimPlayer = cmd.get("to")
	var power: float = cmd.get("power", 0.5)
	var hint: Vector2 = cmd.get("dir", Vector2.ZERO)
	if to == null and not cmd.has("pt"):
		to = pick_receiver(p, hint, kind)
	if hint.length() < 0.2:
		hint = p.facing

	var skill := p.passing
	if kind == "cross":
		skill = p.crossing
	elif kind == "lob":
		skill = (p.passing + p.vision) * 0.5
	if mode == "header":
		skill = (skill + p.heading) * 0.5
	var pr := pressure(p)
	var err := 1.0 + pr * float(bp.pressure_error)
	if first_time:
		err *= float(bp.first_time_error)
	if mode != "foot":
		err *= 1.25
	if cmd.get("throw", false):
		err = 0.8
	var sigma := (float(bp.error_deg_base) + float(bp.error_deg_skill) * (1.0 - skill / 100.0)) * err
	if p.has_trait("gözcü") and (kind == "lob" or kind == "cross"):
		sigma *= 0.8
	var sp_err := 1.0 + gauss() * float(bp.error_speed_skill) * (1.0 - skill / 100.0) * err

	if kind == "ground" or kind == "through":
		var tp: Vector2
		var v0: float
		if cmd.has("pt"):
			tp = cmd["pt"]
			v0 = _ground_speed(from.distance_to(tp), cmd.get("v_end", 5.0))
			if cmd.has("v0"):
				v0 = cmd["v0"]
		elif to != null:
			var r: Array
			if kind == "through":
				r = through_point(p, to)
			else:
				r = lead_ground(to, from, bp.arrive_speed)
			tp = r[0]
			v0 = r[1]
		else:
			tp = from + hint.normalized() * (8.0 + 22.0 * power)
			v0 = _ground_speed(from.distance_to(tp), 4.0)
		var dir := (tp - from)
		if dir.length() < 0.1:
			dir = hint
		dir = dir.normalized()
		var body := 1.0 + float(bp.body_angle_error) * (1.0 - p.facing.dot(dir)) * 0.5
		dir = dir.rotated(deg_to_rad(gauss() * sigma * body))
		if mode == "header":
			v0 = minf(v0, 13.0)
		if cmd.get("throw", false):
			v0 = minf(v0, float(bp.throw_max_speed))
		v0 *= sp_err
		var vz := 0.0
		if cmd.get("throw", false):
			vz = 2.2
		return {"vel": Vector3(dir.x * v0, dir.y * v0, vz), "spin": 0.0, "type": ("through" if kind == "through" else "pass"),
			"intended": to, "anim": ("header" if mode == "header" else "pass"), "target": tp}

	# havadan pas / orta
	var tp2: Vector2
	var d2: float
	var t := 1.0
	var h := 0.9 if kind == "lob" else 1.85
	var per_m: float = bp.lob_time_per_m if kind == "lob" else bp.cross_time_per_m
	if cmd.has("pt"):
		tp2 = cmd["pt"]
		d2 = from.distance_to(tp2)
		t = float(bp.lob_time_base) + per_m * d2
	elif to != null:
		tp2 = to.pos
		for i in 4:
			d2 = from.distance_to(tp2)
			t = float(bp.lob_time_base) + per_m * d2
			tp2 = predict_pos(to, t)
			if kind == "cross":
				# hedef ceza sahasında kalsın, kaleciye fazla yaklaşmasın
				var a := clampf(tp2.x * team.dir, Pitch.HL - 15.0, Pitch.HL - 6.0)
				tp2.x = a * team.dir
	else:
		var dist := 18.0 + 34.0 * power
		tp2 = from + hint.normalized() * dist
		t = float(bp.lob_time_base) + per_m * dist
	tp2 = Pitch.clamp_in(tp2, 1.5)
	d2 = from.distance_to(tp2)
	if d2 > float(bp.lob_max_dist):
		tp2 = from + (tp2 - from).normalized() * float(bp.lob_max_dist)
	if cmd.get("throw", false):
		t = maxf(0.5, d2 / 11.0)
		h = 1.2
	var v := ball.lob_velocity(from3, Vector3(tp2.x, tp2.y, h), t)
	var hv := Vector2(v.x, v.y).rotated(deg_to_rad(gauss() * sigma)) * sp_err
	var spin := 0.0
	if kind == "cross" and not cmd.get("throw", false):
		spin = signf(from.y) * float(team.dir) * -2.0   # hafif içe/dışa falso
		spin = 0.0 if absf(from.y) < 8.0 else spin * 0.0
	return {"vel": Vector3(hv.x, hv.y, v.z * (1.0 + gauss() * 0.03 * err)), "spin": spin, "type": kind,
		"intended": to, "anim": ("header" if mode == "header" else "lob"), "target": tp2, "eta": t}


# ---------------------------------------------------------------- şut

func used_weak_foot(p: SimPlayer) -> bool:
	var rel := ball.xy() - p.pos
	var cr := p.facing.cross(rel)   # + : top sağda (ekran y aşağı)
	if absf(cr) < 0.12:
		return false
	var side := 1 if cr > 0.0 else -1
	return side != p.foot


func shot_sigma(p: SimPlayer, power: float, mode: String, first_time: bool) -> float:
	var skill := p.finishing
	if mode == "header":
		skill = p.heading
	var s := float(bs.error_deg_base) + float(bs.error_deg_skill) * (1.0 - skill / 100.0)
	s *= 1.0 + float(bs.error_power) * power * power
	s *= 1.0 + float(bs.error_pressure) * pressure(p)
	s *= 1.0 + float(bs.error_balance) * clampf(p.speed() / 8.0, 0.0, 1.0)
	if mode == "foot" and used_weak_foot(p):
		s *= 1.0 + float(bs.error_weak_foot) * (5 - p.weak_foot)
	var pr0 := pressure(p)
	if p.has_trait("nişancı") and mode == "foot" and not first_time and pr0 < 0.35:
		s *= 0.85
	if p.has_trait("zehirli") and (first_time or mode != "foot") and Pitch.in_opp_box(ball.xy(), sim.teams[p.team].dir):
		s *= 0.82
	if mode == "volley":
		s *= float(bs.error_volley)
	elif mode == "header":
		s *= float(bs.error_header)
	elif first_time:
		s *= float(bs.error_first_time)
	return s


func shot_speed(p: SimPlayer, power: float, mode: String) -> float:
	if mode == "header":
		return float(bs.header_speed) * (0.75 + 0.3 * power) * (0.85 + 0.2 * p.heading / 100.0)
	var v := (float(bs.speed_base) + float(bs.speed_power) * power) * lerpf(bs.speed_attr_lo, bs.speed_attr_hi, p.shot_power / 100.0)
	if mode == "foot" and used_weak_foot(p):
		v *= 0.84 + 0.03 * p.weak_foot
	return v


func _shot(p: SimPlayer, cmd: Dictionary, mode: String, first_time: bool) -> Dictionary:
	var team: SimTeam = sim.teams[p.team]
	var from3 := ball.pos
	var from := ball.xy()
	var gx := team.dir * Pitch.HL
	var power: float = clampf(cmd.get("power", 0.6), 0.05, 1.0)
	var mod: String = cmd.get("mod", "")
	var y_t := 0.0
	var free_dir := Vector2.ZERO
	if cmd.has("pt"):
		y_t = (cmd["pt"] as Vector3).y
	else:
		var aim: Vector2 = cmd.get("aim", Vector2.ZERO)
		var assist: int = cmd.get("assist", 2)
		if aim.length() < 0.25:
			# yön verilmedi: uzak direğe yakın, kaleci dışı
			var k := sim.teams[1 - p.team].keeper()
			var ky := k.pos.y if k != null else 0.0
			y_t = (-1.9 if ky > 0.0 else 1.9) * (0.6 + 0.4 * sim.rng.randf())
		else:
			aim = aim.normalized()
			if aim.x * team.dir > 0.15:
				var tt := (gx - from.x) / aim.x
				var y_hit := from.y + aim.y * tt
				var tol: float = [0.0, 2.5, 5.0, 8.0][clampi(assist, 0, 3)]
				var lim := Pitch.GOAL_HW - 0.55
				if absf(y_hit) <= lim:
					y_t = y_hit
				elif absf(y_hit) <= lim + tol:
					y_t = signf(y_hit) * lim
				else:
					free_dir = aim
			else:
				free_dir = aim
	var v := shot_speed(p, power, mode)
	var dir: Vector2
	var d: float
	if free_dir != Vector2.ZERO:
		dir = free_dir
		d = 25.0
	else:
		var tgt := Vector2(gx, y_t)
		dir = (tgt - from)
		d = dir.length()
		dir = dir / maxf(d, 0.01)
	var spin: float = cmd.get("spin", 0.0)
	var z_t := 0.25 + 1.75 * pow(power, 1.5)
	if cmd.has("pt"):
		z_t = (cmd["pt"] as Vector3).z
	if mod == "low":
		z_t = 0.2
	if mode == "header":
		z_t = minf(z_t, 1.4)
	var vz: float
	var t_f := d / maxf(v * (1.0 - 0.5 * ball.air_drag * d / maxf(v, 1.0)), 4.0)
	if mod == "chip":
		t_f = clampf(d / 10.5, 0.7, 2.6)
		var lv := ball.lob_velocity(from3, Vector3(from.x + dir.x * d, from.y + dir.y * d, 1.3), t_f)
		v = Vector2(lv.x, lv.y).length()
		vz = lv.z
	else:
		vz = (z_t - from3.z + 0.5 * ball.g * t_f * t_f) / t_f
		if mode == "foot" and vz < 0.0:
			vz = 0.0
	# falso telafisi (yapay zekâ nişanı için)
	if absf(spin) > 0.1 and cmd.get("compensate", false):
		var lat := 0.5 * ball.magnus * spin * v * t_f * t_f * 0.8
		dir = dir.rotated(-atan2(lat, maxf(d, 1.0)))
	var sg := shot_sigma(p, power, mode, first_time)
	if mod == "chip":
		sg *= 1.15
	dir = dir.rotated(deg_to_rad(gauss() * sg))
	var ev := deg_to_rad(gauss() * sg * float(bs.error_vertical_mult))
	vz += tan(ev) * v
	if mod == "low":
		vz = minf(vz, 1.2)
	var anim := "shot"
	if mode == "header":
		anim = "header"
	elif mode == "volley":
		anim = "volley"
		# seyrek akrobatik vuruş: top yüksek, oyuncu kaleye dönük değil ve yetenekli
		var facing_goal := p.facing.dot(dir)
		if from3.z > 0.95 and facing_goal < 0.1 and p.agility + p.finishing > 135.0:
			anim = "bicycle"
	return {"vel": Vector3(dir.x * v, dir.y * v, vz), "spin": spin, "type": "shot", "shot": true,
		"intended": null, "anim": anim, "sigma": sg}


func _clear(p: SimPlayer, mode: String) -> Dictionary:
	var team: SimTeam = sim.teams[p.team]
	var from := ball.xy()
	# ileri ve en yakın yan çizgiye doğru; rakip yarı alana uzun top
	var side := signf(from.y) if absf(from.y) > 4.0 else (1.0 if sim.rng.randf() < 0.5 else -1.0)
	var dir := Vector2(team.dir, side * 0.45).normalized()
	dir = dir.rotated(deg_to_rad(gauss() * 9.0))
	var dist := 34.0 + 12.0 * sim.rng.randf()
	if mode == "header":
		dist = 16.0 + 6.0 * sim.rng.randf()
	var tp := Pitch.clamp_in(from + dir * dist, 3.0)
	var d := from.distance_to(tp)
	var t := 0.6 + 0.045 * d
	var v := ball.lob_velocity(ball.pos, Vector3(tp.x, tp.y, 0.0), t)
	return {"vel": v, "spin": 0.0, "type": "clear", "intended": null, "anim": ("header" if mode == "header" else "lob"), "target": tp}
