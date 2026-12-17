class_name Career
extends RefCounted
## Kariyer durumu ve dünya simülasyonu. Durumun tamamı `d` sözlüğündedir ve JSON olarak kaydedilir.
## Kimlikler (oyuncu uid, kulüp id) kalıcıdır; isim ya da kulüp değişse de geçmiş kopmaz.
## JSON'dan dönen sayılar float olduğu için sözlük anahtarları metindir ve tam sayılar int() ile okunur.

const DATA_VERSION := "0-uretilmis"
const TIER_SIZES := [20, 24, 24, 24, 24]
const TIER_NAMES := ["1. Lig (üretilmiş)", "2. Lig (üretilmiş)", "3. Lig (üretilmiş)", "4. Lig (üretilmiş)", "5. Lig (üretilmiş)"]
const TIER_RATING := [76.0, 68.5, 62.5, 57.0, 52.0]
const TIER_INCOME := [640000.0, 300000.0, 165000.0, 98000.0, 62000.0]     # haftalık temel gelir
const SEASON_WEEKS := 46
const PROMOTE := 3
const WINDOWS := [[0, 6], [22, 26]]           # transfer dönemleri (hafta aralıkları, dahil)
const CUP_WEEKS := [3, 9, 15, 21, 27, 33, 39]   # 7 tur: 104 kulüp ön eleme + 12 bay -> 64 -> ... -> final
const CUP_NAME := "Lig Kupası (üretilmiş)"
const SQUAD_ROLES := ["GK", "GK", "DR", "DL", "DC", "DC", "DC", "DC", "DM", "MC", "MC", "MC", "MC", "AM", "MR", "ML", "WR", "WL", "FW", "FW", "FW", "DR"]

var d: Dictionary = {}
var rng := RandomNumberGenerator.new()
var _week_minutes: Dictionary = {}


# ====================================================================== kurulum

static func create(seed_: int, user_tier: int = 4, user_pick: int = 0, manager: String = "Menajer") -> Career:
	var c := Career.new()
	c.rng = RngUtil.make(seed_)
	c.d = {"format": 1, "data_version": DATA_VERSION, "seed": seed_, "season": 1, "year": 2026, "week": 0, "next_uid": 1,
		"clubs": {}, "players": {}, "leagues": [], "free_agents": [], "user_club": -1,
		"manager": {"name": manager, "level": 1, "xp": 0},
		"history": {"seasons": [], "transfers": [], "matches": []}, "records": {}, "offers": [], "listed": [], "scouting": {},
		"news": [], "meta": {}}
	var used := {}
	var cid := 1
	for tier in TIER_SIZES.size():
		var lg := {"name": TIER_NAMES[tier], "tier": tier, "clubs": [], "fixtures": [], "table": {}}
		for i in int(TIER_SIZES[tier]):
			var rating: float = float(TIER_RATING[tier]) + c.rng.randfn(0.0, 2.6)
			c._make_club(cid, tier, rating, used)
			lg["clubs"].append(cid)
			cid += 1
		c.d["leagues"].append(lg)
	for i in 60:
		var fa := PlayerModel.make(c._uid(), SQUAD_ROLES[c.rng.randi() % SQUAD_ROLES.size()], c.rng.randf_range(46.0, 66.0), 19 + int(c.rng.randi() % 15), c.rng)
		c.d["players"][str(fa["uid"])] = fa
		c.d["free_agents"].append(int(fa["uid"]))
	var lg_user: Dictionary = c.d["leagues"][clampi(user_tier, 0, TIER_SIZES.size() - 1)]
	c.d["user_club"] = int(lg_user["clubs"][clampi(user_pick, 0, lg_user["clubs"].size() - 1)])
	c._start_season()
	c._update_meta()
	return c


func _uid() -> int:
	var u := int(d["next_uid"])
	d["next_uid"] = u + 1
	return u


func _make_club(cid: int, tier: int, rating: float, used: Dictionary) -> void:
	var name := Names.club(rng, used)
	var hue := rng.randf()
	var shirt := Color.from_hsv(hue, rng.randf_range(0.55, 0.9), rng.randf_range(0.6, 0.95)).to_html(false)
	var shorts := "ffffff" if rng.randf() < 0.6 else Color.from_hsv(fmod(hue + 0.5, 1.0), 0.6, 0.3).to_html(false)
	var styles := TeamFactory.STYLES.keys()
	var style: String = styles[rng.randi() % styles.size()]
	var club := {"id": cid, "name": name, "short": Names.abbrev(name), "tier": tier, "rep": clampf(rating + rng.randfn(0.0, 2.0), 30.0, 95.0),
		"colors": {"shirt": shirt, "shorts": shorts, "socks": shirt, "gk": "f2c230"},
		"budget": float(TIER_INCOME[tier]) * rng.randf_range(4.0, 12.0),
		"facilities": {"training": clampi(5 - tier + int(rng.randi() % 2) - 1, 1, 5), "youth": clampi(5 - tier + int(rng.randi() % 3) - 1, 1, 5), "stadium": clampi(5 - tier, 1, 5)},
		"formation": TeamFactory.STYLE_FORMATION[style], "style": style, "tactics": TeamFactory.STYLES[style].duplicate(),
		"players": [], "train": {"intensity": 1.0, "focus": ""}, "must": [], "history": [], "scout": clampi(3 - tier / 2, 1, 5)}
	d["clubs"][str(cid)] = club
	for role in SQUAD_ROLES:
		var age := 17 + int(rng.randi() % 18)
		var r := rating + rng.randfn(0.0, 3.2) - (3.0 if age < 21 else 0.0) - (1.5 if age > 32 else 0.0)
		var p := PlayerModel.make(_uid(), role, r, age, rng)
		_join(p, cid, int(d["season"]) + 1 + int(rng.randi() % 4))
		d["players"][str(p["uid"])] = p


func _join(p: Dictionary, cid: int, contract_end: int) -> void:
	p["club"] = cid
	p["contract_end"] = contract_end
	p["wage"] = PlayerModel.wage(p)
	var cl: Dictionary = d["clubs"][str(cid)]
	if not cl["players"].has(int(p["uid"])):
		cl["players"].append(int(p["uid"]))
	var cs: Array = p["clubs"]
	if cs.is_empty() or int(cs[cs.size() - 1]["club"]) != cid:
		cs.append({"club": cid, "name": cl["name"], "from": int(d["season"])})


# ====================================================================== erişim

## Sözlük anahtarlarını belirli (sıralı) düzende döndürür: kayıt/yükleme sonrası dolaşma sırası
## değişse de rastgele sayı tüketimi aynı kalır (tekrarlanabilirlik).
static func skeys(dict: Dictionary) -> Array:
	var k := dict.keys()
	k.sort()
	return k


func club(cid: int) -> Dictionary:
	return d["clubs"][str(cid)]


func player(uid: int) -> Dictionary:
	return d["players"][str(uid)]


func user_club() -> Dictionary:
	return club(int(d["user_club"]))


func league_of(cid: int) -> Dictionary:
	return d["leagues"][int(club(cid)["tier"])]


func squad(cid: int) -> Array:
	var out: Array = []
	for u in club(cid)["players"]:
		out.append(player(int(u)))
	return out


func in_window() -> bool:
	var w := int(d["week"])
	for win in WINDOWS:
		if w >= int(win[0]) and w <= int(win[1]):
			return true
	return false


func _update_meta() -> void:
	var uc := user_club()
	d["meta"] = {"club": uc["name"], "season": int(d["season"]), "week": int(d["week"]), "tier": int(uc["tier"]), "manager": d["manager"]["name"],
		"data_version": d.get("data_version", "")}


func _news(txt: String) -> void:
	var n: Array = d["news"]
	n.push_front({"s": int(d["season"]), "w": int(d["week"]), "t": txt})
	if n.size() > 40:
		n.resize(40)


func season_row(p: Dictionary) -> Dictionary:
	## Oyuncunun bu sezon ve bu kulüpteki istatistik satırı (yoksa oluşturur).
	var rows: Array = p["seasons"]
	var s := int(d["season"])
	var cid := int(p["club"])
	if not rows.is_empty():
		var last: Dictionary = rows[rows.size() - 1]
		if int(last["s"]) == s and int(last["club"]) == cid:
			return last
	var row := {"s": s, "club": cid, "tier": (int(club(cid)["tier"]) if cid > 0 else -1), "apps": 0, "min": 0, "goals": 0, "ast": 0, "rat": 0.0, "yel": 0, "red": 0, "cs": 0}
	rows.append(row)
	return row


static func career_totals(p: Dictionary) -> Dictionary:
	var t := {"apps": 0, "min": 0, "goals": 0, "ast": 0, "rat": 0.0, "yel": 0, "red": 0}
	for r in p["seasons"]:
		for k in t.keys():
			t[k] += r.get(k, 0)
	return t


# ====================================================================== fikstür ve tablo

func _start_season() -> void:
	for lg in d["leagues"]:
		var ids: Array = lg["clubs"].duplicate()
		# karıştır
		for i in range(ids.size() - 1, 0, -1):
			var j := int(rng.randi() % (i + 1))
			var tmp = ids[i]
			ids[i] = ids[j]
			ids[j] = tmp
		var n := ids.size()
		var rounds: Array = []
		var arr: Array = ids.duplicate()
		for r in n - 1:
			var rd: Array = []
			for i in n / 2:
				var a: int = int(arr[i])
				var b: int = int(arr[n - 1 - i])
				if (r + i) % 2 == 0:
					rd.append([a, b, -1, -1, 0])
				else:
					rd.append([b, a, -1, -1, 0])
			rounds.append(rd)
			var last = arr.pop_back()
			arr.insert(1, last)
		var second: Array = []
		for rd in rounds:
			var rd2: Array = []
			for f in rd:
				rd2.append([f[1], f[0], -1, -1, 0])
			second.append(rd2)
		lg["fixtures"] = rounds + second
		lg["table"] = {}
		for cid in lg["clubs"]:
			lg["table"][str(int(cid))] = {"p": 0, "w": 0, "d": 0, "l": 0, "gf": 0, "ga": 0, "pts": 0}
	d["week"] = 0
	d["offers"] = []
	_cup_start()


func standings(tier: int) -> Array:
	var lg: Dictionary = d["leagues"][tier]
	var rows: Array = []
	for cid in lg["clubs"]:
		var r: Dictionary = lg["table"][str(int(cid))].duplicate()
		r["id"] = int(cid)
		r["name"] = club(int(cid))["name"]
		rows.append(r)
	rows.sort_custom(func(a, b):
		if int(a["pts"]) != int(b["pts"]):
			return int(a["pts"]) > int(b["pts"])
		var gda := int(a["gf"]) - int(a["ga"])
		var gdb := int(b["gf"]) - int(b["ga"])
		if gda != gdb:
			return gda > gdb
		if int(a["gf"]) != int(b["gf"]):
			return int(a["gf"]) > int(b["gf"])
		return int(a["id"]) < int(b["id"]))
	return rows


func position(cid: int) -> int:
	var st := standings(int(club(cid)["tier"]))
	for i in st.size():
		if int(st[i]["id"]) == cid:
			return i + 1
	return 0


## Kullanıcının bu haftaki maçı: {tier, round, idx, home, away} ya da boş.
func user_fixture() -> Dictionary:
	var uc := int(d["user_club"])
	var tier := int(club(uc)["tier"])
	var lg: Dictionary = d["leagues"][tier]
	var w := int(d["week"])
	if w >= lg["fixtures"].size():
		return {}
	var rd: Array = lg["fixtures"][w]
	for i in rd.size():
		var f: Array = rd[i]
		if int(f[0]) == uc or int(f[1]) == uc:
			return {"tier": tier, "round": w, "idx": i, "home": int(f[0]), "away": int(f[1]), "played": int(f[4]) == 1}
	return {}


# ====================================================================== kadro seçimi

func available(p: Dictionary) -> bool:
	return int(p.get("injury", 0)) <= 0 and int(p.get("susp", 0)) <= 0


## İlk 11 + yedekler. Dönen: {lineup: [{p, role}], bench: [p]}
## Yapay zekâ kulüpleri kadrosunu üç haftada bir (ya da seçilen oyuncu sakatlanınca / ayrılınca) yeniler;
## seçim kulüp durumunda saklanır, böylece kayıt/yükleme sonucu değiştirmez.
func pick_lineup(cid: int) -> Dictionary:
	var cl := club(cid)
	var slots := Formations.slots(cl["formation"])
	if cid != int(d["user_club"]) and cl.has("xi") and (int(d["week"]) + cid) % 3 != 0:
		var xi: Array = cl["xi"]
		var okc := xi.size() == 11
		var lu0: Array = []
		if okc:
			for i in 11:
				var key := str(int(xi[i]))
				if not d["players"].has(key):
					okc = false
					break
				var xp: Dictionary = d["players"][key]
				if int(xp["club"]) != cid or not available(xp):
					okc = false
					break
				lu0.append({"p": xp, "role": slots[i][0]})
		if okc:
			var b0: Array = []
			for u in cl.get("xb", []):
				var k2 := str(int(u))
				if d["players"].has(k2) and int(d["players"][k2]["club"]) == cid and available(d["players"][k2]):
					b0.append(d["players"][k2])
			return {"lineup": lu0, "bench": b0, "name": cl["name"], "id": cid}
	var pool: Array = []
	for p in squad(cid):
		if available(p):
			pool.append(p)
	var lineup: Array = []
	lineup.resize(11)
	var taken := {}
	# kullanıcının ilk 11'e sabitlediği oyuncular önce yerleşir (her biri en uygun boş yuvaya)
	for mu in cl.get("must", []):
		var uid := int(mu)
		if not d["players"].has(str(uid)) or taken.has(uid):
			continue
		var mp := player(uid)
		if int(mp["club"]) != cid or not available(mp):
			continue
		var bi := -1
		var bsc := -1e9
		for i in 11:
			if lineup[i] != null:
				continue
			var sc0 := PlayerModel.ability_at(mp, slots[i][0])
			if sc0 > bsc:
				bsc = sc0
				bi = i
		if bi >= 0:
			lineup[bi] = {"p": mp, "role": slots[bi][0]}
			taken[uid] = true
	# boş yuvaları en uygun oyuncuyla doldur (önce kaleci)
	var order := range(11)
	for i in order:
		if lineup[i] != null:
			continue
		var role: String = slots[i][0]
		var best: Dictionary = {}
		var bs := -1e9
		for p in pool:
			if taken.has(int(p["uid"])):
				continue
			var s := PlayerModel.ability_at(p, role) * (0.85 + 0.15 * float(p.get("fitness", 1.0)))
			if s > bs:
				bs = s
				best = p
		if not best.is_empty():
			lineup[i] = {"p": best, "role": role}
			taken[int(best["uid"])] = true
	var lu: Array = []
	for e in lineup:
		if e != null:
			lu.append(e)
	var rest: Array = []
	for p in pool:
		if not taken.has(int(p["uid"])):
			rest.append(p)
	rest.sort_custom(func(a, b): return PlayerModel.overall(a) > PlayerModel.overall(b))
	var bench: Array = []
	var gk_done := false
	for p in rest:
		if bench.size() >= 7:
			break
		if PlayerModel.group(p["role"]) == "GK":
			if gk_done:
				continue
			gk_done = true
		bench.append(p)
	if cid != int(d["user_club"]) and lu.size() == 11:
		var xi2: Array = []
		for e in lu:
			xi2.append(int(e["p"]["uid"]))
		var xb2: Array = []
		for p in bench:
			xb2.append(int(p["uid"]))
		cl["xi"] = xi2
		cl["xb"] = xb2
	return {"lineup": lu, "bench": bench, "name": cl["name"], "id": cid}


## Maç motoru (MatchSim) için takım sözlüğü.
func match_team(cid: int) -> Dictionary:
	var cl := club(cid)
	var sel := pick_lineup(cid)
	var players: Array = []
	var num := 1
	for e in sel["lineup"]:
		var p: Dictionary = e["p"]
		players.append({"uid": int(p["uid"]), "name": Names.short(p["name"]), "number": num, "role": e["role"], "attrs": p["attrs"].duplicate(),
			"traits": p.get("traits", []), "foot": int(p.get("foot", 1)), "weak_foot": int(p.get("weak_foot", 3)), "fitness": float(p.get("fitness", 1.0))})
		num += 1
	for p in sel["bench"]:
		players.append({"uid": int(p["uid"]), "name": Names.short(p["name"]), "number": num, "role": p["role"], "attrs": p["attrs"].duplicate(),
			"traits": p.get("traits", []), "foot": int(p.get("foot", 1)), "weak_foot": int(p.get("weak_foot", 3)), "fitness": float(p.get("fitness", 1.0))})
		num += 1
	return {"id": cid, "name": cl["name"], "short": cl["short"], "colors": cl["colors"], "formation": cl["formation"], "tactics": cl["tactics"].duplicate(), "players": players}


func team_strength(cid: int) -> float:
	var st := QuickSim.strengths(pick_lineup(cid)["lineup"])
	return (float(st["off"]) + float(st["def"])) * 0.5


# ====================================================================== hafta

# ====================================================================== kupa

func _cup_start() -> void:
	var alive: Array = []
	for key in skeys(d["clubs"]):
		alive.append(int(d["clubs"][key]["id"]))
	d["cup"] = {"round": 0, "ties": [], "alive": alive, "done": false, "winner": -1, "log": []}
	_cup_draw()


func _cup_draw() -> void:
	var cup: Dictionary = d["cup"]
	var alive: Array = cup["alive"].duplicate()
	var byes: Array = []
	if int(cup["round"]) == 0 and alive.size() > 64:
		# en itibarlı kulüpler ilk turu bay geçer (64'e inecek kadar)
		var nb := 128 - alive.size()
		alive.sort_custom(func(a, b):
			var ra := float(club(int(a))["rep"])
			var rb := float(club(int(b))["rep"])
			return ra > rb if ra != rb else int(a) < int(b))
		byes = alive.slice(0, nb)
		alive = alive.slice(nb)
	for i in range(alive.size() - 1, 0, -1):
		var j := int(rng.randi() % (i + 1))
		var tmp = alive[i]
		alive[i] = alive[j]
		alive[j] = tmp
	var ties: Array = []
	var k := 0
	while k + 1 < alive.size():
		ties.append([int(alive[k]), int(alive[k + 1]), -1, -1, 0, -1])
		k += 2
	cup["ties"] = ties
	cup["byes"] = byes


func cup_round_name() -> String:
	var n: int = d["cup"]["ties"].size()
	match n:
		1:
			return "Final"
		2:
			return "Yarı final"
		4:
			return "Çeyrek final"
		_:
			return "%d. tur (son %d)" % [int(d["cup"]["round"]) + 1, n * 2 + d["cup"].get("byes", []).size()]


func cup_round_due() -> bool:
	var cup: Dictionary = d["cup"]
	if bool(cup["done"]) or int(cup["round"]) >= CUP_WEEKS.size():
		return false
	return int(d["week"]) >= int(CUP_WEEKS[int(cup["round"])])


## Kullanıcının bu haftaki kupa eşleşmesi (varsa): {idx, home, away}
func user_cup_tie() -> Dictionary:
	if not cup_round_due():
		return {}
	var uc := int(d["user_club"])
	var ties: Array = d["cup"]["ties"]
	for i in ties.size():
		var t: Array = ties[i]
		if int(t[4]) == 0 and (int(t[0]) == uc or int(t[1]) == uc):
			return {"idx": i, "home": int(t[0]), "away": int(t[1]), "round": cup_round_name()}
	return {}


## Kupa turunu oynatır. Berabere biten maç uzatma / penaltılarla sonuçlanır.
func play_cup_round(user_result: Dictionary = {}) -> void:
	if not cup_round_due():
		return
	var cup: Dictionary = d["cup"]
	var uc := int(d["user_club"])
	var winners: Array = cup.get("byes", []).duplicate()
	var rname := cup_round_name()
	for i in cup["ties"].size():
		var t: Array = cup["ties"][i]
		var ids := [int(t[0]), int(t[1])]
		if int(t[4]) == 0:
			var res: Dictionary
			if not user_result.is_empty() and (ids[0] == uc or ids[1] == uc):
				res = user_result
			else:
				res = QuickSim.play(pick_lineup(ids[0]), pick_lineup(ids[1]), rng, true)
			var hs := int(res["score"][0])
			var as_ := int(res["score"][1])
			var w := 0 if hs > as_ else 1
			if hs == as_:
				var so: Dictionary = res.get("shootout", {})
				w = int(so.get("winner", 0 if rng.randf() < 0.5 else 1))
				t.append([int(so.get("score", [0, 0])[0]), int(so.get("score", [0, 0])[1])])
			t[2] = hs
			t[3] = as_
			t[4] = 1
			t[5] = ids[w]
			_apply_players(ids, [hs, as_], res, true)
			if ids[0] == uc or ids[1] == uc:
				var pens := ""
				if hs == as_:
					pens = " (penaltılarla %s)" % club(ids[w])["name"]
				_news("%s %s: %s %d - %d %s%s" % [CUP_NAME, rname, club(ids[0])["name"], hs, as_, club(ids[1])["name"], pens])
				d["history"]["matches"].append({"s": int(d["season"]), "w": int(d["week"]), "tier": -1, "home": ids[0], "away": ids[1], "hn": club(ids[0])["name"], "an": club(ids[1])["name"],
					"score": [hs, as_], "played": bool(res.get("played", false)), "events": _compact_events(res["events"]), "cup": rname})
				_add_xp(15 + (20 if ids[w] == uc else 0))
		winners.append(int(t[5]))
	# tur ödülü
	for wid in winners:
		var wc := club(int(wid))
		wc["budget"] = float(wc["budget"]) + float(TIER_INCOME[int(wc["tier"])]) * 0.6
	cup["log"].append({"round": rname, "ties": cup["ties"].duplicate(true)})
	cup["alive"] = winners
	cup["round"] = int(cup["round"]) + 1
	if winners.size() <= 1:
		cup["done"] = true
		cup["winner"] = int(winners[0]) if winners.size() == 1 else -1
		if int(cup["winner"]) > 0:
			var cc := club(int(cup["winner"]))
			cc["budget"] = float(cc["budget"]) + float(TIER_INCOME[int(cc["tier"])]) * 4.0
			cc["rep"] = minf(97.0, float(cc["rep"]) + 1.5)
			_news("%s şampiyonu: %s" % [CUP_NAME, cc["name"]])
			if int(cup["winner"]) == uc:
				_add_xp(120)
		cup["ties"] = []
		cup["byes"] = []
	else:
		_cup_draw()


## Bir haftayı oynatır. user_result: kullanıcı maçını oynadıysa MatchResult sözlüğü (ev sahibi = takım 0).
func advance_week(user_result: Dictionary = {}) -> void:
	_week_minutes = {}
	var w := int(d["week"])
	if cup_round_due():
		play_cup_round()        # kullanıcı kupa maçını ayrıca oynamadıysa burada simüle edilir
	var uf := user_fixture()
	for tier in d["leagues"].size():
		var lg: Dictionary = d["leagues"][tier]
		if w >= lg["fixtures"].size():
			continue
		var rd: Array = lg["fixtures"][w]
		for i in rd.size():
			var f: Array = rd[i]
			if int(f[4]) == 1:
				continue
			var res: Dictionary
			if not uf.is_empty() and tier == int(uf["tier"]) and i == int(uf["idx"]) and not user_result.is_empty():
				res = user_result
			else:
				res = QuickSim.play(pick_lineup(int(f[0])), pick_lineup(int(f[1])), rng)
			apply_result(tier, w, i, res)
	_weekly_players()
	_weekly_finance()
	_scout_tick()
	if in_window():
		_ai_transfers()
		_ai_offers_for_user()
	d["week"] = w + 1
	if int(d["week"]) >= SEASON_WEEKS:
		_end_season()
	_update_meta()


## Maç sonucunu işler. Aynı maç ikinci kez gönderilirse yok sayılır (çift sayım olmaz).
func apply_result(tier: int, round_: int, idx: int, res: Dictionary) -> bool:
	var lg: Dictionary = d["leagues"][tier]
	var f: Array = lg["fixtures"][round_][idx]
	if int(f[4]) == 1:
		return false
	var hs := int(res["score"][0])
	var as_ := int(res["score"][1])
	f[2] = hs
	f[3] = as_
	f[4] = 1
	var ids := [int(f[0]), int(f[1])]
	var sc := [hs, as_]
	for ti in 2:
		var row: Dictionary = lg["table"][str(ids[ti])]
		row["p"] += 1
		row["gf"] += sc[ti]
		row["ga"] += sc[1 - ti]
		if sc[ti] > sc[1 - ti]:
			row["w"] += 1
			row["pts"] += 3
		elif sc[ti] == sc[1 - ti]:
			row["d"] += 1
			row["pts"] += 1
		else:
			row["l"] += 1
	_apply_players(ids, sc, res, false)
	var uc := int(d["user_club"])
	if ids[0] == uc or ids[1] == uc:
		var hm: Array = d["history"]["matches"]
		hm.append({"s": int(d["season"]), "w": round_, "tier": tier, "home": ids[0], "away": ids[1], "hn": club(ids[0])["name"], "an": club(ids[1])["name"],
			"score": [hs, as_], "played": bool(res.get("played", false)), "events": _compact_events(res["events"])})
		if hm.size() > 400:
			hm.pop_front()
		var mine := 0 if ids[0] == uc else 1
		var xp := 10 + (25 if sc[mine] > sc[1 - mine] else (10 if sc[mine] == sc[1 - mine] else 0))
		_add_xp(xp)
	return true


## Maçın oyuncu kayıtlarını işler (lig ve kupa ortak). Kupa maçları sezon satırında ayrı alanlara
## (cap, cg, ca) yazılır; lig toplamlarıyla karışmaz.
func _apply_players(ids: Array, sc: Array, res: Dictionary, cup: bool) -> void:
	# cezalılar: bu maçta oynamayan cezalı oyuncunun cezası bir maç azalır
	var took_part := {}
	for pr0 in res["players"]:
		took_part[int(pr0["uid"])] = true
	for cid0 in ids:
		for u0 in club(cid0)["players"]:
			var sp0 := player(int(u0))
			if int(sp0.get("susp", 0)) > 0 and not took_part.has(int(u0)):
				sp0["susp"] = int(sp0["susp"]) - 1
	for pr in res["players"]:
		var key := str(int(pr["uid"]))
		if not d["players"].has(key):
			continue
		var p: Dictionary = d["players"][key]
		var ti2 := int(pr["team"])
		if int(p["club"]) != ids[ti2]:
			continue
		var minutes := float(pr["min"])
		var sr := season_row(p)
		if cup:
			sr["cap"] = int(sr.get("cap", 0)) + 1
			sr["cg"] = int(sr.get("cg", 0)) + int(pr["goals"])
			sr["ca"] = int(sr.get("ca", 0)) + int(pr["assists"])
		else:
			sr["apps"] += 1
			sr["min"] += int(round(minutes))
			sr["goals"] += int(pr["goals"])
			sr["ast"] += int(pr["assists"])
			sr["rat"] += float(pr["rating"])
		sr["yel"] += int(pr["yellow"])
		sr["red"] += 1 if bool(pr["red"]) else 0
		# kırmızı kart ya da her 5. sarı kart: bir maç ceza
		if bool(pr["red"]) or (int(pr["yellow"]) > 0 and int(sr["yel"]) > 0 and int(sr["yel"]) % 5 == 0):
			p["susp"] = 1
			if int(p["club"]) == int(d["user_club"]):
				_news("%s bir maç cezalı (%s)." % [p["name"], "kırmızı kart" if bool(pr["red"]) else "5. sarı kart"])
		if not cup and pr["line"] == "G" and sc[1 - ti2] == 0 and minutes >= 60.0:
			sr["cs"] += 1
		_week_minutes[key] = minutes
		p["form"] = clampf(float(p.get("form", 0.0)) * 0.7 + (float(pr["rating"]) - 6.4) * 0.25, -1.0, 1.0)


func _compact_events(ev: Array) -> Array:
	var out: Array = []
	for e in ev:
		if e["type"] == "goal":
			out.append({"m": int(e["min"]), "t": int(e["team"]), "u": int(e["uid"]), "n": e["name"], "a": int(e.get("assist_uid", -1))})
	return out


func _add_xp(xp: int) -> void:
	var m: Dictionary = d["manager"]
	m["xp"] = int(m["xp"]) + xp
	while int(m["xp"]) >= 100 + int(m["level"]) * 60:
		m["xp"] = int(m["xp"]) - (100 + int(m["level"]) * 60)
		m["level"] = int(m["level"]) + 1
		_news("Menajer seviyesi %d oldu." % int(m["level"]))


func _weekly_players() -> void:
	var wf := float(d["week"]) / float(SEASON_WEEKS)
	for key in skeys(d["players"]):
		var p: Dictionary = d["players"][key]
		var cid := int(p["club"])
		var ctx := {"minutes": float(_week_minutes.get(key, 0.0)), "week_frac": wf, "train": 1.0, "facility": 1.0, "focus": ""}
		if cid > 0:
			var cl: Dictionary = d["clubs"][str(cid)]
			ctx["train"] = float(cl["train"]["intensity"])
			ctx["focus"] = cl["train"]["focus"]
			ctx["facility"] = float(cl["facilities"]["training"])
		else:
			ctx["train"] = 0.4
		PlayerModel.weekly_update(p, ctx, rng)


func _weekly_finance() -> void:
	for key in d["clubs"].keys():
		var cl: Dictionary = d["clubs"][key]
		var tier := int(cl["tier"])
		var income: float = float(TIER_INCOME[tier]) * (0.6 + float(cl["rep"]) / 150.0) * (0.85 + 0.06 * float(cl["facilities"]["stadium"]))
		var wages := 0.0
		for u in cl["players"]:
			wages += float(player(int(u))["wage"])
		var upkeep := (float(cl["facilities"]["training"]) + float(cl["facilities"]["youth"]) + float(cl["facilities"]["stadium"])) * float(TIER_INCOME[tier]) * 0.016
		cl["budget"] = float(cl["budget"]) + income - wages - upkeep
		cl["last_income"] = income
		cl["last_wages"] = wages + upkeep


# ====================================================================== transfer

func _record_transfer(p: Dictionary, from_c: int, to_c: int, fee: float, kind: String = "transfer") -> void:
	var tr: Array = d["history"]["transfers"]
	tr.append({"s": int(d["season"]), "w": int(d["week"]), "uid": int(p["uid"]), "name": p["name"], "from": from_c, "to": to_c,
		"fn": (club(from_c)["name"] if from_c > 0 else "Serbest"), "tn": (club(to_c)["name"] if to_c > 0 else "Serbest"), "fee": int(fee), "kind": kind})
	if tr.size() > 1500:
		tr.pop_front()


func _move(p: Dictionary, to_c: int, fee: float, years: int, kind: String = "transfer") -> void:
	var from_c := int(p["club"])
	var uid := int(p["uid"])
	if from_c > 0:
		var fc := club(from_c)
		fc["players"].erase(uid)
		fc["budget"] = float(fc["budget"]) + fee
		if fc.get("must", []).has(uid):
			fc["must"].erase(uid)
	else:
		d["free_agents"].erase(uid)
	if d["listed"].has(uid):
		d["listed"].erase(uid)
	if to_c > 0:
		var tc := club(to_c)
		tc["budget"] = float(tc["budget"]) - fee
		_join(p, to_c, int(d["season"]) + years)
	else:
		p["club"] = -1
		p["contract_end"] = 0
		if not d["free_agents"].has(uid):
			d["free_agents"].append(uid)
	_record_transfer(p, from_c, to_c, fee, kind)


func _in_best_xi(p: Dictionary) -> bool:
	var cid := int(p["club"])
	if cid <= 0:
		return false
	for e in pick_lineup(cid)["lineup"]:
		if int(e["p"]["uid"]) == int(p["uid"]):
			return true
	return false


## Kulübün bir oyuncu için isteyeceği bedel.
func asking_price(p: Dictionary) -> int:
	var v := float(PlayerModel.value(p))
	var cid := int(p["club"])
	if cid <= 0:
		return 0
	var mult := 1.0
	if _in_best_xi(p):
		mult = 1.45
	elif d["listed"].has(int(p["uid"])):
		mult = 0.8
	if int(p["contract_end"]) <= int(d["season"]):
		mult *= 0.6       # sözleşmesi bu sezon bitiyor
	if club(cid)["players"].size() <= 16:
		mult *= 1.3
	return int(v * mult / 1000.0) * 1000


func wage_demand(p: Dictionary, to_c: int) -> int:
	var base := float(PlayerModel.wage(p))
	var tc := club(to_c)
	var from_rep := float(club(int(p["club"]))["rep"]) if int(p["club"]) > 0 else 40.0
	var diff := from_rep - float(tc["rep"])
	return int(base * clampf(1.05 + diff * 0.02, 0.85, 1.9) / 10.0) * 10


## Oyuncunun kulübe gelme isteği: itibar farkı, yaş ve oynama şansı.
func willing(p: Dictionary, to_c: int) -> Dictionary:
	var tc := club(to_c)
	var from_rep := float(club(int(p["club"]))["rep"]) if int(p["club"]) > 0 else float(PlayerModel.overall(p)) - 8.0
	if float(tc["rep"]) < from_rep - 14.0 and int(p["age"]) < 31:
		return {"ok": false, "why": "Oyuncu daha düşük itibarlı bir kulübe gitmek istemiyor."}
	var o := PlayerModel.overall(p)
	if o > float(tc["rep"]) + 13.0:
		return {"ok": false, "why": "Oyuncu kendini bu seviyenin üstünde görüyor."}
	return {"ok": true, "why": ""}


## Kullanıcı teklifi. Dönen: {ok, why}
func bid(uid: int, fee: int, wage_: int, years: int) -> Dictionary:
	var p := player(uid)
	var uc := int(d["user_club"])
	var me := club(uc)
	var from_c := int(p["club"])
	if from_c == uc:
		return {"ok": false, "why": "Oyuncu zaten sende."}
	if from_c > 0 and not in_window():
		return {"ok": false, "why": "Transfer dönemi kapalı."}
	if me["players"].size() >= 28:
		return {"ok": false, "why": "Kadro dolu (en çok 28)."}
	var wl := willing(p, uc)
	if not wl["ok"]:
		return wl
	if wage_ < wage_demand(p, uc):
		return {"ok": false, "why": "Oyuncu daha yüksek maaş istiyor (en az %d)." % wage_demand(p, uc)}
	if from_c > 0:
		var ask := asking_price(p)
		if fee < ask:
			return {"ok": false, "why": "Kulüp teklifi reddetti (beklenti %d civarı)." % (int(ask * rng.randf_range(0.97, 1.1) / 1000.0) * 1000)}
		if club(from_c)["players"].size() <= 14:
			return {"ok": false, "why": "Kulübün kadrosu çok dar; satmıyor."}
	else:
		fee = 0
	if float(me["budget"]) < float(fee):
		return {"ok": false, "why": "Bütçe yetersiz."}
	_move(p, uc, float(fee), clampi(years, 1, 5))
	p["wage"] = wage_
	_news("%s kadroya katıldı (%s)." % [p["name"], ("bonservis %d" % fee) if fee > 0 else "serbest"])
	return {"ok": true, "why": ""}


## Oyuncuyu ilk 11'e sabitler / sabitlemeyi kaldırır (en çok 11). Dönen: yeni durum.
func pin(uid: int) -> bool:
	var cl := user_club()
	var must: Array = cl.get("must", [])
	if must.has(uid):
		must.erase(uid)
		cl["must"] = must
		return false
	if must.size() >= 11:
		return false
	must.append(uid)
	cl["must"] = must
	return true


## Sözleşme yenilemede oyuncunun isteyeceği haftalık maaş.
func renew_demand(p: Dictionary) -> int:
	return int(maxf(float(p["wage"]), float(PlayerModel.wage(p))) * 1.08 / 50.0) * 50 + 50


## Kullanıcının oyuncusuyla sözleşme uzatır. Dönen: {ok, why}
func renew(uid: int, years: int) -> Dictionary:
	var p := player(uid)
	var uc := int(d["user_club"])
	if int(p["club"]) != uc:
		return {"ok": false, "why": "Oyuncu kadronda değil."}
	if PlayerModel.overall(p) > float(club(uc)["rep"]) + 12.0 and int(p["age"]) < 30:
		return {"ok": false, "why": "Oyuncu daha üst seviyede oynamak istiyor; yenilemeyi kabul etmiyor."}
	p["wage"] = renew_demand(p)
	p["contract_end"] = int(d["season"]) + clampi(years, 1, 5)
	return {"ok": true, "why": ""}


func expiring() -> Array:
	var out: Array = []
	for p in squad(int(d["user_club"])):
		if int(p["contract_end"]) <= int(d["season"]):
			out.append(p)
	return out


func list_player(uid: int, on: bool) -> void:
	if on and not d["listed"].has(uid):
		d["listed"].append(uid)
	elif not on:
		d["listed"].erase(uid)


func release(uid: int) -> void:
	var p := player(uid)
	if int(p["club"]) == int(d["user_club"]):
		_move(p, -1, 0.0, 0, "serbest")


func _ai_offers_for_user() -> void:
	var uc := int(d["user_club"])
	var me := club(uc)
	for u in me["players"]:
		var p := player(int(u))
		var listed: bool = d["listed"].has(int(u))
		if rng.randf() > (0.3 if listed else 0.006):
			continue
		var has := false
		for o in d["offers"]:
			if int(o["uid"]) == int(u):
				has = true
		if has:
			continue
		# ilgilenen kulüp: itibarı oyuncuya uygun, bütçesi yeten
		var keys: Array = skeys(d["clubs"])
		for tries in 12:
			var cl: Dictionary = d["clubs"][keys[rng.randi() % keys.size()]]
			if int(cl["id"]) == uc or cl["players"].size() >= 26:
				continue
			var o2 := PlayerModel.overall(p)
			if absf(float(cl["rep"]) - o2) > 9.0:
				continue
			var fee := float(PlayerModel.value(p)) * rng.randf_range(0.75, 1.25) * (0.85 if listed else 1.15)
			if fee > float(cl["budget"]) * 0.7:
				continue
			d["offers"].append({"uid": int(u), "club": int(cl["id"]), "cn": cl["name"], "fee": int(fee / 1000.0) * 1000, "w": int(d["week"])})
			_news("%s için %s kulübünden teklif geldi." % [p["name"], cl["name"]])
			break
	# eski teklifler düşer
	var keep: Array = []
	for o in d["offers"]:
		if int(d["week"]) - int(o["w"]) <= 3:
			keep.append(o)
	d["offers"] = keep


func accept_offer(i: int) -> bool:
	if i < 0 or i >= d["offers"].size():
		return false
	var o: Dictionary = d["offers"][i]
	var p := player(int(o["uid"]))
	if int(p["club"]) != int(d["user_club"]) or user_club()["players"].size() <= 14:
		return false
	_move(p, int(o["club"]), float(o["fee"]), 3)
	_news("%s, %s kulübüne satıldı (%d)." % [p["name"], o["cn"], int(o["fee"])])
	var keep: Array = []
	for x in d["offers"]:
		if int(x["uid"]) != int(o["uid"]):
			keep.append(x)
	d["offers"] = keep
	return true


func _ai_transfers() -> void:
	## Yapay zekâ kulüpleri arası transferler: zayıf mevkiini güçlendirmek isteyen kulüp, gücüne uygun oyuncu alır.
	var keys: Array = skeys(d["clubs"])
	var uc := int(d["user_club"])
	for n in 7:
		var buyer: Dictionary = d["clubs"][keys[rng.randi() % keys.size()]]
		if int(buyer["id"]) == uc or buyer["players"].size() >= 25 or float(buyer["budget"]) < float(TIER_INCOME[int(buyer["tier"])]) * 4.0:
			continue
		# serbest oyuncu ya da başka kulüpten
		var cand: Dictionary = {}
		if rng.randf() < 0.3 and not d["free_agents"].is_empty():
			var fa := player(int(d["free_agents"][rng.randi() % d["free_agents"].size()]))
			if PlayerModel.overall(fa) > float(buyer["rep"]) - 7.0 and PlayerModel.overall(fa) < float(buyer["rep"]) + 8.0:
				_move(fa, int(buyer["id"]), 0.0, 1 + int(rng.randi() % 3), "serbest")
			continue
		var seller: Dictionary = d["clubs"][keys[rng.randi() % keys.size()]]
		if int(seller["id"]) == int(buyer["id"]) or int(seller["id"]) == uc or seller["players"].size() <= 18:
			continue
		if float(seller["rep"]) > float(buyer["rep"]) + 6.0:
			continue
		var sp: Array = seller["players"]
		cand = player(int(sp[rng.randi() % sp.size()]))
		var o := PlayerModel.overall(cand)
		if o < float(buyer["rep"]) - 6.0 or o > float(buyer["rep"]) + 10.0 or int(cand["age"]) > 31:
			continue
		var fee := float(asking_price(cand))
		if fee > float(buyer["budget"]) * 0.55:
			continue
		_move(cand, int(buyer["id"]), fee, 2 + int(rng.randi() % 3))


# ====================================================================== keşif (scouting)

## Oyuncuya dair görülen bilgi. Kendi oyuncunda ve keşfi tamamlanmış oyuncuda aralık dardır.
func scout_view(uid: int) -> Dictionary:
	var p := player(uid)
	var o := PlayerModel.overall(p)
	var pot := float(p.get("pot", o))
	var own := int(p["club"]) == int(d["user_club"])
	var lvl := float(user_club().get("scout", 1))
	var weeks := float(d["scouting"].get(str(uid), 0))
	var width := maxf(1.5, (15.0 - 2.0 * lvl) * pow(0.78, weeks))
	if own:
		width = maxf(1.5, 6.0 - lvl)
	# oyuncuya özgü sabit sapma (her bakışta değişmez)
	var h := float(RngUtil.mix(uid * 7919 + int(d["seed"])) % 2001) / 1000.0 - 1.0
	var center := pot + h * width * 0.45
	var lo := maxf(o, center - width * 0.5)
	var hi := minf(99.0, maxf(lo + 1.0, center + width * 0.5))
	if int(p["age"]) >= 29:
		lo = o
		hi = o
	return {"ovr": o, "pot_lo": lo, "pot_hi": hi, "width": width, "weeks": weeks}


func scout_assign(uid: int) -> bool:
	var sc: Dictionary = d["scouting"]
	if sc.has(str(uid)):
		return true
	var active := 0
	for k in sc.keys():
		if float(sc[k]) < 8.0:
			active += 1
	if active >= 2 + int(user_club().get("scout", 1)):
		return false
	sc[str(uid)] = 0
	return true


func _scout_tick() -> void:
	var sc: Dictionary = d["scouting"]
	for k in sc.keys():
		sc[k] = minf(8.0, float(sc[k]) + 1.0)


# ====================================================================== tesisler ve antrenman

func upgrade_cost(kind: String) -> int:
	var cl := user_club()
	var lvl := int(cl["facilities"][kind]) if kind != "scout" else int(cl.get("scout", 1))
	if lvl >= 5:
		return -1
	return int(float(TIER_INCOME[int(cl["tier"])]) * 6.0 * lvl * lvl + 40000.0 * lvl)


func upgrade(kind: String) -> bool:
	var cl := user_club()
	var cost := upgrade_cost(kind)
	if cost < 0 or float(cl["budget"]) < float(cost):
		return false
	cl["budget"] = float(cl["budget"]) - float(cost)
	if kind == "scout":
		cl["scout"] = int(cl.get("scout", 1)) + 1
	else:
		cl["facilities"][kind] = int(cl["facilities"][kind]) + 1
	return true


# ====================================================================== sezon sonu

func _end_season() -> void:
	var season := int(d["season"])
	var rec := {"s": season, "year": int(d["year"]), "champions": [], "promoted": [], "relegated": [], "top_scorers": [], "user": {}}
	var cupw := int(d["cup"].get("winner", -1))
	rec["cup"] = {"id": cupw, "name": (club(cupw)["name"] if cupw > 0 else "")}
	var uc := int(d["user_club"])
	var tables: Array = []
	for tier in d["leagues"].size():
		tables.append(standings(tier))
	for tier in d["leagues"].size():
		var st: Array = tables[tier]
		rec["champions"].append({"tier": tier, "id": int(st[0]["id"]), "name": st[0]["name"], "pts": int(st[0]["pts"])})
		for i in st.size():
			var cl := club(int(st[i]["id"]))
			cl["history"].append({"s": season, "tier": tier, "pos": i + 1, "pts": int(st[i]["pts"]), "gf": int(st[i]["gf"]), "ga": int(st[i]["ga"])})
			# ödül ve itibar
			var prize: float = float(TIER_INCOME[tier]) * (3.0 * (st.size() - i) / float(st.size()) + (2.0 if i == 0 else 0.0))
			cl["budget"] = float(cl["budget"]) + prize
			var exp_pos := float(st.size()) * 0.5
			cl["rep"] = clampf(float(cl["rep"]) + (exp_pos - float(i)) * 0.06, 25.0, 97.0)
			if int(cl["id"]) == uc:
				rec["user"] = {"tier": tier, "pos": i + 1, "pts": int(st[i]["pts"]), "club": cl["name"]}
				_add_xp(40 + (60 if i == 0 else 0) + (40 if i < PROMOTE and tier > 0 else 0))
	# gol krallığı (kademe başına ilk 3)
	for tier in d["leagues"].size():
		var best: Array = []
		for cid in d["leagues"][tier]["clubs"]:
			for u in club(int(cid))["players"]:
				var p := player(int(u))
				var rows: Array = p["seasons"]
				if rows.is_empty():
					continue
				var g := 0
				for r in rows:
					if int(r["s"]) == season and int(r["tier"]) == tier:
						g += int(r["goals"])
				if g > 0:
					best.append({"uid": int(u), "name": p["name"], "club": club(int(cid))["name"], "goals": g, "tier": tier})
		best.sort_custom(func(a, b): return int(a["goals"]) > int(b["goals"]))
		for i in mini(3, best.size()):
			rec["top_scorers"].append(best[i])
	# yükselme / düşme
	for tier in range(0, d["leagues"].size() - 1):
		var up_t: Array = tables[tier + 1]
		var dn_t: Array = tables[tier]
		for i in PROMOTE:
			var up_id := int(up_t[i]["id"])
			var dn_id := int(dn_t[dn_t.size() - 1 - i]["id"])
			rec["promoted"].append({"id": up_id, "name": club(up_id)["name"], "to": tier})
			rec["relegated"].append({"id": dn_id, "name": club(dn_id)["name"], "to": tier + 1})
			club(up_id)["tier"] = tier
			club(dn_id)["tier"] = tier + 1
			club(up_id)["rep"] = minf(97.0, float(club(up_id)["rep"]) + 2.5)
			club(dn_id)["rep"] = maxf(25.0, float(club(dn_id)["rep"]) - 2.5)
			d["leagues"][tier]["clubs"].erase(dn_id)
			d["leagues"][tier + 1]["clubs"].erase(up_id)
			d["leagues"][tier]["clubs"].append(up_id)
			d["leagues"][tier + 1]["clubs"].append(dn_id)
	d["history"]["seasons"].append(rec)
	var ur: Dictionary = rec["user"]
	_news("Sezon %d bitti: %s, %d. kademede %d. sırada." % [season, ur.get("club", ""), int(ur.get("tier", 0)) + 1, int(ur.get("pos", 0))])
	# yaş, emeklilik, sözleşmeler
	var retired := 0
	for key in skeys(d["players"]):
		var p: Dictionary = d["players"][key]
		p["age"] = int(p["age"]) + 1
		p["susp"] = 0
		p["train_load"] = 0.0
		p["fitness"] = 1.0
		p["injury"] = 0
		var cid := int(p["club"])
		if rng.randf() < PlayerModel.retire_chance(p):
			_retire(p)
			retired += 1
			continue
		if cid > 0 and int(p["contract_end"]) <= season:
			var cl2 := club(cid)
			var o := PlayerModel.overall(p)
			var keep := o > float(cl2["rep"]) - 9.0 and int(p["age"]) < 35
			if cid == uc:
				# kullanıcı: "kendiliğinden uzat" yardımcısı açıksa ya da kadro çok daralacaksa uzatılır;
				# kapalıysa yenilenmeyen oyuncu serbest kalır
				keep = bool(cl2.get("auto_renew", true)) or cl2["players"].size() <= 16
				if not keep:
					_news("%s sözleşmesi bittiği için ayrıldı." % p["name"])
			if keep and cl2["players"].size() <= 27:
				p["contract_end"] = season + 1 + int(rng.randi() % 3)
				p["wage"] = maxi(int(p["wage"]), PlayerModel.wage(p))
			else:
				_move(p, -1, 0.0, 0, "serbest")
		elif cid <= 0 and (int(p["age"]) > 34 or rng.randf() < 0.3):
			_retire(p)
			retired += 1
	rec["retired"] = retired
	# altyapı: her kulübe genç oyuncular; kadro çok dar ise takviye
	var youths := 0
	for key in skeys(d["clubs"]):
		var cl3: Dictionary = d["clubs"][key]
		var n := 2 + int(rng.randi() % 2) + (1 if int(cl3["facilities"]["youth"]) >= 4 else 0)
		while cl3["players"].size() + n < 20:
			n += 1
		for i in n:
			if cl3["players"].size() >= 28:
				break
			var role: String = SQUAD_ROLES[rng.randi() % SQUAD_ROLES.size()]
			var need := _needed_role(int(cl3["id"]))
			if need != "":
				role = need
			var base: float = float(TIER_RATING[int(cl3["tier"])]) - 15.0 + float(cl3["facilities"]["youth"]) * 1.0 + rng.randfn(0.0, 3.0)
			var y := PlayerModel.make(_uid(), role, base, 16 + int(rng.randi() % 3), rng, true)
			y["pot"] = clampf(float(y["pot"]) + float(cl3["facilities"]["youth"]) * 0.5, PlayerModel.overall(y), 96.0)
			y["origin"] = "altyapi"
			d["players"][str(y["uid"])] = y
			_join(y, int(cl3["id"]), season + 3)
			youths += 1
		# kadro fazlası: en zayıf yaşlıları serbest bırak
		while cl3["players"].size() > 27 and int(cl3["id"]) != uc:
			var worst: Dictionary = {}
			var ws := 1e9
			for u in cl3["players"]:
				var q := player(int(u))
				var sc := PlayerModel.overall(q) + (4.0 if int(q["age"]) < 22 else 0.0)
				if sc < ws:
					ws = sc
					worst = q
			_move(worst, -1, 0.0, 0, "serbest")
	rec["youths"] = youths
	# yapay zekâ kulüpleri fazla nakdi tesise yatırır; kalan fazlalık işletme giderlerine gider
	# (kullanıcının kulübüne uygulanmaz: parasını nasıl kullanacağına kendisi karar verir)
	for key in skeys(d["clubs"]):
		var cl4: Dictionary = d["clubs"][key]
		if int(cl4["id"]) == uc:
			continue
		var annual: float = float(TIER_INCOME[int(cl4["tier"])]) * float(SEASON_WEEKS)
		var cap := clampi(6 - int(cl4["tier"]), 2, 5)
		for kind in ["training", "youth", "stadium"]:
			var lvl := int(cl4["facilities"][kind])
			var cost := float(TIER_INCOME[int(cl4["tier"])]) * 6.0 * lvl * lvl + 40000.0 * lvl
			if lvl < cap and float(cl4["budget"]) > cost + annual * 0.25:
				cl4["budget"] = float(cl4["budget"]) - cost
				cl4["facilities"][kind] = lvl + 1
		# küme düşen kulübün tesisleri zamanla kademesine iner
		for kind in ["training", "youth", "stadium"]:
			if int(cl4["facilities"][kind]) > cap and rng.randf() < 0.35:
				cl4["facilities"][kind] = int(cl4["facilities"][kind]) - 1
		if float(cl4["budget"]) < 0.0 and cl4["players"].size() > 19:
			# borçlu kulüp maaş yükünü azaltır: ilk 11 dışındaki en yüksek maaşlı oyuncularla yollarını ayırır
			var xi_now: Array = cl4.get("xi", [])
			for n in 3:
				var top: Dictionary = {}
				for u in cl4["players"]:
					var q2 := player(int(u))
					if not xi_now.has(int(u)) and (top.is_empty() or int(q2["wage"]) > int(top["wage"])):
						top = q2
				if top.is_empty() or cl4["players"].size() <= 19:
					break
				_move(top, -1, 0.0, 0, "serbest")
		if float(cl4["budget"]) > annual * 0.5:
			cl4["budget"] = annual * 0.5 + (float(cl4["budget"]) - annual * 0.5) * 0.5
		elif float(cl4["budget"]) < -annual * 0.15:
			cl4["budget"] = -annual * 0.15     # borç tavanı: kulüp batmaz, ama transfer yapamaz
	# serbest oyuncu havuzunu sınırlı tut
	var fa: Array = d["free_agents"]
	while fa.size() > 140:
		var idx := int(rng.randi() % fa.size())
		_retire(player(int(fa[idx])))
	d["season"] = season + 1
	d["year"] = int(d["year"]) + 1
	_start_season()


func _needed_role(cid: int) -> String:
	var cnt := {"GK": 0, "DC": 0, "DW": 0, "DM": 0, "MC": 0, "AM": 0, "W": 0, "FW": 0}
	for p in squad(cid):
		cnt[PlayerModel.group(p["role"])] += 1
	if int(cnt["GK"]) < 2:
		return "GK"
	if int(cnt["DC"]) < 3:
		return "DC"
	if int(cnt["DW"]) < 3:
		return "DR" if rng.randf() < 0.5 else "DL"
	if int(cnt["MC"]) + int(cnt["DM"]) + int(cnt["AM"]) < 5:
		return "MC"
	if int(cnt["FW"]) < 3:
		return "FW"
	if int(cnt["W"]) < 3:
		return "WR" if rng.randf() < 0.5 else "WL"
	return ""


func _retire(p: Dictionary) -> void:
	var uid := int(p["uid"])
	var cid := int(p["club"])
	if cid > 0:
		club(cid)["players"].erase(uid)
		if club(cid).get("must", []).has(uid):
			club(cid)["must"].erase(uid)
	d["free_agents"].erase(uid)
	d["listed"].erase(uid)
	# kullanıcının kulübünde oynamış oyuncuların özeti efsaneler listesi için saklanır
	var uc := int(d["user_club"])
	var apps := 0
	var goals := 0
	for r in p["seasons"]:
		if int(r["club"]) == uc:
			apps += int(r["apps"])
			goals += int(r["goals"])
	if apps >= 30:
		var lg: Array = d["records"].get("legends", [])
		lg.append({"uid": uid, "name": p["name"], "apps": apps, "goals": goals, "retired": int(d["season"]), "role": p["role"]})
		d["records"]["legends"] = lg
	d["players"].erase(str(uid))


# ====================================================================== kayıt

func to_payload() -> Dictionary:
	d["rng_state"] = str(rng.state)
	d["rng_seed"] = str(rng.seed)
	_update_meta()
	return d


## JSON'dan dönen tam değerli float'ları int'e çevirir (dizi aramaları tür duyarlı olduğu için gerekli).
static func _fix(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			if f == floorf(f) and absf(f) < 9.0e15:
				return int(f)
			return f
		TYPE_ARRAY:
			var a: Array = v
			for i in a.size():
				var t := typeof(a[i])
				if t == TYPE_FLOAT or t == TYPE_ARRAY or t == TYPE_DICTIONARY:
					a[i] = _fix(a[i])
			return a
		TYPE_DICTIONARY:
			var dd: Dictionary = v
			for k in dd.keys():
				var t2 := typeof(dd[k])
				if t2 == TYPE_FLOAT or t2 == TYPE_ARRAY or t2 == TYPE_DICTIONARY:
					dd[k] = _fix(dd[k])
			return dd
	return v


static func from_payload(payload: Dictionary) -> Career:
	var c := Career.new()
	_fix(payload)
	c.d = payload
	c.rng.seed = int(str(payload.get("rng_seed", "1")))
	c.rng.state = int(str(payload.get("rng_state", "1")))
	# eski sürüm kayıtları: sonradan eklenen alanlar yerinde tamamlanır (mevcut dünya değiştirilmez)
	if not c.d.has("cup"):
		c._cup_start()
	return c


func save(store: SaveStore, slot: int) -> bool:
	return store.write(slot, to_payload())


static func load_from(store: SaveStore, slot: int) -> Career:
	var r := store.read(slot)
	if not r["ok"]:
		return null
	return from_payload(r["payload"])
