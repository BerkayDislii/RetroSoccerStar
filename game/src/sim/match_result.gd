class_name MatchResult
## Maç sonucu sözleşmesi. Oynanan ve simüle edilen maçlar aynı yapıyı üretir:
## { score:[a,b], events:[...], team_stats:[{},{}], players:[{uid, team, min, goals, ... , rating, short}], shootout:{} }

const STAT_KEYS := ["goals", "assists", "shots", "on_target", "passes", "pass_ok", "key_passes", "tackles", "tackle_ok",
	"interceptions", "saves", "fouls", "dribbles", "lost", "conceded", "crosses", "headers_won"]


## Mevkiye duyarlı maç performans puanı (overall'dan bağımsız). 3.0 .. 10.0
static func rating(line: String, s: Dictionary, minutes: float, team_goals_against: int, result: int, yellow: int, red: bool) -> float:
	var r := 6.0
	var g: float = s.get("goals", 0)
	var gw := 1.0
	if line == "A":
		gw = 0.9
	elif line == "D" or line == "G":
		gw = 1.15
	r += g * gw
	r += float(s.get("assists", 0)) * 0.65
	r += minf(float(s.get("key_passes", 0)) * 0.15, 0.9)
	var sh: float = s.get("shots", 0)
	var on: float = s.get("on_target", 0)
	r += on * 0.1 - (sh - on) * 0.03
	var pa: float = s.get("passes", 0)
	if pa >= 4.0:
		var acc: float = float(s.get("pass_ok", 0)) / pa
		r += (acc - 0.7) * 1.3 * minf(1.0, pa / 15.0)
	r += minf(float(s.get("tackle_ok", 0)) * 0.14, 1.2)
	r -= maxf(0.0, float(s.get("tackles", 0)) - float(s.get("tackle_ok", 0))) * 0.03
	r += minf(float(s.get("interceptions", 0)) * 0.12, 1.2)
	r += minf(float(s.get("headers_won", 0)) * 0.05, 0.4)
	r += minf(float(s.get("dribbles", 0)) * 0.08, 0.6)
	r -= minf(float(s.get("lost", 0)) * 0.04, 0.6)
	r -= float(s.get("fouls", 0)) * 0.08
	r -= yellow * 0.3
	if red:
		r -= 1.5
	var played_most := minutes >= 55.0
	if line == "G":
		r += float(s.get("saves", 0)) * 0.3
		r -= team_goals_against * 0.35
		if team_goals_against == 0 and played_most:
			r += 0.6
	elif line == "D":
		r -= team_goals_against * 0.2
		if team_goals_against == 0 and played_most:
			r += 0.6
	elif line == "M":
		r -= team_goals_against * 0.07
		if team_goals_against == 0 and played_most:
			r += 0.2
	r += 0.2 * result
	# kısa süre oynayanlarda puan sınırlıdır: 6.0'a doğru çekilir
	if minutes < 15.0:
		r = lerpf(6.0, r, clampf(minutes / 15.0, 0.2, 1.0))
	return clampf(r, 3.0, 10.0)


static func from_sim(sim: MatchSim) -> Dictionary:
	var res := {"score": [sim.teams[0].score, sim.teams[1].score], "events": sim.log.duplicate(true),
		"team_stats": [], "players": [], "shootout": sim.shootout.duplicate(true), "played": true}
	var tot: float = maxf(1.0, sim.teams[0].stats.poss + sim.teams[1].stats.poss)
	for t in sim.teams:
		var ts: Dictionary = t.stats.duplicate()
		ts["possession"] = 100.0 * t.stats.poss / tot
		ts["name"] = t.name
		ts["id"] = t.id
		res["team_stats"].append(ts)
	for p in sim.all_participants():
		var ga: int = sim.teams[1 - p.team].score
		var gf: int = sim.teams[p.team].score
		var rr := 0
		if gf > ga:
			rr = 1
		elif gf < ga:
			rr = -1
		var minutes: float = p.minutes
		if minutes < 0.5:
			continue
		var d := {"uid": p.uid, "name": p.name, "team": p.team, "line": p.line, "role": p.role, "number": p.number,
			"min": minutes, "yellow": p.yellow, "red": p.red, "stamina": p.stamina,
			"rating": rating(p.line, p.st, minutes, ga, rr, p.yellow, p.red), "short": minutes < 15.0}
		for k in STAT_KEYS:
			d[k] = int(p.st.get(k, 0))
		res["players"].append(d)
	return res
