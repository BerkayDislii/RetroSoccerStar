class_name MatchSim
extends RefCounted
## Maç simülasyonu çekirdeği. Sabit adım (60 Hz), görselden bağımsız, tohumlanabilir.
## Oynanan maç ve yapay zekâ–yapay zekâ test maçları aynı kodu kullanır.

const DT := 1.0 / 60.0
enum Ph { PLAY, DEAD, GOAL, HALF_TIME, FULL_TIME }
const St := SimPlayer.St

static var _bal_cache: Dictionary = {}

var bal: Dictionary
var rng := RandomNumberGenerator.new()
var teams: Array[SimTeam] = []
var players: Array[SimPlayer] = []
var ball := SimBall.new()
var kicks: Kicks
var ai: MatchAI

var phase: int = Ph.DEAD
var half := 1
var clock := 0.0               # oyun saniyesi (0..5400)
var real_t := 0.0              # simülasyon saniyesi
var time_scale := 15.0
var stam_scale := 1.0
var half_len := 2700.0
var extra_time := false
var restart: Dictionary = {}
var last_restart_type := ""
var events: Array = []         # görünüm için anlık olaylar (her karede tüketilir)
var log: Array = []            # kalıcı maç olayları
var chain: Array = []
var chain_team := -1
var pending_foul: Dictionary = {}
var shot: Dictionary = {}
var goal_t := 0.0
var kickoff_team := 0
var overrun_t := 0.0
var opts: Dictionary = {}
var auto_continue := false
var shootout: Dictionary = {}
var pending_subs: Array = []     # [{team, out_uid, in_uid}] ilk duran topta uygulanır

# kullanıcı
var user_team := -1
var user_player: SimPlayer = null
var user_move := Vector2.ZERO
var user_sprint := false
var switch_cd := 0.0
var switch_mode := "mixed"
var dribble_assist := 2
var pass_assist := 2
var skill_cd := 0.0
var pass_lock_t := 0.0          # pas sonrası: alıcı, değişmeyen joystick yönünü yok sayar
var pass_lock_dir := Vector2.ZERO
var pass_lock_mag := 0.0

# sık kullanılan denge değerleri
var mv: Dictionary
var ct: Dictionary
var tk: Dictionary
var kp: Dictionary
var sm: Dictionary
var icpt_pt := Vector2.ZERO
var icpt_z := 0.0
var profiling := false
var shot_from_box := false
var c_speed_base := 4.7
var c_speed_pace := 3.5
var c_jog := 0.74
var c_acc_base := 7.0
var c_acc_attr := 9.0
var c_brake := 1.9
var c_rev_brake := 1.0
var c_face_turn := 12.0
var c_turn_base := 9.0
var c_turn_agi := 17.0
var c_bs_base := 0.8
var c_bs_ctl := 0.15
var c_tired := 0.16
var c_drain_jog := 0.0016
var c_drain_sprint := 0.0068
var c_recover := 0.0018
var c_sta_attr := 0.55
var c_radius2 := 0.84
var _cx := PackedFloat32Array()
var _cy := PackedFloat32Array()
var _cok := PackedByteArray()
var prof := {}


static func load_balance() -> Dictionary:
	if _bal_cache.is_empty():
		var f := FileAccess.open("res://data/balance.json", FileAccess.READ)
		_bal_cache = JSON.parse_string(f.get_as_text())
	return _bal_cache


func setup(team_a: Dictionary, team_b: Dictionary, o: Dictionary = {}) -> void:
	opts = o
	bal = load_balance()
	if o.has("balance"):
		bal = o["balance"]
	mv = bal["move"]
	ct = bal["control"]
	tk = bal["tackle"]
	kp = bal["keeper"]
	sm = bal["stamina"]
	c_speed_base = mv.speed_base
	c_speed_pace = mv.speed_pace
	c_jog = mv.jog_factor
	c_acc_base = mv.accel_base
	c_acc_attr = mv.accel_attr
	c_brake = mv.brake_mult
	c_rev_brake = float(mv.get("reverse_brake", 1.0))
	c_face_turn = float(mv.get("face_turn", 12.0))
	c_turn_base = mv.turn_base
	c_turn_agi = mv.turn_agility
	c_bs_base = mv.ball_speed_base
	c_bs_ctl = mv.ball_speed_ctl
	c_tired = mv.tired_speed_loss
	c_drain_jog = sm.drain_jog
	c_drain_sprint = sm.drain_sprint
	c_recover = sm.recover_idle
	c_sta_attr = sm.attr_scale
	c_radius2 = float(mv.player_radius) * 2.0
	_cx.resize(22)
	_cy.resize(22)
	_cok.resize(22)
	rng.seed = RngUtil.mix(int(o.get("seed", randi())))
	for i in 4:
		rng.randi()
	var match_seconds: float = float(o.get("match_minutes", 6.0)) * 60.0
	time_scale = 5400.0 / match_seconds
	stam_scale = 360.0 / match_seconds
	ball.configure(bal["ball"])
	user_team = int(o.get("user_team", -1))
	switch_mode = o.get("switch_mode", "mixed")
	dribble_assist = int(o.get("dribble_assist", 2))
	pass_assist = int(o.get("pass_assist", 2))
	auto_continue = o.get("auto_continue", false)
	profiling = o.get("profile", false)
	var d0 := -1 if o.get("flip_dirs", false) else 1
	teams = [_make_team(0, team_a, d0), _make_team(1, team_b, -d0)]
	for t in teams:
		t.is_user = t.index == user_team
		t.difficulty = int(o.get("difficulty", 2)) if not t.is_user else 3
	if o.has("difficulty_a"):
		teams[0].difficulty = int(o["difficulty_a"])
	if o.has("difficulty_b"):
		teams[1].difficulty = int(o["difficulty_b"])
	kicks = Kicks.new(self)
	ai = MatchAI.new(self)
	kickoff_team = rng.randi() % 2
	for p in players:
		p.pos = teams[p.team].w(-20.0 - 3.0 * p.idx, 30.0)
		p.prev_pos = p.pos
	start_restart("kickoff", kickoff_team, Vector2.ZERO)
	restart["t"] = 5.0   # ilk santrada bekleme yok
	_place_restart()
	for p in players:
		p.pos = p.target
		p.prev_pos = p.pos


func _make_team(i: int, td: Dictionary, dir: int) -> SimTeam:
	var t := SimTeam.new()
	t.index = i
	t.id = int(td.get("id", i))
	t.name = td.get("name", "Takım %d" % (i + 1))
	t.short_name = td.get("short", t.name.substr(0, 3).to_upper())
	t.colors = td.get("colors", {})
	t.dir = dir
	t.formation = td.get("formation", "4-4-2")
	t.set_tactics(td.get("tactics", {}))
	var slots := Formations.slots(t.formation)
	var pl: Array = td.get("players", [])
	for s in 11:
		var p := _make_player(pl[s], slots[s], i, s)
		t.players.append(p)
		players.append(p)
	for s in range(11, pl.size()):
		t.bench.append(pl[s])
	return t


func _make_player(pd: Dictionary, slot: Array, team: int, s: int) -> SimPlayer:
	var p := SimPlayer.new()
	p.uid = int(pd.get("uid", team * 100 + s))
	p.name = pd.get("name", "Oyuncu %d" % (s + 1))
	p.number = int(pd.get("number", s + 1))
	p.team = team
	p.idx = s
	p.gid = team * 11 + s
	p.role = slot[0]
	p.line = slot[1]
	p.slot_u = slot[2]
	p.slot_v = slot[3]
	p.is_gk = slot[1] == "G"
	p.traits = pd.get("traits", [])
	p.foot = int(pd.get("foot", 1))
	p.weak_foot = int(pd.get("weak_foot", 3))
	p.setup_attrs(pd.get("attrs", {}))
	p.stamina = float(pd.get("fitness", 1.0))
	return p


func dispose() -> void:
	## Döngüsel başvuruları kopar (RefCounted sızıntısını önler).
	if kicks != null:
		kicks.sim = null
		kicks.ball = null
	if ai != null:
		ai.sim = null
		ai.ball = null
	kicks = null
	ai = null
	for p in players:
		p.mark = null
		p.last_pass_from = null
		p.kick_buf = {}
	for t in teams:
		t.chaser = null
		t.presser = null
		t.presser2 = null
	ball.owner = null
	ball.last_touch = null
	ball.intended = null
	ball.kicker = null
	user_player = null
	chain.clear()
	restart = {}
	shot = {}
	pending_foul = {}
	events.clear()
	if has_meta("subbed"):
		remove_meta("subbed")


# ====================================================================== adım

func step() -> void:
	real_t += DT
	switch_cd -= DT
	skill_cd -= DT
	match phase:
		Ph.PLAY:
			_tick_play()
		Ph.DEAD:
			_tick_dead()
		Ph.GOAL:
			_tick_goal()
		Ph.HALF_TIME:
			if auto_continue:
				start_second_half()
		_:
			pass


func _tick_play() -> void:
	clock += DT * time_scale
	if profiling:
		_tick_play_prof()
		return
	ai.update(DT)
	_apply_user()
	for p in players:
		_update_player(p, DT, false)
	_collide_players()
	_ball_tick()
	_post_tick()


func _ball_tick() -> void:
	if ball.held and ball.owner != null:
		_pin_ball(ball.owner)
	else:
		if ball.owner != null:
			_dribble(ball.owner)
		ball.step(DT)
		if ball.bounced_now:
			events.append({"t": "bounce", "v": absf(ball.vel.z)})
		_check_shot()
		_kick_buffers()
		_contacts()
		_slide_contacts()
		if phase == Ph.PLAY:
			_bounds()


func _post_tick() -> void:
	if phase == Ph.PLAY:
		_pending_foul_tick()
		var pt := ball.last_team
		if ball.owner != null:
			pt = ball.owner.team
		if pt >= 0:
			var tt := teams[pt]
			tt.stats.poss += 1
			if ball.pos.x * tt.dir > Pitch.HL - 35.0:
				tt.stats.ft_time += 1
			if ball.owner != null:
				var inb := Pitch.in_opp_box(ball.xy(), tt.dir)
				if inb and not tt.in_box_flag:
					tt.stats.box_entries += 1
				tt.in_box_flag = inb
			else:
				tt.in_box_flag = tt.in_box_flag and Pitch.in_opp_box(ball.xy(), tt.dir)
			teams[1 - pt].in_box_flag = false
		_check_clock()


func _tick_play_prof() -> void:
	var t0 := Time.get_ticks_usec()
	ai.update(DT)
	var t1 := Time.get_ticks_usec()
	_apply_user()
	for p in players:
		_update_player(p, DT, false)
	var t2 := Time.get_ticks_usec()
	_collide_players()
	var t3 := Time.get_ticks_usec()
	_ball_tick()
	var t4 := Time.get_ticks_usec()
	_post_tick()
	prof["ai"] = prof.get("ai", 0) + t1 - t0
	prof["players"] = prof.get("players", 0) + t2 - t1
	prof["collide"] = prof.get("collide", 0) + t3 - t2
	prof["ball"] = prof.get("ball", 0) + t4 - t3
	prof["ticks"] = prof.get("ticks", 0) + 1


func _check_clock() -> void:
	var end := half_len * half
	if extra_time:
		end = 5400.0 + 900.0 * (half - 2)
	if clock < end:
		return
	clock = end           # süre doldu: saat ve oyuncu dakikaları ilerlemez, atak bitene dek oyun sürer
	overrun_t += DT
	# tehlikeli atak sürüyorsa birkaç saniye bekle
	var danger := absf(ball.pos.x) > Pitch.HL - 30.0 and overrun_t < 5.0 and not ball.held
	if danger:
		return
	overrun_t = 0.0
	clock = end
	events.append({"t": "whistle", "type": "half"})
	if half == 1 or (extra_time and half == 3):
		phase = Ph.HALF_TIME
	elif not extra_time and half == 2 and opts.get("must_have_winner", false) and teams[0].score == teams[1].score:
		extra_time = true
		phase = Ph.HALF_TIME
	elif extra_time and half == 4 and teams[0].score == teams[1].score:
		_run_shootout()
		_finish()
	else:
		_finish()


func _finish() -> void:
	phase = Ph.FULL_TIME
	events.append({"t": "fulltime"})


func start_second_half() -> void:
	if phase != Ph.HALF_TIME:
		return
	half += 1
	for t in teams:
		t.dir = -t.dir
	for p in players:
		p.stamina = minf(1.0, p.stamina + float(sm.halftime_recover))
		p.state = St.NORMAL
		p.kick_buf = {}
		if p.on_pitch:
			p.pos = teams[p.team].w(-15.0, 0.0)
	var kt := 1 - kickoff_team if half % 2 == 0 else kickoff_team
	start_restart("kickoff", kt, Vector2.ZERO)
	restart["t"] = 5.0
	_place_restart()
	for p in players:
		if p.on_pitch:
			p.pos = p.target
			p.prev_pos = p.pos
			p.vel = Vector2.ZERO


# ====================================================================== oyuncu hareketi

func max_speed(p: SimPlayer, sprint: bool) -> float:
	var v := c_speed_base + c_speed_pace * p.pace * 0.01
	if p.stamina < 0.5:
		v *= 1.0 - c_tired * (0.5 - p.stamina) * 2.0
	if not sprint:
		v *= c_jog
	if ball.owner == p:
		v *= c_bs_base + c_bs_ctl * p.control * 0.01
	return v


func _update_player(p: SimPlayer, dt: float, boost: bool) -> void:
	if not p.on_pitch:
		return
	p.prev_pos = p.pos
	p.touch_cd -= dt
	p.no_touch_t -= dt
	p.tackle_cd -= dt
	p.run_t -= dt
	p.anim_t += dt
	if p.kick_buf_t > 0.0:
		p.kick_buf_t -= dt
		if p.kick_buf_t <= 0.0:
			p.kick_buf = {}
	match p.state:
		St.SLIDE:
			p.state_t -= dt
			var f := clampf(p.state_t / float(tk.slide_time), 0.0, 1.0)
			p.vel = p.slide_dir * float(tk.slide_speed) * (0.3 + 0.7 * f)
			if p.state_t <= 0.0:
				p.state = St.DOWN
				p.state_t = float(tk.down_after_slide)
		St.DOWN, St.STUN:
			p.state_t -= dt
			p.vel *= 0.86
			if p.state_t <= 0.0:
				p.state = St.NORMAL
				p.z = 0.0
		St.DIVE:
			p.state_t -= dt
			p.vel = p.dive_dir
			p.z = maxf(0.0, p.z - dt * 0.6)
			if p.state_t <= 0.0:
				if ball.owner == p and ball.held:
					p.state = St.HOLD
				else:
					p.state = St.DOWN
					p.state_t = 0.5
				p.z = 0.0
		St.HOLD:
			p.vel = Vector2.ZERO
		_:
			if p.state == St.KICK or p.state == St.JUMP:
				p.state_t -= dt
				if p.state == St.JUMP:
					var jf := clampf(1.0 - p.state_t / 0.5, 0.0, 1.0)
					p.z = 2.4 * jf * (1.0 - jf)
				if p.state_t <= 0.0:
					p.state = St.NORMAL
					p.z = 0.0
			_steer(p, dt, boost)
	p.pos += p.vel * dt
	p.pos.x = clampf(p.pos.x, -Pitch.HL - 2.5, Pitch.HL + 2.5)
	p.pos.y = clampf(p.pos.y, -Pitch.HW - 2.5, Pitch.HW + 2.5)
	var sp := p.vel.length()
	if p.state == St.NORMAL or p.state == St.KICK or p.state == St.JUMP or p.state == St.CELEBRATE:
		var fd := Vector2.ZERO
		if sp > 0.8:
			fd = p.vel / sp
		elif p.state == St.NORMAL:
			fd = (ball.xy() - p.pos).normalized()
		if fd != Vector2.ZERO:
			# açısal dönüş: doğrusal karışım tam ters yönde sıfıra düşüp dönmüyordu
			var mx := c_face_turn * dt * (1.0 if sp > 0.8 else 0.5)
			p.facing = p.facing.rotated(clampf(p.facing.angle_to(fd), -mx, mx)).normalized()
	p.stride += sp * dt
	p.dist_run += sp * dt
	if not boost and phase == Ph.PLAY:
		var drain := 0.0
		if sp > 5.2 and p.want_sprint:
			drain = c_drain_sprint
			p.sprint_time += dt
		elif sp > 1.5:
			drain = c_drain_jog
		else:
			drain = -c_recover
		if drain > 0.0:
			drain *= 1.0 - c_sta_attr * (p.stamina_attr - 50.0) * 0.01
		p.stamina = clampf(p.stamina - drain * stam_scale * dt, 0.0, 1.0)
		if overrun_t <= 0.0:
			p.minutes += dt * time_scale / 60.0


func _steer(p: SimPlayer, dt: float, boost: bool) -> void:
	var sprint := p.want_sprint and p.stamina > 0.03
	var maxs := max_speed(p, sprint or boost)
	if boost:
		maxs *= 1.45
	var desired: Vector2
	if p.use_target:
		var to := p.target - p.pos
		var d := to.length()
		if d < 0.12:
			desired = Vector2.ZERO
		else:
			var s := maxs
			if p.arrive_slow:
				s = minf(maxs, d * 3.2 + 0.4)
			desired = to / d * s
	else:
		desired = p.want_dir * maxs
	# top sürerken top uzaklaştıysa önce topa yönel
	if ball.owner == p and not ball.held:
		var tb := ball.xy() - p.pos
		var db := tb.length()
		var user_ctl := p.team == user_team and p == user_player
		if not p.kick_buf.is_empty() and db > 0.3:
			# vuruş istendi ve top açık: topa uzan (komutun kendisi; yön değiştirmez)
			desired = tb / db * maxs
		elif db > 0.7 and desired.length() <= 0.3:
			# yapay zekâ beklerken top açıldıysa topun başına gider. Kullanıcı joystick'i
			# bıraktıysa oyuncu DURUR (top tabanla kesilir, bkz. _dribble); kendiliğinden yürümez.
			if not user_ctl:
				desired = tb / db * minf(maxs, db * 4.0)
		elif db > 0.55 and desired.length() > 0.3:
			var wgt := clampf((db - 0.5) / 1.0, 0.0, 1.0)
			var dl := desired.length()
			var lead := ball.xy() + ball.vxy() * 0.15
			var nd := (lead - p.pos).normalized()
			if user_ctl:
				# yardım yalnızca top komut yönündeyken çizgiyi düzeltir; ters / yan komutu bastırmaz
				var align := (desired / dl).dot(nd)
				wgt *= [0.35, 0.65, 0.85, 1.0][clampi(dribble_assist, 0, 3)] * clampf((align - 0.5) / 0.4, 0.0, 1.0)
			desired = (desired / dl).lerp(nd, wgt).normalized() * dl
	if p.state == St.KICK:
		desired *= 0.7
	var dv := desired - p.vel
	var sp := p.vel.length()
	var acc := c_acc_base + c_acc_attr * p.accel * 0.01
	var trn := c_turn_base + c_turn_agi * p.agility * 0.01
	if boost:
		acc *= 1.5
		trn *= 1.5
	elif sprint and sp < maxs * 0.6 and p.has_trait("hızlı"):
		acc *= 1.2        # ilk adım patlayıcılığı (en yüksek hız değişmez)
	if sp > 0.5:
		var fw := p.vel / sp
		var along := dv.dot(fw)
		var perp := dv - fw * along
		var lim_a := (acc if along > 0.0 else acc * c_brake) * dt
		if along < 0.0 and desired.dot(fw) < -0.3 * desired.length():
			lim_a *= c_rev_brake     # ters yöne dönüşte ayak basıp kesme
		along = clampf(along, -lim_a, lim_a)
		var pl := perp.length()
		var lim_p := trn * dt
		if pl > lim_p:
			perp = perp / pl * lim_p
		p.vel += fw * along + perp
	else:
		var l := dv.length()
		var lim := acc * dt * 1.2
		if l > lim:
			dv = dv / l * lim
		p.vel += dv


func _collide_players() -> void:
	var r := c_radius2
	var r2 := r * r
	var n := players.size()
	for i in n:
		var a := players[i]
		_cx[i] = a.pos.x
		_cy[i] = a.pos.y
		_cok[i] = 1 if (a.on_pitch and a.state != St.DOWN and a.state != St.SLIDE and a.state != St.DIVE) else 0
	for i in n:
		if _cok[i] == 0:
			continue
		var ax := _cx[i]
		var ay := _cy[i]
		for j in range(i + 1, n):
			var dx := _cx[j] - ax
			if dx > r or dx < -r:
				continue
			var dy := _cy[j] - ay
			if dy > r or dy < -r or _cok[j] == 0:
				continue
			var d2 := dx * dx + dy * dy
			if d2 >= r2 or d2 < 0.0001:
				continue
			var a := players[i]
			var b := players[j]
			var d := sqrt(d2)
			var push := (r - d)
			var nx := dx / d
			var ny := dy / d
			var wa := b.strength / (a.strength + b.strength)
			if a.state == St.HOLD:
				wa = 0.0
			elif b.state == St.HOLD:
				wa = 1.0
			a.pos.x -= nx * push * wa
			a.pos.y -= ny * push * wa
			b.pos.x += nx * push * (1.0 - wa)
			b.pos.y += ny * push * (1.0 - wa)
			ax = a.pos.x
			ay = a.pos.y
			_cx[i] = ax
			_cy[i] = ay
			_cx[j] = b.pos.x
			_cy[j] = b.pos.y


# ====================================================================== top kontrolü

func nearest_opp_dist(pt: Vector2, team: int) -> float:
	var best := 999.0
	for q in teams[1 - team].players:
		if not q.on_pitch:
			continue
		var d := q.pos.distance_to(pt)
		if d < best:
			best = d
	return best


func _pin_ball(p: SimPlayer) -> void:
	var h := 0.0
	if p.is_gk and not restart.get("ready", false):
		h = 1.0
	elif restart.get("type", "") == "throw_in":
		h = 1.9
	var off := p.facing * (0.35 if h > 0.0 else 0.55)
	ball.prev_pos = ball.pos
	ball.pos = Vector3(p.pos.x + off.x, p.pos.y + off.y, h)
	ball.vel = Vector3.ZERO
	ball.spin = 0.0


func _set_owner(p: SimPlayer) -> void:
	if ball.owner == p:
		return
	var prev_team := ball.last_team
	ball.owner = p
	p.own_t = 0.0
	ball.last_touch = p
	ball.last_team = p.team
	ball.is_shot = false
	ball.touch()
	if prev_team != p.team:
		_on_possession_change(p.team)
	_chain_touch(p)
	for q in players:
		q.offside_flag = false
	if p.team == user_team and user_player != p:
		if not (restart.get("ready", false)):
			user_player = p
			switch_cd = 0.4


func _in_final_third(team: int) -> bool:
	return ball.pos.x * teams[team].dir > Pitch.HL - 35.0


func _on_possession_change(team: int) -> void:
	var t := teams[team]
	var o := teams[1 - team]
	t.transition_t = 6.0
	t.entered_final_third = false
	if o.seq_passes > 0:
		o.stats.pass_seq_sum += o.seq_passes
		o.stats.pass_seq_n += 1
		o.stats.pass_seq_max = maxi(o.stats.pass_seq_max, o.seq_passes)
	o.seq_passes = 0
	for q in o.players:
		q.run_t = 0.0
	if team != user_team and user_team >= 0 and switch_mode != "manual":
		switch_cd = 0.0
		_auto_switch(true)


func _chain_touch(p: SimPlayer) -> void:
	if chain_team != p.team:
		chain = [p]
		chain_team = p.team
	elif chain.is_empty() or chain[chain.size() - 1] != p:
		chain.append(p)
		if chain.size() > 6:
			chain.pop_front()


func _dribble(p: SimPlayer) -> void:
	if not p.on_pitch or (p.state != St.NORMAL and p.state != St.KICK and p.state != St.JUMP):
		ball.owner = null
		return
	var b := ball.xy()
	var d := b.distance_to(p.pos)
	p.own_t += DT
	if ball.pos.z > 2.7 or d > float(ct.lose_radius):
		ball.owner = null
		p.st.lost += 1
		return
	if ball.pos.z > 0.5:
		# havada kontrol edilen top: oyuncuyla birlikte düşer
		ball.vel.x = lerpf(ball.vel.x, p.vel.x, 0.25)
		ball.vel.y = lerpf(ball.vel.y, p.vel.y, 0.25)
		if ball.vel.z > 0.5:
			ball.vel.z *= 0.8
		return
	var mvd := Vector2.ZERO
	if p.use_target:
		var to := p.target - p.pos
		if to.length() > 0.5:
			mvd = to.normalized()
	elif p.want_dir.length() > 0.15:
		mvd = p.want_dir.normalized()
	var bv := ball.vxy()
	var bsp := bv.length()
	var since := real_t - p.touch_at
	# Taban kontrolü: oyuncu durur ya da topun gidişine ters döner ve top uzanma mesafesindeyse
	# top kesilir. Erişim top kontrolüne bağlı (beceri farkı korunur).
	var stop_r: float = float(ct.stop_reach) * (0.85 + 0.3 * p.control / 100.0)
	if bsp > 1.0 and d <= stop_r and since > float(ct.turn_touch_gap) and p.kick_buf.is_empty():
		if mvd == Vector2.ZERO or mvd.dot(bv / bsp) < -0.2:
			var keep := 0.25 if mvd == Vector2.ZERO else 0.1
			ball.vel = Vector3(p.vel.x * keep, p.vel.y * keep, 0.0)
			ball.last_touch = p
			ball.touch()
			p.touch_at = real_t
			p.touch_cd = 0.08
			return
	# Yön değişikliği: komut topun gidişinden belirgin saparsa dokunuş beklemesi atlanır ve
	# top biraz daha uzaktan (uzanarak) yeni yöne çevrilir.
	var turn_req := mvd != Vector2.ZERO and since > float(ct.turn_touch_gap) and \
			(bsp <= 0.5 or rad_to_deg(acos(clampf(mvd.dot(bv / bsp), -1.0, 1.0))) >= float(ct.turn_touch_deg))
	if d > float(ct.touch_radius) and not (turn_req and d <= stop_r * 0.85):
		return
	if p.touch_cd > 0.0 and not turn_req:
		return
	var sp := p.vel.length()
	if mvd == Vector2.ZERO:
		ball.vel = Vector3(p.vel.x * 0.4, p.vel.y * 0.4, 0.0)
		ball.touch()
		p.touch_cd = 0.1
		return
	var sprinting := p.want_sprint and sp > 4.5
	var assist := 1
	if p == user_player and p.team == user_team:
		assist = clampi(dribble_assist, 0, 3)
	var push: float = (float(ct.push_sprint) if sprinting else float(ct.push_jog)) * float(ct.assist_push_scale[assist])
	var mult: float = float(ct.push_mult_sprint) if sprinting else float(ct.push_mult_jog)
	push *= 1.3 - 0.6 * p.control / 100.0
	# önünde yakın rakip varsa top ayağa yakın tutulur (yakın kontrol); beceri ve yardım belirler
	var ahead := 99.0
	for q in teams[1 - p.team].players:
		if q.on_pitch and not q.is_gk:
			var rel := q.pos - p.pos
			var dq := rel.length()
			if rel.dot(mvd) > 0.0 and dq > 0.01:
				# yaklaşma hızı hesaba katılır: üstüne gelen rakip daha yakın sayılır
				var eff := dq - maxf(0.0, (p.vel - q.vel).dot(rel / dq)) * 0.45
				if eff < ahead:
					ahead = eff
	var close_touch := false
	if ahead < 5.0:
		var close := clampf(ahead / 5.0, 0.3, 1.0)
		var keep_close: float = [0.25, 0.75, 0.9, 1.0][assist] * (0.55 + 0.45 * p.control / 100.0)
		if keep_close > 0.45:
			# sprintte bile kısa dokunuş: top savunmacıya ikram edilmez
			close_touch = true
			push = float(ct.push_jog) * float(ct.assist_push_scale[assist]) * (1.3 - 0.6 * p.control / 100.0)
			mult = float(ct.push_mult_jog)
		push *= lerpf(1.0, close, keep_close)
	var bs := maxf(sp, 1.4) * mult + push
	var turn := clampf(1.0 - p.facing.dot(mvd), 0.0, 1.0)
	var flex := p.has_trait("esnek bilek")
	# top oyuncunun gerisinde ya da yanında (ters dönüş / geri çekme): yavaş itilirse oyuncu
	# hızlanırken topu geride bırakır. Top oyuncunun varacağı hıza göre önüne itilir; dönüşün
	# bedeli hızdan değil isabetten ödenir (top kontrolü ve "esnek bilek" farkı korunur).
	var behind := (b - p.pos).dot(mvd) < 0.1
	if behind:
		bs = maxf(sp, max_speed(p, p.want_sprint) * 0.75) * mult + push
	else:
		bs *= 1.0 - (0.25 if flex else 0.45) * turn
	var pr := clampf((3.5 - nearest_opp_dist(p.pos, p.team)) / 2.5, 0.0, 1.0)
	var err: float = float(ct.touch_error_deg) * (1.0 - p.control / 100.0) * float(ct.assist_error_scale[assist]) * (0.5 + sp / 8.0) * (1.0 + 0.5 * pr)
	if behind and not flex:
		err *= 1.3
	if flex and turn > 0.3:
		err *= 0.7
	var dir := mvd.rotated(deg_to_rad(rng.randfn(0.0, 1.0) * err))
	ball.vel = Vector3(dir.x * bs, dir.y * bs, 0.0)
	ball.pos.z = 0.0
	ball.last_touch = p
	ball.touch()
	p.touch_at = real_t
	p.touch_cd = float(ct.touch_cd_sprint) if (sprinting and not close_touch) else float(ct.touch_cd_jog)


func _seg_dist(a: Vector2, b: Vector2, p: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return a.distance_to(p)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return (a + ab * t).distance_to(p)


func _keeper_can_handle(p: SimPlayer) -> bool:
	if not p.is_gk or not Pitch.in_own_box(p.pos, teams[p.team].dir):
		return false
	# geri pas kuralı: takım arkadaşının ayakla bilerek verdiği pas elle tutulamaz
	if ball.kicker != null and ball.kicker.team == p.team and ball.kicker != p and (ball.kick_type == "pass" or ball.kick_type == "through") and ball.last_touch == ball.kicker:
		return false
	return true


func _contacts() -> void:
	if ball.held:
		return
	var b := ball.xy()
	var bz := ball.pos.z
	var bprev := Vector2(ball.prev_pos.x, ball.prev_pos.y)
	var fast := ball.hspeed() > 11.0
	if ball.owner != null:
		_challenge_contacts(b)
		return
	var best: SimPlayer = null
	var best_s := -1e9
	var cands := 0
	var base_reach: float = float(ct.reach)
	for p in players:
		if not p.on_pitch or p.no_touch_t > 0.0:
			continue
		if p.state != St.NORMAL and p.state != St.JUMP and p.state != St.KICK:
			continue
		var gk_hands := _keeper_can_handle(p)
		if gk_hands and ball.is_shot and not shot.is_empty() and not shot.get("resolved", true) and shot.get("team", -1) != p.team:
			continue   # kurtarış ayrı çözülür
		var maxz := 2.6 if gk_hands else (2.3 + 0.25 * p.heading / 100.0)
		if bz > maxz:
			continue
		var reach := base_reach + (0.35 if gk_hands else 0.0)
		var rel := (ball.vxy() - p.vel).length()
		if rel > 7.0 and not gk_hands:
			reach = lerpf(base_reach, 0.5, clampf((rel - 7.0) / 12.0, 0.0, 1.0))
			if ball.intended == p:
				reach = maxf(reach, 0.8)     # pası bekleyen oyuncu topu karşılar
			elif ball.is_shot and ball.kicker != null and ball.kicker.team != p.team and ball.flight_t < 0.45 and bz < 1.5:
				# şut bloğu: şutörün yakınındaki savunmacı vücudunu şutun önüne koyar
				reach = maxf(reach, 0.5 + 0.35 * p.positioning / 100.0 + (0.15 if p.has_trait("kalkan") else 0.0))
		var d := _seg_dist(bprev, b, p.pos) if fast else b.distance_to(p.pos)
		if d > reach:
			continue
		cands += 1
		var s := -d * 6.0
		if bz > 1.0:
			s += p.heading * 0.05 + p.strength * 0.02 + rng.randf() * 3.0
		else:
			s += p.control * 0.02 + rng.randf() * 0.6
		if not p.kick_buf.is_empty():
			s += 1.0
		if gk_hands:
			s += 3.0
		if s > best_s:
			best_s = s
			best = p
	if best == null:
		return
	if cands > 1:
		for p in players:
			if p != best and p.on_pitch and p.no_touch_t <= 0.0 and b.distance_to(p.pos) < base_reach + 0.4:
				p.no_touch_t = 0.22
		if bz > 1.3:
			best.st.headers_won += 1
	_first_touch(best)


func _first_touch(p: SimPlayer) -> void:
	if p.offside_flag and ball.last_team == p.team:
		_call_offside(p)
		return
	p.touch_at = real_t
	var was_team := ball.last_team
	var kt := ball.kick_type
	var kicker := ball.kicker
	var bz := ball.pos.z
	if bz > 1.75 and p.state == St.NORMAL:
		p.state = St.JUMP
		p.state_t = 0.5
	if _keeper_can_handle(p) and p.kick_buf.is_empty():
		_keeper_collect(p)
		_pass_result(p, was_team, kt, kicker)
		return
	if not p.kick_buf.is_empty():
		var cmd := p.kick_buf
		p.kick_buf = {}
		_pass_result(p, was_team, kt, kicker)
		_exec_cmd(p, cmd, true)
		return
	var rel := (ball.vxy() - p.vel).length()
	var thr: float = float(ct.first_touch_speed_ok) + float(ct.first_touch_speed_ctl) * p.control / 100.0
	if bz > 0.6:
		thr *= 0.9
	if rel <= thr:
		# kontrollü ilk dokunuş
		var q := clampf(rel / thr, 0.0, 1.0)
		var e := (1.0 - p.control / 100.0) * q * 2.2
		var ev := Vector2(rng.randfn(0.0, 1.0), rng.randfn(0.0, 1.0)) * e
		ball.vel = Vector3(p.vel.x * 0.9 + ev.x, p.vel.y * 0.9 + ev.y, minf(ball.vel.z, 0.0) * 0.3)
		ball.spin = 0.0
		_set_owner(p)
		p.touch_cd = 0.12
		_pass_result(p, was_team, kt, kicker)
		ball.intended = null
		ball.kick_type = ""
		events.append({"t": "trap", "p": p})
	else:
		# ağır dokunuş / sekme
		var inc := ball.vxy()
		var sp := inc.length()
		var n := (ball.xy() - p.pos)
		if n.length() < 0.05:
			n = -inc
		n = n.normalized()
		var refl := inc - 2.0 * inc.dot(n) * n if inc.dot(n) < 0.0 else inc
		var out := refl.normalized().rotated(rng.randf_range(-0.6, 0.6)) * sp * float(ct.heavy_touch_keep) * rng.randf_range(0.6, 1.2)
		out += p.vel * 0.5
		ball.vel = Vector3(out.x, out.y, absf(ball.vel.z) * 0.3 + rng.randf_range(0.0, 2.0))
		ball.spin = 0.0
		var was_shot := ball.is_shot
		ball.last_touch = p
		if ball.last_team != p.team:
			_on_possession_change(p.team)
		ball.last_team = p.team
		ball.intended = null
		ball.kick_type = "deflect"
		ball.kick_id += 1
		ball.is_shot = false
		ball.touch()
		p.no_touch_t = 0.3
		_chain_touch(p)
		for q2 in players:
			q2.offside_flag = false
		events.append({"t": "deflect", "p": p, "shot": was_shot})
		if was_shot and was_team != p.team:
			p.st.interceptions += 1
			teams[was_team].stats.blocked += 1


func _pass_result(p: SimPlayer, was_team: int, kt: String, kicker: SimPlayer) -> void:
	if kicker == null or kicker == p:
		return
	var is_pass := kt == "pass" or kt == "through" or kt == "lob" or kt == "cross"
	if not is_pass:
		return
	if kicker.team == p.team and was_team == p.team:
		kicker.st.pass_ok += 1
		var t := teams[p.team]
		t.stats.pass_ok += 1
		if kt == "through":
			t.stats.through_ok += 1
		elif kt == "cross":
			t.stats.cross_ok += 1
		elif kt == "lob":
			t.stats.lob_ok += 1
		t.seq_passes += 1
		p.last_pass_from = kicker
	elif kicker.team != p.team:
		p.st.interceptions += 1
		teams[kicker.team].stats.lost_intercept += 1
		if _in_final_third(kicker.team):
			if p.is_gk:
				teams[kicker.team].stats.ft_keeper += 1
			else:
				teams[kicker.team].stats.ft_lost_pass += 1


func _challenge_contacts(b: Vector2) -> void:
	var o := ball.owner
	var d_o := b.distance_to(o.pos)
	for q in teams[1 - o.team].players:
		if not q.on_pitch or q.state != St.NORMAL or q.no_touch_t > 0.0 or q.tackle_cd > 0.0:
			continue
		var dq := b.distance_to(q.pos)
		if dq < 0.72 and dq + 0.22 < d_o and ball.pos.z < 1.0:
			if q.is_gk and Pitch.in_own_box(q.pos, teams[q.team].dir):
				_keeper_collect(q)
				return
			_resolve_tackle(q, o, false, 0.04)
			return


# ====================================================================== vuruşlar

func request_kick(p: SimPlayer, cmd: Dictionary) -> void:
	if not p.on_pitch:
		return
	if _ball_kickable(p):
		_exec_cmd(p, cmd, ball.owner != p)
	else:
		p.kick_buf = cmd
		p.kick_buf_t = 0.8


func _ball_kickable(p: SimPlayer) -> bool:
	if ball.owner != null and ball.owner != p:
		return false
	if p.state != St.NORMAL and p.state != St.HOLD and p.state != St.JUMP:
		return false
	if ball.owner == p and ball.held:
		return true
	if p.no_touch_t > 0.0:
		return false
	var r: float = float(ct.reach) + 0.12
	if ball.owner == p:
		r = maxf(r, float(ct.owner_kick_reach))   # sürülen top: uzanarak vurulur, beklenmez
	return ball.xy().distance_to(p.pos) <= r and ball.pos.z <= 2.4


func _kick_buffers() -> void:
	if ball.owner == null:
		return   # serbest topta sıra _contacts'ta çözülür
	var p := ball.owner
	if not p.kick_buf.is_empty() and _ball_kickable(p):
		var cmd := p.kick_buf
		p.kick_buf = {}
		_exec_cmd(p, cmd, false)


func _exec_cmd(p: SimPlayer, cmd: Dictionary, first_time: bool) -> void:
	if p.offside_flag and ball.last_team == p.team and ball.owner != p:
		_call_offside(p)
		return
	if cmd.get("c", "") == "skill":
		return
	var k := kicks.build(p, cmd, first_time)
	if k.is_empty():
		return
	if ball.pos.z > 1.75 and p.state == St.NORMAL:
		p.state = St.JUMP
		p.state_t = 0.5
	apply_kick(p, k)


func apply_kick(p: SimPlayer, k: Dictionary) -> void:
	var was_restart: bool = phase == Ph.DEAD and restart.get("ready", false)
	if ball.held:
		_pin_ball(p)
	if was_restart:
		var rp: Vector2 = restart["pos"]
		ball.pos.x = clampf(rp.x, -Pitch.HL + 0.25, Pitch.HL - 0.25)
		ball.pos.y = clampf(rp.y, -Pitch.HW + 0.25, Pitch.HW - 0.25)
		ball.prev_pos = ball.pos
	ball.held = false
	ball.owner = null
	ball.vel = k["vel"]
	ball.spin = k.get("spin", 0.0)
	if ball.pos.z < 0.04 and ball.vel.z > 0.0:
		ball.pos.z = 0.04
	if ball.last_team != p.team:
		_on_possession_change(p.team)
	ball.kicker = p
	ball.last_touch = p
	ball.last_team = p.team
	ball.intended = k.get("intended")
	ball.kick_type = k.get("type", "pass")
	ball.kick_id += 1
	ball.is_shot = k.get("shot", false)
	ball.flight_t = 0.0
	ball.touch()
	p.no_touch_t = 0.38
	if p.state != St.JUMP:
		p.state = St.KICK
		p.state_t = 0.2
	p.kick_anim = k.get("anim", "pass")
	p.anim_t = 0.0
	p.kick_buf = {}
	p.hold_t = 0.0
	_chain_touch(p)
	var t := teams[p.team]
	var kt: String = ball.kick_type
	for q in players:
		q.offside_flag = false
	if was_restart:
		last_restart_type = restart.get("type", "")
		phase = Ph.PLAY
		restart = {}
		p.state = St.KICK
		p.state_t = 0.2
	else:
		last_restart_type = ""
	if kt == "pass" or kt == "through" or kt == "lob" or kt == "cross":
		p.st.passes += 1
		t.stats.passes += 1
		if kt == "cross":
			p.st.crosses += 1
			t.stats.crosses += 1
		elif kt == "through":
			t.stats.through += 1
		elif kt == "lob":
			t.stats.long_balls += 1
		if ball.vel.x * t.dir < -2.0:
			t.stats.back_passes += 1
		var exempt := last_restart_type == "throw_in" or last_restart_type == "goal_kick" or last_restart_type == "corner"
		if bal["rules"].offside and not exempt:
			_mark_offside(p)
	elif kt == "shot":
		p.st.shots += 1
		t.stats.shots += 1
		var sd := ball.xy().distance_to(Vector2(t.dir * Pitch.HL, 0.0))
		t.stats.shot_dist += sd
		if Pitch.in_opp_box(ball.xy(), t.dir):
			t.stats.shots_box += 1
		if p.kick_anim == "header":
			t.stats.headers += 1
		if _in_final_third(p.team):
			t.stats.ft_shots += 1
		shot_from_box = Pitch.in_opp_box(ball.xy(), t.dir)
		if chain.size() >= 2 and chain[chain.size() - 2].team == p.team:
			chain[chain.size() - 2].st.key_passes += 1
		_plan_shot(p)
	events.append({"t": "kick", "p": p, "type": kt, "v": ball.vel.length(), "anim": p.kick_anim})
	if p.team == user_team and ball.intended != null and ball.intended.team == user_team:
		user_player = ball.intended
		switch_cd = 0.5
		if user_move.length() > 0.15:
			pass_lock_dir = user_move.normalized()
			pass_lock_mag = minf(1.0, user_move.length())
			pass_lock_t = float(ct.get("pass_lock_max", 1.8))


func _mark_offside(kicker: SimPlayer) -> void:
	var t := teams[kicker.team]
	var o := teams[1 - kicker.team]
	var a1 := -999.0
	var a2 := -999.0
	for q in o.players:
		if not q.on_pitch:
			continue
		var a := q.pos.x * t.dir
		if a > a1:
			a2 = a1
			a1 = a
		elif a > a2:
			a2 = a
	var line_a := maxf(maxf(a2, ball.pos.x * t.dir), 0.0)
	for m in t.players:
		if m != kicker and m.on_pitch and m.pos.x * t.dir > line_a + 0.2:
			m.offside_flag = true
			m.offside_pos = m.pos


func offside_line(att_team: int) -> float:
	## Hücum eden takım için (takım-göreli a) ofsayt çizgisi.
	var t := teams[att_team]
	var o := teams[1 - att_team]
	var a1 := -999.0
	var a2 := -999.0
	for q in o.players:
		if not q.on_pitch:
			continue
		var a := q.pos.x * t.dir
		if a > a1:
			a2 = a1
			a1 = a
		elif a > a2:
			a2 = a
	return maxf(maxf(a2, ball.pos.x * t.dir), 0.0)


func _call_offside(p: SimPlayer) -> void:
	var t := teams[p.team]
	t.stats.offsides += 1
	events.append({"t": "offside", "p": p})
	log.append({"type": "offside", "min": minute(), "team": p.team, "uid": p.uid})
	start_restart("free_kick", 1 - p.team, Pitch.clamp_in(p.offside_pos, 1.0))


# ====================================================================== müdahale

func cmd_tackle(q: SimPlayer) -> void:
	if q.state != St.NORMAL or q.tackle_cd > 0.0 or ball.held:
		return
	var b := ball.xy()
	var d := b.distance_to(q.pos)
	var dir := (b - q.pos).normalized() if d > 0.05 else q.facing
	q.vel += dir * 2.6
	q.kick_anim = "tackle"
	q.anim_t = 0.0
	q.st.tackles += 1
	teams[q.team].stats.tackles += 1
	var o := ball.owner
	if d <= float(tk.stand_reach) and ball.pos.z < 0.9:
		if o != null and o.team != q.team:
			_resolve_tackle(q, o, false, 0.0)
		elif o == null:
			q.tackle_cd = 0.4
			q.state = St.KICK
			q.state_t = 0.18
		return
	q.tackle_cd = 0.7
	q.state = St.STUN
	q.state_t = 0.22


func cmd_slide(q: SimPlayer, dir: Vector2) -> void:
	if q.state != St.NORMAL or q.tackle_cd > 0.0:
		return
	if dir.length() < 0.2:
		dir = ball.xy() + ball.vxy() * 0.25 - q.pos
	q.slide_dir = dir.normalized()
	q.facing = q.slide_dir
	q.state = St.SLIDE
	q.state_t = float(tk.slide_time)
	q.tackle_cd = 1.3
	q.kick_anim = "slide"
	q.anim_t = 0.0
	q.kick_buf = {}
	q.st.tackles += 1
	teams[q.team].stats.tackles += 1
	q.intent = 0
	q.slide_done = false
	events.append({"t": "slide", "p": q})


func _slide_contacts() -> void:
	if ball.held:
		return
	for q in players:
		if q.state != St.SLIDE or q.slide_done:
			continue
		var b := ball.xy()
		var d := b.distance_to(q.pos + q.slide_dir * 0.5)
		var o := ball.owner
		if d <= float(tk.slide_reach) and ball.pos.z < 0.7:
			q.slide_done = true
			if o != null and o.team != q.team:
				_resolve_tackle(q, o, true, 0.1)
			elif o == null or o.team == q.team:
				# serbest topu sürükle
				var out := q.slide_dir.rotated(rng.randf_range(-0.5, 0.5)) * rng.randf_range(5.0, 9.0)
				ball.vel = Vector3(out.x, out.y, rng.randf_range(0.0, 1.5))
				ball.owner = null
				if ball.last_team != q.team:
					_on_possession_change(q.team)
					q.st.interceptions += 1
				ball.last_touch = q
				ball.last_team = q.team
				ball.intended = null
				ball.kick_type = "deflect"
				ball.is_shot = false
				ball.kick_id += 1
				ball.touch()
				_chain_touch(q)
			return
		# topa değmeden adama çarpma
		if o != null and o.team != q.team and o.pos.distance_to(q.pos) < 0.75 and o.state == St.NORMAL:
			q.slide_done = true
			if bal["rules"].fouls and rng.randf() < 0.75:
				_foul(q, o, true, true)
			return


func tackle_estimate(q: SimPlayer, o: SimPlayer, _slide: bool) -> float:
	## Müdahale başarı olasılığı: beceri farkı, topun oyuncudan uzaklığı, yaklaşma açısı.
	var b := ball.xy()
	var d_o := b.distance_to(o.pos)
	var diff := q.defending - (0.45 * o.control + 0.3 * o.agility + 0.25 * o.strength)
	var pw: float = float(tk.base_p) + float(tk.skill_k) * diff
	pw += float(tk.ball_far_bonus) * clampf((d_o - 0.5) / 1.5, 0.0, 1.0)
	var appr := (b - q.pos).normalized()
	var facing_dot := appr.dot(o.facing)
	if facing_dot > 0.45:
		pw -= float(tk.behind_penalty)
	elif facing_dot < -0.3:
		pw += 0.06
	# hız farkı: top savunmacıdan uzaklaşıyorsa hızlı oyuncuya yetişmek zordur
	var away := (b - q.pos).normalized().dot(o.vel)      # + : top savunmacıdan uzaklaşıyor
	if away > -1.0:
		pw -= clampf(away * 0.025 + (o.vel.length() - q.vel.length()) * 0.03, -0.06, 0.3)
	if q.stamina < 0.3:
		pw -= 0.06
	if q.has_trait("kalkan") and facing_dot < 0.2 and o.pos.x * teams[o.team].dir > Pitch.HL - 32.0:
		pw += 0.05        # kendi kalesine yakın bölgede, kale tarafından girilen müdahale
	return clampf(pw, 0.05, 0.93)


func _resolve_tackle(q: SimPlayer, o: SimPlayer, slide: bool, bonus: float) -> void:
	var b := ball.xy()
	var appr := (b - q.pos).normalized()
	var behind := appr.dot(o.facing) > 0.45
	var pw := clampf(tackle_estimate(q, o, slide) + bonus, 0.05, 0.93)
	q.tackle_cd = 0.9
	if rng.randf() < pw:
		q.st.tackle_ok += 1
		teams[o.team].stats.lost_tackle += 1
		if _in_final_third(o.team):
			teams[o.team].stats.ft_lost_tackle += 1
		o.no_touch_t = 0.35
		o.st.lost += 1
		if o.state == St.NORMAL:
			o.state = St.STUN
			o.state_t = 0.22
		ball.owner = null
		if not slide and rng.randf() < 0.3 + 0.5 * q.defending / 100.0:
			ball.vel = Vector3(q.vel.x * 0.6, q.vel.y * 0.6, 0.0)
			_set_owner(q)
			q.touch_cd = 0.15
		else:
			var out := appr.rotated(rng.randf_range(-0.8, 0.8)) * rng.randf_range(3.5, 7.5)
			if slide:
				out *= 1.3
			ball.vel = Vector3(out.x, out.y, rng.randf_range(0.0, 1.2))
			ball.last_touch = q
			if ball.last_team != q.team:
				_on_possession_change(q.team)
			ball.last_team = q.team
			ball.intended = null
			ball.kick_type = "deflect"
			ball.is_shot = false
			ball.kick_id += 1
			ball.touch()
			_chain_touch(q)
			q.no_touch_t = 0.12
		events.append({"t": "tackle", "p": q, "ok": true})
	else:
		var pf: float = float(tk.foul_base)
		if behind:
			pf += float(tk.foul_behind)
		if slide:
			pf *= float(tk.foul_slide_mult)
		if bal["rules"].fouls and rng.randf() < pf:
			_foul(q, o, slide, behind)
		else:
			if not slide:
				q.state = St.STUN
				q.state_t = float(tk.beaten_stun)
			o.st.dribbles += 1
			events.append({"t": "tackle", "p": q, "ok": false})


func _foul(q: SimPlayer, o: SimPlayer, slide: bool, behind: bool) -> void:
	q.st.fouls += 1
	teams[q.team].stats.fouls += 1
	var pos := o.pos
	o.state = St.DOWN
	o.state_t = 0.9
	if not slide:
		q.state = St.STUN
		q.state_t = 0.4
	if ball.owner == o:
		ball.owner = null
	var card := ""
	var py: float = float(tk.card_yellow_p) * (1.7 if slide else 1.0) * (1.4 if behind else 1.0)
	var pr: float = float(tk.card_red_p) * (2.0 if slide and behind else 1.0)
	# bariz gol şansı engelleme
	var ot := teams[o.team]
	if (slide or behind) and o.pos.x * ot.dir > Pitch.HL - 28.0 and absf(o.pos.y) < 16.0 and nearest_goal_side_defenders(o) == 0:
		pr += 0.12
	var r := rng.randf()
	if r < pr:
		card = "red"
	elif r < pr + py:
		card = "yellow"
	events.append({"t": "foul", "p": q, "victim": o})
	var in_box := Pitch.in_own_box(pos, teams[q.team].dir)
	pending_foul = {"team": o.team, "pos": pos, "t": float(bal["rules"].advantage_time), "offender": q, "card": card,
		"penalty": in_box, "val": Pitch.value(pos, ot.dir)}
	if in_box:
		pending_foul["t"] = 0.0


func nearest_goal_side_defenders(o: SimPlayer) -> int:
	var t := teams[o.team]
	var n := 0
	var oa := o.pos.x * t.dir
	for q in teams[1 - o.team].players:
		if q.on_pitch and not q.is_gk and q.pos.x * t.dir > oa + 1.0 and absf(q.pos.y - o.pos.y) < 12.0:
			n += 1
	return n


func _pending_foul_tick() -> void:
	if pending_foul.is_empty():
		return
	pending_foul["t"] -= DT
	var team: int = pending_foul["team"]
	if pending_foul["t"] > 0.0:
		if ball.owner != null and ball.owner.team != team:
			pending_foul["t"] = 0.0
		else:
			return
	var adv := false
	if not pending_foul["penalty"] and ball.owner != null and ball.owner.team == team:
		if Pitch.value(ball.xy(), teams[team].dir) >= float(pending_foul["val"]) - 0.01:
			adv = true
	var off: SimPlayer = pending_foul["offender"]
	var card: String = pending_foul["card"]
	var pos: Vector2 = pending_foul["pos"]
	var pen: bool = pending_foul["penalty"]
	pending_foul = {}
	if card != "":
		_give_card(off, card)
	if adv:
		events.append({"t": "advantage"})
		return
	if pen:
		var dt := teams[1 - team]
		start_restart("penalty", team, Vector2(-dt.dir * (Pitch.HL - Pitch.PEN_SPOT), 0.0))
	else:
		start_restart("free_kick", team, Pitch.clamp_in(pos, 1.0))


func _give_card(p: SimPlayer, card: String) -> void:
	var t := teams[p.team]
	if card == "yellow":
		p.yellow += 1
		t.stats.yellows += 1
		log.append({"type": "yellow", "min": minute(), "team": p.team, "uid": p.uid, "name": p.name})
		events.append({"t": "card", "p": p, "card": "yellow"})
		if p.yellow >= 2:
			card = "red"
	if card == "red":
		p.red = true
		t.stats.reds += 1
		log.append({"type": "red", "min": minute(), "team": p.team, "uid": p.uid, "name": p.name})
		events.append({"t": "card", "p": p, "card": "red"})
		_send_off(p)


func _send_off(p: SimPlayer) -> void:
	p.on_pitch = false
	p.state = St.SENT_OFF
	p.pos = Vector2(0.0, -Pitch.HW - 6.0)
	p.vel = Vector2.ZERO
	if ball.owner == p:
		ball.owner = null
	if user_player == p:
		user_player = null
	if p.is_gk:
		# sahadaki bir oyuncu kaleye geçer (en iyi kalecilik değeri)
		var best: SimPlayer = null
		for q in teams[p.team].players:
			if q.on_pitch and (best == null or q.keeping > best.keeping):
				best = q
		if best != null:
			best.is_gk = true
			best.line = "G"
			best.role = "GK"


func cmd_skill(p: SimPlayer, dir: Vector2) -> void:
	## Çalım: ani yön değişimi + yakın savunmacıyı ters ayakta bırakma şansı.
	if ball.owner != p or p.state != St.NORMAL or ball.held:
		return
	if p == user_player:
		if skill_cd > 0.0:
			return
		skill_cd = 1.1
	var side := signf(p.facing.cross(dir)) if dir.length() > 0.3 else (1.0 if rng.randf() < 0.5 else -1.0)
	if side == 0.0:
		side = 1.0
	var nd := p.facing.rotated(side * 0.85)
	var sp := max_speed(p, true)
	p.vel = nd * sp * 0.95
	p.facing = nd
	p.kick_anim = "skill"
	p.anim_t = 0.0
	p.stamina = maxf(0.0, p.stamina - 0.012)
	var bsp := sp * 1.02 + 1.2
	ball.pos = Vector3(p.pos.x + nd.x * 0.5, p.pos.y + nd.y * 0.5, 0.0)
	ball.vel = Vector3(nd.x * bsp, nd.y * bsp, 0.0)
	ball.touch()
	p.touch_cd = 0.28
	for q in teams[1 - p.team].players:
		if not q.on_pitch or q.state != St.NORMAL or q.is_gk:
			continue
		var d := q.pos.distance_to(p.pos)
		if d < 2.6:
			var pb := 0.4 + 0.006 * (p.agility * 0.5 + p.control * 0.5 - q.defending * 0.6 - q.positioning * 0.4) + (0.08 if p.has_trait("esnek bilek") else 0.0)
			pb *= clampf(1.3 - d / 3.0, 0.3, 1.0)
			if rng.randf() < clampf(pb, 0.05, 0.8):
				q.state = St.STUN
				q.state_t = 0.4
				p.st.dribbles += 1
	events.append({"t": "skill", "p": p})


# ====================================================================== şut ve kaleci

func _plan_shot(shooter: SimPlayer) -> void:
	var at := teams[shooter.team]
	var dt_ := teams[1 - shooter.team]
	var k := dt_.keeper()
	var gx := at.dir * Pitch.HL
	shot = {"id": ball.kick_id, "shooter": shooter, "team": shooter.team, "resolved": false, "on_target": false,
		"t0": real_t, "dived": false, "t_k": INF, "t_goal": INF, "high_retry": false}
	var kx := k.pos.x if k != null else gx
	if (kx - ball.pos.x) * at.dir < 0.3:
		kx = ball.pos.x + at.dir * 0.3
	ball._p = ball.pos
	ball._v = ball.vel
	ball._s = ball.spin
	var prev := ball._p
	for i in 220:
		ball._adv(DT)
		var cur := ball._p
		if shot["t_k"] == INF and (cur.x - kx) * at.dir >= 0.0:
			var f := 0.0 if cur.x == prev.x else (kx - prev.x) / (cur.x - prev.x)
			shot["t_k"] = (i + f) * DT
			shot["y_k"] = lerpf(prev.y, cur.y, f)
			shot["z_k"] = lerpf(prev.z, cur.z, f)
			shot["v_k"] = Vector2(ball._v.x, ball._v.y).length()
		if (cur.x - gx) * at.dir >= 0.0:
			var f2 := 0.0 if cur.x == prev.x else (gx - prev.x) / (cur.x - prev.x)
			shot["t_goal"] = (i + f2) * DT
			shot["y_g"] = lerpf(prev.y, cur.y, f2)
			shot["z_g"] = lerpf(prev.z, cur.z, f2)
			break
		prev = cur
	if shot["t_goal"] != INF:
		var on: bool = absf(shot["y_g"]) < Pitch.GOAL_HW - 0.1 and shot["z_g"] < Pitch.GOAL_H - 0.1
		shot["on_target"] = on
		if on:
			shooter.st.on_target += 1
			at.stats.on_target += 1
	if k != null:
		var react: float = float(kp.react_base) + float(kp.react_skill) * (1.0 - k.keeping / 100.0)
		# görüşü kapatan oyuncular
		var b := ball.xy()
		var screen := 0
		for q in players:
			if q == k or q == shooter or not q.on_pitch:
				continue
			if _seg_dist(b, k.pos, q.pos) < 0.8 and q.pos.distance_to(k.pos) < 14.0:
				screen += 1
		if screen >= 1:
			react += float(kp.react_screen) * minf(screen, 2)
		shot["react"] = react
		shot["ky0"] = k.pos.y
		shot["kx0"] = k.pos.x
	events.append({"t": "shot", "p": shooter, "on_target": shot["on_target"]})


func _check_shot() -> void:
	if shot.is_empty() or shot["resolved"]:
		return
	if shot["id"] != ball.kick_id or not ball.is_shot:
		shot["resolved"] = true
		return
	var k := teams[1 - shot["team"]].keeper()
	if k == null:
		shot["resolved"] = true
		return
	var el: float = real_t - shot["t0"]
	var react: float = shot["react"]
	var use_goal_plane: bool = shot["high_retry"]
	var t_arr: float = shot["t_goal"] if use_goal_plane else shot["t_k"]
	if t_arr == INF:
		if el > 2.5 or ball.hspeed() < 5.0:
			shot["resolved"] = true
			ball.is_shot = false
		return
	var y_a: float = shot["y_g"] if use_goal_plane else shot["y_k"]
	var z_a: float = shot["z_g"] if use_goal_plane else shot["z_k"]
	var lat: float = y_a - k.pos.y
	# görsel dalış
	if not shot["dived"] and el >= react and k.state == St.NORMAL:
		var left := t_arr - el
		var near_frame: bool = shot["t_goal"] != INF and absf(shot["y_g"]) < Pitch.GOAL_HW + 1.5 and shot["z_g"] < Pitch.GOAL_H + 1.0
		if absf(lat) > 0.8 and near_frame and left < 0.6:
			shot["dived"] = true
			var dsp := minf(absf(lat) / maxf(left, 0.1), float(kp.dive_speed_base) + float(kp.dive_speed_skill) * k.keeping / 100.0)
			k.state = St.DIVE
			k.state_t = maxf(left, 0.2) + 0.12
			k.dive_dir = Vector2(0.0, signf(lat)) * dsp
			k.z = clampf(z_a * 0.5, 0.0, 1.2)
			k.kick_anim = "dive"
			k.anim_t = 0.0
	if el < t_arr - DT * 0.5:
		return
	# top kaleci düzlemine ulaştı: kurtarış çözümü
	var tau := t_arr - react
	var lat0: float = absf(y_a - float(shot["ky0"]))
	var dive_sp: float = float(kp.dive_speed_base) + float(kp.dive_speed_skill) * k.keeping / 100.0
	var reach_lat := minf(float(kp.arm_reach) + maxf(0.0, tau) * dive_sp, 3.9)
	var reach_z: float = float(kp.reach_z)
	if z_a > reach_z or (z_a > 2.0 and tau < 0.12):
		# üstünden aşan top: kale çizgisinde ikinci şans
		if not use_goal_plane and shot["t_goal"] != INF and shot["on_target"]:
			var back := absf(teams[k.team].dir * -Pitch.HL - float(shot["kx0"]))
			var tau2: float = shot["t_goal"] - react
			if back <= 4.6 * maxf(tau2, 0.0) + 0.5:
				shot["high_retry"] = true
				shot["ky0"] = k.pos.y
				return
		shot["resolved"] = true
		k.no_touch_t = 0.5
		return
	var can := lat0 <= reach_lat
	var psave := 0.0
	if can:
		var stretch := lat0 / maxf(reach_lat, 0.01)
		var v: float = shot.get("v_k", ball.hspeed())
		psave = float(kp.save_base) + float(kp.save_skill) * k.keeping / 100.0
		psave -= float(kp.save_speed_penalty) * maxf(0.0, v - 18.0)
		psave -= float(kp.save_stretch_penalty) * stretch * stretch
		psave += 0.2 * clampf((tau - 0.25) / 0.6, 0.0, 1.0)
		if z_a < 0.35 and lat0 > 1.2:
			psave -= 0.06      # yerden köşe: yere inmek zor
		if use_goal_plane:
			psave *= 0.8
		psave = clampf(psave, 0.04, 0.985)
		shot["psave"] = psave
	shot["resolved"] = true
	if can and rng.randf() < psave:
		_do_save(k, lat0 / maxf(reach_lat, 0.01), shot.get("v_k", 20.0), signf(lat) if lat != 0.0 else 1.0)
	else:
		k.no_touch_t = 0.5


func _do_save(k: SimPlayer, stretch: float, v: float, side: float) -> void:
	var t := teams[k.team]
	if shot.get("on_target", false):
		k.st.saves += 1
		t.stats.saves += 1
	var catch_p := 0.0
	if v < float(kp.catch_speed) + k.keeping * 0.09 and stretch < 0.75:
		catch_p = 0.55 + 0.4 * k.keeping / 100.0 - 0.3 * stretch
	ball.is_shot = false
	ball.intended = null
	ball.kick_id += 1
	if ball.last_team != k.team:
		_on_possession_change(k.team)
	for q in players:
		q.offside_flag = false
	if rng.randf() < catch_p:
		ball.vel = Vector3.ZERO
		ball.owner = k
		ball.last_touch = k
		ball.last_team = k.team
		ball.held = true
		k.hold_t = float(kp.hold_time)
		if k.state != St.DIVE:
			k.state = St.HOLD
		_chain_touch(k)
		events.append({"t": "save", "p": k, "catch": true})
		return
	# çelme
	var out: Vector2
	var sp := v * rng.randf_range(0.22, 0.42)
	if stretch > 0.55 and rng.randf() < 0.55:
		# direğin dışına / kornere
		out = Vector2(-t.dir * 0.55, side * 1.0).normalized()
	else:
		out = Vector2(t.dir * rng.randf_range(0.5, 1.0), side * rng.randf_range(0.3, 1.3)).normalized()
	ball.vel = Vector3(out.x * sp, out.y * sp, rng.randf_range(1.5, 4.5))
	ball.spin = 0.0
	ball.last_touch = k
	ball.last_team = k.team
	ball.kick_type = "parry"
	ball.kicker = k
	ball.touch()
	k.no_touch_t = 0.45
	_chain_touch(k)
	events.append({"t": "save", "p": k, "catch": false})


func _keeper_collect(k: SimPlayer) -> void:
	## Şut olmayan top (orta, ara pası, seken top) kaleciye geldi.
	var v := ball.vel.length()
	var p := 0.72 + 0.27 * k.keeping / 100.0 - 0.012 * maxf(0.0, v - 12.0)
	if ball.pos.z > 1.6:
		p -= 0.08 * clampf((3.0 - nearest_opp_dist(k.pos, k.team)) / 3.0, 0.0, 1.0)
	if ball.last_team != k.team:
		_on_possession_change(k.team)
	for q in players:
		q.offside_flag = false
	ball.is_shot = false
	ball.intended = null
	ball.kick_id += 1
	if rng.randf() < p:
		ball.vel = Vector3.ZERO
		ball.owner = k
		ball.last_touch = k
		ball.last_team = k.team
		ball.held = true
		k.hold_t = float(kp.hold_time)
		k.state = St.HOLD
		k.kick_buf = {}
		_chain_touch(k)
		events.append({"t": "save", "p": k, "catch": true, "collect": true})
	else:
		var out := Vector2(teams[k.team].dir, rng.randf_range(-1.0, 1.0)).normalized() * rng.randf_range(2.5, 5.0)
		ball.vel = Vector3(out.x, out.y, 1.5)
		ball.last_touch = k
		ball.last_team = k.team
		ball.kick_type = "parry"
		ball.touch()
		k.no_touch_t = 0.4
		_chain_touch(k)
		events.append({"t": "fumble", "p": k})


# ====================================================================== saha sınırı, gol

func _bounds() -> void:
	var x := ball.pos.x
	var y := ball.pos.y
	if absf(x) > Pitch.HL:
		var side := signf(x)
		var px := ball.prev_pos.x
		var f := 1.0
		if x != px:
			f = clampf((side * Pitch.HL - px) / (x - px), 0.0, 1.0)
		var yc := lerpf(ball.prev_pos.y, y, f)
		var zc := lerpf(ball.prev_pos.z, ball.pos.z, f)
		if absf(yc) < Pitch.GOAL_HW + 0.13 and zc < Pitch.GOAL_H + 0.13:
			if absf(yc) > Pitch.GOAL_HW - 0.1 or zc > Pitch.GOAL_H - 0.1:
				# direk / üst direk
				ball.pos = Vector3(side * (Pitch.HL - 0.2), yc, minf(zc, Pitch.GOAL_H))
				ball.vel.x = -ball.vel.x * 0.5
				ball.vel.y = ball.vel.y * 0.6 + signf(yc) * rng.randf_range(0.0, 3.0)
				if zc > Pitch.GOAL_H - 0.1:
					ball.vel.z = -absf(ball.vel.z) * 0.4
				ball.is_shot = false
				ball.kick_type = "deflect"
				ball.kick_id += 1
				ball.touch()
				events.append({"t": "post"})
				return
			_goal(int(side))
			return
		var def_team := 0 if teams[0].dir == -int(side) else 1
		if ball.last_team == def_team:
			teams[1 - def_team].stats.corners += 1
			start_restart("corner", 1 - def_team, Vector2(side * (Pitch.HL - 0.4), signf(yc) * (Pitch.HW - 0.4)))
		else:
			if ball.owner != null:
				teams[ball.last_team].stats.dribble_out += 1
			if not ball.is_shot and ball.kick_type != "shot":
				teams[ball.last_team].stats.ft_out += 1
			start_restart("goal_kick", def_team, Vector2(side * (Pitch.HL - Pitch.SIX_L), signf(yc) * 4.5))
	elif absf(y) > Pitch.HW:
		if ball.owner != null:
			teams[ball.last_team].stats.dribble_out += 1
		start_restart("throw_in", 1 - ball.last_team, Vector2(clampf(x, -Pitch.HL + 1.0, Pitch.HL - 1.0), signf(y) * Pitch.HW))


func _goal(side: int) -> void:
	var st := 0 if teams[0].dir == side else 1
	var t := teams[st]
	t.score += 1
	var scorer: SimPlayer = ball.last_touch
	var own := scorer == null or scorer.team != st
	var assist: SimPlayer = null
	if not own:
		scorer.st.goals += 1
		if shot_from_box:
			t.stats.goals_box += 1
		if chain_team == st and chain.size() >= 2:
			var c: SimPlayer = chain[chain.size() - 2]
			if c != scorer and c.team == st:
				assist = c
				c.st.assists += 1
	var gk := teams[1 - st].keeper()
	if gk != null:
		gk.st.conceded += 1
	log.append({"type": "goal", "min": minute(), "team": st, "uid": (scorer.uid if scorer != null else -1),
		"name": (scorer.name if scorer != null else "?"), "own": own,
		"assist_uid": (assist.uid if assist != null else -1), "assist": (assist.name if assist != null else "")})
	events.append({"t": "goal", "team": st, "p": scorer, "own": own})
	phase = Ph.GOAL
	goal_t = float(opts.get("goal_pause", 3.2))
	ball.owner = null
	ball.is_shot = false
	shot = {}
	pending_foul = {}
	kickoff_team = 1 - st
	for p in players:
		p.kick_buf = {}
		p.run_t = 0.0
		if p.on_pitch and p.state != St.DOWN and p.state != St.DIVE:
			p.state = St.CELEBRATE if (p.team == st) else St.NORMAL
		p.use_target = true
		p.arrive_slow = true
		p.want_sprint = false
		if p.team == st and not own and scorer != null:
			p.target = scorer.pos + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
			if p == scorer:
				p.target = Vector2(scorer.pos.x * 0.8, signf(scorer.pos.y + 0.01) * (Pitch.HW - 3.0))
				p.want_sprint = true
		else:
			p.target = p.pos


func _tick_goal() -> void:
	goal_t -= DT
	for p in players:
		_update_player(p, DT, true)
	ball.step(DT)
	# ağda dur. Gol kararı verildikten sonra çalışır; yalnızca top kalenin içinde kalır.
	# Ağa değme anı görünüme "net" olayı olarak bildirilir (ağ esnemesi yalnızca görseldir).
	ball.vel.x *= 0.9
	ball.vel.y *= 0.9
	var v0 := ball.vel.length()
	var hit := false
	var lim_x := Pitch.HL + 1.8
	if absf(ball.pos.x) > lim_x:
		ball.pos.x = signf(ball.pos.x) * lim_x
		if ball.vel.x * signf(ball.pos.x) > 0.0:
			ball.vel.x *= -0.15
			hit = true
	if absf(ball.pos.y) > Pitch.GOAL_HW - 0.11:
		ball.pos.y = signf(ball.pos.y) * (Pitch.GOAL_HW - 0.11)
		if ball.vel.y * signf(ball.pos.y) > 0.0:
			ball.vel.y *= -0.15
			hit = true
	var inside := absf(ball.pos.x) > Pitch.HL
	if inside:
		var u := clampf((absf(ball.pos.x) - Pitch.HL) / 2.0, 0.0, 1.0)
		var roof := lerpf(Pitch.GOAL_H, Pitch.GOAL_H * 0.75, u) - 0.11
		if ball.pos.z > roof:
			ball.pos.z = roof
			if ball.vel.z > 0.0:
				ball.vel.z *= -0.2
				hit = true
	if hit and v0 > 1.2 and inside:
		events.append({"t": "net", "pos": ball.pos, "v": v0})
	if goal_t <= 0.0:
		for p in players:
			if p.state == St.CELEBRATE:
				p.state = St.NORMAL
		start_restart("kickoff", kickoff_team, Vector2.ZERO)
		restart["t"] = 0.9


func minute() -> int:
	return int(clock / 60.0) + 1


# ====================================================================== duran toplar

func start_restart(type: String, team: int, pos: Vector2) -> void:
	phase = Ph.DEAD
	_ai_subs()
	_apply_pending_subs()
	restart = {"type": type, "team": team, "pos": pos, "t": 0.0, "ready": false, "placed": false, "taker": null, "wait": 0.0}
	ball.owner = null
	ball.held = false
	ball.intended = null
	ball.is_shot = false
	shot = {}
	pending_foul = {}
	for p in players:
		p.kick_buf = {}
		p.run_t = 0.0
		p.offside_flag = false
		p.hold_t = 0.0
		if p.state == St.HOLD or p.state == St.KICK or p.state == St.JUMP or p.state == St.CELEBRATE:
			p.state = St.NORMAL
			p.z = 0.0
	events.append({"t": "whistle", "type": type})


func _place_restart() -> void:
	restart["placed"] = true
	var pos: Vector2 = restart["pos"]
	ball.pos = Vector3(pos.x, pos.y, 0.0)
	ball.prev_pos = ball.pos
	ball.vel = Vector3.ZERO
	ball.spin = 0.0
	ball.touch()
	ai.setpiece_positions(restart)


func _tick_dead() -> void:
	restart["t"] += DT
	var t: float = restart["t"]
	if t < 0.9:
		for p in players:
			_update_player(p, DT, false)
		if not ball.held:
			ball.step(DT)
			ball.pos.x = clampf(ball.pos.x, -Pitch.HL - 4.0, Pitch.HL + 4.0)
			ball.pos.y = clampf(ball.pos.y, -Pitch.HW - 4.0, Pitch.HW + 4.0)
		return
	if not restart["placed"]:
		_place_restart()
	var taker: SimPlayer = restart["taker"]
	for p in players:
		if p.state == St.DOWN or p.state == St.STUN or p.state == St.SLIDE or p.state == St.DIVE:
			p.state = St.NORMAL
			p.z = 0.0
		_update_player(p, DT, true)
	_collide_players()
	var pos: Vector2 = restart["pos"]
	if not restart["ready"]:
		ball.pos = Vector3(pos.x, pos.y, 0.0)
		ball.vel = Vector3.ZERO
		var min_wait := 1.9
		var rt: String = restart["type"]
		if rt == "corner" or rt == "free_kick" or rt == "penalty":
			min_wait = 2.8
		var all_set := true
		if t > min_wait:
			for p in players:
				if p.on_pitch and p.pos.distance_to(p.target) > 4.0 and p.target.distance_to(pos) < 30.0:
					all_set = false
					break
		if (t > min_wait and all_set and taker.pos.distance_to(taker.target) < 0.8) or t > 5.0:
			for p in players:
				if p.on_pitch and p.pos.distance_to(p.target) > 1.0:
					p.pos = p.target
				p.vel = Vector2.ZERO
			restart["ready"] = true
			restart["wait"] = 0.0
			taker.state = St.HOLD
			var look := (Vector2(teams[taker.team].dir * 20.0, 0.0) - taker.pos)
			if rt == "throw_in":
				look = Vector2(0.0, -signf(pos.y))
			elif rt == "corner" or rt == "penalty" or rt == "free_kick":
				look = Vector2(teams[taker.team].dir * Pitch.HL, 0.0) - taker.pos
			taker.facing = look.normalized()
			ball.owner = taker
			ball.last_touch = taker
			if ball.last_team != taker.team:
				ball.last_team = taker.team
			ball.held = true
			chain = [taker]
			chain_team = taker.team
			if taker.team == user_team:
				user_player = taker
			events.append({"t": "restart_ready", "type": rt})
	else:
		restart["wait"] += DT
		_pin_ball(taker)
		var is_user: bool = taker.team == user_team and not opts.get("auto_restarts", false)
		if is_user:
			if user_move.length() > 0.3:
				var nf := user_move.normalized()
				if restart["type"] == "throw_in":
					# sahaya doğru yarım düzlemle sınırla
					var inward := -signf(pos.y)
					if nf.y * inward < 0.1:
						nf = Vector2(nf.x, inward * 0.15).normalized()
				taker.facing = nf
			if restart["wait"] > 12.0:
				ai.take_restart(restart)
		elif restart["wait"] > 0.75:
			ai.take_restart(restart)


# ====================================================================== tahmin

## Oyuncunun topa tahmini erişim süresi; icpt_pt / icpt_z yan çıktıdır.
func calc_intercept(p: SimPlayer, maxz: float = 2.2) -> float:
	ball.ensure_pred()
	var sp := max_speed(p, true)
	var n := ball.pred.size()
	var px := p.pos.x
	var py := p.pos.y
	for i in n:
		var q := ball.pred[i]
		if q.z > maxz:
			continue
		var t := (i + 1) * 0.1
		var dx := q.x - px
		var dy := q.y - py
		var d := sqrt(dx * dx + dy * dy) - 0.75
		if d <= 0.0 or d / sp + 0.15 <= t:
			icpt_pt = Vector2(q.x, q.y)
			icpt_z = q.z
			return maxf(t * 0.5, maxf(d, 0.0) / sp)
	var last := ball.pred[n - 1]
	icpt_pt = Vector2(last.x, last.y)
	icpt_z = last.z
	return icpt_pt.distance_to(p.pos) / sp + 0.15


## Kullanıcı alıcısının pas karşılama noktası: erişilebilen ilk nokta değil, topun ilk
## dokunuşta kontrol edilebilecek hıza düştüğü ilk erişilebilir nokta (yoksa icpt_pt değişmez).
func _receive_point(p: SimPlayer) -> void:
	ball.ensure_pred()
	var thr: float = (float(ct.first_touch_speed_ok) + float(ct.first_touch_speed_ctl) * p.control / 100.0) * 0.85
	var sp := max_speed(p, true)
	var n := ball.pred.size()
	for i in range(1, n):
		var q := ball.pred[i]
		if q.z > 2.2:
			continue
		var pr := ball.pred[i - 1]
		if Vector2(q.x - pr.x, q.y - pr.y).length() / 0.1 > thr:
			continue
		var t := (i + 1) * 0.1
		var d := Vector2(q.x, q.y).distance_to(p.pos) - 0.75
		if d <= 0.0 or d / sp + 0.15 <= t:
			icpt_pt = Vector2(q.x, q.y)
			icpt_z = q.z
			return


# ====================================================================== kullanıcı

func user_context() -> String:
	if user_team < 0:
		return "none"
	if phase == Ph.DEAD:
		if restart.get("ready", false) and restart["taker"].team == user_team:
			return "restart"
		return "wait"
	if ball.owner != null:
		return "attack" if ball.owner.team == user_team else "defend"
	if ball.last_team == user_team and (ball.intended != null or ball.flight_t < 1.2):
		return "attack"
	if user_player != null:
		var tu := calc_intercept(user_player)
		var best := 99.0
		for q in teams[1 - user_team].players:
			if q.on_pitch:
				best = minf(best, calc_intercept(q))
		if tu <= best + 0.1 and tu < 1.0:
			return "attack"
	return "defend"


func _apply_user() -> void:
	if user_team < 0:
		return
	var t := teams[user_team]
	if user_player == null or not user_player.on_pitch:
		_auto_switch(true)
		if user_player == null:
			return
	if switch_mode == "auto" and switch_cd <= 0.0:
		_auto_switch(false)
	elif switch_mode == "mixed" and switch_cd <= 0.0 and phase == Ph.PLAY and ball.owner == null and not ball.held \
			and not (ball.intended != null and ball.intended.team == user_team):
		# karma: serbest topta başka bir oyuncu belirgin biçimde daha önce ulaşacaksa ona geç
		_loose_ball_switch()
	var p := user_player
	var mvv := user_move
	if pass_lock_t > 0.0:
		# Pas atıldıktan sonra parmak pas yönünde HİÇ oynamadan duruyorsa alıcı topa gelir
		# (pası veren yönü, alıcı için bir komut değildir). Joystick'te en küçük yeni hareket
		# (yön > pass_lock_deg ya da büyüklük değişimi) ya da bırakma kilidi hemen açar.
		pass_lock_t -= DT
		if ball.owner == p or mvv.length() < 0.15 or ball.intended != p:
			pass_lock_t = 0.0
		elif mvv.normalized().dot(pass_lock_dir) > cos(deg_to_rad(float(ct.get("pass_lock_deg", 20.0)))) \
				and absf(minf(1.0, mvv.length()) - pass_lock_mag) < 0.25:
			mvv = Vector2.ZERO
		else:
			pass_lock_t = 0.0
	if p.state == St.NORMAL or p.state == St.KICK or p.state == St.JUMP:
		if mvv.length() > 0.15:
			p.use_target = false
			p.want_dir = mvv.limit_length(1.0)
			p.want_sprint = user_sprint
			p.arrive_slow = false
		else:
			var auto := false
			if ball.owner != p and pass_assist > 0 and not ball.held:
				# yalnızca kendisine gelen pası karşılar; serbest topa kendiliğinden yürümez
				if ball.intended == p:
					var ti := calc_intercept(p, 2.3)
					if ti < 3.0:
						_receive_point(p)
						p.target = icpt_pt
						p.use_target = true
						p.arrive_slow = false
						p.want_sprint = true
						auto = true
			if not auto:
				p.use_target = false
				p.want_dir = Vector2.ZERO
				p.want_sprint = false


func _auto_switch(force: bool) -> void:
	if user_team < 0:
		return
	var t := teams[user_team]
	if ball.owner != null and ball.owner.team == user_team:
		user_player = ball.owner
		return
	var best: SimPlayer = null
	var best_t := 1e9
	var cur_t := 1e9
	for q in t.players:
		if not q.on_pitch or q.is_gk:
			continue
		var tt: float
		if ball.owner != null:
			# top rakipte: kaleyle top arasına en çabuk girebilecek oyuncu
			var goal := Vector2(-t.dir * Pitch.HL, 0.0)
			var pt := ball.xy() + (goal - ball.xy()).normalized() * 2.0 + ball.owner.vel * 0.3
			tt = q.pos.distance_to(pt) / max_speed(q, true)
		else:
			tt = calc_intercept(q)
		if q.state != St.NORMAL:
			tt += 1.0
		if q == user_player:
			cur_t = tt
		if tt < best_t:
			best_t = tt
			best = q
	if best == null:
		return
	if force or user_player == null or best_t < cur_t * 0.72:
		if user_player != best:
			user_player = best
			switch_cd = 0.9


func _loose_ball_switch() -> void:
	var t := teams[user_team]
	var cur := 99.0
	if user_player != null and user_player.on_pitch:
		cur = calc_intercept(user_player)
	if cur < 1.2:
		return
	var best: SimPlayer = null
	var best_t := 1e9
	for q in t.players:
		if not q.on_pitch or q.is_gk or q == user_player or q.state != St.NORMAL:
			continue
		var tt := calc_intercept(q)
		if tt < best_t:
			best_t = tt
			best = q
	if best != null and best_t < cur * 0.6 and best_t + 0.7 < cur:
		user_player = best
		switch_cd = 1.0


func user_switch() -> void:
	if user_team < 0 or phase != Ph.PLAY:
		return
	var t := teams[user_team]
	var best: SimPlayer = null
	var best_t := 1e9
	var goal := Vector2(-t.dir * Pitch.HL, 0.0)
	# joystick bir yön gösteriyorsa: o yöndeki, topla ilgili (top çevresinde) oyuncuya geç
	var jd := user_move
	var from := user_player.pos if user_player != null else ball.xy()
	if jd.length() > 0.45:
		jd = jd.normalized()
		for q in t.players:
			if not q.on_pitch or q.is_gk or q == user_player:
				continue
			var to := q.pos - from
			var d := to.length()
			if d < 1.0 or q.pos.distance_to(ball.xy()) > 38.0:
				continue
			var ang := absf(rad_to_deg(jd.angle_to(to)))
			if ang > 55.0:
				continue
			var sc := ang * 0.06 + d * 0.05 + q.pos.distance_to(ball.xy()) * 0.04
			if sc < best_t:
				best_t = sc
				best = q
	if best == null:
		best_t = 1e9
		for q in t.players:
			if not q.on_pitch or q.is_gk or q == user_player:
				continue
			var tt: float
			if ball.owner != null:
				var pt := ball.xy() + (goal - ball.xy()).normalized() * 2.0
				tt = q.pos.distance_to(pt) / max_speed(q, true)
				# topun gerisinde (kendi kalesinden uzak tarafta) kalan oyuncu daha az uygundur
				if (q.pos - ball.xy()).dot(goal - ball.xy()) < 0.0:
					tt += 0.6
			else:
				tt = calc_intercept(q)
			if tt < best_t:
				best_t = tt
				best = q
	if best != null:
		user_player = best
		switch_cd = 1.2


## Sade kontrol şemasında havadan top: hücumun son üçte birinde kanattan (ceza sahası
## genişliğinin dışından) orta, diğer yerlerde uzun / havadan pas. Konuma bağlı ve öngörülebilir.
func air_kind(p: SimPlayer) -> String:
	var a := p.pos.x * teams[p.team].dir
	if a > Pitch.HL - 32.0 and absf(p.pos.y) > Pitch.BOX_HW - 6.0:
		return "cross"
	return "lob"


## İki düğmeli düzende ŞUT ↑ kaydırma: rakip ceza sahası önünde / içinde aşırtma şut,
## son bölgede kanattan orta, diğer yerlerde uzun top. Konuma bağlı ve düğmede yazılı.
func air_action(p: SimPlayer) -> String:
	if p == null:
		return "cross"
	var t := teams[p.team]
	if phase == Ph.DEAD and restart.get("ready", false):
		var rt: String = restart.get("type", "")
		if rt == "corner" or rt == "free_kick" and p.pos.x * t.dir > Pitch.HL - 40.0:
			return "cross"
		if rt == "penalty":
			return "chip"
		return "lob"
	var goal := Vector2(t.dir * Pitch.HL, 0.0)
	if p.pos.distance_to(goal) < 24.0 and absf(p.pos.y) < Pitch.BOX_HW + 2.0:
		return "chip"
	return air_kind(p)


func user_air(power: float) -> void:
	var p := user_player
	if p == null:
		return
	var a := air_action(p)
	if a == "chip":
		user_shot(power, "chip")
	else:
		user_pass(a, power)


func user_pass(kind: String, power: float) -> void:
	var p := user_player
	if p == null:
		return
	if kind == "air":
		kind = air_kind(p)
	var cmd := {"c": "pass", "kind": kind, "dir": user_move, "power": power}
	if phase == Ph.DEAD:
		if restart.get("ready", false) and restart["taker"] == p:
			if restart["type"] == "throw_in":
				cmd["throw"] = true
				if user_move.length() < 0.2:
					cmd["dir"] = p.facing
			_exec_cmd(p, cmd, false)
		return
	request_kick(p, cmd)


func user_shot(power: float, mod: String) -> void:
	var p := user_player
	if p == null:
		return
	var cmd := {"c": "shot", "power": power, "aim": user_move, "mod": mod, "assist": pass_assist}
	if phase == Ph.DEAD:
		if restart.get("ready", false) and restart["taker"] == p and restart["type"] != "throw_in":
			if user_move.length() < 0.2:
				cmd["aim"] = p.facing
			_exec_cmd(p, cmd, false)
		return
	request_kick(p, cmd)


func user_aftertouch(v: Vector2, dt: float) -> void:
	## Vuruştan hemen sonra joystick ile falso (ilk 0.5 sn).
	if user_player == null and ball.kicker == null:
		return
	if ball.kicker == null or ball.kicker.team != user_team or ball.owner != null:
		return
	if ball.flight_t > 0.5 or ball.pos.z < 0.05 and not ball.is_shot:
		return
	if not (ball.is_shot or ball.kick_type == "lob" or ball.kick_type == "cross"):
		return
	var hv := ball.vxy()
	if hv.length() < 3.0 or v.length() < 0.3:
		return
	var lat := hv.normalized().cross(v.normalized())   # + : sağa
	ball.spin = clampf(ball.spin + lat * 26.0 * dt, -9.0, 9.0)
	if absf(lat) > 0.3 and ball.is_shot and not shot.is_empty() and not shot["resolved"]:
		# falso şutun yolunu değiştirir: kaleci planını tazele
		var keep_t0: float = shot["t0"]
		var shooter: SimPlayer = shot["shooter"]
		var was_on: bool = shot["on_target"]
		var dived: bool = shot["dived"]
		var react: float = shot.get("react", 0.2)
		if was_on:
			shooter.st.on_target -= 1
			teams[shooter.team].stats.on_target -= 1
		var el := real_t - keep_t0
		_plan_shot(shooter)
		events.pop_back()
		shot["t0"] = keep_t0
		shot["dived"] = dived
		shot["react"] = react
		if shot["t_k"] != INF:
			shot["t_k"] += el
		if shot["t_goal"] != INF:
			shot["t_goal"] += el


func user_tackle() -> void:
	if user_player != null and phase == Ph.PLAY:
		cmd_tackle(user_player)


func user_slide() -> void:
	if user_player != null and phase == Ph.PLAY:
		cmd_slide(user_player, user_move if user_move.length() > 0.3 else Vector2.ZERO)


func user_skill() -> void:
	if user_player != null and phase == Ph.PLAY:
		cmd_skill(user_player, user_move)


# ====================================================================== değişiklik, penaltılar

func substitute(team: int, out_idx: int, bench_idx: int) -> bool:
	var t := teams[team]
	if t.subs_left <= 0 or bench_idx < 0 or bench_idx >= t.bench.size():
		return false
	if phase == Ph.PLAY:
		return false
	var old := t.players[out_idx]
	if not old.on_pitch:
		return false
	var pd: Dictionary = t.bench[bench_idx]
	var slots := Formations.slots(t.formation)
	var np := _make_player(pd, slots[out_idx], team, out_idx)
	np.is_gk = old.is_gk
	np.line = old.line
	np.role = old.role
	np.pos = old.pos
	np.prev_pos = old.pos
	np.target = old.target
	np.set_meta("sub_in_min", minute())
	old.set_meta("sub_out_min", minute())
	t.bench.remove_at(bench_idx)
	t.players[out_idx] = np
	players[old.gid] = np
	t.subs_left -= 1
	if not has_meta("subbed"):
		set_meta("subbed", [])
	get_meta("subbed").append(old)
	if user_player == old:
		user_player = np
	if restart.get("taker") == old:
		restart["taker"] = np
	log.append({"type": "sub", "min": minute(), "team": team, "out": old.name, "in": np.name, "out_uid": old.uid, "in_uid": np.uid})
	return true


## Değişikliği sıraya alır; ilk duran topta (ya da devre arasında) uygulanır.
func queue_sub(team: int, out_uid: int, in_uid: int) -> bool:
	var t := teams[team]
	var queued := 0
	for q in pending_subs:
		if int(q["team"]) == team:
			queued += 1
			if int(q["out_uid"]) == out_uid or int(q["in_uid"]) == in_uid:
				return false
	if t.subs_left - queued <= 0:
		return false
	pending_subs.append({"team": team, "out_uid": out_uid, "in_uid": in_uid})
	if phase != Ph.PLAY:
		_apply_pending_subs()
	return true


func _apply_pending_subs() -> void:
	if pending_subs.is_empty():
		return
	var rest: Array = []
	for q in pending_subs:
		var t := teams[int(q["team"])]
		var oi := -1
		for i in t.players.size():
			if t.players[i].uid == int(q["out_uid"]) and t.players[i].on_pitch:
				oi = i
		var bi := -1
		for i in t.bench.size():
			if int(t.bench[i].get("uid", -1)) == int(q["in_uid"]):
				bi = i
		if oi >= 0 and bi >= 0:
			if substitute(int(q["team"]), oi, bi):
				events.append({"t": "sub", "team": int(q["team"])})
	pending_subs = rest


## Yapay zekâ değişikliği: 55. dakikadan sonra yorulan oyuncuyu aynı hattan yedekle değiştirir.
func _ai_subs() -> void:
	if clock < 55.0 * 60.0:
		return
	for t in teams:
		if t.is_user or t.subs_left <= 0:
			continue
		var made := 0
		for p in t.players:
			if made >= 2 or t.subs_left - made <= 0:
				break
			if not p.on_pitch or p.is_gk or p.stamina > 0.42:
				continue
			var grp := TeamFactory.role_group(p.role)
			var best := -1
			for i in t.bench.size():
				var bd: Dictionary = t.bench[i]
				var bg := TeamFactory.role_group(bd.get("role", "MC"))
				var same_line := (grp in ["DC", "DW"] and bg in ["DC", "DW"]) or (grp in ["DM", "MC", "AM"] and bg in ["DM", "MC", "AM"]) or (grp in ["W", "FW"] and bg in ["W", "FW"])
				if bg == grp or (best < 0 and same_line):
					best = i
					if bg == grp:
						break
			if best >= 0:
				var taken := false
				for q in pending_subs:
					if int(q["in_uid"]) == int(t.bench[best].get("uid", -1)):
						taken = true
				if not taken:
					pending_subs.append({"team": t.index, "out_uid": p.uid, "in_uid": int(t.bench[best].get("uid", -1))})
					made += 1


## Maç içinde diziliş değiştirir; oyuncular sıralarını korur, yeni yuvalara yerleşir.
func set_formation(team: int, fname: String) -> void:
	var t := teams[team]
	t.formation = fname
	var slots := Formations.slots(fname)
	for i in t.players.size():
		var p := t.players[i]
		if p.is_gk and i != 0:
			continue
		var sl: Array = slots[i]
		if i == 0 and not p.is_gk:
			continue
		p.role = sl[0]
		p.line = sl[1]
		p.slot_u = sl[2]
		p.slot_v = sl[3]
		p.sup_valid = false


func all_participants() -> Array:
	var a: Array = []
	for p in players:
		a.append(p)
	if has_meta("subbed"):
		for p in get_meta("subbed"):
			a.append(p)
	return a


func _run_shootout() -> void:
	## Penaltı serisi (şimdilik hesapla çözülür; görsel oynatma sonraki aşamada).
	var res := [0, 0]
	var kicks_log: Array = []
	var order := [[], []]
	for ti in 2:
		var arr: Array = []
		for p in teams[ti].players:
			if p.on_pitch:
				arr.append(p)
		arr.sort_custom(func(a, b): return a.finishing > b.finishing)
		order[ti] = arr
	var i := 0
	while true:
		for ti in 2:
			var arr2: Array = order[ti]
			var kicker: SimPlayer = arr2[i % arr2.size()]
			var gk := teams[1 - ti].keeper()
			var pg := 0.76 + 0.0025 * (kicker.finishing - 60.0) - 0.0022 * ((gk.keeping if gk != null else 30.0) - 60.0)
			var ok := rng.randf() < clampf(pg, 0.5, 0.92)
			if ok:
				res[ti] += 1
			kicks_log.append({"team": ti, "name": kicker.name, "ok": ok})
		i += 1
		if i >= 5 and res[0] != res[1]:
			break
		if i < 5:
			var rem := 5 - i
			if res[0] > res[1] + rem or res[1] > res[0] + rem:
				break
		if i > 40:
			break
	shootout = {"score": res, "kicks": kicks_log, "winner": (0 if res[0] > res[1] else 1)}
	log.append({"type": "shootout", "score": res})
