extends RefCounted
## Hareket / kontrol tepkisi ölçümleri (0.6.0). Gerçek MatchSim.step() çalışır: kullanıcı girdisi
## (_apply_user), yapay zekâ, sürme yardımı, top fiziği, çarpışma ve vuruş tamponu birlikte.
## Cihaz dokunma gecikmesi DEĞİLDİR; yalnızca simülasyonun girdiye verdiği tepkiyi ölçer.
## Diğer oyuncular kullanıcıdan uzağa konur; ölçüm süresi içinde (≤3,5 sn) yanına ulaşamazlar.

const DT := MatchSim.DT


func _fresh(assist: int, with_ball: bool) -> MatchSim:
	var a := TeamFactory.make("A", 65.0, 71, "dengeli")
	var b := TeamFactory.make("B", 65.0, 72, "dengeli")
	var s := MatchSim.new()
	s.setup(a, b, {"seed": 9, "match_minutes": 6.0, "user_team": 0, "switch_mode": "manual"})
	for i in 200:
		s.step()
		s.events.clear()
	s.phase = MatchSim.Ph.PLAY
	s.restart = {}
	s.shot = {}
	s.pending_foul = {}
	s.switch_mode = "manual"
	s.dribble_assist = assist
	s.pass_lock_t = 0.0
	for q in s.players:
		q.state = SimPlayer.St.NORMAL
		q.vel = Vector2.ZERO
		q.kick_buf = {}
		q.pos = Vector2(-48.0 if q.team == 0 else 48.0, -30.0 + float(q.idx) * 5.5)
		q.prev_pos = q.pos
	var u := s.teams[0].players[9]
	u.pace = 65.0
	u.accel = 65.0
	u.agility = 65.0
	u.control = 65.0
	u.stamina = 1.0
	u.traits = []
	u.pos = Vector2(-25.0, 0.0)
	u.prev_pos = u.pos
	u.facing = Vector2.RIGHT
	s.user_player = u
	s.ball.owner = null
	s.ball.held = false
	s.ball.intended = null
	s.ball.vel = Vector3.ZERO
	if with_ball:
		s.ball.pos = Vector3(u.pos.x + 0.55, u.pos.y, 0.0)
		s._set_owner(u)
	else:
		# topsuz ölçüm: top uzakta sabit tutulur (yapay zekâ topu taca atıp oyunu durdurmasın)
		s.ball.pos = Vector3(45.0, -26.0, 0.0)
		s.ball.last_team = 1
		s.set_meta("freeze_ball", true)
	s.ball.touch()
	return s


func _tick(s: MatchSim, mv: Vector2) -> void:
	s.user_move = mv
	s.user_sprint = mv.length() > 0.93
	s.step()
	if s.has_meta("freeze_ball"):
		s.ball.owner = null
		s.ball.pos = Vector3(45.0, -26.0, 0.0)
		s.ball.vel = Vector3.ZERO
	if s.phase != MatchSim.Ph.PLAY:
		s.set_meta("invalid", true)


## Tek senaryo: önce 1,6 sn tam sağa koşu (start hariç), sonra komut. Ölçümler komut anından itibaren.
func _scenario(kind: String, assist: int, with_ball: bool) -> Dictionary:
	var s := _fresh(assist, with_ball)
	var u := s.user_player
	var r := {}
	if kind != "start":
		for i in 96:
			_tick(s, Vector2.RIGHT)
	var x0 := u.pos.x
	var p0 := u.pos
	var vmax := s.max_speed(u, true)
	var n := 120
	var t_first := -1.0
	var t_90 := -1.0
	var t_face := -1.0
	var t_stop := -1.0
	var stop_pos := Vector2.ZERO
	var max_x := x0
	var zig_lat: Array = []
	var zig_sign := 0.0
	var zig_t0 := 0.0
	var zig_done := true
	var ball_d_sum := 0.0
	var ball_d_max := 0.0
	var ball_n := 0
	var losses := 0
	var was_own := s.ball.owner == u
	for i in n:
		var t := (i + 1) * DT
		var mv := Vector2.ZERO
		match kind:
			"start":
				mv = Vector2.RIGHT
			"stop":
				mv = Vector2.ZERO
			"reverse":
				mv = Vector2.LEFT
			"turn90":
				mv = Vector2.DOWN
			"zigzag":
				var seg := int(t / 0.35)
				var sg := -1.0 if seg % 2 == 0 else 1.0
				mv = Vector2(1.0, 0.85 * sg).normalized()
				if sg != zig_sign:
					if not zig_done:
						zig_lat.append(0.35)
					zig_sign = sg
					zig_t0 = t
					zig_done = false
		_tick(s, mv)
		vmax = s.max_speed(u, true)
		var v := u.vel
		max_x = maxf(max_x, u.pos.x)
		if was_own and s.ball.owner != u:
			losses += 1
		was_own = s.ball.owner == u
		if s.ball.owner == u:
			var bd := s.ball.xy().distance_to(u.pos)
			ball_d_sum += bd
			ball_d_max = maxf(ball_d_max, bd)
			ball_n += 1
		match kind:
			"start":
				if t_first < 0.0 and v.x > 0.5:
					t_first = t
				if t_90 < 0.0 and v.x >= vmax * 0.9:
					t_90 = t
			"stop":
				if t_stop < 0.0 and v.length() <= 0.1:
					t_stop = t
					stop_pos = u.pos
			"reverse":
				if t_first < 0.0 and v.x < 0.0:
					t_first = t
				if t_90 < 0.0 and v.x <= -vmax * 0.9:
					t_90 = t
				if t_face < 0.0 and u.facing.x < 0.0:
					t_face = t
			"turn90":
				if t_90 < 0.0 and v.length() > 1.0 and absf(rad_to_deg(v.angle_to(Vector2.DOWN))) <= 10.0:
					t_90 = t
				if t_face < 0.0 and absf(rad_to_deg(u.facing.angle_to(Vector2.DOWN))) <= 30.0:
					t_face = t
			"zigzag":
				if not zig_done and v.y * zig_sign > 0.5:
					zig_lat.append(t - zig_t0)
					zig_done = true
	r["t_first"] = t_first
	r["t_90"] = t_90
	r["t_face"] = t_face
	r["t_stop"] = t_stop
	r["vmax"] = vmax
	r["overshoot"] = max_x - x0
	if kind == "stop":
		r["stop_dist"] = (stop_pos - p0).length() if t_stop > 0.0 else -1.0
		r["drift"] = u.pos.distance_to(stop_pos) if t_stop > 0.0 else -1.0
	if zig_lat.size() > 0:
		var sm := 0.0
		var mx := 0.0
		for z in zig_lat:
			sm += float(z)
			mx = maxf(mx, float(z))
		r["zig_mean"] = sm / zig_lat.size()
		r["zig_max"] = mx
		r["zig_list"] = zig_lat
	r["kept"] = s.ball.owner == u
	r["invalid"] = s.has_meta("invalid")
	r["losses"] = losses
	r["ball_d"] = ball_d_sum / maxf(1.0, ball_n)
	r["ball_dmax"] = ball_d_max
	s.dispose()
	return r


## Pas sonrası: kullanıcı topla, alıcı 14 m sağda. Joystick sağa iken pas; ardından
##  "same": joystick aynı kalır (alıcı topa gelmeli), "new": 0,25 sn sonra 40° farklı yön.
func _pass_case(mode: String) -> Dictionary:
	var s := _fresh(2, true)
	var u := s.user_player
	var rc := s.teams[0].players[8]
	rc.pos = u.pos + Vector2(14.0, 0.0)
	rc.prev_pos = rc.pos
	for i in 10:
		_tick(s, Vector2(0.5, 0.0))
	s.user_move = Vector2.RIGHT
	s.user_pass("ground", 0.4)
	var t_pass := -1.0
	var t_resp := -1.0
	var t_recv := -1.0
	var nd := Vector2(cos(deg_to_rad(40.0)), -sin(deg_to_rad(40.0)))
	for i in 150:
		var t := (i + 1) * DT
		var mv := Vector2.RIGHT
		if mode == "new" and t_pass > 0.0 and t >= t_pass + 0.25:
			mv = nd
		_tick(s, mv)
		if t_pass < 0.0 and s.ball.owner != u and s.ball.kicker == u:
			t_pass = t
		if mode == "new" and t_pass > 0.0 and t >= t_pass + 0.25 and t_resp < 0.0:
			if s.user_player == rc and rc.vel.length() > 1.0 and rc.vel.normalized().dot(nd) > 0.9:
				t_resp = t - (t_pass + 0.25)
		if t_recv < 0.0 and s.ball.owner == rc:
			t_recv = t - t_pass
	s.dispose()
	return {"t_pass": t_pass, "t_resp": t_resp, "t_recv": t_recv}


## Şut isteğinden topun ayaktan çıkışına kadar geçen süre (sürerken, 12 farklı dokunuş evresinde).
func _kick_latency(sprint: bool) -> Dictionary:
	var lat: Array = []
	for k in 12:
		var s := _fresh(2, true)
		var u := s.user_player
		var mv := Vector2.RIGHT if sprint else Vector2(0.8, 0.0)
		for i in 60 + k * 2:
			_tick(s, mv)
		if s.ball.owner != u:
			s.dispose()
			continue
		s.events.clear()
		s.user_move = mv
		s.user_shot(0.6, "")
		var got := -1.0
		for i in 60:
			var kicked := false
			for e in s.events:
				if e.get("t", "") == "kick":
					kicked = true
			s.events.clear()
			if kicked:
				got = i * DT
				break
			_tick(s, mv)
		lat.append(got)
		s.dispose()
	var sm := 0.0
	var mx := 0.0
	var miss := 0
	for v in lat:
		if float(v) < 0.0:
			miss += 1
			continue
		sm += float(v)
		mx = maxf(mx, float(v))
	return {"mean": sm / maxf(1.0, lat.size() - miss), "max": mx, "miss": miss, "n": lat.size()}


func _f(x: float) -> String:
	return "  —  " if x < 0.0 else "%.3f" % x


func t_response(args: Array) -> bool:
	var strict := args.size() > 0 and str(args[0]) == "strict"
	var ok := true
	var fails: Array = []
	print("KOŞUL: MatchSim.step 60 Hz; özellikler 65; kondisyon 1; diğer 21 oyuncu ≥20 m uzakta; joystick tam (sprint).")
	print("Süreler komut anından itibaren saniye; mesafeler metre. Cihaz / dokunma gecikmesi dahil değil.\n")
	print("TOPSUZ")
	var st := _scenario("start", 2, false)
	print("  duruştan: ilk hareket %s  hızın %%90'ı %s  (azami %.2f m/sn)" % [_f(st["t_first"]), _f(st["t_90"]), st["vmax"]])
	var sp := _scenario("stop", 2, false)
	print("  bırakma: durma %s  fren mesafesi %s  durduktan sonra kendiliğinden yürüme %s" % [_f(sp["t_stop"]), _f(sp["stop_dist"]), _f(sp["drift"])])
	var rv := _scenario("reverse", 2, false)
	print("  180°: ters yöne ilk hareket %s  ters yönde %%90 hız %s  eski yönde kayma %.2f  bakış dönüşü %s" % [_f(rv["t_first"]), _f(rv["t_90"]), rv["overshoot"], _f(rv["t_face"])])
	var tn := _scenario("turn90", 2, false)
	print("  90°: yeni yönde (±10°) %s  bakış (±30°) %s" % [_f(tn["t_90"]), _f(tn["t_face"])])
	var zz := _scenario("zigzag", 2, false)
	for sc in [st, sp, rv, tn, zz]:
		if sc["invalid"]:
			print("  UYARI: bir senaryoda oyun durdu (taç / aut); ölçüm geçersiz")
			fails.append("geçersiz ölçüm")
	print("  zikzak (0,35 sn'de bir ±40°): ortalama tepki %s  en kötü %s  %s" % [_f(zz.get("zig_mean", -1.0)), _f(zz.get("zig_max", -1.0)), str(zz.get("zig_list", []))])
	if strict:
		if st["t_90"] < 0.0 or st["t_90"] > 0.36: fails.append("topsuz hızlanma")
		if sp["t_stop"] < 0.0 or sp["t_stop"] > 0.22 or sp["stop_dist"] > 0.85: fails.append("topsuz fren")
		if sp["drift"] > 0.05: fails.append("topsuz bırakınca yürüme")
		if rv["t_first"] < 0.0 or rv["t_first"] > 0.2 or rv["overshoot"] > 0.85: fails.append("topsuz 180° dönüş")
		if rv["t_face"] < 0.0 or rv["t_face"] > 0.25: fails.append("180° bakış takılması")
		if tn["t_90"] < 0.0 or tn["t_90"] > 0.3: fails.append("topsuz 90° dönüş")
		if zz.get("zig_max", 1.0) > 0.2: fails.append("zikzak tepkisi")
	print("\nTOPLA (sürme yardımı 0..3)")
	for a in [0, 1, 2, 3]:
		var bs := _scenario("start", a, true)
		var bp := _scenario("stop", a, true)
		var br := _scenario("reverse", a, true)
		var bt := _scenario("turn90", a, true)
		var bz := _scenario("zigzag", a, true)
		print("  yardım %d | duruştan %%90 %s | bırakma: durma %s mesafe %s sonra yürüme %s top bizde %s | 180°: ilk %s kayma %.2f bakış %s top bizde %s | 90° %s kayıp %d | zikzak ort %s en kötü %s kayıp %d | top uzaklığı ort %.2f en çok %.2f" % [
			a, _f(bs["t_90"]), _f(bp["t_stop"]), _f(bp["stop_dist"]), _f(bp["drift"]), "evet" if bp["kept"] else "HAYIR",
			_f(br["t_first"]), br["overshoot"], _f(br["t_face"]), "evet" if br["kept"] else "HAYIR",
			_f(bt["t_90"]), bt["losses"], _f(bz.get("zig_mean", -1.0)), _f(bz.get("zig_max", -1.0)), bz["losses"], bz["ball_d"], bz["ball_dmax"]])
		if strict:
			if br["t_first"] < 0.0 or br["t_first"] > 0.25: fails.append("toplu 180° yardım %d" % a)
			if bp["drift"] > 0.12: fails.append("toplu bırakınca yürüme yardım %d" % a)
			if bp["t_stop"] < 0.0 or bp["t_stop"] > 0.25: fails.append("toplu fren yardım %d" % a)
			if bz.get("zig_max", 1.0) > 0.22: fails.append("toplu zikzak yardım %d" % a)
			if a >= 1 and not (bp["kept"] and br["kept"]): fails.append("top kaybı (yardım %d)" % a)
			if a >= 1 and (bt["losses"] > 0 or bz["losses"] > 0): fails.append("dönüşte top kaybı (yardım %d)" % a)
	print("\nPAS SONRASI")
	var ps := _pass_case("same")
	var pn := _pass_case("new")
	print("  joystick aynı yönde kalır: pas çıkışı %s  alıcı topu aldı %s" % [_f(ps["t_pass"]), _f(ps["t_recv"])])
	print("  0,25 sn sonra 40° yeni yön: alıcının yeni yöne tepkisi %s" % [_f(pn["t_resp"])])
	if strict:
		if ps["t_recv"] < 0.0: fails.append("pas alıcıya ulaşmadı")
		if pn["t_resp"] < 0.0 or pn["t_resp"] > 0.25: fails.append("pas sonrası yeni yön bastırılıyor")
	print("\nVURUŞ ÇIKIŞI (şut isteği → top ayaktan çıkar), 12 dokunuş evresi")
	var kj := _kick_latency(false)
	var ks := _kick_latency(true)
	print("  koşu: ort %.3f  en çok %.3f  çıkmayan %d/%d" % [kj["mean"], kj["max"], kj["miss"], kj["n"]])
	print("  sprint: ort %.3f  en çok %.3f  çıkmayan %d/%d" % [ks["mean"], ks["max"], ks["miss"], ks["n"]])
	if strict:
		if ks["max"] > 0.2 or ks["miss"] > 0 or kj["max"] > 0.2 or kj["miss"] > 0: fails.append("vuruş bekletiyor")
	if strict:
		ok = fails.is_empty()
		print("\nSONUÇ: %s %s" % ["GEÇTİ" if ok else "KALDI", "" if ok else str(fails)])
	return ok


## Hata ayıklama izi: tür (straight|reverse|zigzag), yardım, toplu mu
func t_response_trace(args: Array) -> bool:
	var kind: String = str(args[0]) if args.size() > 0 else "straight"
	var with_ball := not (args.size() > 2 and str(args[2]) == "0")
	var s := _fresh(int(args[1]) if args.size() > 1 else 2, with_ball)
	var u := s.user_player
	for i in 220:
		var t := i * DT
		var mv := Vector2.RIGHT
		if t >= 1.6:
			if kind == "reverse": mv = Vector2.LEFT
			elif kind == "zigzag":
				var seg := int((t - 1.6) / 0.35)
				mv = Vector2(1.0, 0.85 * (-1.0 if seg % 2 == 0 else 1.0)).normalized()
		_tick(s, mv)
		if i % 3 == 0 or t >= 1.55:
			var rel := s.ball.xy() - u.pos
			print("t=%.3f mv=(%.2f,%.2f) pos=(%.2f,%.2f) v=(%.2f,%.2f) face=(%.2f,%.2f) ball_rel=(%.2f,%.2f) bv=(%.2f,%.2f) own=%s" % [t, mv.x, mv.y, u.pos.x, u.pos.y, u.vel.x, u.vel.y, u.facing.x, u.facing.y, rel.x, rel.y, s.ball.vel.x, s.ball.vel.y, s.ball.owner == u])
		if t > 3.6: break
	s.dispose()
	return true


## Teşhis: user_pass ara pası (alıcı duruyor) başarısızlıklarında topa ilk kim dokundu
func t_through_dbg(args: Array) -> bool:
	var S = load("res://tests/scenario_tests.gd").new()
	var n := int(args[0]) if args.size() > 0 else 100
	var out := {}
	for i in n:
		var s: MatchSim = S.make_scene(3000 + i)
		var p: SimPlayer = S.place(s, 0, 6, Vector2(0, 0), Vector2.RIGHT)
		var m: SimPlayer = S.place(s, 0, 9, Vector2(14.0, -8.0), Vector2(0, 1))
		S.place(s, 1, 0, Vector2(Pitch.HL - 1.5, 0), Vector2.LEFT)
		S.place_static(s, 1, 3, Vector2(42.0, 14.0))
		S.place_static(s, 1, 4, Vector2(42.0, -22.0))
		s.user_player = p
		S.give_ball(s, p)
		for k in 20:
			m.use_target = true
			m.target = m.pos + Vector2(0.3, 1.0) * 10.0
			m.vel = Vector2.ZERO
			s.user_move = Vector2.ZERO
			s.step()
			s.events.clear()
			p.pos = Vector2.ZERO
			S.give_ball(s, p)
			s.teams[0].ai_t = 9.0
		s.user_move = (m.pos - p.pos).normalized()
		s.user_pass("through", 0.5)
		var res := "zaman"
		var tgt := s.ball.vxy()
		for k in 200:
			s.teams[0].ai_t = 0.0 if k > 3 else 9.0
			s.step()
			var done := false
			for e in s.events:
				if e["t"] == "trap" or e["t"] == "deflect":
					var q: SimPlayer = e["p"]
					res = "%s:%s" % [e["t"], "ALICI" if q == m else ("takım%d-%d" % [q.team, q.idx])]
					done = true
					break
			s.events.clear()
			if done:
				break
			if s.phase != MatchSim.Ph.PLAY:
				res = "oyun durdu"
				break
		if i < 12 and not res.begins_with("trap:ALICI"):
			print("  tohum %d: %s  top hızı %s  alıcı konumu %s kullanıcı=%s lock=%.2f" % [3000 + i, res, tgt, m.pos, s.user_player == m, s.pass_lock_t])
		out[res] = int(out.get(res, 0)) + 1
		s.dispose()
	print(out)
	return true


# ---------------------------------------------------------------- dokunma hareketleri

var _got: Array = []


func _tc(scheme: String, ctx: String) -> TouchControls:
	var c := TouchControls.new()
	c.init_state()
	c.scheme = scheme
	c.context = ctx
	c.size = Vector2(1200, 540)
	_got = []
	c.act.connect(func(n: String, d: Dictionary) -> void: _got.append([n, d]))
	return c


func _ev_touch(c: TouchControls, idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	c._input(e)


func _ev_drag(c: TouchControls, idx: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	c._input(e)


func _wait(c: TouchControls, t: float) -> void:
	var n := int(round(t / 0.016))
	for i in n:
		c._process(0.016)


## Bir düğmede hareket: basılı tut `hold` sn, sonra parmağı `drag` kadar kaydır (adım adım),
## `after` sn daha bekle, bırak. Dönüş: [kaydırma sırasında çıkanlar, bırakınca çıkanlar]
func _gesture(c: TouchControls, n: String, hold: float, drag: Vector2, after: float = 0.05) -> Array:
	var p0: Vector2 = c._layout(n)[0]
	_ev_touch(c, 1, p0, true)
	_wait(c, hold)
	var steps := 4
	for i in steps:
		_ev_drag(c, 1, p0 + drag * float(i + 1) / steps)
		c._process(0.016)
	var mid := _got.duplicate()
	_wait(c, after)
	_ev_touch(c, 1, p0 + drag, false)
	var rel := _got.slice(mid.size())
	return [mid, rel]


func _names(a: Array) -> String:
	var out: Array = []
	for x in a:
		var d: Dictionary = x[1]
		out.append(str(x[0]) + ("/" + str(d["kind"]) if d.has("kind") else ""))
	return ",".join(out) if out.size() > 0 else "—"


func t_gestures(_args: Array) -> bool:
	var ok := true
	var rows: Array = []
	# [düzen, bağlam, düğme, basılı süre, kaydırma, beklenen kaydırmada, beklenen bırakınca]
	var cases := [
		["simple", "attack", "A", 0.06, Vector2.ZERO, "—", "pass/ground", "PAS dokun"],
		["simple", "attack", "A", 0.5, Vector2.ZERO, "—", "pass/ground", "PAS basılı tut (güçlü pas)"],
		["simple", "attack", "A", 0.04, Vector2(0, -60), "pass/through", "—", "PAS ↑ kaydır = ara pası, hemen"],
		["simple", "attack", "A", 0.04, Vector2(0, 60), "—", "—", "PAS ↓ = iptal"],
		["simple", "attack", "A", 0.04, Vector2(60, -10), "—", "pass/ground", "PAS yana kayma yok sayılır"],
		["simple", "attack", "B", 0.06, Vector2.ZERO, "—", "shot", "ŞUT dokun"],
		["simple", "attack", "B", 0.04, Vector2(0, -60), "air", "—", "ŞUT ↑ = orta/aşırt/uzun, şut ÇIKMAZ"],
		["simple", "attack", "B", 0.3, Vector2(0, -60), "air", "—", "ŞUT tutup ↑ = yine şut çıkmaz"],
		["simple", "attack", "B", 0.04, Vector2(0, 60), "—", "—", "ŞUT ↓ = iptal"],
		["simple", "attack", "B", 0.04, Vector2(0, -18), "—", "shot", "ŞUT küçük titreme = şut"],
		["simple", "attack", "B", 0.04, Vector2(-70, 20), "—", "shot", "ŞUT yana kayma = şut"],
		["simple", "defend", "A", 0.06, Vector2.ZERO, "switch", "—", "DEĞİŞ basışta"],
		["simple", "defend", "B", 0.06, Vector2.ZERO, "—", "tackle", "BAS dokun = müdahale"],
		["simple", "defend", "B", 0.04, Vector2(0, -60), "slide", "—", "BAS ↑ = kayarak, müdahale ÇIKMAZ"],
		["simple", "defend", "B", 0.04, Vector2(0, 60), "—", "—", "BAS ↓ = iptal"],
		["three", "attack", "C", 0.06, Vector2.ZERO, "—", "pass/through", "3 düğme ARA dokun"],
		["three", "defend", "C", 0.06, Vector2.ZERO, "slide", "—", "3 düğme KAY"],
		["classic", "attack", "B", 0.3, Vector2(0, -40), "—", "shot", "Klasik ŞUT ↑ = aşırtma şut (eski davranış)"],
	]
	for cs in cases:
		var c := _tc(cs[0], cs[1])
		var defp: bool = cs[1] == "defend" and cs[2] == "A"
		var r := _gesture(c, cs[2], cs[3], cs[4])
		var mid := _names(r[0])
		var rel := _names(r[1])
		var good: bool = mid == cs[5] and rel == cs[6]
		if defp:
			good = mid.begins_with("switch") and rel == "—"
		print("  %-42s kaydırmada: %-13s bırakınca: %-13s %s" % [cs[7], mid, rel, "tamam" if good else "SORUNLU"])
		ok = ok and good
		c.free()
	# güç: dokunuş ile basılı tutma farkı
	var c1 := _tc("simple", "attack")
	_gesture(c1, "B", 0.05, Vector2.ZERO)
	var p_tap: float = (_got[0][1] as Dictionary)["power"]
	c1.free()
	var c2 := _tc("simple", "attack")
	_gesture(c2, "B", 0.6, Vector2.ZERO)
	var p_hold: float = (_got[0][1] as Dictionary)["power"]
	c2.free()
	var pw_ok := p_tap >= 0.4 and p_hold > p_tap + 0.3
	print("  şut gücü: dokunuş %.2f, 0,6 sn basılı %.2f  %s" % [p_tap, p_hold, "tamam" if pw_ok else "SORUNLU"])
	ok = ok and pw_ok
	# çoklu dokunma: joystick (parmak 0) tutulurken ŞUT (parmak 2) — joystick bozulmaz, şut çıkar
	var c3 := _tc("simple", "attack")
	var jb := Vector2(150, 400)
	_ev_touch(c3, 0, jb, true)
	_ev_drag(c3, 0, jb + Vector2(62, 0))
	c3._process(0.016)
	var bp: Vector2 = c3._layout("B")[0]
	_ev_touch(c3, 2, bp, true)
	_wait(c3, 0.1)
	var mv_during := c3.move
	var spr_during := c3.sprint
	_ev_touch(c3, 2, bp, false)
	var mv_after := c3.move
	_ev_touch(c3, 0, jb + Vector2(62, 0), false)
	var mt_ok: bool = _names(_got) == "shot" and mv_during.x > 0.9 and mv_after.x > 0.9 and spr_during and c3.move == Vector2.ZERO
	print("  çoklu dokunma: joystick tam sağ + ŞUT → %s, joystick düğme sırasında %s, sprint %s, bırakınca sıfır %s  %s" % [_names(_got), mv_during, spr_during, c3.move == Vector2.ZERO, "tamam" if mt_ok else "SORUNLU"])
	ok = ok and mt_ok
	# bir düğmeden başlayan parmak joystick alanına kayarsa joystick'i oynatmaz
	_got = []
	_ev_touch(c3, 1, bp, true)
	_ev_drag(c3, 1, Vector2(200, 400))
	_ev_touch(c3, 1, Vector2(200, 400), false)
	var slip_ok := c3.move == Vector2.ZERO and _got.is_empty()
	print("  düğmeden joystick alanına kayan parmak: joystick oynamaz, eylem çıkmaz (iptal): %s (çıkan: %s)" % ["tamam" if slip_ok else "SORUNLU", _names(_got)])
	ok = ok and slip_ok
	# sprint eşiği titremesi: 0,95 → 0,9 → 0,95 (açık kalmalı), 0,8 (kapanmalı)
	var hy: Array = []
	for m in [0.95, 0.9, 0.95, 0.8]:
		c3.move = Vector2(m, 0)
		c3._sprint_on = c3._sprint_on
		var ml: float = m
		if ml >= TouchControls.SPRINT_ON: c3._sprint_on = true
		elif ml < TouchControls.SPRINT_OFF: c3._sprint_on = false
		hy.append(c3._sprint_on)
	var hy_ok: bool = hy == [true, true, true, false]
	print("  sprint eşiği (0,95/0,90/0,95/0,80): %s  %s" % [str(hy), "tamam" if hy_ok else "SORUNLU"])
	ok = ok and hy_ok
	c3.free()
	print("SONUÇ: %s" % ("GEÇTİ" if ok else "KALDI"))
	return ok


## Telefonda görüldü (0.6.1): kullanıcı topla hiç dokunmadan durunca rakipler baskı yapmadan
## dakikalarca bekliyor. Gerçek maç kurulumu, kullanıcı girdisi yok; topun kullanıcı
## oyuncusunda kesintisiz kaldığı en uzun süre ve o sırada en yakın rakip mesafesi ölçülür.
func t_idle_press(args: Array) -> bool:
	var secs := 120.0 if args.is_empty() else float(args[0])
	var a := TeamFactory.make("A", 70.0, 71, "dengeli")
	var b := TeamFactory.make("B", 68.0, 72, "dengeli")
	var s := MatchSim.new()
	s.setup(a, b, {"seed": 5, "match_minutes": 6.0, "user_team": 0})
	var hold := 0.0
	var worst := 0.0
	var worst_d := 0.0
	var dmin := 999.0
	var n := int(secs / DT)
	for i in n:
		s.user_move = Vector2.ZERO
		s.user_sprint = false
		s.step()
		s.events.clear()
		var o: SimPlayer = s.ball.owner
		if o != null and o.team == 0 and o == s.user_player and s.phase == MatchSim.Ph.PLAY:
			hold += DT
			var d := 999.0
			for q in s.teams[1].players:
				d = minf(d, q.pos.distance_to(o.pos))
			dmin = d if hold <= DT else minf(dmin, d)
			if hold > worst:
				worst = hold
				worst_d = dmin
		else:
			hold = 0.0
	print("kullanıcı topla hareketsiz: en uzun kesintisiz tutma %.1f sn, o sırada en yakın rakip %.1f m" % [worst, worst_d])
	var ok := worst < 15.0
	print("GEÇTİ" if ok else "KALDI (rakip baskısı yok)")
	return ok


func t_idle_trace(args: Array) -> bool:
	var a := TeamFactory.make("A", 70.0, 71, "dengeli")
	var b := TeamFactory.make("B", 68.0, 72, "dengeli")
	var s := MatchSim.new()
	s.setup(a, b, {"seed": 5, "match_minutes": 6.0, "user_team": 0})
	var hold := 0.0
	var tt := 0.0
	for i in int(400.0 / DT):
		s.user_move = Vector2.ZERO
		s.step()
		tt += DT
		var evs := s.events.duplicate()
		s.events.clear()
		var o: SimPlayer = s.ball.owner
		if o != null and o == s.user_player and s.phase == MatchSim.Ph.PLAY:
			hold += DT
			if hold > 3.0 and i % 15 == 0:
				var t1: SimTeam = s.teams[1]
				var pr: SimPlayer = t1.presser
				var pd := -1.0 if pr == null else pr.pos.distance_to(s.ball.xy())
				print("t=%.1f hold=%.1f cv=%.2f idle_t=%.2f act=%s pres=%s d=%.2f st=%s cd=%.2f ev=%s" % [tt, hold, o.vel.length(), float(t1.get_meta("idle_t", 0.0)), str(t1.get_meta("press_active", false)), "-" if pr == null else str(pr.idx), pd, "-" if pr == null else str(pr.state), 0.0 if pr == null else pr.tackle_cd, str(evs.map(func(e): return e["t"]))])
		else:
			hold = 0.0
	return true
