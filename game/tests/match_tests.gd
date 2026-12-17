extends RefCounted
## Maç motoru testleri ve ölçümleri. Her test koşul ve örnek sayısını yazdırır.

func run_match(a: Dictionary, b: Dictionary, o: Dictionary) -> MatchSim:
	var s := MatchSim.new()
	o["auto_continue"] = true
	if not o.has("goal_pause"):
		o["goal_pause"] = 0.5
	s.setup(a, b, o)
	var guard := 0
	var max_ticks := int(float(o.get("match_minutes", 6.0)) * 60.0 * 60.0 * 4.0)
	var last_b := Vector3.ZERO
	var still := 0
	while s.phase != MatchSim.Ph.FULL_TIME and guard < max_ticks:
		s.step()
		s.events.clear()
		guard += 1
		if guard % 60 == 0:
			if s.ball.pos.distance_to(last_b) < 0.5:
				still += 1
				if still == 25:
					var ow := s.ball.owner
					print("RSS_STALL t=%.1f phase=%d restart=%s owner=%s held=%s ball=%s" % [s.real_t, s.phase, str(s.restart.get("type", "-")) + "/" + str(s.restart.get("ready", "-")),
						(ow.role + str(ow.team) + " st=" + str(ow.state) + " hold_t=" + str(ow.hold_t)) if ow != null else "-", s.ball.held, s.ball.pos])
			else:
				still = 0
			last_b = s.ball.pos
	if s.phase != MatchSim.Ph.FULL_TIME:
		s.set_meta("timeout", true)
	return s


func fmt_stats(s: MatchSim) -> String:
	var t0 := s.teams[0]
	var t1 := s.teams[1]
	var tot: float = maxf(1.0, t0.stats.poss + t1.stats.poss)
	return "%s %d-%d %s | şut %d(%d)-%d(%d) | top %%%d-%%%d | pas %d/%d - %d/%d | korner %d-%d | faul %d-%d | ofsayt %d-%d" % [
		t0.name, t0.score, t1.score, t1.name, t0.stats.shots, t0.stats.on_target, t1.stats.shots, t1.stats.on_target,
		int(100.0 * t0.stats.poss / tot), int(100.0 * t1.stats.poss / tot),
		t0.stats.pass_ok, t0.stats.passes, t1.stats.pass_ok, t1.stats.passes,
		t0.stats.corners, t1.stats.corners, t0.stats.fouls, t1.stats.fouls, t0.stats.offsides, t1.stats.offsides]


func t_smoke(args: Array) -> bool:
	var seed_ := int(args[0]) if args.size() > 0 else 1
	var a := TeamFactory.make("Kırmızı", 65.0, 11, "dengeli")
	var b := TeamFactory.make("Mavi", 65.0, 22, "pasci")
	var t0 := Time.get_ticks_msec()
	var s := run_match(a, b, {"seed": seed_, "match_minutes": 6.0})
	var ms := Time.get_ticks_msec() - t0
	print(fmt_stats(s))
	for e in s.log:
		if e.type == "goal":
			print("  %d' GOL %s (%s)%s" % [e.min, e.name, s.teams[e.team].name, ("  asist: " + e.assist) if e.assist != "" else ""])
		elif e.type in ["yellow", "red"]:
			print("  %d' %s %s" % [e.min, e.type, e.name])
	print("süre: %d ms, sim sn: %.0f, bitti: %s" % [ms, s.real_t, s.phase == MatchSim.Ph.FULL_TIME])
	return s.phase == MatchSim.Ph.FULL_TIME


func t_series(args: Array) -> bool:
	var n := int(args[0]) if args.size() > 0 else 20
	var ra := float(args[1]) if args.size() > 1 else 65.0
	var rb := float(args[2]) if args.size() > 2 else 65.0
	var sa: String = args[3] if args.size() > 3 else "dengeli"
	var sb: String = args[4] if args.size() > 4 else "dengeli"
	var agg := {"g0": 0, "g1": 0, "w0": 0, "w1": 0, "d": 0, "timeouts": 0}
	var keys := ["shots", "on_target", "passes", "pass_ok", "corners", "fouls", "offsides", "yellows", "reds", "saves", "tackles",
		"attacks_center", "attacks_wing", "crosses", "long_balls", "back_passes", "through", "final_third_entries", "dribble_out", "pass_seq_max"]
	var sums := [{}, {}]
	for k in keys:
		sums[0][k] = 0.0
		sums[1][k] = 0.0
	var poss := [0.0, 0.0]
	var seq := [0.0, 0.0]
	var t0 := Time.get_ticks_msec()
	for i in n:
		var a := TeamFactory.make("A", ra, 100 + i, sa)
		var b := TeamFactory.make("B", rb, 500 + i, sb)
		var s := run_match(a, b, {"seed": 1000 + i, "match_minutes": 6.0})
		if s.has_meta("timeout"):
			agg.timeouts += 1
		agg.g0 += s.teams[0].score
		agg.g1 += s.teams[1].score
		if s.teams[0].score > s.teams[1].score:
			agg.w0 += 1
		elif s.teams[0].score < s.teams[1].score:
			agg.w1 += 1
		else:
			agg.d += 1
		var tot: float = maxf(1.0, s.teams[0].stats.poss + s.teams[1].stats.poss)
		for ti in 2:
			var st: Dictionary = s.teams[ti].stats
			for k in keys:
				sums[ti][k] += float(st[k])
			poss[ti] += st.poss / tot
			seq[ti] += float(st.pass_seq_sum) / maxf(1.0, st.pass_seq_n)
	var ms := Time.get_ticks_msec() - t0
	print("SERİ n=%d  A(%s, %.0f) - B(%s, %.0f)  maç=6 dk  süre=%.1f sn" % [n, sa, ra, sb, rb, ms / 1000.0])
	print("  sonuç: A %d G / %d B / %d M B   gol ort: %.2f - %.2f   zaman aşımı: %d" % [agg.w0, agg.d, agg.w1, agg.g0 / float(n), agg.g1 / float(n), agg.timeouts])
	print("  top: %%%.0f - %%%.0f   ort pas dizisi: %.2f - %.2f" % [100.0 * poss[0] / n, 100.0 * poss[1] / n, seq[0] / n, seq[1] / n])
	for k in keys:
		print("  %-20s %7.2f  %7.2f" % [k, sums[0][k] / n, sums[1][k] / n])
	return agg.timeouts == 0


func t_profile(_args: Array) -> bool:
	var a := TeamFactory.make("Kırmızı", 65.0, 11, "dengeli")
	var b := TeamFactory.make("Mavi", 65.0, 22, "pasci")
	var t0 := Time.get_ticks_msec()
	var s := run_match(a, b, {"seed": 1, "match_minutes": 6.0, "profile": true})
	print("toplam ms: ", Time.get_ticks_msec() - t0)
	for k in s.prof.keys():
		print("  %-12s %8.1f ms" % [k, s.prof[k] / 1000.0] if k != "ticks" and k != "decides" else "  %-12s %d" % [k, s.prof[k]])
	return true


## Toplu maç: her maç için bir JSON satırı basar (tools/series.py toplar).
## args: n seed0 ra rb stil_a stil_b [zorluk_a zorluk_b]
func t_batch(args: Array) -> bool:
	var n := int(args[0])
	var seed0 := int(args[1])
	var ra := float(args[2])
	var rb := float(args[3])
	var sa: String = args[4]
	var sb: String = args[5]
	var da := int(args[6]) if args.size() > 6 else 2
	var db := int(args[7]) if args.size() > 7 else 2
	for i in n:
		var sd := seed0 + i
		var a := TeamFactory.make("A", ra, 100 + sd, sa)
		var b := TeamFactory.make("B", rb, 50000 + sd, sb)
		if args.size() > 8 and args[8] == "mirror":
			b = TeamFactory.make("B", rb, 100 + sd, sb)
		elif args.size() > 8 and args[8] == "swap":
			a = TeamFactory.make("A", ra, 50000 + sd, sa)
			b = TeamFactory.make("B", rb, 100 + sd, sb)
		var mo := {"seed": 1000 + sd, "match_minutes": 6.0, "difficulty_a": da, "difficulty_b": db}
		if args.size() > 9 and args[9] == "flip":
			mo["flip_dirs"] = true
		var s := run_match(a, b, mo)
		var gh := [0, 0, 0, 0]   # [A ilk yarı, A ikinci yarı, B ilk yarı, B ikinci yarı]
		for e in s.log:
			if e["type"] == "goal":
				gh[int(e["team"]) * 2 + (0 if int(e["min"]) <= 45 else 1)] += 1
		var out := {"score": [s.teams[0].score, s.teams[1].score], "timeout": s.has_meta("timeout"), "stats": [], "sim_s": s.real_t, "gh": gh}
		for ti in 2:
			var st: Dictionary = s.teams[ti].stats.duplicate()
			var sprint := 0.0
			var stam := 0.0
			var dist := 0.0
			for p in s.teams[ti].players:
				sprint += p.sprint_time
				stam += p.stamina
				dist += p.dist_run
			st["sprint_time"] = sprint
			st["end_stamina"] = stam / 11.0
			st["dist"] = dist
			out["stats"].append(st)
		print("RSS_JSON ", JSON.stringify(out))
		s.dispose()
	return true


## Olay günlüğü: bir maçın ilk N olayını zaman damgasıyla yazar. args: seed [N] [başlangıç_sn]
func t_trace(args: Array) -> bool:
	var seed_ := int(args[0]) if args.size() > 0 else 1
	var maxn := int(args[1]) if args.size() > 1 else 150
	var from_t := float(args[2]) if args.size() > 2 else 0.0
	var a := TeamFactory.make("A", 65.0, 100 + seed_, "dengeli")
	var b := TeamFactory.make("B", 65.0, 50000 + seed_, "dengeli")
	var s := MatchSim.new()
	s.setup(a, b, {"seed": 1000 + seed_, "match_minutes": 6.0, "auto_continue": true, "goal_pause": 0.5, "dbg_decide": args.size() > 3, "dbg_min_a": float(args[3]) if args.size() > 3 else 15.0})
	var n := 0
	var guard := 0
	var last_owner: SimPlayer = null
	while s.phase != MatchSim.Ph.FULL_TIME and guard < 200000 and n < maxn:
		s.step()
		guard += 1
		if s.real_t >= from_t:
			for e in s.events:
				var t: String = e["t"]
				var line := ""
				if t == "kick":
					var p: SimPlayer = e["p"]
					var to: SimPlayer = s.ball.intended
					var d := 0.0
					if to != null:
						d = to.pos.distance_to(p.pos)
					line = "KICK %s T%d %s(%s) -> %s d=%.0f v=%.0f pos=(%.0f,%.0f) dec=%s" % [e["type"], p.team, p.role, p.idx, (to.role + str(to.idx)) if to != null else "-", d, e["v"], p.pos.x, p.pos.y, str(s.ai.dbg_last.get("k", "")) + ":" + str(s.ai.dbg_last.get("kind", ""))]
				elif t == "trap":
					line = "  trap T%d %s%d" % [e["p"].team, e["p"].role, e["p"].idx]
				elif t == "deflect":
					line = "  deflect T%d %s%d shot=%s" % [e["p"].team, e["p"].role, e["p"].idx, e["shot"]]
				elif t == "tackle":
					line = "  tackle T%d %s%d ok=%s" % [e["p"].team, e["p"].role, e["p"].idx, e["ok"]]
				elif t == "shot":
					line = "  SHOT on=%s plan=%s" % [e["on_target"], str(s.shot.get("t_k", 0)).substr(0, 5)]
				elif t == "save":
					line = "  SAVE catch=%s psave=%s" % [e["catch"], str(s.shot.get("psave", "-")).substr(0, 5)]
				elif t == "whistle":
					line = "WHISTLE %s team=%s" % [e["type"], str(s.restart.get("team", "-"))]
				elif t in ["goal", "post", "foul", "offside", "fumble", "skill", "slide", "advantage"]:
					line = "  " + t.to_upper()
				if line != "" and (args.size() <= 4 or absf(s.ball.pos.x) > float(args[4])):
					print("%6.1f %s" % [s.real_t, line])
					n += 1
		s.events.clear()
	return true


## Oyuncu değişikliği: sıraya alınan değişiklik ilk duran topta uygulanır; istatistik sözleşmesi korunur.
func t_subs(_args: Array) -> bool:
	var a := TeamFactory.make("A", 65.0, 31, "dengeli")
	var b := TeamFactory.make("B", 65.0, 32, "dengeli")
	var s := MatchSim.new()
	s.setup(a, b, {"seed": 77, "match_minutes": 3.0, "auto_continue": true, "goal_pause": 0.2, "user_team": 0, "auto_restarts": true})
	var out_p := s.teams[0].players[9]
	var in_uid := int(s.teams[0].bench[6]["uid"])
	var out_uid := out_p.uid
	var queued := false
	var applied_min := -1
	var guard := 0
	while s.phase != MatchSim.Ph.FULL_TIME and guard < 100000:
		s.step()
		guard += 1
		if not queued and s.real_t > 20.0 and s.phase == MatchSim.Ph.PLAY:
			queued = s.queue_sub(0, out_uid, in_uid)
			print("  sıraya alındı: dakika %d" % s.minute())
		for e in s.events:
			if e["t"] == "sub" and applied_min < 0:
				applied_min = s.minute()
			if e["t"] == "whistle" and queued and applied_min < 0:
				print("  düdük: %s dakika %d bekleyen=%d" % [e["type"], s.minute(), s.pending_subs.size()])
		s.events.clear()
	var res := MatchResult.from_sim(s)
	var n0 := 0
	var min_sum := 0.0
	var has_in := false
	var has_out := false
	for p in res["players"]:
		if int(p["team"]) == 0:
			n0 += 1
			min_sum += float(p["min"])
			if int(p["uid"]) == in_uid:
				has_in = true
			if int(p["uid"]) == out_uid:
				has_out = true
	var subs_ai := 0
	for e in res["events"]:
		if e["type"] == "sub" and int(e["team"]) == 1:
			subs_ai += 1
	var reds := 0
	for e in res["events"]:
		if e["type"] == "red" and int(e["team"]) == 0:
			reds += 1
	print("DEĞİŞİKLİK  sıraya alındı=%s  uygulandığı dakika=%d  A takımı oyuncu sayısı=%d  giren var=%s çıkan var=%s  dakika toplamı=%.1f (beklenen ≈ %d)  rakip YZ değişikliği=%d" % [
		queued, applied_min, n0, has_in, has_out, min_sum, 990 - reds * 0, subs_ai])
	var ok := queued and applied_min > 0 and n0 == 12 and has_in and has_out and absf(min_sum - 990.0) < 1.0 + reds * 90.0
	print("SONUÇ: %s" % ("GEÇTİ" if ok else "KALDI"))
	s.dispose()
	return ok


## Uzatma ve penaltı serisi: kazananı olması gereken maçta 90 dakika berabere biterse.
func t_extra_time(_args: Array) -> bool:
	var ok := true
	var n_et := 0
	var n_pen := 0
	var n := 0
	print("UZATMA / PENALTI  kazananı olması gereken maçlar (3 dk ayarı), denk kadrolar")
	for i in 14:
		var a := TeamFactory.make("A", 64.0, 300 + i, "dengeli")
		var b := TeamFactory.make("B", 64.0, 800 + i, "dengeli")
		var s := run_match(a, b, {"seed": 40 + i, "match_minutes": 3.0, "must_have_winner": true})
		n += 1
		var res := MatchResult.from_sim(s)
		var sc: Array = res["score"]
		var maxmin := 0.0
		for p in res["players"]:
			maxmin = maxf(maxmin, float(p["min"]))
		if s.extra_time:
			n_et += 1
			if int(sc[0]) == int(sc[1]):
				n_pen += 1
				var so: Dictionary = res["shootout"]
				if so.is_empty() or int(so["score"][0]) == int(so["score"][1]) or not so.has("winner"):
					ok = false
					print("  [KALDI] berabere biten uzatmada penaltı sonucu yok")
			if s.clock > 7200.5 or maxmin > 120.5 or maxmin < 119.0:
				ok = false
				print("  [KALDI] uzatma süresi/dakikası hatalı: saat=%.0f en uzun oynayan=%.1f dk" % [s.clock, maxmin])
			if s.half != 4:
				ok = false
				print("  [KALDI] uzatma iki devre oynanmadı (devre=%d)" % s.half)
		else:
			if int(sc[0]) == int(sc[1]) or maxmin > 90.5:
				ok = false
				print("  [KALDI] 90 dakikada berabere biten maç uzatmaya gitmedi")
		if s.has_meta("timeout"):
			ok = false
			print("  [KALDI] maç bitmedi")
		s.dispose()
	print("  %d maç: %d'i uzatmaya gitti, %d'i penaltılarla bitti" % [n, n_et, n_pen])
	if n_et == 0:
		ok = false
	print("SONUÇ: %s (uzatma 2×15 dk oynanır, dakikalar 120'yi aşmaz, beraberlikte penaltı kazananı belirlenir)" % ("GEÇTİ" if ok else "KALDI"))
	return ok


## Penaltı yerleşimi (0.4.0 videosunda 00:59–01:04 arası görülen dikey yığılma).
## Her iki takım / iki saha yönü / birkaç tohum için: vurucu ve kaleci dışındaki herkes ceza
## sahası ve yayın dışında, sahada, birbirinden aralıklı ve tek çizgiye dizilmemiş olmalı.
func t_penalty_layout(args: Array) -> bool:
	var n := int(args[0]) if args.size() > 0 else 6
	var ok := true
	var worst_gap := 99.0
	var worst_crowd := 0
	var min_xspread := 99.0
	for k in n:
		var a := TeamFactory.make("A", 65.0, 41 + k, "dengeli")
		var b := TeamFactory.make("B", 65.0, 51 + k, "pres")
		var s := MatchSim.new()
		s.setup(a, b, {"seed": 300 + k, "match_minutes": 6.0, "auto_continue": true, "user_team": -1})
		var team := k % 2
		if k >= 2:
			s.start_second_half()   # saha yönleri değişsin
		var att := s.teams[team]
		var spot := Vector2(att.dir * (Pitch.HL - Pitch.PEN_SPOT), 0.0)
		s.start_restart("penalty", team, spot)
		var guard := 0
		while not s.restart.get("ready", false) and guard < 600:
			s.step()
			s.events.clear()
			guard += 1
		var taker: SimPlayer = s.restart.get("taker")
		var pts: Array = []
		var bad := 0
		for p in s.players:
			if not p.on_pitch or p == taker or (p.is_gk and p.team != team):
				continue
			if p.is_gk:
				continue
			pts.append(p.pos)
			var in_box := Pitch.in_opp_box(p.pos, att.dir)
			var in_arc := p.pos.distance_to(spot) < Pitch.CENTER_R - 0.05
			if in_box or in_arc or not Pitch.inside(p.pos, 0.0):
				bad += 1
		var gap := 99.0
		var crowd := 0
		for i in pts.size():
			var c := 0
			for j in pts.size():
				if i != j:
					var dd: float = (pts[i] as Vector2).distance_to(pts[j])
					gap = minf(gap, dd)
					if dd < 2.0:
						c += 1
			crowd = maxi(crowd, c)
		# ceza sahası çevresindeki oyuncuların boyuna (x) yayılımı: tek dikey çizgi = küçük yayılım
		var xs: Array = []
		for q in pts:
			if (q as Vector2).distance_to(spot) < 18.0:
				xs.append(absf((q as Vector2).x))
		var xmin := 999.0
		var xmax := -999.0
		for x in xs:
			xmin = minf(xmin, x)
			xmax = maxf(xmax, x)
		var spread := xmax - xmin if xs.size() > 1 else 0.0
		var ymin := 999.0
		var ymax := -999.0
		for q in pts:
			if (q as Vector2).distance_to(spot) < 18.0:
				ymin = minf(ymin, (q as Vector2).y)
				ymax = maxf(ymax, (q as Vector2).y)
		worst_gap = minf(worst_gap, gap)
		worst_crowd = maxi(worst_crowd, crowd)
		min_xspread = minf(min_xspread, spread)
		var case_ok := bad == 0 and gap >= 1.6 and crowd <= 1 and spread >= 4.0
		print("  durum %d: takım %d yön %+d  kural dışı=%d  en yakın iki oyuncu=%.2f m  2 m içinde en çok komşu=%d  boyuna yayılım=%.1f m  enine %.1f..%.1f  hazır adım=%d  %s" % [
			k, team, att.dir, bad, gap, crowd, spread, ymin, ymax, guard, "tamam" if case_ok else "SORUNLU"])
		if k == 0:
			_print_layout(s, spot, att.dir)
		ok = ok and case_ok
		s.dispose()
	print("PENALTI YERLEŞİMİ  n=%d  en küçük aralık=%.2f m  en kalabalık=%d komşu  en küçük boyuna yayılım=%.1f m" % [n, worst_gap, worst_crowd, min_xspread])
	print("SONUÇ: %s" % ("GEÇTİ" if ok else "KALDI"))
	return ok


func _print_layout(s: MatchSim, spot: Vector2, dir: int) -> void:
	# kaleye yakın 36 m × 68 m bölgenin kaba ASCII çizimi (1 karakter = 1,5 m × 2,8 m)
	var rows := 25
	var cols := 24
	var grid: Array = []
	for r in rows:
		var line: Array = []
		for c in cols:
			line.append(".")
		grid.append(line)
	for p in s.players:
		if not p.on_pitch:
			continue
		var gx := Pitch.HL - p.pos.x * dir      # kale çizgisinden uzaklık
		var c2 := int(gx / 1.5)
		var r2 := int((p.pos.y + Pitch.HW) / 2.8)
		if c2 >= 0 and c2 < cols and r2 >= 0 and r2 < rows:
			var ch := "A" if p.team == s.restart["team"] else "s"
			if p == s.restart.get("taker"):
				ch = "V"
			elif p.is_gk:
				ch = "K"
			grid[r2][cols - 1 - c2] = ch
	print("  (sağda kale; A = hücum, s = savunma, V = vurucu, K = kaleci)")
	for r in rows:
		print("  " + "".join(PackedStringArray(grid[r])))


## Kontrol mantığı (0.5.0): sade şemada havadan topun türü, joystick yönlü oyuncu değiştirme,
## karma kipte serbest topta daha yakın oyuncuya geçiş ve pas alıcısı önizlemesinin pasla aynı seçimi yapması.
func t_controls(_args: Array) -> bool:
	var ok := true
	var a := TeamFactory.make("A", 65.0, 61, "dengeli")
	var b := TeamFactory.make("B", 65.0, 62, "dengeli")
	var s := MatchSim.new()
	s.setup(a, b, {"seed": 5, "match_minutes": 6.0, "user_team": 0, "switch_mode": "mixed"})
	for i in 200:
		s.step()
		s.events.clear()
	var t := s.teams[0]
	var d := float(t.dir)
	var p := t.players[9]
	# 1) havadan top türü
	p.pos = Vector2(d * 38.0, 26.0)
	var k1 := s.air_kind(p)
	p.pos = Vector2(d * 38.0, 4.0)
	var k2 := s.air_kind(p)
	p.pos = Vector2(-d * 10.0, 26.0)
	var k3 := s.air_kind(p)
	var c1 := k1 == "cross" and k2 == "lob" and k3 == "lob"
	print("  havadan top: kanat/son bölge=%s  merkez/son bölge=%s  kendi yarı kanat=%s  %s" % [k1, k2, k3, "tamam" if c1 else "SORUNLU"])
	ok = ok and c1
	# 2) joystick yönlü değiştirme: kullanıcı ortada, iki aday (yukarı ve aşağı)
	s.phase = MatchSim.Ph.PLAY
	for q in s.players:
		q.pos = Vector2(-40.0 if q.team == 0 else 40.0, float(q.gid) * 2.0 - 20.0)
		q.vel = Vector2.ZERO
	var u := t.players[6]
	var up := t.players[7]
	var dn := t.players[8]
	u.pos = Vector2(0, 0)
	up.pos = Vector2(2.0, -12.0)
	dn.pos = Vector2(2.0, 12.0)
	s.ball.owner = null
	s.ball.held = false
	s.ball.pos = Vector3(-4.0, 0.0, 0.0)
	s.ball.vel = Vector3.ZERO
	s.ball.touch()
	s.user_player = u
	s.user_move = Vector2(0, -1)
	s.user_switch()
	var got_up := s.user_player == up
	s.user_player = u
	s.user_move = Vector2(0, 1)
	s.user_switch()
	var got_dn := s.user_player == dn
	s.user_player = u
	s.user_move = Vector2.ZERO
	s.user_switch()
	var got_none := s.user_player != u
	var c2 := got_up and got_dn and got_none
	print("  yönlü değiştirme: yukarı→üstteki=%s  aşağı→alttaki=%s  yönsüz→topa en yakın (kendisi hariç)=%s  %s" % [got_up, got_dn, got_none, "tamam" if c2 else "SORUNLU"])
	ok = ok and c2
	# 3) karma kipte serbest top: kullanıcı uzakta, başka oyuncu topun dibinde
	u.pos = Vector2(-30.0, 25.0)
	up.pos = Vector2(-3.0, 0.5)
	s.user_player = u
	s.switch_cd = 0.0
	s.ball.intended = null
	s.ball.vel = Vector3.ZERO
	s.ball.touch()
	s.user_move = Vector2.ZERO
	s._apply_user()
	var c3 := s.user_player == up
	# yakın kullanıcıyı değiştirmemeli
	u.pos = Vector2(-4.5, 0.0)
	up.pos = Vector2(-3.5, 1.0)
	s.user_player = u
	s.switch_cd = 0.0
	s._apply_user()
	var c4 := s.user_player == u
	print("  serbest top (karma): uzaktaki kullanıcı→yakın arkadaşa geçti=%s  zaten yakınken değişmedi=%s  %s" % [c3, c4, "tamam" if (c3 and c4) else "SORUNLU"])
	ok = ok and c3 and c4
	print("SONUÇ: %s" % ("GEÇTİ" if ok else "KALDI"))
	s.dispose()
	return ok
