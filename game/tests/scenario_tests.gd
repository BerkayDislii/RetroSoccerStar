extends RefCounted
## Kontrollü senaryo testleri (kabul senaryoları). Her test koşulları ve örnek sayısını yazdırır.

const St := SimPlayer.St


## Yalnızca istenen oyuncuların sahada olduğu bir sahne kurar.
func make_scene(seed_: int, attrs_a: Dictionary = {}, attrs_b: Dictionary = {}, opts: Dictionary = {}) -> MatchSim:
	var a := TeamFactory.make("A", 65.0, 777, "dengeli")
	var b := TeamFactory.make("B", 65.0, 888, "dengeli")
	for p in a["players"]:
		for k in TeamFactory.ATTRS:
			if k != "keeping":
				p["attrs"][k] = 65.0
		p["weak_foot"] = 3
		for k in attrs_a.keys():
			p["attrs"][k] = attrs_a[k]
	for p in b["players"]:
		for k in TeamFactory.ATTRS:
			if k != "keeping" or p["role"] == "GK":
				p["attrs"][k] = 65.0
		p["weak_foot"] = 3
		for k in attrs_b.keys():
			if k != "keeping" or p["role"] == "GK":
				p["attrs"][k] = attrs_b[k]
	var s := MatchSim.new()
	var o := {"seed": seed_, "match_minutes": 6.0, "auto_continue": true, "goal_pause": 0.1, "user_team": 0, "auto_restarts": true}
	o.merge(opts, true)
	s.setup(a, b, o)
	s.phase = MatchSim.Ph.PLAY
	s.restart = {}
	s.ball.held = false
	s.ball.owner = null
	for p in s.players:
		p.on_pitch = false
		p.state = St.NORMAL
		p.pos = Vector2(0, -60)
	return s


func place(s: MatchSim, team: int, idx: int, pos: Vector2, facing: Vector2 = Vector2.RIGHT) -> SimPlayer:
	var p := s.teams[team].players[idx]
	p.on_pitch = true
	p.pos = pos
	p.prev_pos = pos
	p.vel = Vector2.ZERO
	p.facing = facing.normalized()
	p.target = pos
	p.use_target = true
	return p


## Yalnızca ofsayt çizgisini belirleyen, oyuna karışmayan sabit oyuncu.
func place_static(s: MatchSim, team: int, idx: int, pos: Vector2) -> SimPlayer:
	var p := place(s, team, idx, pos, Vector2.LEFT)
	p.state = St.HOLD
	return p


func give_ball(s: MatchSim, p: SimPlayer) -> void:
	var bp := p.pos + p.facing * 0.5
	s.ball.pos = Vector3(bp.x, bp.y, 0.0)
	s.ball.prev_pos = s.ball.pos
	s.ball.vel = Vector3.ZERO
	s.ball.owner = p
	s.ball.last_touch = p
	s.ball.last_team = p.team
	s.ball.touch()
	s.chain = [p]
	s.chain_team = p.team


## Tek şut denemesi. Dönen: {goal, on_target, saved, blocked}
func one_shot(seed_: int, dist: float, y: float, sh_attrs: Dictionary, gk_keeping: float, cmd: Dictionary, defender_gap: float = -1.0, run_speed: float = 0.0) -> Dictionary:
	var s := make_scene(seed_, sh_attrs, {"keeping": gk_keeping})
	var gx := Pitch.HL
	var pos := Vector2(gx - dist, y)
	var goal := Vector2(gx, 0)
	var sh := place(s, 0, 9, pos, (goal - pos))
	var gk := place(s, 1, 0, Vector2(gx - 1.5, 0), Vector2.LEFT)
	s.user_player = sh
	give_ball(s, sh)
	if defender_gap >= 0.0:
		var dpos := pos + (goal - pos).normalized().rotated(0.9) * defender_gap
		var df := place(s, 1, 2, dpos, (pos - dpos))
		df.tackle_cd = 99.0     # yalnızca baskı; müdahale etmesin
	# kaleci konumunu alsın
	for i in 50:
		s.user_move = Vector2.ZERO
		s.step()
		s.events.clear()
		sh.pos = pos
		sh.vel = sh.facing * run_speed
		give_ball(s, sh)
	var c := cmd.duplicate()
	if c.has("aim_far"):
		# uzak direğe doğru nişan (kullanıcı joystick yönü)
		var side := -1.0 if y > 0.0 else 1.0
		if absf(y) < 0.5:
			side = 1.0
		c["aim"] = (Vector2(gx, side * 3.0) - pos).normalized()
		c.erase("aim_far")
	s.request_kick(sh, c)
	var res := {"goal": false, "on_target": false, "saved": false, "blocked": false}
	var score0 := s.teams[0].score
	for i in 240:
		s.step()
		for e in s.events:
			if e["t"] == "shot":
				res["on_target"] = e["on_target"]
			elif e["t"] == "save":
				res["saved"] = true
			elif e["t"] == "deflect":
				res["blocked"] = true
		s.events.clear()
		if s.teams[0].score > score0:
			res["goal"] = true
			break
		if s.phase != MatchSim.Ph.PLAY:
			break
	s.dispose()
	return res


func shot_series(n: int, dist: float, y: float, sh_attrs: Dictionary, gk: float, cmd: Dictionary, gap: float = -1.0, run_speed: float = 0.0) -> Dictionary:
	var g := 0
	var on := 0
	var sv := 0
	for i in n:
		var r := one_shot(5000 + i, dist, y, sh_attrs, gk, cmd, gap, run_speed)
		if r["goal"]:
			g += 1
		if r["on_target"]:
			on += 1
		if r["saved"]:
			sv += 1
	return {"goal": 100.0 * g / n, "on": 100.0 * on / n, "save": 100.0 * sv / n}


## Kabul: şut becerisi 60 ve 80 çoklu denemede farklı profil gösterir (isabet, güç, baskı, zayıf ayak).
func t_shot_skill(args: Array) -> bool:
	var n := int(args[0]) if args.size() > 0 else 200
	print("ŞUT BECERİSİ  n=%d/hücre  kaleci=65  şut: güç 0.7, uzak köşe nişanı (kullanıcı tarzı, yardım orta)" % n)
	print("  mesafe  bitiricilik  isabet%  gol%  kurtarış%")
	var ok := true
	for dist in [10.0, 16.0, 22.0, 28.0]:
		var r60 := shot_series(n, dist, 4.0, {"finishing": 60.0, "shot_power": 60.0}, 65.0, {"c": "shot", "power": 0.7, "aim_far": true, "assist": 2})
		var r80 := shot_series(n, dist, 4.0, {"finishing": 80.0, "shot_power": 80.0}, 65.0, {"c": "shot", "power": 0.7, "aim_far": true, "assist": 2})
		print("  %5.0f m      60       %5.1f  %5.1f  %5.1f" % [dist, r60["on"], r60["goal"], r60["save"]])
		print("  %5.0f m      80       %5.1f  %5.1f  %5.1f" % [dist, r80["on"], r80["goal"], r80["save"]])
		if r80["on"] <= r60["on"]:
			ok = false
	print("  baskı altında (16 m, savunmacı 1.2 m):")
	for fin in [60.0, 80.0]:
		var rp := shot_series(n, 16.0, 4.0, {"finishing": fin, "shot_power": fin}, 65.0, {"c": "shot", "power": 0.7, "aim_far": true, "assist": 2}, 1.2)
		print("    bitiricilik %2.0f: isabet %5.1f  gol %5.1f" % [fin, rp["on"], rp["goal"]])
	print("  koşarken (16 m, 7 m/sn):")
	for fin in [60.0, 80.0]:
		var rr := shot_series(n, 16.0, 4.0, {"finishing": fin, "shot_power": fin}, 65.0, {"c": "shot", "power": 0.7, "aim_far": true, "assist": 2}, -1.0, 7.0)
		print("    bitiricilik %2.0f: isabet %5.1f  gol %5.1f" % [fin, rr["on"], rr["goal"]])
	print("SONUÇ: %s (80 bitiricilik her mesafede 60'tan daha isabetli olmalı)" % ("GEÇTİ" if ok else "KALDI"))
	return ok


## Kabul: boş köşeye sert şut mesafeden bağımsız garanti gol değildir.
func t_far_corner(args: Array) -> bool:
	var n := int(args[0]) if args.size() > 0 else 200
	print("UZAK KÖŞE  n=%d/hücre  şutör 75/75, kaleci 65, tam güç (1.0), uzak köşe nişanı" % n)
	print("  mesafe  açı(y)  isabet%  gol%  kurtarış%")
	var ok := true
	var prev_goal := 101.0
	for dist in [8.0, 12.0, 18.0, 25.0, 32.0, 38.0]:
		for y in [0.0, 10.0]:
			var r := shot_series(n, dist, y, {"finishing": 75.0, "shot_power": 75.0}, 65.0, {"c": "shot", "power": 1.0, "aim_far": true, "assist": 2})
			print("  %5.0f m  %4.0f   %5.1f  %5.1f  %5.1f" % [dist, y, r["on"], r["goal"], r["save"]])
			if dist >= 25.0 and r["goal"] > 30.0:
				ok = false
	print("SONUÇ: %s (25 m ve ötesinde gol oranı %%30'u aşmamalı; garanti gol yok)" % ("GEÇTİ" if ok else "KALDI"))
	return ok


## Kabul: koşu yoluna orta. Farklı hız ve yönlerde koşan forvete atılan ortalar sistematik
## biçimde arkaya düşmemeli; savunmacı varken de müdahale mümkün kalmalı.
func t_cross_lead(args: Array) -> bool:
	var n := int(args[0]) if args.size() > 0 else 60
	print("KOŞU YOLUNA ORTA  n=%d/hücre  ortayı yapan: orta 70, sağ kanat (x=HL-12, y=26)" % n)
	print("  forvet hızı  koşu hedefi     temas%%  kaleci%%  ort. sapma(m, + = önünde)  arkaya düşen%%   | savunmacılı temas%%")
	var ok := true
	var gx := Pitch.HL
	var targets := {"ön direk": Vector2(gx - 6.0, 4.0), "penaltı nok.": Vector2(gx - 11.0, 0.0), "arka direk": Vector2(gx - 7.0, -6.0)}
	for pace in [50.0, 70.0, 90.0]:
		for tn in targets.keys():
			var res := _cross_cell(n, pace, targets[tn], false)
			var resd := _cross_cell(n, pace, targets[tn], true)
			print("     %3.0f       %-13s   %5.1f    %5.1f        %+5.2f                 %5.1f        |      %5.1f" % [pace, tn, res["contact"], res["keeper"], res["dev"], res["behind"], resd["contact"]])
			if res["behind"] > 50.0 or res["contact"] < 25.0:
				ok = false
	print("SONUÇ: %s (hiçbir hücrede ortaların yarıdan fazlası arkaya düşmemeli, temas ≥ %%25)" % ("GEÇTİ" if ok else "KALDI"))
	return ok


func _cross_cell(n: int, pace: float, run_to: Vector2, with_def: bool) -> Dictionary:
	var contact := 0
	var keeper := 0
	var behind := 0
	var dev_sum := 0.0
	var dev_n := 0
	var gx := Pitch.HL
	for i in n:
		var s := make_scene(9000 + i, {"crossing": 70.0})
		var cr := place(s, 0, 5, Vector2(gx - 12.0, 26.0), Vector2(0.2, -1.0))
		var start := Vector2(gx - 24.0, 2.0 + (i % 5) * 1.5 - 3.0)
		var fw := place(s, 0, 9, start, (run_to - start))
		fw.pace = pace
		fw.accel = pace
		var gk := place(s, 1, 0, Vector2(gx - 1.5, 0), Vector2.LEFT)
		place_static(s, 1, 4, Vector2(gx - 1.0, -24.0))
		if with_def:
			var df := place(s, 1, 2, start + (Vector2(gx, 0) - start).normalized() * 2.0, Vector2.LEFT)
			df.pace = 65.0
		s.user_player = cr
		give_ball(s, cr)
		var run_dir := (run_to - start).normalized()
		# forvet koşuya başlasın (0.5 sn), sonra orta
		for k in 30:
			fw.run_t = 3.0
			fw.run_target = run_to + run_dir * 4.0
			s.user_move = Vector2.ZERO
			s.step()
			s.events.clear()
			cr.pos = Vector2(gx - 12.0, 26.0)
			give_ball(s, cr)
		s.user_move = (fw.pos - cr.pos).normalized()
		s.request_kick(cr, {"c": "pass", "kind": "cross", "dir": s.user_move, "power": 0.6})
		s.user_move = Vector2.ZERO
		s.user_player = cr
		var done := false
		var measured := false
		var prev_z := 0.0
		for k in 300:
			s.step()
			var b := s.ball
			if not measured and b.vel.z < 0.0 and b.pos.z <= 1.9 and prev_z > 1.9:
				measured = true
				var d := (b.xy() - fw.pos).dot(run_dir)
				dev_sum += d
				dev_n += 1
				if d < -1.2:
					behind += 1
			prev_z = b.pos.z
			for e in s.events:
				if e["t"] in ["trap", "deflect", "kick"] and e.get("p") == fw:
					contact += 1
					done = true
				elif e["t"] in ["trap", "deflect", "kick"] and e.get("p") != null and e["p"] != cr and e["p"].team == 1 and not e["p"].is_gk:
					done = true
				elif e["t"] == "save" or (e["t"] in ["trap", "deflect", "kick"] and e.get("p") == gk):
					keeper += 1
					done = true
				elif e["t"] == "shot" and e.get("p") == fw:
					pass
			s.events.clear()
			if done or s.phase != MatchSim.Ph.PLAY:
				break
		s.dispose()
	return {"contact": 100.0 * contact / n, "keeper": 100.0 * keeper / n, "behind": 100.0 * behind / maxi(1, dev_n), "dev": dev_sum / maxi(1, dev_n)}


## Kabul: hızlı ama teknik olarak zayıf oyuncu, pozisyonunu doğru alan iyi savunmacıyı
## her seferinde otomatik geçememeli.
func t_speed_balance(args: Array) -> bool:
	var n := int(args[0]) if args.size() > 0 else 100
	print("HIZ DENGESİ  n=%d/hücre  1'e 1: hücumcu orta sahadan (x=8) topla başlar, savunmacı 12 m önünde kale tarafında" % n)
	print("  başarı = topu kaybetmeden ceza sahasına girmek ya da 20 m içinden şut çekmek (12 sn içinde)")
	var profiles := {
		"hızlı-teknik zayıf (hız 92, kontrol 45, çeviklik 55)": {"pace": 92.0, "accel": 90.0, "control": 45.0, "agility": 55.0},
		"dengeli (hız 75, kontrol 70, çeviklik 70)": {"pace": 75.0, "accel": 75.0, "control": 70.0, "agility": 70.0},
		"teknik (hız 68, kontrol 88, çeviklik 85)": {"pace": 68.0, "accel": 70.0, "control": 88.0, "agility": 85.0},
		"yavaş-teknik zayıf (hız 55, kontrol 45, çeviklik 50)": {"pace": 55.0, "accel": 55.0, "control": 45.0, "agility": 50.0},
	}
	var defs := {"iyi savunmacı (sav 82, poz 82, hız 62)": {"defending": 82.0, "positioning": 82.0, "pace": 62.0, "accel": 62.0, "strength": 72.0},
		"zayıf savunmacı (sav 50, poz 50, hız 62)": {"defending": 50.0, "positioning": 50.0, "pace": 62.0, "accel": 62.0, "strength": 60.0}}
	var ok := true
	for dn in defs.keys():
		print("  -- %s" % dn)
		for pn in profiles.keys():
			var succ := 0
			var lost := 0
			for i in n:
				var r := _one_v_one(7000 + i, profiles[pn], defs[dn])
				if r == 1:
					succ += 1
				elif r == -1:
					lost += 1
			var rate := 100.0 * succ / n
			print("     %-52s başarı %5.1f%%   top kaybı %5.1f%%" % [pn, rate, 100.0 * lost / n])
			if dn.begins_with("iyi") and pn.begins_with("hızlı") and rate > 85.0:
				ok = false
	print("SONUÇ: %s (hızlı-teknik zayıf oyuncu iyi savunmacıya karşı %%85'in üzerinde başarı göstermemeli)" % ("GEÇTİ" if ok else "KALDI"))
	return ok


func _one_v_one(seed_: int, att: Dictionary, dfa: Dictionary) -> int:
	var s := make_scene(seed_, {}, {}, {"user_team": -1})
	var gx := Pitch.HL
	var a := place(s, 0, 9, Vector2(8.0, 0.0), Vector2.RIGHT)
	for k in att.keys():
		a.set(k, att[k])
	var d := place(s, 1, 2, Vector2(20.0, 1.0), Vector2.LEFT)
	for k in dfa.keys():
		d.set(k, dfa[k])
	place(s, 1, 0, Vector2(gx - 1.5, 0), Vector2.LEFT)
	give_ball(s, a)
	s.user_team = -1
	s.user_player = null
	for i in 720:
		s.step()
		for e in s.events:
			if e["t"] == "kick" and e["p"] == a and e["type"] == "shot":
				var dist := a.pos.distance_to(Vector2(gx, 0))
				s.dispose()
				return 1 if dist < 20.0 else 0
		s.events.clear()
		if s.ball.owner == a and Pitch.in_opp_box(a.pos, 1):
			s.dispose()
			return 1
		if (s.ball.owner != null and s.ball.owner.team == 1) or s.phase != MatchSim.Ph.PLAY:
			s.dispose()
			return -1
	s.dispose()
	return 0


## Kullanıcı pası: gösterilen yöndeki koşan arkadaşa yerden pas ve ara pası isabeti.
func t_user_pass(args: Array) -> bool:
	var n := int(args[0]) if args.size() > 0 else 100
	print("KULLANICI PASI  n=%d/hücre  pasör pas 65, baskısız; alıcı 16 m uzakta, pas yönüne dik koşuyor" % n)
	var ok := true
	for kind in ["ground", "through"]:
		for sp in [0.0, 4.0, 7.0]:
			var got := 0
			for i in n:
				var s := make_scene(3000 + i)
				var p := place(s, 0, 6, Vector2(0, 0), Vector2.RIGHT)
				var m := place(s, 0, 9, Vector2(14.0, -8.0), Vector2(0, 1))
				place(s, 1, 0, Vector2(Pitch.HL - 1.5, 0), Vector2.LEFT)
				place_static(s, 1, 3, Vector2(42.0, 14.0))
				place_static(s, 1, 4, Vector2(42.0, -22.0))
				s.user_player = p
				give_ball(s, p)
				for k in 20:
					m.use_target = true
					m.target = m.pos + Vector2(0.3, 1.0) * 10.0
					m.vel = Vector2(0.3, 1.0).normalized() * sp
					s.user_move = Vector2.ZERO
					s.step()
					s.events.clear()
					p.pos = Vector2.ZERO
					give_ball(s, p)
					s.teams[0].ai_t = 9.0     # takım yapay zekâsı alıcının koşusunu bozmasın
				s.user_move = (m.pos - p.pos).normalized()
				s.user_pass(kind, 0.5)
				# joystick pas yönünde basılı kalır (gerçek kullanım); alıcı yine de topa gelmeli
				for k in 200:
					s.teams[0].ai_t = 0.0 if k > 3 else 9.0
					s.step()
					var hit := false
					for e in s.events:
						if e["t"] == "trap" and e["p"] == m:
							hit = true
					s.events.clear()
					if hit:
						got += 1
						break
					if s.phase != MatchSim.Ph.PLAY:
						break
				s.dispose()
			var rate := 100.0 * got / n
			print("  %-8s alıcı hızı %.0f m/sn: kontrol edilen pas %5.1f%%" % [kind, sp, rate])
			if rate < (90.0 if kind == "ground" else 70.0):
				ok = false
	print("SONUÇ: %s (baskısız: yerden pas ≥ %%90, boş alana ara pası ≥ %%70 kontrol edilmeli)" % ("GEÇTİ" if ok else "KALDI"))
	return ok


## Kabul: kullanıcı kadrosu değiştiğinde rakibin sabit beceri ve karar parametreleri değişmez.
func t_strength_independence(_args: Array) -> bool:
	print("TAKIM GÜCÜ BAĞIMSIZLIĞI  rakip B sabit kadro (tohum 4242, güç 65), A zayıf (55) ve güçlü (88) iken")
	var snaps: Array = []
	for ra in [55.0, 88.0]:
		var a := TeamFactory.make("A", ra, 1234, "dengeli")
		var b := TeamFactory.make("B", 65.0, 4242, "dengeli")
		var s := MatchSim.new()
		s.setup(a, b, {"seed": 99, "match_minutes": 3.0, "auto_continue": true, "goal_pause": 0.2, "difficulty": 2})
		var guard := 0
		var e_min := [9.0, 9.0, 9.0]
		var e_max := [-9.0, -9.0, -9.0]
		while s.phase != MatchSim.Ph.FULL_TIME and guard < 60000:
			s.step()
			s.events.clear()
			guard += 1
		var t := s.teams[1]
		# kadronun tamamı: sahadakiler + oyundan çıkanlar + kullanılmayan yedekler (değişiklikten etkilenmez)
		var asum := 0.0
		for p in s.all_participants():
			if p.team == 1:
				for k in TeamFactory.ATTRS:
					asum += float(p.get("stamina_attr" if k == "stamina" else k))
		for bd in t.bench:
			for k in TeamFactory.ATTRS:
				asum += float(bd["attrs"][k])
		snaps.append({"attr_sum": asum, "difficulty": t.difficulty, "press": t.press, "line": t.line, "risk": t.risk, "tempo": t.tempo,
			"noise": s.bal["ai"].decide_noise[t.difficulty], "tick": s.bal["ai"].decide_tick[t.difficulty], "score": [s.teams[0].score, s.teams[1].score],
			"shots_b": t.stats.shots, "pass_b": "%d/%d" % [t.stats.pass_ok, t.stats.passes]})
		print("  A güç %2.0f: B özellik toplamı=%.2f zorluk=%d pres=%.2f çizgi=%.2f risk=%.2f tempo=%.2f karar gürültüsü=%.3f karar aralığı=%.2f | skor %d-%d, B şut %d, B pas %s" % [
			ra, asum, t.difficulty, t.press, t.line, t.risk, t.tempo, snaps[-1]["noise"], snaps[-1]["tick"], s.teams[0].score, s.teams[1].score, t.stats.shots, snaps[-1]["pass_b"]])
		s.dispose()
	var same := true
	for k in ["attr_sum", "difficulty", "press", "line", "risk", "tempo", "noise", "tick"]:
		if snaps[0][k] != snaps[1][k]:
			same = false
	print("  Not: maç içi uyarlama (_adapt) yalnızca skor, süre, oyuncu sayısı ve kondisyona bakar; rakip kadro gücünü okumaz.")
	print("SONUÇ: %s (rakibin özellikleri ve karar parametreleri iki durumda özdeş; yalnızca maç sonucu farklı)" % ("GEÇTİ" if same else "KALDI"))
	return same


## Karakter etiketleri: etkiler koşulludur (her durumda güç artışı değil) ve ölçülebilir.
func t_traits(_args: Array) -> bool:
	var fails: Array = []
	var gx := Pitch.HL
	print("KARAKTER ETİKETLERİ  (aynı oyuncu, etiketli / etiketsiz; şut sapması derece cinsinden, küçük = isabetli)")
	# nişancı: baskısız ve durdurarak vuruşta; baskı altında ve tek vuruşta etkisiz
	var s := make_scene(1)
	var sh := place(s, 0, 9, Vector2(gx - 16.0, 3.0), Vector2.RIGHT)
	place(s, 1, 0, Vector2(gx - 1.5, 0), Vector2.LEFT)
	give_ball(s, sh)
	var base := s.kicks.shot_sigma(sh, 0.7, "foot", false)
	sh.traits = ["nişancı"]
	var with_t := s.kicks.shot_sigma(sh, 0.7, "foot", false)
	var ft := s.kicks.shot_sigma(sh, 0.7, "foot", true)
	sh.traits = []
	var ft0 := s.kicks.shot_sigma(sh, 0.7, "foot", true)
	var df := place_static(s, 1, 2, sh.pos + Vector2(0.0, 1.2))
	var pr0 := s.kicks.shot_sigma(sh, 0.7, "foot", false)
	sh.traits = ["nişancı"]
	var pr1 := s.kicks.shot_sigma(sh, 0.7, "foot", false)
	print("  nişancı   baskısız: %.2f -> %.2f   tek vuruş: %.2f -> %.2f   baskı altında: %.2f -> %.2f" % [base, with_t, ft0, ft, pr0, pr1])
	if not (with_t < base * 0.9 and absf(ft - ft0) < 0.001 and absf(pr1 - pr0) < 0.001):
		fails.append("nişancı")
	# zehirli: ceza sahasında tek vuruşta etkili; ceza sahası dışında etkisiz
	df.on_pitch = false
	sh.traits = []
	sh.pos = Vector2(gx - 10.0, 2.0)
	give_ball(s, sh)
	var zb0 := s.kicks.shot_sigma(sh, 0.7, "foot", true)
	sh.traits = ["zehirli"]
	var zb1 := s.kicks.shot_sigma(sh, 0.7, "foot", true)
	sh.pos = Vector2(gx - 24.0, 2.0)
	give_ball(s, sh)
	var zo1 := s.kicks.shot_sigma(sh, 0.7, "foot", true)
	sh.traits = []
	var zo0 := s.kicks.shot_sigma(sh, 0.7, "foot", true)
	print("  zehirli   ceza sahasında tek vuruş: %.2f -> %.2f   ceza sahası dışında: %.2f -> %.2f" % [zb0, zb1, zo0, zo1])
	if not (zb1 < zb0 * 0.9 and absf(zo1 - zo0) < 0.001):
		fails.append("zehirli")
	s.dispose()
	# hızlı: kalkış ivmesi artar, en yüksek hız değişmez
	var d1 := [0.0, 0.0]
	var vmax := [0.0, 0.0]
	for k in 2:
		var s2 := make_scene(2, {}, {}, {"user_team": -1})
		var r := place(s2, 0, 9, Vector2(-30.0, 0.0), Vector2.RIGHT)
		if k == 1:
			r.traits = ["hızlı"]
		for i in 240:
			r.use_target = true
			r.target = Vector2(40.0, 0.0)
			r.arrive_slow = false
			r.want_sprint = true
			s2._update_player(r, MatchSim.DT, false)
			if i == 59:
				d1[k] = r.pos.x + 30.0
			vmax[k] = maxf(vmax[k], r.vel.length())
		s2.dispose()
	print("  hızlı     ilk 1 sn'de kat edilen yol: %.2f m -> %.2f m   en yüksek hız: %.2f -> %.2f m/sn" % [d1[0], d1[1], vmax[0], vmax[1]])
	if not (d1[1] > d1[0] + 0.15 and absf(vmax[1] - vmax[0]) < 0.05):
		fails.append("hızlı")
	# joker: mevki dışı ceza azalır, kendi mevkiinde fark yok
	var rng := RngUtil.make(3)
	var jp := PlayerModel.make(1, "MC", 70.0, 25, rng)
	jp["traits"] = []
	var own0 := PlayerModel.ability_at(jp, "MC")
	var off0 := PlayerModel.ability_at(jp, "DC")
	jp["traits"] = ["joker"]
	var own1 := PlayerModel.ability_at(jp, "MC")
	var off1 := PlayerModel.ability_at(jp, "DC")
	print("  joker     kendi mevkii (MC): %.1f -> %.1f   mevki dışı (DC): %.1f -> %.1f" % [own0, own1, off0, off1])
	if not (absf(own1 - own0) < 0.001 and off1 > off0 + 3.0):
		fails.append("joker")
	print("  gözcü, kalkan, oyun kurucu, esnek bilek: etkileri kodda tanımlı (kicks.gd, match_sim.gd, match_ai.gd); bu testte ayrı ölçülmedi.")
	print("SONUÇ: %s (başarısız: %s)" % ["GEÇTİ" if fails.is_empty() else "KALDI", str(fails)])
	return fails.is_empty()
