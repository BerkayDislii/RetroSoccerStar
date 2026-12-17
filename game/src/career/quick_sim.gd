class_name QuickSim
## Hızlı maç simülasyonu: tam maç motorunu çalıştırmadan, kadro özelliklerinden sonuç üretir.
## Çıktı, oynanan maçlarla AYNI sonuç sözleşmesindedir (MatchResult): skor, olaylar, oyuncu satırları.

static func _poisson(lam: float, rng: RandomNumberGenerator) -> int:
	var l := exp(-lam)
	var k := 0
	var p := 1.0
	while true:
		p *= rng.randf()
		if p <= l:
			return k
		k += 1
		if k > 12:
			return k
	return k


## lineup: [{p: oyuncu sözlüğü, role: yuva rolü}] (11) ; bench: [oyuncu sözlüğü]
static func strengths(lineup: Array) -> Dictionary:
	var sum := {"G": 0.0, "D": 0.0, "M": 0.0, "A": 0.0}
	var cnt := {"G": 0, "D": 0, "M": 0, "A": 0}
	for e in lineup:
		var p: Dictionary = e["p"]
		var g := PlayerModel.group(e["role"])
		var line: String = PlayerModel.GROUP_LINE[g]
		var ab := PlayerModel.ability_at(p, e["role"]) * (0.9 + 0.1 * float(p.get("fitness", 1.0))) + float(p.get("form", 0.0)) * 1.5
		sum[line] += ab
		cnt[line] += 1
	var g_ := float(sum["G"]) / maxf(1.0, cnt["G"])
	var d_ := float(sum["D"]) / maxf(1.0, cnt["D"])
	var m_ := float(sum["M"]) / maxf(1.0, cnt["M"])
	var a_ := float(sum["A"]) / maxf(1.0, cnt["A"]) if int(cnt["A"]) > 0 else m_ - 3.0
	var missing := 11 - lineup.size()
	return {"off": 0.55 * a_ + 0.35 * m_ + 0.1 * d_ - missing * 2.5, "def": 0.5 * d_ + 0.25 * m_ + 0.25 * g_ - missing * 2.5}


static func _pick(weights: Array, rng: RandomNumberGenerator) -> int:
	var tot := 0.0
	for w in weights:
		tot += float(w)
	if tot <= 0.0:
		return 0
	var r := rng.randf() * tot
	for i in weights.size():
		r -= float(weights[i])
		if r <= 0.0:
			return i
	return weights.size() - 1


static func play(home: Dictionary, away: Dictionary, rng: RandomNumberGenerator, must_have_winner: bool = false) -> Dictionary:
	var sides := [home, away]
	var st := [strengths(home["lineup"]), strengths(away["lineup"])]
	var lam := [
		clampf(1.12 * exp(0.055 * (float(st[0]["off"]) - float(st[1]["def"]))) * 1.08, 0.1, 4.5),
		clampf(1.12 * exp(0.055 * (float(st[1]["off"]) - float(st[0]["def"]))) * 0.94, 0.1, 4.5)]
	var goals := [_poisson(lam[0], rng), _poisson(lam[1], rng)]
	var res := {"score": goals.duplicate(), "events": [], "team_stats": [], "players": [], "shootout": {}, "played": false}
	var rows := [{}, {}]
	for ti in 2:
		var lu: Array = sides[ti]["lineup"]
		for e in lu:
			var p: Dictionary = e["p"]
			var grp := PlayerModel.group(e["role"])
			rows[ti][int(p["uid"])] = {"uid": int(p["uid"]), "name": Names.short(p["name"]), "team": ti, "line": PlayerModel.GROUP_LINE[grp], "role": e["role"],
				"number": 0, "min": 90.0, "yellow": 0, "red": false, "stamina": 0.5, "goals": 0, "assists": 0, "shots": 0, "on_target": 0,
				"passes": 0, "pass_ok": 0, "key_passes": 0, "tackles": 0, "tackle_ok": 0, "interceptions": 0, "saves": 0, "fouls": 0,
				"dribbles": 0, "lost": 0, "conceded": 0, "crosses": 0, "headers_won": 0, "_p": p, "_grp": grp}
	# değişiklikler: 60-80. dakikalar arasında en çok 3
	for ti in 2:
		var bench: Array = sides[ti].get("bench", [])
		var lu2: Array = sides[ti]["lineup"]
		var nsub := mini(3, bench.size())
		var used := {}
		for s in nsub:
			var b: Dictionary = bench[s]
			if PlayerModel.group(b["role"]) == "GK":
				continue
			var cands: Array = []
			for e in lu2:
				var ep: Dictionary = e["p"]
				if PlayerModel.group(e["role"]) != "GK" and not used.has(int(ep["uid"])):
					cands.append(e)
			if cands.is_empty():
				break
			cands.sort_custom(func(x, y): return float(x["p"].get("fitness", 1.0)) < float(y["p"].get("fitness", 1.0)))
			var out_e: Dictionary = cands[0]
			var m := float(58 + int(rng.randi() % 25))
			var orow: Dictionary = rows[ti][int(out_e["p"]["uid"])]
			orow["min"] = m
			used[int(out_e["p"]["uid"])] = true
			used[int(b["uid"])] = true
			var grp2: String = orow["_grp"]
			rows[ti][int(b["uid"])] = orow.duplicate()
			var nr: Dictionary = rows[ti][int(b["uid"])]
			nr["uid"] = int(b["uid"])
			nr["name"] = Names.short(b["name"])
			nr["min"] = 90.0 - m
			nr["_p"] = b
			nr["_grp"] = grp2
			res["events"].append({"type": "sub", "min": int(m), "team": ti, "out": orow["name"], "in": nr["name"], "out_uid": orow["uid"], "in_uid": nr["uid"]})
	# goller
	for ti in 2:
		var uids: Array = rows[ti].keys()
		for g in int(goals[ti]):
			var minute := 1 + int(rng.randi() % 90)
			var wts: Array = []
			var elig: Array = []
			for u in uids:
				var r: Dictionary = rows[ti][u]
				var p: Dictionary = r["_p"]
				var a: Dictionary = p["attrs"]
				var w := 0.0
				match r["line"]:
					"A":
						w = float(a["finishing"]) * 3.0
					"M":
						w = float(a["finishing"]) * (1.9 if r["_grp"] == "AM" else 1.1)
					"D":
						w = float(a["heading"]) * 0.28
				w *= float(r["min"]) / 90.0
				wts.append(w)
				elig.append(u)
			var su: int = elig[_pick(wts, rng)]
			var srow: Dictionary = rows[ti][su]
			srow["goals"] += 1
			srow["shots"] += 1
			srow["on_target"] += 1
			var au := -1
			var an := ""
			if rng.randf() < 0.72:
				var w2: Array = []
				var e2: Array = []
				for u in uids:
					if u == su:
						continue
					var r2: Dictionary = rows[ti][u]
					var a2: Dictionary = r2["_p"]["attrs"]
					var w3 := float(a2["passing"]) + float(a2["vision"]) + float(a2["crossing"]) * 0.6
					if r2["line"] == "D":
						w3 *= 0.45
					elif r2["line"] == "G":
						w3 *= 0.03
					w2.append(w3 * float(r2["min"]) / 90.0)
					e2.append(u)
				au = e2[_pick(w2, rng)]
				rows[ti][au]["assists"] += 1
				rows[ti][au]["key_passes"] += 1
				an = rows[ti][au]["name"]
			res["events"].append({"type": "goal", "min": minute, "team": ti, "uid": su, "name": srow["name"], "own": false, "assist_uid": au, "assist": an})
	# takım istatistikleri ve oyuncu ayrıntıları
	var poss0 := clampf(50.0 + (float(st[0]["off"]) + float(st[0]["def"]) - float(st[1]["off"]) - float(st[1]["def"])) * 0.6 + rng.randf_range(-6.0, 6.0), 28.0, 72.0)
	for ti in 2:
		var ot := 1 - ti
		var on_extra := _poisson(2.3 + 0.35 * float(lam[ti]), rng)
		var off_t := _poisson(4.5 + 0.5 * float(lam[ti]), rng)
		var yel := _poisson(1.5, rng)
		var ts := {"shots": int(goals[ti]) + on_extra + off_t, "on_target": int(goals[ti]) + on_extra, "possession": (poss0 if ti == 0 else 100.0 - poss0),
			"passes": 0, "pass_ok": 0, "corners": _poisson(4.5, rng), "fouls": 8 + int(rng.randi() % 8), "offsides": _poisson(1.8, rng),
			"saves": 0, "yellows": yel, "reds": 0, "name": sides[ti].get("name", ""), "id": sides[ti].get("id", 0)}
		var uids2: Array = rows[ti].keys()
		for u in uids2:
			var r: Dictionary = rows[ti][u]
			var a: Dictionary = r["_p"]["attrs"]
			var mf := float(r["min"]) / 90.0
			var base_pass := {"G": 18.0, "D": 38.0, "M": 46.0, "A": 24.0}
			var np := int(float(base_pass[r["line"]]) * mf * rng.randf_range(0.7, 1.3))
			var acc := clampf(0.6 + float(a["passing"]) * 0.0035 + rng.randf_range(-0.06, 0.06), 0.4, 0.97)
			r["passes"] = np
			r["pass_ok"] = int(np * acc)
			ts["passes"] += np
			ts["pass_ok"] += int(np * acc)
			if r["line"] == "D" or r["_grp"] == "DM":
				var tk := _poisson(2.6 * mf, rng)
				r["tackles"] = tk
				r["tackle_ok"] = int(round(tk * clampf(0.35 + float(a["defending"]) * 0.006, 0.3, 0.9)))
				r["interceptions"] = _poisson((0.8 + float(a["positioning"]) * 0.02) * mf, rng)
			elif r["line"] == "M":
				r["tackles"] = _poisson(1.4 * mf, rng)
				r["tackle_ok"] = int(r["tackles"] * 0.55)
				r["interceptions"] = _poisson(0.9 * mf, rng)
			if r["line"] == "A" or r["_grp"] == "AM":
				var sh := _poisson(1.3 * mf, rng)
				r["shots"] += sh
				r["on_target"] += int(sh * 0.4)
				r["dribbles"] = _poisson(1.0 * mf, rng)
		# kaleci kurtarışları: rakibin isabetli şutu - gol
		res["team_stats"].append(ts)
	for ti in 2:
		var ot2 := 1 - ti
		var sv: int = maxi(0, int(res["team_stats"][ot2]["on_target"]) - int(goals[ot2]))
		res["team_stats"][ti]["saves"] = sv
		for u in rows[ti].keys():
			var r: Dictionary = rows[ti][u]
			if r["line"] == "G":
				r["saves"] = sv
				r["conceded"] = int(goals[ot2])
		# kartlar
		var uu: Array = rows[ti].keys()
		for y in int(res["team_stats"][ti]["yellows"]):
			var cu: int = uu[rng.randi() % uu.size()]
			var cr: Dictionary = rows[ti][cu]
			if int(cr["yellow"]) == 0 and cr["line"] != "G":
				cr["yellow"] = 1
				res["events"].append({"type": "yellow", "min": 1 + int(rng.randi() % 90), "team": ti, "uid": cu, "name": cr["name"]})
		if rng.randf() < 0.04:
			var ru: int = uu[rng.randi() % uu.size()]
			var rr: Dictionary = rows[ti][ru]
			if rr["line"] != "G":
				rr["red"] = true
				res["team_stats"][ti]["reds"] = 1
				res["events"].append({"type": "red", "min": 20 + int(rng.randi() % 70), "team": ti, "uid": ru, "name": rr["name"]})
	if must_have_winner and goals[0] == goals[1]:
		var w := 0 if rng.randf() < 0.5 + (float(st[0]["off"]) - float(st[1]["off"])) * 0.01 else 1
		var ws := 3 + int(rng.randi() % 3)
		res["shootout"] = {"score": [ws if w == 0 else ws - 1, ws if w == 1 else ws - 1], "winner": w, "kicks": []}
	res["events"].sort_custom(func(x, y): return int(x["min"]) < int(y["min"]))
	# puanlar (oynanan maçlarla aynı işlev)
	for ti in 2:
		var ga: int = goals[1 - ti]
		var gf: int = goals[ti]
		var rs := 1 if gf > ga else (-1 if gf < ga else 0)
		for u in rows[ti].keys():
			var r: Dictionary = rows[ti][u]
			var ab := PlayerModel.ability_at(r["_p"], r["role"])
			var rt := MatchResult.rating(r["line"], r, float(r["min"]), ga, rs, int(r["yellow"]), bool(r["red"]))
			rt = clampf(rt + (ab - 62.0) * 0.012 + rng.randfn(0.0, 0.35), 3.0, 10.0)
			r["rating"] = rt
			r["short"] = float(r["min"]) < 15.0
			r.erase("_p")
			r.erase("_grp")
			res["players"].append(r)
	return res
