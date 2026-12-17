class_name MatchAI
extends RefCounted
## Takım ve oyuncu yapay zekâsı.
## Zorluk yalnızca karar sıklığı, karar gürültüsü, tepki süresi ve markaj sıkılığını
## değiştirir; hız/şut gibi özelliklere gizli bonus VERMEZ, kullanıcı girdisini okumaz.

const St := SimPlayer.St
const HL := Pitch.HL
const HW := Pitch.HW

var sim: MatchSim
var ball: SimBall
var rng: RandomNumberGenerator
var A: Dictionary
var dbg_last: Dictionary = {}

const SUP_OFFS := [Vector2(0, 0), Vector2(4.5, 0), Vector2(-4.5, 0), Vector2(0, 5.5), Vector2(0, -5.5),
	Vector2(4, 5), Vector2(4, -5), Vector2(-4, 5), Vector2(-4, -5)]
const DRIB_ANGLES := [0.0, 0.6, -0.6, 1.25, -1.25, 2.2, -2.2, 3.14]


func _init(s: MatchSim) -> void:
	sim = s
	ball = s.ball
	rng = s.rng
	A = s.bal["ai"]
	sim.teams[1].ai_t = 0.07


func update(dt: float) -> void:
	var pf := sim.profiling
	for t in sim.teams:
		t.transition_t -= dt
		t.ai_t -= dt
		if t.ai_t <= 0.0:
			t.ai_t = float(A.team_tick)
			var u0 := Time.get_ticks_usec() if pf else 0
			_team_update(t)
			if pf:
				sim.prof["ai_team"] = sim.prof.get("ai_team", 0) + Time.get_ticks_usec() - u0
		var u1 := Time.get_ticks_usec() if pf else 0
		_press_tick(t, dt)
		var u2 := Time.get_ticks_usec() if pf else 0
		var k := t.keeper()
		if k != null:
			_keeper_tick(k, t, dt)
		if pf:
			sim.prof["ai_press"] = sim.prof.get("ai_press", 0) + u2 - u1
			sim.prof["ai_keeper"] = sim.prof.get("ai_keeper", 0) + Time.get_ticks_usec() - u2
	var o := ball.owner
	if o != null and not ball.held and o != sim.user_player:
		o.decide_t -= dt
		if o.decide_t <= 0.0:
			var u3 := Time.get_ticks_usec() if pf else 0
			_decide(o)
			if pf:
				sim.prof["ai_decide"] = sim.prof.get("ai_decide", 0) + Time.get_ticks_usec() - u3
				sim.prof["decides"] = sim.prof.get("decides", 0) + 1


# ====================================================================== takım

func _adapt(t: SimTeam, opp: SimTeam) -> void:
	t.e_press = t.press
	t.e_line = t.line
	t.e_risk = t.risk
	t.e_tempo = t.tempo
	if t.is_user:
		return
	var m := sim.clock / 60.0
	var diff := t.score - opp.score
	if m > 60.0:
		var f := clampf((m - 60.0) / 30.0, 0.0, 1.0)
		if diff < 0:
			t.e_press += 0.25 * f
			t.e_line += 0.2 * f
			t.e_risk += 0.3 * f
			t.e_tempo += 0.2 * f
		elif diff > 0:
			t.e_press -= 0.15 * f
			t.e_line -= 0.2 * f
			t.e_risk -= 0.25 * f
			t.e_tempo -= 0.25 * f
	var n := t.on_pitch_count()
	var no := opp.on_pitch_count()
	if n < no:
		t.e_line -= 0.15
		t.e_press -= 0.15
	var avg := 0.0
	for p in t.players:
		if p.on_pitch:
			avg += p.stamina
	avg /= maxf(1.0, n)
	if avg < 0.45:
		t.e_press -= 0.3 * (0.45 - avg) / 0.45
	t.e_press = clampf(t.e_press, 0.0, 1.0)
	t.e_line = clampf(t.e_line, 0.0, 1.0)
	t.e_risk = clampf(t.e_risk, 0.0, 1.0)
	t.e_tempo = clampf(t.e_tempo, 0.0, 1.0)


func _team_update(t: SimTeam) -> void:
	var opp := sim.teams[1 - t.index]
	_adapt(t, opp)
	var o := ball.owner
	var mine := (o != null and o.team == t.index) or (o == null and ball.last_team == t.index and ball.intended != null and ball.intended.team == t.index)
	t.has_ball = mine
	t.off_line_a = sim.offside_line(t.index)
	if mine and not t.entered_final_third:
		var ba := ball.pos.x * t.dir
		if ba > HL - 35.0:
			t.entered_final_third = true
			t.stats.final_third_entries += 1
			if absf(ball.pos.y) < 13.0:
				t.stats.attacks_center += 1
			else:
				t.stats.attacks_wing += 1
	_pick_chaser(t)
	if mine:
		t.presser = null
		t.presser2 = null
		t.set_meta("idle_t", 0.0)
		_attack_shape(t, opp)
	else:
		_defend_shape(t, opp)


func _pick_chaser(t: SimTeam) -> void:
	t.chaser = null
	if ball.owner != null or ball.held:
		return
	var intended := ball.intended
	if intended != null and intended.team == t.index and intended.on_pitch and not intended.busy():
		t.chaser = intended
	else:
		var best: SimPlayer = null
		var bt := 1e9
		for p in t.players:
			if not p.on_pitch or p.is_gk or p.state == St.DOWN or p.state == St.SLIDE or p.state == St.STUN:
				continue
			var tt := sim.calc_intercept(p, 2.3)
			if tt < bt:
				bt = tt
				best = p
		if best != null and intended != null and intended.team != t.index:
			# rakibin pası: savunmacı pası okuyup hamle yapmak için tepki süresine ihtiyaç duyar;
			# ancak alıcıdan belirgin önce yetişebiliyorsa araya girer
			var tr := sim.calc_intercept(intended, 2.3)
			var rd: float = float(A.react_delay[t.difficulty])
			if ball.flight_t < rd or bt > tr + 0.1:
				best = null
		t.chaser = best
	var c := t.chaser
	if c != null and c != sim.user_player:
		var tt2 := sim.calc_intercept(c, 2.3)
		var pt := sim.icpt_pt
		# saha dışına çıkan topun peşinden çizgiyi geçme
		pt.x = clampf(pt.x, -HL - 0.5, HL + 0.5)
		pt.y = clampf(pt.y, -HW - 0.5, HW + 0.5)
		c.target = pt
		c.use_target = true
		c.arrive_slow = false
		c.want_sprint = true
		_plan_first_time(c, t, tt2, sim.icpt_z, pt)


func _plan_first_time(c: SimPlayer, t: SimTeam, tt: float, z: float, pt: Vector2) -> void:
	if not c.kick_buf.is_empty() or tt > 0.55:
		return
	var a := pt.x * t.dir
	var goal := t.w(HL, 0.0)
	var dgoal := pt.distance_to(goal)
	var od := sim.nearest_opp_dist(pt, t.index)
	var cmd := {}
	if z > 0.55:
		if dgoal < 15.0 and a > HL - 17.0 and absf(pt.y) < 13.0:
			cmd = {"c": "shot", "power": 0.75, "pt": _shot_target(c, t, pt, dgoal)}
		elif a < -HL + 28.0 and od < 5.0:
			cmd = {"c": "clear"}
		elif z > 1.3 and od < 2.5:
			var m := _nearest_mate(c, t, pt, 18.0)
			if m != null:
				cmd = {"c": "pass", "kind": "ground", "to": m}
	else:
		if dgoal < 13.0 and od < 3.0 and absf(pt.y) < 11.0:
			cmd = {"c": "shot", "power": 0.7, "pt": _shot_target(c, t, pt, dgoal)}
		elif a < -HL + 18.0 and od < 2.0 and not c.is_gk:
			cmd = {"c": "clear"}
	if not cmd.is_empty():
		c.kick_buf = cmd
		c.kick_buf_t = tt + 0.45


func _nearest_mate(c: SimPlayer, t: SimTeam, pt: Vector2, maxd: float) -> SimPlayer:
	var best: SimPlayer = null
	var bs := -1e9
	for m in t.players:
		if m == c or not m.on_pitch or m.is_gk:
			continue
		var d := m.pos.distance_to(pt)
		if d > maxd or d < 3.0:
			continue
		var s := sim.nearest_opp_dist(m.pos, t.index) * 0.5 + (m.pos.x - pt.x) * t.dir * 0.2 - d * 0.1
		if s > bs:
			bs = s
			best = m
	return best


# ---------------------------------------------------------------------- savunma şekli

func _defend_shape(t: SimTeam, opp: SimTeam) -> void:
	var d := float(t.dir)
	var ba := ball.pos.x * d
	var bl := ball.pos.y * d
	var line_max := lerpf(-36.0, -10.0, t.e_line)
	var gap := lerpf(17.0, 9.0, t.e_line)
	var la := minf(line_max, ba - gap)
	la = maxf(la, -HL + lerpf(15.0, 25.0, t.e_line))
	if ba < la + 5.0:
		la = maxf(ba - 5.0, -HL + 5.5)
	t.def_line_a = la
	var depth := lerpf(36.0, 44.0, t.e_press)
	var wh := lerpf(15.0, 22.0, t.width)
	var carrier: SimPlayer = null
	if ball.owner != null and ball.owner.team == opp.index:
		carrier = ball.owner
	_pick_pressers(t, carrier)
	var tight: float = clampf(float(A.mark_tightness[t.difficulty]) * (0.6 + 0.8 * t.marking), 0.0, 1.0)
	var goal := t.w(-HL, 0.0)
	var marked := {}
	for p in t.players:
		if not p.on_pitch or p.is_gk:
			continue
		if p == sim.user_player or p == t.chaser or p == t.presser or p == t.presser2:
			continue
		if p.state != St.NORMAL:
			continue
		var a := la + p.slot_u * depth
		var l := clampf(p.slot_v * wh + bl * 0.55, -HW + 3.0, HW - 3.0)
		var zone := t.w(a, l)
		var tgt := zone
		p.mark = null
		if p.line != "A":
			var bestm: SimPlayer = null
			var bsc := -1e9
			for m in opp.players:
				if not m.on_pitch or m.is_gk or marked.has(m.gid):
					continue
				if m == carrier and t.presser != null:
					continue
				var dz := m.pos.distance_to(zone)
				if dz < 10.0:
					var danger := Pitch.value(m.pos, opp.dir) - dz * 0.03
					if danger > bsc:
						bsc = danger
						bestm = m
			if bestm != null:
				marked[bestm.gid] = true
				p.mark = bestm
				var gs := (goal - bestm.pos).normalized()
				# kaleye yakınken sıkı, orta sahada gevşek markaj
				var near_goal := clampf((34.0 - bestm.pos.distance_to(goal)) / 16.0, 0.0, 1.0)
				var md := lerpf(lerpf(5.0, 2.4, tight), lerpf(3.4, 1.6, tight), near_goal)
				var mp := bestm.pos + gs * md + bestm.vel * (0.06 * t.difficulty)
				if p.line == "D":
					var m_a := bestm.pos.x * d
					if m_a < la + 1.5:
						tgt = mp
					else:
						tgt = t.w(la, lerpf(l, mp.y * d, 0.6))
				else:
					tgt = zone.lerp(mp, tight * lerpf(0.35, 0.8, near_goal))
		p.target = Pitch.clamp_in(tgt, 1.0)
		p.use_target = true
		p.arrive_slow = true
		p.want_sprint = p.pos.distance_to(tgt) > 7.0


func _pick_pressers(t: SimTeam, carrier: SimPlayer) -> void:
	if carrier == null:
		t.presser = null
		t.presser2 = null
		t.set_meta("idle_t", 0.0)
		return
	var goal := t.w(-HL, 0.0)
	var cpt := carrier.pos + (goal - carrier.pos).normalized() * 2.0 + carrier.vel * 0.3
	var b1: SimPlayer = null
	var b2: SimPlayer = null
	var t1 := 1e9
	var t2 := 1e9
	var prev_t := 1e9
	for p in t.players:
		if not p.on_pitch or p.is_gk or p == sim.user_player or p.state != St.NORMAL:
			continue
		var tt := p.pos.distance_to(cpt) / sim.max_speed(p, true)
		if p == t.presser:
			prev_t = tt
		if tt < t1:
			t2 = t1
			b2 = b1
			t1 = tt
			b1 = p
		elif tt < t2:
			t2 = tt
			b2 = p
	if t.presser != null and prev_t < t1 * 1.35 + 0.15 and t.presser != b1:
		b2 = b1
		b1 = t.presser
	var ca := carrier.pos.x * t.dir
	var press_line := lerpf(-14.0, 36.0, t.e_press)
	var danger := ca < -HL + 28.0
	var active := ca < press_line or danger
	# Top taşıyıcı neredeyse duruyorsa bekleme süresi dolunca blok da basar: yoksa kendi yarısında
	# hareketsiz duran taşıyıcının önünde 7 m'de sonsuza dek beklenirdi (0.6.1 telefon denemesi).
	var idle_t: float = t.get_meta("idle_t", 0.0)
	if carrier == t.get_meta("idle_c", null) and carrier.vel.length() < float(A.get("idle_press_speed", 1.0)):
		idle_t += float(A.team_tick)
	else:
		idle_t = 0.0
	t.set_meta("idle_c", carrier)
	t.set_meta("idle_t", idle_t)
	var idle := idle_t >= float(A.get("idle_press_t", 3.0))
	if idle:
		active = true
	t.set_meta("press_idle", idle)
	t.set_meta("press_active", active)
	t.set_meta("press_danger", danger)
	if t.is_user and sim.user_player != null:
		var ud := sim.user_player.pos.distance_to(carrier.pos)
		if t.user_press:
			t.set_meta("press_active", true)
			t.presser = b1
			t.presser2 = b2 if danger else null
		elif ud > 12.0 or danger:
			t.presser = b1
			t.presser2 = null
			if not danger:
				t.set_meta("press_active", false)
		else:
			t.presser = null
			t.presser2 = null
		return
	t.presser = b1
	t.presser2 = b2 if ((t.e_press > 0.62 and active) or ca < -HL + 20.0) else null


func _press_tick(t: SimTeam, dt: float) -> void:
	var c := ball.owner
	if c == null or c.team == t.index or ball.held or sim.phase != MatchSim.Ph.PLAY:
		return
	var active: bool = t.get_meta("press_active", false)
	var danger: bool = t.get_meta("press_danger", false)
	if t.presser != null:
		_press_move(t.presser, c, t, active, danger, 0, dt)
		if active:
			t.stats.press_time += dt
	if t.presser2 != null:
		_press_move(t.presser2, c, t, active, danger, 1, dt)


func _press_move(p: SimPlayer, c: SimPlayer, t: SimTeam, active: bool, danger: bool, role: int, dt: float) -> void:
	if not p.on_pitch or p.state != St.NORMAL or p == sim.user_player:
		return
	var goal := t.w(-HL, 0.0)
	var b := ball.xy()
	var tg := (goal - c.pos).normalized()
	var pt: Vector2
	if role == 1 and not danger:
		# ikinci presçi: en yakın pas seçeneğinin yolunu kes
		var m := _nearest_mate(c, sim.teams[c.team], c.pos, 16.0)
		if m != null:
			pt = c.pos.lerp(m.pos, 0.62)
		else:
			pt = c.pos + tg * 5.0
		p.target = pt
		p.use_target = true
		p.arrive_slow = true
		p.want_sprint = p.pos.distance_to(pt) > 4.0
		return
	var cd := 1.5 if active else 7.0
	if role == 1:
		cd = 3.0
	pt = c.pos + c.vel * 0.28 + tg * cd
	var goal_side := (p.pos - c.pos).dot(tg) > 0.2
	var d := p.pos.distance_to(b)
	p.use_target = true
	p.target = pt
	p.arrive_slow = goal_side
	p.want_sprint = (not goal_side) or p.pos.distance_to(pt) > 3.5
	if not (active or danger):
		return
	if goal_side and d < 3.0:
		p.target = b + c.vel * 0.12
		p.arrive_slow = false
	p.react_t -= dt
	var reach: float = float(sim.tk.stand_reach)
	if d < reach and p.tackle_cd <= 0.0 and p.react_t <= 0.0:
		var est := sim.tackle_estimate(p, c, false)
		var aggr := 0.35 + 0.5 * t.e_press
		var thr := lerpf(0.66, 0.48, aggr) + rng.randf_range(-0.08, 0.08)
		if danger or t.get_meta("press_idle", false):
			thr -= 0.08
		p.react_t = float(A.react_delay[t.difficulty]) * 0.6
		if est > thr:
			sim.cmd_tackle(p)
	elif danger and not goal_side and d < 3.4 and d > 1.3 and p.tackle_cd <= 0.0 and p.yellow == 0:
		# son çare kayarak müdahale
		if rng.randf() < 0.012 * (1.0 + t.e_press):
			sim.cmd_slide(p, b + c.vel * 0.3 - p.pos)


# ---------------------------------------------------------------------- hücum şekli

func _attack_shape(t: SimTeam, opp: SimTeam) -> void:
	var d := float(t.dir)
	var carrier := ball.owner
	var refp := ball.xy()
	if carrier == null and ball.intended != null:
		carrier = ball.intended
	var ba := refp.x * d
	var bl := refp.y * d
	var off := t.off_line_a
	var back_a := clampf(ba - lerpf(30.0, 20.0, t.e_line), -HL + 14.0, 10.0)
	var front_a := maxf(minf(off - 0.5, ba + 32.0), back_a + 24.0)
	front_a = minf(front_a, HL - 7.0)
	var wh := lerpf(20.0, 31.0, t.width)
	var has_carrier := ball.owner != null and ball.owner.team == t.index
	var can_run := has_carrier and not ball.held and ball.owner.state == St.NORMAL
	var lane_w := 2.0
	if carrier != null and carrier.has_trait("oyun kurucu"):
		lane_w = 3.2      # top oyun kurucudayken arkadaşları açık pas yolunu daha çok arar
	var targets: Array[Vector2] = []
	for p in t.players:
		if not p.on_pitch or p.is_gk:
			continue
		if p == carrier or p == sim.user_player or p == t.chaser:
			p.sup_valid = false
			continue
		if p.state != St.NORMAL:
			continue
		var pa := p.pos.x * d
		# aktif koşu
		if p.run_t > 0.0:
			var rt := p.run_target
			if has_carrier:
				# pas atılana dek ofsayt çizgisinde kal
				var ra := minf(rt.x * d, off - 0.2)
				rt = Vector2(ra * d, rt.y)
			p.target = rt
			p.use_target = true
			p.arrive_slow = false
			p.want_sprint = true
			targets.append(rt)
			continue
		var u := pow(p.slot_u, 0.9)
		var a := back_a + u * (front_a - back_a)
		if p.line == "D" and absf(p.slot_v) > 0.6 and ba > -10.0:
			a += lerpf(3.0, 13.0, t.width)       # bekler bindirme yapar
		elif p.line == "M" and ba > 5.0 and p.slot_u > 0.35:
			a += clampf((ba - 5.0) * 0.3, 0.0, 9.0)   # orta sahalar hücuma katılır
		var l := p.slot_v * wh + bl * 0.3
		if p.line == "A" and absf(p.slot_v) < 0.4:
			l = p.slot_v * wh * 0.8 + bl * 0.45
		l = clampf(l, -HW + 2.0, HW - 2.0)
		a = minf(a, HL - 6.0)
		var base := t.w(a, l)
		# destek noktası araması
		var best := base
		var bs := -1e9
		for off2 in SUP_OFFS:
			var cand := base + Vector2(off2.x * d, off2.y)
			if absf(cand.x) > HL - 2.0 or absf(cand.y) > HW - 1.5:
				continue
			var ca := cand.x * d
			var s := 0.0
			var dopp := sim.nearest_opp_dist(cand, t.index)
			s += minf(dopp, 7.0) * 0.5
			var dcb := cand.distance_to(refp)
			if dcb < 30.0 and _lane_clear(refp, cand, opp, 1.6):
				s += lane_w
			if p.line != "D":
				s -= maxf(0.0, 8.0 - dcb) * 0.6
				s -= maxf(0.0, dcb - 28.0) * 0.1
			else:
				s -= maxf(0.0, 6.0 - dcb) * 0.6
			s -= cand.distance_to(base) * 0.12
			var vw := 4.0 if p.line == "A" else (2.0 if p.line == "M" else 0.0)
			s += Pitch.value(cand, t.dir) * vw
			if ca > off - 0.3 and ca > ba:
				s -= 6.0
			for tg2 in targets:
				if tg2.distance_to(cand) < 6.0:
					s -= 1.5
			if p.sup_valid and cand.distance_to(p.sup_target) < 2.6:
				s += 0.9
			if s > bs:
				bs = s
				best = cand
		p.sup_target = best
		p.sup_valid = true
		p.target = best
		p.use_target = true
		p.arrive_slow = true
		p.want_sprint = p.pos.distance_to(best) > 9.0 or (t.transition_t > 0.0 and t.counter > 0.4 and p.line != "D" and p.pos.distance_to(best) > 4.0)
		targets.append(best)
		# arkaya koşu
		if can_run and p.line != "D" and pa > off - 7.0 and HL - off > 11.0:
			var co := ball.owner
			var cd := co.pos.distance_to(p.pos)
			if cd > 7.0 and cd < 42.0 and co.pos.x * d < pa + 6.0:
				var ch := 0.06 + 0.1 * t.directness
				if p.line == "A":
					ch *= 1.8
				if t.transition_t > 0.0:
					ch += 0.1 * t.counter
				if p.has_trait("zehirli"):
					ch *= 1.5
				if rng.randf() < ch:
					p.run_t = 2.8
					var rl := lerpf(p.pos.y * d, 0.0, 0.35) + rng.randf_range(-4.0, 4.0)
					p.run_target = t.w(minf(off + 15.0, HL - 5.0), clampf(rl, -HW + 4.0, HW - 4.0))


func _lane_clear(from: Vector2, to: Vector2, opp: SimTeam, r: float) -> bool:
	var ab := to - from
	var l2 := ab.length_squared()
	if l2 < 0.25:
		return true
	for q in opp.players:
		if not q.on_pitch:
			continue
		var tpar := clampf((q.pos - from).dot(ab) / l2, 0.0, 1.0)
		if (from + ab * tpar).distance_to(q.pos) < r:
			return false
	return true


## Pas yolunun güvenlik payı (sn): en hızlı rakibin yola ulaşma süresi - topun süresi.
func _lane_margin(from: Vector2, to: Vector2, v0: float, opp: SimTeam) -> float:
	var ab := to - from
	var ln := ab.length()
	if ln < 0.5:
		return 1.0
	var dirn := ab / ln
	var vavg := v0 * 0.8
	var mmin := 9.0
	for q in opp.players:
		if not q.on_pitch or q.state == St.DOWN or q.state == St.STUN:
			continue
		var sraw := (q.pos - from).dot(dirn)
		if sraw < 0.25:
			continue         # pas yönünün gerisindeki rakip yolu kesemez
		var s := minf(sraw, ln)
		var c := from + dirn * s
		var dq := c.distance_to(q.pos)
		if dq > 14.0:
			continue
		var tq := (dq - 0.95) / (sim.max_speed(q, true) * 0.88) + 0.2
		var m: float
		if s > ln - 2.2:
			# alıcının dibindeki rakip: alıcı topa önce dokunur; baskı ayrıca hesaplanır
			m = tq + 0.12 if dq > 1.0 else 0.1
		else:
			if dq < 1.05:
				return -1.0      # yol üzerinde duran rakip: pas kesilir
			m = tq - s / vavg
		if m < mmin:
			mmin = m
	return mmin


func _sig(x: float) -> float:
	return 1.0 / (1.0 + exp(-x))


# ====================================================================== top sahibinin kararı

func shot_xg(p: SimPlayer, t: SimTeam, b: Vector2) -> float:
	var gx := HL - b.x * t.dir
	if gx < 0.3:
		return 0.0
	var y := b.y
	var dgoal := sqrt(gx * gx + y * y)
	var den := gx * gx + y * y - Pitch.GOAL_HW * Pitch.GOAL_HW
	var theta := atan2(2.0 * Pitch.GOAL_HW * gx, den) if den > 0.0 else 1.5
	var xg := 0.9 * exp(-dgoal / 9.5) * (0.3 + 0.7 * clampf(theta / 0.6, 0.0, 1.0))
	var goal := t.w(HL, 0.0)
	var opp := sim.teams[1 - t.index]
	for q in opp.players:
		if not q.on_pitch or q.is_gk:
			continue
		if q.pos.distance_to(b) < 10.0 and sim._seg_dist(b, goal, q.pos) < 1.0 and (q.pos.x - b.x) * t.dir > 0.3:
			xg *= 0.6
	var od := sim.nearest_opp_dist(b, t.index)
	xg *= 1.0 - 0.3 * clampf((3.5 - od) / 3.0, 0.0, 1.0)
	xg *= 0.7 + 0.6 * p.finishing / 100.0
	return clampf(xg, 0.0, 0.9)


func _shot_target(p: SimPlayer, t: SimTeam, b: Vector2, dgoal: float) -> Vector3:
	var k := sim.teams[1 - t.index].keeper()
	var ky := k.pos.y if k != null else 0.0
	var margin := 0.75 + 0.9 * (1.0 - p.finishing / 100.0) + dgoal * 0.012
	var side := -1.0 if ky > 0.0 else 1.0
	if absf(ky) < 0.5:
		# kaleci ortada: uzak direk tercih edilir
		side = -signf(b.y) if absf(b.y) > 2.0 else (1.0 if rng.randf() < 0.5 else -1.0)
	if rng.randf() < 0.18:
		side = -side
	var y := side * maxf(0.3, Pitch.GOAL_HW - margin)
	var z := 0.3 + rng.randf() * (0.5 + dgoal * 0.035)
	return Vector3(t.dir * HL, y, minf(z, 1.9))


func _decide(p: SimPlayer) -> void:
	var t := sim.teams[p.team]
	var opp := sim.teams[1 - p.team]
	var diff := t.difficulty
	var b := ball.xy()
	var d := float(t.dir)
	var pa := b.x * d
	var goal := t.w(HL, 0.0)
	var dgoal := b.distance_to(goal)
	var od := 99.0
	for q in opp.players:
		if q.on_pitch:
			od = minf(od, minf(q.pos.distance_to(b), (q.pos + q.vel * 0.4).distance_to(b + p.vel * 0.4)))
	var pr := clampf((3.6 - od) / 2.6, 0.0, 1.0)
	var val0 := Pitch.value(b, t.dir)
	var prog := clampf((pa + HL) / (2.0 * HL), 0.0, 1.0)
	var loss := lerpf(float(A.loss_cost_own), float(A.loss_cost_opp), clampf(prog * 1.7 - 0.25, 0.0, 1.0)) * (1.4 - 0.8 * t.e_risk)
	var keep: float = float(A.keep_bonus)
	var noise: float = float(A.decide_noise[diff]) * (1.35 - 0.7 * p.vision / 100.0)
	if p.has_trait("gözcü"):
		noise *= 0.75
	var off := t.off_line_a
	var transition := t.transition_t > 0.0
	p.decide_t = float(A.decide_tick[diff]) * (1.25 - 0.5 * t.e_tempo) * rng.randf_range(0.8, 1.2)

	var best_u := -1e9
	var best := {}
	var dbg: bool = sim.opts.get("dbg_decide", false)
	var dl := {}

	# --- şut
	var xg_here := 0.0
	if dgoal < float(sim.bal["shot"].max_ai_range) and pa > 0.0:
		var xg := shot_xg(p, t, b)
		xg_here = xg
		var u := xg * float(A.shot_k)
		if dgoal > 18.0:
			u *= 0.35 + 0.9 * t.long_shots
			u *= clampf(1.0 - (dgoal - 21.0) / 14.0 * (1.2 - t.long_shots), 0.25, 1.0)
		u += rng.randf_range(-noise, noise) * 0.5
		if dbg:
			dl["shot"] = u
		if u > best_u and xg > 0.028:
			best_u = u
			best = {"k": "shot", "xg": xg}

	# --- paslar
	var sigma_p := deg_to_rad((1.6 + 8.5 * (1.0 - p.passing / 100.0)) * (1.0 + 0.7 * pr))
	for m in t.players:
		if m == p or not m.on_pitch or m.busy():
			continue
		var ma := m.pos.x * d
		var offside := ma > off + 0.15 and ma > pa
		var dm := m.pos.distance_to(b)
		if dm < 3.5:
			continue
		# yerden pas
		if dm < 38.0 and not offside:
			var tp := m.pos + m.vel * 0.5
			var v0 := clampf(ball.ground_speed_for(dm, 6.5), 7.0, 24.0)
			var mg := _lane_margin(b, tp, v0, opp)
			var ps := _sig((mg - 0.05) / 0.18)
			var rod := sim.nearest_opp_dist(tp, t.index)
			ps *= 0.97 - 0.22 * clampf((2.5 - rod) / 2.5, 0.0, 1.0)
			var lat_err := dm * sigma_p
			ps *= exp(-(lat_err / 3.0) * (lat_err / 3.0))
			var vr := Pitch.value(tp, t.dir)
			var u2 := ps * (vr - val0 + keep) - (1.0 - ps) * loss
			if ma > pa + 2.0:
				u2 += 0.04 * (t.directness - 0.3) + (0.03 * t.counter if transition else 0.0)
			elif ma < pa - 3.0:
				u2 -= 0.015 + 0.03 * t.directness
				if m.is_gk:
					u2 -= 0.04
					if dm > 28.0 or pr < 0.3:
						u2 -= 0.2
			if m == p.last_pass_from and dm < 14.0:
				u2 -= 0.02      # hemen geri verme eğilimini azalt
			if m.run_t > 0.0 and ma > pa:
				u2 += 0.03      # verkaç / koşuyu gör
			u2 += rng.randf_range(-noise, noise)
			if dbg and u2 > float(dl.get("pass", -9.0)):
				dl["pass"] = u2
				dl["pass_ps"] = ps
			if u2 > best_u:
				best_u = u2
				best = {"k": "pass", "to": m, "kind": "ground"}
		# ara pası
		if not offside and not m.is_gk and ma > pa - 4.0 and dm < 36.0 and ma > -5.0:
			var fwd := Vector2(d, 0)
			var rd := fwd
			if m.run_t > 0.0 and m.run_target.distance_to(m.pos) > 2.0:
				rd = (m.run_target - m.pos).normalized()
			else:
				rd = (fwd * 2.0 + (goal - m.pos).normalized()).normalized()
			var lead := clampf(5.0 + dm * 0.22, 6.0, 15.0)
			var tp2 := m.pos + rd * lead
			var maxa := HL - (5.0 if absf(tp2.y) < Pitch.BOX_HW else 3.0)
			if tp2.x * d > maxa:
				tp2.x = maxa * d
			if absf(tp2.y) < HW - 2.5 and tp2.x * d > ma + 2.0:
				var spm := sim.max_speed(m, true) * 0.92
				var tr := m.pos.distance_to(tp2) / spm + (0.05 if m.run_t > 0.0 else 0.22)
				var tq_min := 9.0
				for q in opp.players:
					if not q.on_pitch:
						continue
					var tq := q.pos.distance_to(tp2) / (sim.max_speed(q, true) * 0.95) + (0.36 if not q.is_gk else 0.45)
					if tq < tq_min:
						tq_min = tq
				var prace := _sig((tq_min - tr) / 0.3)
				var dthr := b.distance_to(tp2)
				var mg2 := _lane_margin(b, tp2, clampf(ball.ground_speed_for(dthr, 3.2), 7.0, 24.0), opp)
				var ps2 := prace * _sig((mg2 + 0.05) / 0.2)
				var lat2 := dthr * sigma_p
				ps2 *= exp(-(lat2 / 4.0) * (lat2 / 4.0))
				var vr2 := Pitch.value(tp2, t.dir) + (0.2 if tp2.x * d > off + 2.0 else 0.0)
				var u3 := ps2 * (vr2 - val0 + keep) - (1.0 - ps2) * loss * 0.8
				u3 += 0.03 * (t.directness - 0.4) + (0.04 * t.counter if transition else 0.0)
				if p.has_trait("oyun kurucu"):
					u3 += 0.02
				u3 += rng.randf_range(-noise, noise)
				if dbg and u3 > float(dl.get("thr", -9.0)):
					dl["thr"] = u3
				if u3 > best_u:
					best_u = u3
					best = {"k": "pass", "to": m, "kind": "through"}
		# havadan pas / oyun değiştirme
		if dm > 25.0 and dm < 58.0 and not offside and not m.is_gk and pr < 0.75:
			var tl := 0.55 + 0.038 * dm
			var tp3 := m.pos + m.vel * minf(tl, 1.2) * 0.8
			var rod3 := sim.nearest_opp_dist(tp3, t.index)
			var skill := (p.passing + p.vision) * 0.5
			var ps3 := clampf(0.2 + 0.075 * (rod3 - 2.0), 0.08, 0.7) * (0.45 + 0.5 * skill / 100.0)
			var vr3 := Pitch.value(tp3, t.dir)
			var u4 := ps3 * (vr3 - val0 + keep) - (1.0 - ps3) * loss * 0.8 - 0.045 + 0.06 * t.directness
			if ma > pa + 5.0:
				u4 += 0.07 * (t.directness - 0.5)
			u4 += rng.randf_range(-noise, noise)
			if u4 > best_u:
				best_u = u4
				best = {"k": "pass", "to": m, "kind": "lob"}
		# orta
		if absf(b.y) > 11.0 and pa > HL - 32.0 and ma > HL - 19.0 and absf(m.pos.y) < 15.0 and not m.is_gk:
			var rodc := sim.nearest_opp_dist(m.pos + m.vel * 0.6, t.index)
			var pw := clampf(0.22 + 0.1 * rodc + 0.004 * (m.heading - 60.0), 0.08, 0.72) * (0.5 + 0.5 * p.crossing / 100.0)
			var u5 := pw * 0.17 * float(A.shot_k) * (0.55 + 0.9 * t.cross_bias) - (1.0 - pw) * loss * 0.5
			u5 += rng.randf_range(-noise, noise)
			if dbg and u5 > float(dl.get("cross", -9.0)):
				dl["cross"] = u5
			if u5 > best_u:
				best_u = u5
				best = {"k": "pass", "to": m, "kind": "cross"}

	# --- top sürme
	# topu uzun süre taşımanın artan bedeli (tempo yükseldikçe daha erken)
	var tired_of_ball := maxf(0.0, p.own_t - lerpf(4.0, 1.5, t.e_tempo)) * 0.02
	var base_dir := ((goal - b).normalized() + Vector2(d, 0)).normalized()
	if absf(b.y) > HW - 6.0 and pa > HL - 22.0:
		base_dir = (goal - b).normalized()
	var skill_d := p.control * 0.6 + p.agility * 0.4
	# en yakın rakibe karşı hız üstünlüğü: yanından geçip koşma seçeneklerini güçlendirir
	var pace_adv := 0.0
	var qn_d := 99.0
	for q in opp.players:
		if q.on_pitch and not q.is_gk:
			var dq0 := q.pos.distance_to(b)
			if dq0 < qn_d:
				qn_d = dq0
				pace_adv = (p.pace - q.pace) * 0.018
	for ang in DRIB_ANGLES:
		var dir := base_dir.rotated(ang)
		var pt := b + dir * 5.5
		if absf(pt.x) > HL - 1.2 or absf(pt.y) > HW - 1.2:
			continue
		var pt2 := b + dir * 9.0
		var edge_pen := 0.0
		if absf(pt2.x) > HL - 1.0 or absf(pt2.y) > HW - 1.0:
			edge_pen = 0.05
		var dmin := 99.0
		for q in opp.players:
			if not q.on_pitch:
				continue
			var ds := sim._seg_dist(b, pt, q.pos + q.vel * 0.45)
			# önündeki rakip daha tehlikelidir
			if (q.pos - b).dot(dir) < 0.0:
				ds += 1.2
			if ds < dmin:
				dmin = ds
		var pk := _sig((dmin - 1.25 + 0.016 * (skill_d - 60.0) + (pace_adv if absf(ang) > 0.3 and absf(ang) < 2.0 else 0.0)) / 0.8)
		var dv := Pitch.value(pt, t.dir) - val0
		var u6 := pk * (dv + keep * 0.35 + float(A.dribble_bonus) * (0.4 + 1.2 * t.dribble)) - (1.0 - pk) * loss - edge_pen
		if dgoal < 36.0 and pa > 0.0:
			# kaleye yaklaşmanın getireceği şut değeri: boşsa şutu erken harcama, yaklaş
			u6 += pk * float(A.shot_k) * maxf(0.0, shot_xg(p, t, pt) - xg_here) * 0.9
		if p.dribble_dir != Vector2.ZERO and p.dribble_dir.dot(dir) > 0.85:
			u6 += 0.02
		u6 -= tired_of_ball
		u6 += rng.randf_range(-noise, noise) * 0.4
		if dbg and u6 > float(dl.get("drib", -9.0)):
			dl["drib"] = u6
		if u6 > best_u:
			best_u = u6
			best = {"k": "dribble", "dir": dir, "space": dmin}

	# --- bekle / topu sakla
	var uh := float(A.hold_value) * (1.6 - 1.2 * t.e_tempo) * (1.0 - pr) - pr * 0.12 - tired_of_ball
	if transition:
		uh -= 0.03
	if p.last_dec == "hold":
		uh += 0.01
	if uh > best_u:
		best_u = uh
		best = {"k": "hold"}

	# --- uzaklaştır
	if pa < -HL + 30.0 and pr > 0.55:
		var uc := 0.06 + 0.1 * pr - 0.06 * t.e_risk
		if uc > best_u:
			best_u = uc
			best = {"k": "clear"}
	# kaleci ayağında topla oyalanmaz: pas yoksa uzun oynar
	if p.is_gk and best.get("k", "hold") != "pass" and (p.own_t > 1.2 or pr > 0.25):
		best = {"k": "clear"}

	dbg_last = best
	if dbg and pa > float(sim.opts.get("dbg_min_a", 15.0)):
		var parts := ""
		for kk in dl.keys():
			parts += " %s=%.3f" % [kk, dl[kk]]
		print("%6.1f   DEC T%d %s%d a=%.0f y=%.0f dg=%.0f pr=%.2f own=%.1f -> %s %s | hold=%.3f%s" % [sim.real_t, p.team, p.role, p.idx, pa, b.y, dgoal, pr, p.own_t,
			best.get("k", "hold"), str(best.get("kind", "")), uh, parts])
	p.last_dec = best.get("k", "hold")
	match best.get("k", "hold"):
		"shot":
			var pw2 := clampf(0.42 + dgoal / 65.0, 0.45, 0.9)
			var cmd := {"c": "shot", "power": pw2, "pt": _shot_target(p, t, b, dgoal)}
			var k := opp.keeper()
			if k != null and dgoal > 13.0 and dgoal < 30.0 and k.pos.distance_to(goal) > 7.5 and p.finishing > 62.0 and rng.randf() < 0.5:
				cmd["mod"] = "chip"
				cmd["pt"] = Vector3(goal.x, clampf(-k.pos.y, -2.0, 2.0), 1.2)
			sim.request_kick(p, cmd)
		"pass":
			var to: SimPlayer = best["to"]
			sim.request_kick(p, {"c": "pass", "kind": best["kind"], "to": to})
			# verkaç: pas sonrası ileri koşu
			if best["kind"] == "ground" and p.line != "D" and not p.is_gk and rng.randf() < 0.12 + 0.35 * t.directness:
				p.run_t = 2.4
				p.run_target = Pitch.clamp_in(p.pos + Vector2(d * 14.0, rng.randf_range(-4.0, 4.0)), 4.0)
		"dribble":
			p.use_target = false
			p.dribble_dir = best["dir"]
			p.want_dir = best["dir"]
			p.want_sprint = float(best["space"]) > 3.5 and p.stamina > 0.2 and (pa > -15.0 or transition or pr > 0.4)
			# üstüne gelen savunmacıya tam hızla dalma: temasa az kaldıysa topu yakın tut
			var bd: Vector2 = best["dir"]
			for q in opp.players:
				if not q.on_pitch or q.is_gk:
					continue
				var rq := q.pos - b
				var dq1 := rq.length()
				if dq1 > 0.1 and dq1 < 12.0 and rq.dot(bd) > dq1 * 0.75:
					var closing := (p.vel - q.vel).dot(rq / dq1)
					if closing > 1.0 and (dq1 - 1.5) / closing < 0.75:
						p.want_sprint = false
			# çalım denemesi
			if float(best["space"]) < 2.6 and od < 2.5 and p.agility > 55.0 and rng.randf() < 0.15 + 0.4 * t.dribble:
				sim.cmd_skill(p, best["dir"])
		"hold":
			p.use_target = false
			p.dribble_dir = Vector2.ZERO
			p.want_dir = Vector2.ZERO
			p.want_sprint = false
		"clear":
			sim.request_kick(p, {"c": "clear"})


# ====================================================================== kaleci

func _keeper_tick(k: SimPlayer, t: SimTeam, dt: float) -> void:
	if k == sim.user_player and sim.phase == MatchSim.Ph.DEAD:
		return
	if sim.phase != MatchSim.Ph.PLAY:
		return
	if ball.held and ball.owner == k:
		k.hold_t -= dt
		if k.hold_t <= 0.0 and k.state == St.HOLD:
			_keeper_distribute(k, t)
		return
	if k.state != St.NORMAL:
		return
	var goal := t.w(-HL, 0.0)
	var b := ball.xy()
	var d := float(t.dir)
	var opp := sim.teams[1 - t.index]
	if ball.owner == k:
		return   # ayağında top: saha oyuncusu gibi karar verir (_decide)
	k.use_target = true
	k.arrive_slow = true
	k.want_sprint = false
	# şut havada: dalış MatchSim tarafından yönetilir
	if ball.is_shot and not sim.shot.is_empty() and not sim.shot["resolved"] and sim.shot["team"] != t.index:
		var yk: float = sim.shot.get("y_k", k.pos.y)
		k.target = Vector2(k.pos.x, lerpf(k.pos.y, yk, 0.35))
		return
	var dball := b.distance_to(goal)
	var o := ball.owner
	if o != null or ball.is_shot:
		k.intent = 0
	# ayağında top varsa saha oyuncusu gibi karar verir (update içinde _decide)
	if o == k:
		return
	# serbest top: önce biz yetişiyorsak çık (değerlendirme 0.1 sn'de bir)
	if o == null and not ball.is_shot and dball < 48.0:
		var maxz := 2.6
		k.react_t -= dt
		if k.react_t > 0.0:
			if k.intent == 1:
				sim.calc_intercept(k, maxz)
				k.target = sim.icpt_pt
				k.arrive_slow = false
				k.want_sprint = true
				return
		else:
			k.react_t = 0.1
			k.intent = 0
		var tk := sim.calc_intercept(k, maxz) if k.intent == 0 and k.react_t == 0.1 else 99.0
		var ip := sim.icpt_pt
		var in_box := Pitch.in_own_box(ip, t.dir)
		var near := ip.distance_to(goal) < 24.0
		if (in_box or near) and tk < 2.5:
			var best_o := 9.0
			for q in opp.players:
				if q.on_pitch:
					best_o = minf(best_o, sim.calc_intercept(q, 2.3))
			var mate_first := false
			if ball.intended == null or ball.intended.team != t.index:
				for m in t.players:
					if m != k and m.on_pitch and sim.calc_intercept(m, 2.3) < tk - 0.2 and best_o > tk:
						mate_first = true
						break
			var margin := 0.1 if in_box else 0.45
			var claim := in_box and ip.distance_to(goal) < float(sim.kp.claim_radius)
			if not mate_first and (tk < best_o - margin or (claim and tk < best_o + 0.1)):
				sim.calc_intercept(k, maxz)
				k.target = sim.icpt_pt
				k.arrive_slow = false
				k.want_sprint = true
				k.intent = 1
				if not in_box and k.kick_buf.is_empty() and tk < 0.6:
					k.kick_buf = {"c": "clear"}
					k.kick_buf_t = tk + 0.4
				return
	# karşı karşıya: açıyı kapat
	var out := clampf(dball * float(sim.kp.out_factor), float(sim.kp.out_min), float(sim.kp.out_max))
	if o != null and o.team != t.index:
		var oa := o.pos.x * d
		if dball < 24.0 and sim.nearest_goal_side_defenders(o) == 0:
			out = clampf(dball * 0.42, 1.5, 9.5)
			var bd := b.distance_to(o.pos)
			# top oyuncudan açıldıysa ayağına kapan
			if bd > 1.5 and k.pos.distance_to(b) < o.pos.distance_to(b) + 0.6 and Pitch.in_own_box(b, t.dir):
				k.target = b
				k.arrive_slow = false
				k.want_sprint = true
				return
		elif oa > 5.0 and t.e_line > 0.55:
			out = lerpf(out, 9.0, (t.e_line - 0.55) * 1.5)
	elif dball > 55.0:
		out = lerpf(5.5, 11.0, t.e_line)
	var dirv := (b - goal).normalized()
	var pt := goal + dirv * out
	# konum hatası: pozisyon alma becerisi
	pt.x = clampf(pt.x * d, -HL + 0.7, -HL + 16.0) * d
	pt.y = clampf(pt.y, -Pitch.GOAL_HW - 1.0, Pitch.GOAL_HW + 1.0) if out < 6.0 else pt.y
	k.target = pt
	k.want_sprint = k.pos.distance_to(pt) > 4.0


func _keeper_distribute(k: SimPlayer, t: SimTeam) -> void:
	var opp := sim.teams[1 - t.index]
	var b := k.pos
	var best: SimPlayer = null
	var bs := -1e9
	var d := float(t.dir)
	for m in t.players:
		if m == k or not m.on_pitch:
			continue
		var dm := m.pos.distance_to(b)
		if dm < 8.0 or dm > 34.0:
			continue
		var od := sim.nearest_opp_dist(m.pos, t.index)
		if od < 6.0:
			continue
		if not _lane_clear(b, m.pos, opp, 2.5):
			continue
		var s := od * 0.3 + (m.pos.x - b.x) * d * 0.05 + rng.randf() * 2.0
		if s > bs:
			bs = s
			best = m
	k.state = St.NORMAL
	k.facing = Vector2(d, 0)
	var short_pref := 0.85 - 0.6 * t.directness
	if best != null and rng.randf() < short_pref:
		sim.request_kick(k, {"c": "pass", "kind": "ground", "to": best, "throw": true})
		return
	# uzun vuruş: en iyi kafa oyuncusu forvet/orta saha
	var tgt: SimPlayer = null
	var ts := -1e9
	for m in t.players:
		if m == k or not m.on_pitch or m.line == "D":
			continue
		var s2 := m.heading * 0.03 + m.pos.x * d * 0.04 + sim.nearest_opp_dist(m.pos, t.index) * 0.2 + rng.randf()
		if s2 > ts:
			ts = s2
			tgt = m
	if tgt != null:
		sim.request_kick(k, {"c": "pass", "kind": "lob", "to": tgt})
	else:
		sim.request_kick(k, {"c": "clear"})


# ====================================================================== duran toplar

func _shape_for_restart(t: SimTeam, attacking: bool, pos: Vector2) -> void:
	var d := float(t.dir)
	var ba := pos.x * d
	var bl := pos.y * d
	for p in t.players:
		if not p.on_pitch:
			continue
		p.use_target = true
		p.arrive_slow = true
		p.want_sprint = true
		p.run_t = 0.0
		p.sup_valid = false
		if p.is_gk:
			p.target = t.w(-HL + 2.5, 0.0)
			continue
		var a: float
		var l: float
		if attacking:
			var back_a := clampf(ba - 26.0, -HL + 14.0, 8.0)
			var front_a := minf(maxf(ba + 28.0, back_a + 26.0), HL - 8.0)
			a = back_a + pow(p.slot_u, 0.9) * (front_a - back_a)
			l = p.slot_v * lerpf(20.0, 30.0, t.width) + bl * 0.3
		else:
			var la := clampf(minf(lerpf(-36.0, -12.0, t.line), ba - 13.0), -HL + 14.0, 0.0)
			a = la + p.slot_u * 32.0
			l = p.slot_v * lerpf(15.0, 22.0, t.width) + bl * 0.5
		p.target = t.w(clampf(a, -HL + 3.0, HL - 3.0), clampf(l, -HW + 2.0, HW - 2.0))


func _keep_away(t: SimTeam, pos: Vector2, r: float) -> void:
	for p in t.players:
		if not p.on_pitch:
			continue
		var dv := p.target - pos
		var dl := dv.length()
		if dl < r:
			if dl < 0.1:
				dv = Vector2(-t.dir, 0)
			else:
				dv /= dl
			# kendi kalesine doğru it
			var n := (dv + Vector2(-t.dir * 0.8, 0)).normalized()
			p.target = Pitch.clamp_in(pos + n * (r + 0.3), 0.5)


## Penaltı yerleşimi: vurucu ve kaleci dışındaki herkes ceza sahası ve yayın dışında.
## Hücumcular ile savunmacılar ceza sahası çizgisi boyunca, iki yana ve yayın arkasına
## karışık ve aralıklı dizilir (ikinci top için). Hücum eden takım iki savunmacısını
## geride, savunan takım bir-iki forvetini orta sahada (kontra için) bırakır.
## Eski sürümde 18 oyuncu tek dikey çizgide yığılıyordu.
func _penalty_layout(att: SimTeam, def: SimTeam, taker: SimPlayer) -> void:
	var d := float(att.dir)
	# (kale çizgisinden uzaklık, enine, 0 = savunma / 1 = hücum) — öncelik sırasıyla.
	# Yay: noktadan 9,15 m. Ceza sahası çizgisi boyunca iki takım dönüşümlü durur.
	var slots := [
		Vector3(17.4, 7.8, 0), Vector3(17.4, -7.8, 1), Vector3(19.9, 4.6, 1), Vector3(19.9, -4.6, 0),
		Vector3(17.4, 10.3, 1), Vector3(17.4, -10.3, 0), Vector3(21.9, 1.5, 0), Vector3(21.9, -1.5, 1),
		Vector3(17.4, 12.8, 0), Vector3(17.4, -12.8, 1), Vector3(22.6, 4.4, 0), Vector3(22.6, -4.4, 1),
		Vector3(17.4, 15.3, 1), Vector3(17.4, -15.3, 0), Vector3(20.3, 9.0, 1), Vector3(20.3, -9.0, 0),
		Vector3(20.3, 13.6, 0), Vector3(20.3, -13.6, 1), Vector3(24.8, 0.0, 0), Vector3(24.8, 7.0, 1),
	]
	var gk := def.keeper()
	if gk != null:
		gk.target = Vector2((HL - 0.3) * d, 0.0)
	var ak := att.keeper()
	if ak != null:
		ak.target = att.w(-HL + 6.0, 0.0)
	var atts: Array = []
	for p in att.players:
		if p.on_pitch and not p.is_gk and p != taker:
			atts.append(p)
	var defs: Array = []
	for p in def.players:
		if p.on_pitch and not p.is_gk:
			defs.append(p)
	# geride kalanlar: hücum eden takımın en derin iki oyuncusu, savunanın en ileri forveti
	atts.sort_custom(func(x, y): return x.slot_u < y.slot_u)
	var back_n := mini(2, maxi(0, atts.size() - 4))
	for i in back_n:
		var p: SimPlayer = atts[i]
		p.target = att.w(-6.0 - i * 3.0, (-1.0 if i == 0 else 1.0) * 9.0)
	atts = atts.slice(back_n)
	defs.sort_custom(func(x, y): return x.slot_u > y.slot_u)
	var fwd_n := mini(1 if defs.size() < 9 else 2, maxi(0, defs.size() - 5))
	for i in fwd_n:
		var p: SimPlayer = defs[i]
		p.target = def.w(-2.0, (1.0 if i == 0 else -1.0) * 7.0)
	defs = defs.slice(fwd_n)
	# ikinci topa en uygunlar öne: hücumda bitiricilik, savunmada savunma + kafa
	atts.sort_custom(func(x, y): return x.finishing + x.heading * 0.5 > y.finishing + y.heading * 0.5)
	defs.sort_custom(func(x, y): return x.defending + x.heading * 0.5 > y.defending + y.heading * 0.5)
	var used := {}
	var ia := 0
	var idf := 0
	for pass_i in 2:
		# önce her takım kendi etiketli yuvalarını, sonra kalan boş yuvaları kullanır
		for si in slots.size():
			if used.has(si):
				continue
			var sv: Vector3 = slots[si]
			var tgt := Vector2((HL - sv.x) * d, sv.y)
			var want_def := sv.z < 0.5
			if pass_i == 1:
				want_def = idf < defs.size()
			if want_def and idf < defs.size():
				(defs[idf] as SimPlayer).target = tgt
				idf += 1
				used[si] = true
			elif not want_def and ia < atts.size():
				(atts[ia] as SimPlayer).target = tgt
				ia += 1
				used[si] = true
	# yuva kalmadıysa (olmamalı) orta saha tarafına aralıklı
	var extra := 0
	while ia < atts.size():
		(atts[ia] as SimPlayer).target = Vector2((HL - 28.0) * d, -10.0 + extra * 4.0)
		ia += 1
		extra += 1
	while idf < defs.size():
		(defs[idf] as SimPlayer).target = Vector2((HL - 28.0) * d, -8.0 + extra * 4.0)
		idf += 1
		extra += 1


func setpiece_positions(rs: Dictionary) -> void:
	var type: String = rs["type"]
	var pos: Vector2 = rs["pos"]
	var att := sim.teams[int(rs["team"])]
	var def := sim.teams[1 - int(rs["team"])]
	var d := float(att.dir)
	_shape_for_restart(att, true, pos)
	_shape_for_restart(def, false, pos)
	var taker: SimPlayer = null
	match type:
		"kickoff":
			for t in sim.teams:
				for p in t.players:
					if p.on_pitch and not p.is_gk:
						var a := -4.0 - (1.0 - p.slot_u) * 30.0
						p.target = t.w(a, p.slot_v * 24.0)
			var fw: Array = []
			for p in att.players:
				if p.on_pitch and not p.is_gk:
					fw.append(p)
			fw.sort_custom(func(x, y): return x.slot_u > y.slot_u)
			taker = fw[0]
			taker.target = att.w(-0.5, 0.0)
			if fw.size() > 1:
				fw[1].target = att.w(-1.0, 4.5)
			_keep_away(def, pos, Pitch.CENTER_R + 0.5)
		"goal_kick":
			taker = att.keeper()
			if taker == null:
				taker = att.players[1]
			taker.target = pos - Vector2(d * 0.6, 0)
			for p in att.players:
				if p.on_pitch and p.line == "D" and absf(p.slot_v) < 0.6:
					p.target = att.w(-HL + 15.0, signf(p.slot_v) * 17.0)
			for p in def.players:
				if p.on_pitch and Pitch.in_opp_box(p.target, def.dir):
					p.target.x = (HL - 18.5) * def.dir
		"throw_in":
			var bd := 1e9
			for p in att.players:
				if not p.on_pitch or p.is_gk:
					continue
				var dd := p.target.distance_to(pos) + (0.0 if (p.line == "D" or absf(p.slot_v) > 0.6) else 12.0)
				if dd < bd:
					bd = dd
					taker = p
			taker.target = pos + Vector2(0, signf(pos.y) * 0.6)
			# iki kısa seçenek
			var opts: Array = []
			for p in att.players:
				if p.on_pitch and not p.is_gk and p != taker:
					opts.append(p)
			opts.sort_custom(func(x, y): return x.target.distance_to(pos) < y.target.distance_to(pos))
			var inward := -signf(pos.y)
			if opts.size() > 0:
				opts[0].target = Pitch.clamp_in(pos + Vector2(d * 7.0, inward * 6.0), 2.0)
			if opts.size() > 1:
				opts[1].target = Pitch.clamp_in(pos + Vector2(-d * 6.0, inward * 8.0), 2.0)
			_keep_away(def, pos, 3.0)
		"corner":
			var bc := -1.0
			for p in att.players:
				if p.on_pitch and not p.is_gk and not (p.line == "D" and absf(p.slot_v) < 0.6):
					if p.crossing > bc:
						bc = p.crossing
						taker = p
			taker.target = pos + Vector2(signf(pos.x) * 0.5, signf(pos.y) * 0.5)
			var side := signf(pos.y)
			var spots := [Vector2(HL - 5.0, 3.0), Vector2(HL - 8.5, -0.5), Vector2(HL - 6.0, -5.0), Vector2(HL - 11.5, 2.5), Vector2(HL - 13.0, -4.0)]
			var hs: Array = []
			for p in att.players:
				if p.on_pitch and not p.is_gk and p != taker:
					hs.append(p)
			hs.sort_custom(func(x, y): return x.heading + x.strength * 0.3 > y.heading + y.strength * 0.3)
			var used := 0
			var box_att: Array = []
			for p in hs:
				if used < spots.size():
					var sp: Vector2 = spots[used]
					p.target = Vector2(sp.x * d, sp.y * side)
					box_att.append(p)
				elif used == spots.size():
					p.target = Vector2((HL - 20.0) * d, side * 4.0)
				elif used == spots.size() + 1:
					p.target = Vector2((HL - 9.0) * d, side * (HW - 12.0))
				else:
					p.target = att.w(-6.0 + (used - 7) * 6.0, (used - 8) * 14.0)
				used += 1
			# savunma: adam adama + direkler
			var ds: Array = []
			for p in def.players:
				if p.on_pitch and not p.is_gk:
					ds.append(p)
			ds.sort_custom(func(x, y): return x.heading + x.defending > y.heading + y.defending)
			var gl := Vector2(HL * d, 0)
			var di := 0
			for a2 in box_att:
				if di < ds.size():
					ds[di].target = a2.target + (gl - a2.target).normalized() * 1.2
					di += 1
			if di < ds.size():
				ds[di].target = Vector2((HL - 0.8) * d, side * 3.4)
				di += 1
			if di < ds.size():
				ds[di].target = Vector2((HL - 5.0) * d, side * 5.5)
				di += 1
			if di < ds.size():
				ds[di].target = Vector2((HL - 17.0) * d, side * 3.0)
				di += 1
			while di < ds.size():
				ds[di].target = def.w(-HL + 34.0 + (di - 8) * 10.0, (di - 9) * 10.0)
				di += 1
			var gk := def.keeper()
			if gk != null:
				gk.target = Vector2((HL - 1.0) * d, -side * 0.8)
			_keep_away(def, pos, Pitch.CENTER_R)
		"free_kick":
			var goal := att.w(HL, 0.0)
			var dg := pos.distance_to(goal)
			var shooting := dg < 30.0 and absf(pos.y) < 22.0
			var bsc := -1e9
			for p in att.players:
				if not p.on_pitch or p.is_gk:
					continue
				var sc: float
				if shooting or pos.x * d > 15.0:
					sc = p.shot_power * 0.3 + p.finishing * 0.3 + p.crossing * 0.4
				else:
					sc = -p.target.distance_to(pos) + (p.passing * 0.05)
				if sc > bsc:
					bsc = sc
					taker = p
			if pos.x * d < -HL + 22.0 and att.keeper() != null and Pitch.in_own_box(pos, att.dir):
				taker = att.keeper()
			taker.target = pos - (goal - pos).normalized() * 0.7
			rs["shooting"] = shooting
			if pos.x * d > HL - 40.0:
				# hücum serbest vuruşu: ceza sahasına oyuncu yığ
				var spots2 := [Vector2(HL - 9.0, 4.0), Vector2(HL - 10.0, -3.0), Vector2(HL - 13.0, 0.5), Vector2(HL - 12.0, -7.0)]
				var hs2: Array = []
				for p in att.players:
					if p.on_pitch and not p.is_gk and p != taker:
						hs2.append(p)
				hs2.sort_custom(func(x, y): return x.heading > y.heading)
				var s3 := -signf(pos.y) if absf(pos.y) > 1.0 else 1.0
				for i in mini(spots2.size(), hs2.size()):
					var sp2: Vector2 = spots2[i]
					hs2[i].target = Vector2(minf(sp2.x, att.off_line_a + 40.0) * d, sp2.y * s3)
				# savunma hattı ceza sahası çizgisine
				for p in def.players:
					if p.on_pitch and p.line == "D":
						p.target = Vector2((HL - 15.0) * d, p.slot_v * 14.0 * def.dir)
			_keep_away(def, pos, float(sim.bal["rules"].wall_distance) + 0.3)
			if shooting:
				var wn := 4 if dg < 24.0 else 3
				var ws: Array = []
				for p in def.players:
					if p.on_pitch and not p.is_gk and p.line != "D":
						ws.append(p)
				ws.sort_custom(func(x, y): return x.heading + x.strength > y.heading + y.strength)
				var wd := (goal - pos).normalized()
				var wperp := Vector2(-wd.y, wd.x)
				var wc := pos + wd * 9.15
				for i in mini(wn, ws.size()):
					ws[i].target = wc + wperp * ((i - (wn - 1) * 0.5) * 0.75)
				var gk2 := def.keeper()
				if gk2 != null:
					gk2.target = Vector2((HL - 1.0) * d, clampf(-signf(pos.y) * 1.2, -1.5, 1.5) if absf(pos.y) > 3.0 else 1.0)
		"penalty":
			var bf := -1.0
			for p in att.players:
				if p.on_pitch and not p.is_gk and p.finishing > bf:
					bf = p.finishing
					taker = p
			_penalty_layout(att, def, taker)
			taker.target = pos - Vector2(d * 1.2, 0)
	if taker == null:
		for p in att.players:
			if p.on_pitch and not p.is_gk:
				taker = p
				break
	rs["taker"] = taker
	taker.arrive_slow = true


func take_restart(rs: Dictionary) -> void:
	var type: String = rs["type"]
	var p: SimPlayer = rs["taker"]
	var t := sim.teams[p.team]
	var opp := sim.teams[1 - p.team]
	var pos: Vector2 = rs["pos"]
	var d := float(t.dir)
	var goal := t.w(HL, 0.0)
	match type:
		"kickoff":
			var m := _nearest_mate(p, t, p.pos - Vector2(d * 8.0, 0), 20.0)
			if m == null:
				m = _nearest_mate(p, t, p.pos, 40.0)
			sim._exec_cmd(p, {"c": "pass", "kind": "ground", "to": m}, false)
		"throw_in":
			var best: SimPlayer = null
			var bs := -1e9
			for m in t.players:
				if m == p or not m.on_pitch or m.is_gk:
					continue
				var dm := m.pos.distance_to(pos)
				if dm < 3.0 or dm > 24.0:
					continue
				var s := sim.nearest_opp_dist(m.pos, t.index) * 0.6 + (m.pos.x - pos.x) * d * 0.08 - dm * 0.08 + rng.randf() * 1.5
				if s > bs:
					bs = s
					best = m
			if best == null:
				best = _nearest_mate(p, t, pos, 40.0)
			var kind := "ground" if best.pos.distance_to(pos) < 10.0 else "lob"
			sim._exec_cmd(p, {"c": "pass", "kind": kind, "to": best, "throw": true}, false)
		"goal_kick":
			p.state = St.NORMAL
			_keeper_distribute(p, t)
			if sim.phase == MatchSim.Ph.DEAD:
				sim._exec_cmd(p, {"c": "clear"}, false)
		"corner":
			var tgt: SimPlayer = null
			var ts := -1e9
			for m in t.players:
				if m == p or not m.on_pitch or not Pitch.in_opp_box(m.pos, t.dir):
					continue
				var s2 := m.heading * 0.04 + sim.nearest_opp_dist(m.pos, t.index) * 0.8 + rng.randf() * 2.5
				if s2 > ts:
					ts = s2
					tgt = m
			if tgt != null and rng.randf() < 0.85:
				sim._exec_cmd(p, {"c": "pass", "kind": "cross", "to": tgt}, false)
			else:
				var m2 := _nearest_mate(p, t, pos, 22.0)
				if m2 != null:
					sim._exec_cmd(p, {"c": "pass", "kind": "ground", "to": m2}, false)
				else:
					sim._exec_cmd(p, {"c": "pass", "kind": "cross", "pt": t.w(HL - 9.0, 0.0)}, false)
		"free_kick":
			var dg := pos.distance_to(goal)
			if rs.get("shooting", false) and dg < 29.0:
				var side := -signf(pos.y) if absf(pos.y) > 2.0 else (1.0 if rng.randf() < 0.5 else -1.0)
				if rng.randf() < 0.4:
					side = -side
				var tgtp := Vector3(goal.x, side * (Pitch.GOAL_HW - 0.8), 1.7 + rng.randf() * 0.4)
				var spin := -side * d * 5.0
				sim._exec_cmd(p, {"c": "shot", "power": clampf(0.62 + dg / 90.0, 0.6, 0.95), "pt": tgtp, "spin": spin, "compensate": true}, false)
			elif pos.x * d > HL - 42.0:
				var tgt2: SimPlayer = null
				var ts2 := -1e9
				for m in t.players:
					if m == p or not m.on_pitch or m.pos.x * d < HL - 20.0:
						continue
					var s3 := m.heading * 0.04 + sim.nearest_opp_dist(m.pos, t.index) * 0.8 + rng.randf() * 2.5
					if s3 > ts2:
						ts2 = s3
						tgt2 = m
				if tgt2 != null:
					sim._exec_cmd(p, {"c": "pass", "kind": "cross", "to": tgt2}, false)
				else:
					sim._exec_cmd(p, {"c": "pass", "kind": "cross", "pt": t.w(HL - 10.0, 0.0)}, false)
			else:
				var best2: SimPlayer = null
				var bs2 := -1e9
				for m in t.players:
					if m == p or not m.on_pitch:
						continue
					var dm2 := m.pos.distance_to(pos)
					if dm2 < 5.0 or dm2 > 35.0:
						continue
					if not _lane_clear(pos, m.pos, opp, 2.0):
						continue
					var s4 := sim.nearest_opp_dist(m.pos, t.index) * 0.4 + (m.pos.x - pos.x) * d * 0.06 + rng.randf()
					if m.is_gk:
						s4 -= 3.0
					if s4 > bs2:
						bs2 = s4
						best2 = m
				if best2 != null:
					sim._exec_cmd(p, {"c": "pass", "kind": "ground", "to": best2}, false)
				else:
					sim._exec_cmd(p, {"c": "clear"}, false)
		"penalty":
			var sy := (1.0 if rng.randf() < 0.5 else -1.0) * (Pitch.GOAL_HW - 0.9 - 0.6 * (1.0 - p.finishing / 100.0))
			var z := 0.3 + rng.randf() * 1.3
			sim._exec_cmd(p, {"c": "shot", "power": 0.72, "pt": Vector3(goal.x, sy, z)}, false)
	if sim.phase == MatchSim.Ph.DEAD and sim.restart.get("ready", false):
		# güvenlik: vuruş gerçekleşmediyse ileri oyna
		sim._exec_cmd(p, {"c": "pass", "kind": "ground", "pt": pos + Vector2(d * 12.0, 0.0)}, false)
