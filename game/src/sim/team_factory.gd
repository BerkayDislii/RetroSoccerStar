class_name TeamFactory
## Üretilmiş (gerçek olmayan) takım ve oyuncular: test maçları ve hızlı maç için.
## Kariyer verisi ayrı veri dosyalarından gelir; burası yalnızca üreticidir.

const ATTRS := ["pace", "accel", "agility", "control", "passing", "vision", "crossing", "finishing",
	"shot_power", "heading", "defending", "positioning", "strength", "stamina", "keeping"]

const ROLE_OFF := {
	"GK": {"pace": -18, "accel": -14, "agility": -6, "control": -22, "passing": -12, "vision": -10, "crossing": -30,
		"finishing": -40, "shot_power": -8, "heading": -25, "defending": -25, "positioning": 2, "strength": 0, "stamina": -10, "keeping": 0},
	"DC": {"pace": -4, "accel": -5, "agility": -7, "control": -8, "passing": -6, "vision": -8, "crossing": -16,
		"finishing": -22, "shot_power": -6, "heading": 5, "defending": 5, "positioning": 4, "strength": 5, "stamina": 0},
	"DW": {"pace": 3, "accel": 3, "agility": 0, "control": -3, "passing": -3, "vision": -5, "crossing": 0,
		"finishing": -18, "shot_power": -8, "heading": -6, "defending": 1, "positioning": 1, "strength": -2, "stamina": 5},
	"DM": {"pace": -3, "accel": -3, "agility": -3, "control": -1, "passing": 2, "vision": 1, "crossing": -8,
		"finishing": -12, "shot_power": 0, "heading": 0, "defending": 3, "positioning": 4, "strength": 3, "stamina": 4},
	"MC": {"pace": -1, "accel": -1, "agility": 0, "control": 2, "passing": 4, "vision": 4, "crossing": -3,
		"finishing": -6, "shot_power": 1, "heading": -5, "defending": -6, "positioning": 0, "strength": -1, "stamina": 4},
	"AM": {"pace": 1, "accel": 2, "agility": 4, "control": 5, "passing": 4, "vision": 5, "crossing": -1,
		"finishing": 0, "shot_power": 1, "heading": -10, "defending": -20, "positioning": -4, "strength": -5, "stamina": 0},
	"W": {"pace": 5, "accel": 5, "agility": 4, "control": 3, "passing": -1, "vision": -1, "crossing": 4,
		"finishing": -4, "shot_power": -2, "heading": -10, "defending": -16, "positioning": -6, "strength": -6, "stamina": 2},
	"FW": {"pace": 2, "accel": 2, "agility": 0, "control": 0, "passing": -6, "vision": -5, "crossing": -10,
		"finishing": 5, "shot_power": 3, "heading": 2, "defending": -26, "positioning": -4, "strength": 1, "stamina": -1},
}

const FIRST := ["Ali", "Can", "Emre", "Kaan", "Mert", "Ozan", "Sarp", "Tuna", "Umut", "Yiğit", "Baran", "Deniz",
	"Jack", "Tom", "Harry", "Luke", "Ben", "Sam", "Joe", "Max", "Leo", "Dan", "Kyle", "Ryan", "Owen", "Alfie"]
const LAST := ["Aksoy", "Bulut", "Çelik", "Demir", "Erdem", "Güneş", "Kaya", "Koç", "Polat", "Şahin", "Tekin", "Yıldız",
	"Hartley", "Mercer", "Ashdown", "Pryce", "Whitlock", "Garrow", "Fenwick", "Stroud", "Holloway", "Banks", "Kirby", "Marsh", "Tolley", "Ravens"]

const STYLES := {
	"dengeli": {"press": 0.5, "line": 0.5, "width": 0.5, "directness": 0.5, "tempo": 0.5, "risk": 0.5, "cross": 0.5, "long_shots": 0.4, "counter": 0.5, "dribble": 0.5, "marking": 0.5},
	"pasci": {"press": 0.6, "line": 0.62, "width": 0.55, "directness": 0.22, "tempo": 0.4, "risk": 0.4, "cross": 0.3, "long_shots": 0.25, "counter": 0.3, "dribble": 0.45, "marking": 0.5},
	"kontra": {"press": 0.3, "line": 0.28, "width": 0.45, "directness": 0.8, "tempo": 0.75, "risk": 0.6, "cross": 0.45, "long_shots": 0.45, "counter": 0.95, "dribble": 0.6, "marking": 0.6},
	"kanat": {"press": 0.5, "line": 0.5, "width": 0.9, "directness": 0.55, "tempo": 0.55, "risk": 0.5, "cross": 0.9, "long_shots": 0.35, "counter": 0.5, "dribble": 0.6, "marking": 0.5},
	"pres": {"press": 0.92, "line": 0.8, "width": 0.5, "directness": 0.6, "tempo": 0.8, "risk": 0.6, "cross": 0.5, "long_shots": 0.5, "counter": 0.7, "dribble": 0.5, "marking": 0.75},
	"uzun_top": {"press": 0.4, "line": 0.38, "width": 0.6, "directness": 0.95, "tempo": 0.7, "risk": 0.65, "cross": 0.7, "long_shots": 0.55, "counter": 0.6, "dribble": 0.3, "marking": 0.55},
	"otobus": {"press": 0.15, "line": 0.12, "width": 0.3, "directness": 0.7, "tempo": 0.45, "risk": 0.3, "cross": 0.4, "long_shots": 0.5, "counter": 0.85, "dribble": 0.35, "marking": 0.8},
}

const STYLE_FORMATION := {"dengeli": "4-4-2", "pasci": "4-3-3", "kontra": "4-2-3-1", "kanat": "4-4-2", "pres": "4-3-3", "uzun_top": "4-4-2", "otobus": "5-3-2"}


static func role_group(role: String) -> String:
	match role:
		"GK":
			return "GK"
		"DC":
			return "DC"
		"DR", "DL", "WBR", "WBL":
			return "DW"
		"DM":
			return "DM"
		"MC":
			return "MC"
		"AM":
			return "AM"
		"MR", "ML", "AMR", "AML", "WR", "WL":
			return "W"
		_:
			return "FW"


static func make_attrs(role: String, rating: float, rng: RandomNumberGenerator, spread: float = 5.0) -> Dictionary:
	var off: Dictionary = ROLE_OFF[role_group(role)]
	var a := {}
	for k in ATTRS:
		var base := rating + float(off.get(k, 0))
		if k == "keeping" and role != "GK":
			base = 12.0 + rng.randf() * 10.0
			a[k] = base
			continue
		a[k] = clampf(base + rng.randfn(0.0, spread), 5.0, 99.0)
	return a


static func make_player(uid: int, role: String, rating: float, rng: RandomNumberGenerator, number: int) -> Dictionary:
	var foot := 1 if rng.randf() < 0.75 else -1
	if role.ends_with("L") and rng.randf() < 0.6:
		foot = -1
	return {
		"uid": uid, "name": "%s. %s" % [FIRST[rng.randi() % FIRST.size()].substr(0, 1), LAST[rng.randi() % LAST.size()]],
		"number": number, "role": role, "attrs": make_attrs(role, rating, rng), "traits": [],
		"foot": foot, "weak_foot": 1 + int(rng.randi() % 4) + (1 if rng.randf() < 0.3 else 0), "generated": true,
	}


static func make(name: String, rating: float, seed_: int, style: String = "dengeli", colors: Dictionary = {}, formation: String = "") -> Dictionary:
	var rng := RngUtil.make(seed_)
	if formation == "":
		formation = STYLE_FORMATION.get(style, "4-4-2")
	var slots := Formations.slots(formation)
	var players: Array = []
	var uid := seed_ * 100
	for i in 11:
		players.append(make_player(uid + i, slots[i][0], rating + rng.randfn(0.0, 2.0), rng, i + 1))
	var bench_roles := ["GK", "DC", "DR", "MC", "MC", "WR", "FW"]
	for i in bench_roles.size():
		players.append(make_player(uid + 11 + i, bench_roles[i], rating - 3.0 + rng.randfn(0.0, 2.0), rng, 12 + i))
	if colors.is_empty():
		colors = {"shirt": Color.from_hsv(rng.randf(), 0.75, 0.9).to_html(false), "shorts": "ffffff", "socks": "ffffff", "gk": "f2c230"}
	return {"id": seed_, "name": name, "short": name.substr(0, 3).to_upper(), "colors": colors, "formation": formation,
		"tactics": STYLES.get(style, STYLES["dengeli"]).duplicate(), "style": style, "players": players, "rating": rating}
