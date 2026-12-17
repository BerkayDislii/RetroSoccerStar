class_name PlayerModel
## Kariyer oyuncu modeli: overall, değer, maaş, üretim, haftalık gelişim ve yaşlanma.
## Overall, mevkiye uygun özelliklerin ağırlıklı özetidir; ayrı bir "sihirli" güç değildir.

const ATTRS := ["pace", "accel", "agility", "control", "passing", "vision", "crossing", "finishing",
	"shot_power", "heading", "defending", "positioning", "strength", "stamina", "keeping"]
const PHYSICAL := ["pace", "accel", "agility", "stamina", "strength"]
const MENTAL := ["vision", "positioning"]

const WEIGHTS := {
	"GK": {"keeping": 0.7, "positioning": 0.15, "agility": 0.05, "strength": 0.05, "passing": 0.05},
	"DC": {"defending": 0.3, "positioning": 0.2, "heading": 0.15, "strength": 0.15, "pace": 0.1, "passing": 0.05, "control": 0.05},
	"DW": {"defending": 0.22, "pace": 0.18, "stamina": 0.12, "positioning": 0.12, "crossing": 0.12, "control": 0.1, "passing": 0.1, "accel": 0.04},
	"DM": {"defending": 0.22, "positioning": 0.18, "passing": 0.18, "strength": 0.1, "stamina": 0.1, "vision": 0.1, "control": 0.08, "heading": 0.04},
	"MC": {"passing": 0.22, "vision": 0.18, "control": 0.16, "stamina": 0.1, "positioning": 0.08, "defending": 0.08, "finishing": 0.06, "shot_power": 0.06, "agility": 0.06},
	"AM": {"vision": 0.2, "control": 0.2, "passing": 0.18, "agility": 0.12, "finishing": 0.12, "pace": 0.08, "shot_power": 0.06, "accel": 0.04},
	"W": {"pace": 0.18, "accel": 0.1, "control": 0.18, "crossing": 0.16, "agility": 0.14, "passing": 0.08, "finishing": 0.1, "stamina": 0.06},
	"FW": {"finishing": 0.28, "shot_power": 0.1, "pace": 0.14, "control": 0.14, "heading": 0.12, "accel": 0.08, "strength": 0.08, "agility": 0.06},
}

const GROUP_LINE := {"GK": "G", "DC": "D", "DW": "D", "DM": "M", "MC": "M", "AM": "M", "W": "A", "FW": "A"}
const GROUP_TR := {"GK": "Kaleci", "DC": "Stoper", "DW": "Bek", "DM": "Ön libero", "MC": "Orta saha", "AM": "On numara", "W": "Kanat", "FW": "Forvet"}


## Karakter etiketleri: her biri belirli bir durumda geçerli olan sınırlı bir davranış farkıdır;
## koşulsuz güç artışı değildir ve overall'a katılmaz.
const TRAITS := {
	"gözcü": "Oyunu geniş görür: havadan pas ve oyun değiştirmede isabeti artar; yapay zekâ kontrolündeyken pas kararlarında daha az hata yapar.",
	"nişancı": "Baskı altında değilken ve topu durdurarak vurduğunda şut isabeti artar. Güce ya da tek vuruşlara etkisi yoktur.",
	"zehirli": "Ceza sahası avcısı: savunma arkasına daha sık koşu yapar; ceza sahası içindeki tek vuruş, vole ve kafalarda isabeti artar.",
	"kalkan": "Alan kapatır: yakınındaki şutları bloklama alanı genişler; kendi kalesine yakın bölgede kale tarafındayken müdahalesi biraz daha güvenlidir.",
	"oyun kurucu": "Top ondayken takım arkadaşları ona açık pas yolu veren destek konumlarını daha çok arar; ara pasını daha sık dener.",
	"hızlı": "İlk adım patlayıcılığı: düşük hızdan sprinte kalkışta ivmesi yüksektir. En yüksek hızına etkisi yoktur.",
	"esnek bilek": "Top ayağındayken keskin yön değişimlerinde hız ve kontrol kaybı azalır; çalımda rakibi ters ayakta bırakma şansı artar.",
	"joker": "Asıl mevkii dışında oynadığında yaşadığı verim kaybı azalır.",
}


static func group(role: String) -> String:
	return TeamFactory.role_group(role)


static func overall_for(attrs: Dictionary, grp: String) -> float:
	var w: Dictionary = WEIGHTS[grp]
	var s := 0.0
	for k in w.keys():
		s += float(attrs.get(k, 40.0)) * float(w[k])
	return s


static func overall(p: Dictionary) -> float:
	return overall_for(p["attrs"], group(p["role"]))


## Oyuncunun bir mevki grubundaki etkinliği (asıl mevkii dışında düşer; "joker" etiketi cezayı azaltır).
static func ability_at(p: Dictionary, slot_role: String) -> float:
	var g := group(slot_role)
	var own := group(p["role"])
	var o := overall_for(p["attrs"], g)
	if g == own:
		return o
	var pen := 4.0
	if GROUP_LINE[g] != GROUP_LINE[own]:
		pen = 9.0
	if g == "GK" or own == "GK":
		pen = 30.0
	if (p.get("traits", []) as Array).has("joker"):
		pen *= 0.4
	return o - pen


static func value(p: Dictionary) -> int:
	var o := overall(p)
	var age := int(p["age"])
	var v := 50000.0 * exp((o - 50.0) * 0.14)
	if age < 23:
		v *= 1.0 + maxf(0.0, float(p.get("pot", o)) - o) * 0.045
	elif age > 28:
		v *= pow(0.82, age - 28)
	if age >= 34:
		v *= 0.5
	return int(maxf(v, 2000.0) / 1000.0) * 1000


static func wage(p: Dictionary) -> int:
	var o := overall(p)
	return int(maxf(300.0, 1500.0 * exp((o - 50.0) * 0.115)) / 50.0) * 50


## Yeni oyuncu üretir (köken: "uretilmis"). rating = hedef overall civarı.
static func make(uid: int, role: String, rating: float, age: int, rng: RandomNumberGenerator, youth: bool = false) -> Dictionary:
	var attrs := TeamFactory.make_attrs(role, rating - 3.0, rng, 4.5)
	var p := {"uid": uid, "name": Names.person(rng), "age": age, "role": role, "attrs": attrs, "traits": [],
		"foot": (1 if rng.randf() < 0.74 else -1), "weak_foot": 1 + int(rng.randi() % 4) + (1 if rng.randf() < 0.3 else 0),
		"club": -1, "contract_end": 0, "wage": 0, "fitness": 1.0, "form": 0.0, "morale": 0.6, "injury": 0,
		"origin": "uretilmis", "seasons": [], "clubs": [], "train_load": 0.0}
	# hedef overall'a ölçekle
	var o := overall(p)
	var diff := rating - o
	for k in ATTRS:
		if k != "keeping" or role == "GK":
			attrs[k] = clampf(float(attrs[k]) + diff, 5.0, 99.0)
	o = overall(p)
	var room := 0.0
	if age <= 21:
		room = rng.randf_range(2.0, 15.0) if youth else rng.randf_range(1.0, 11.0)
	elif age <= 25:
		room = rng.randf_range(0.0, 5.0)
	elif age <= 28:
		room = rng.randf_range(0.0, 3.0)
	p["pot"] = clampf(o + room, o, 97.0)
	if rng.randf() < 0.12:
		p["traits"] = [["gözcü", "nişancı", "zehirli", "kalkan", "oyun kurucu", "hızlı", "esnek bilek", "joker"][rng.randi() % 8]]
	p["wage"] = wage(p)
	return p


## Haftalık gelişim / yaşlanma. ctx: {minutes (o hafta), train (0..2 yoğunluk), facility (1..5), focus (özellik grubu ya da "")}
## Gelişim haftalara yayılır; potansiyel yaşlanmayı durdurmaz.
static func weekly_update(p: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	var age := float(p["age"]) + float(ctx.get("week_frac", 0.0))
	var attrs: Dictionary = p["attrs"]
	var grp := group(p["role"])
	var o := overall_for(attrs, grp)
	var pot := float(p.get("pot", o))
	var minutes := float(ctx.get("minutes", 0.0))
	var train := float(ctx.get("train", 1.0))
	var fac := float(ctx.get("facility", 2.0))
	# antrenman yükü birikir; aşırı yükte getiri azalır, kondisyon düşer, sakatlık riski artar
	var load := float(p.get("train_load", 0.0)) * 0.6 + train * 0.3 + minutes / 90.0 * 0.3
	p["train_load"] = load
	var over := maxf(0.0, load - 1.8)
	# --- gelişim
	var age_rate := 0.0
	if age < 20.0:
		age_rate = 1.0
	elif age < 24.0:
		age_rate = 0.75
	elif age < 27.0:
		age_rate = 0.4
	elif age < 30.0:
		age_rate = 0.12
	var gap := maxf(0.0, pot - o)
	if age_rate > 0.0 and gap > 0.05:
		var play := 0.3 + 0.7 * clampf(minutes / 90.0, 0.0, 1.0)
		var tr := (0.35 + 0.5 * train) / (1.0 + 0.9 * over)      # azalan getiri
		var gain := 0.16 * age_rate * minf(gap / 6.0, 1.3) * play * tr * (0.75 + 0.1 * fac)
		var w: Dictionary = WEIGHTS[grp]
		var keys := w.keys()
		var focus: String = ctx.get("focus", "")
		for i in 3:
			var k: String = keys[rng.randi() % keys.size()]
			if focus == "fizik" and rng.randf() < 0.5:
				k = PHYSICAL[rng.randi() % PHYSICAL.size()]
			elif focus == "teknik" and rng.randf() < 0.5:
				k = ["control", "passing", "finishing", "crossing"][rng.randi() % 4]
			elif focus == "savunma" and rng.randf() < 0.5:
				k = ["defending", "positioning", "heading"][rng.randi() % 3]
			if k == "keeping" and grp != "GK":
				continue
			attrs[k] = minf(99.0, float(attrs[k]) + gain * rng.randf_range(0.4, 1.6))
	# --- yaşlanma: önce fizik, sonra teknik; zihinsel özellikler daha uzun korunur
	if age >= 30.0:
		var yrs := age - 30.0
		var phys := (0.02 + 0.011 * yrs) * rng.randf_range(0.5, 1.5)
		if grp == "GK":
			phys *= 0.45
		for k in PHYSICAL:
			attrs[k] = maxf(5.0, float(attrs[k]) - phys)
		if age >= 32.0:
			var tech := (0.008 + 0.008 * (age - 32.0)) * rng.randf_range(0.5, 1.5)
			for k in ATTRS:
				if not PHYSICAL.has(k) and not MENTAL.has(k) and (k != "keeping" or grp == "GK"):
					attrs[k] = maxf(5.0, float(attrs[k]) - tech)
		if age >= 35.0:
			for k in MENTAL:
				attrs[k] = maxf(5.0, float(attrs[k]) - 0.03)
		elif age < 33.0:
			for k in MENTAL:
				attrs[k] = minf(99.0, float(attrs[k]) + 0.01)
	# --- kondisyon, form, sakatlık
	var fit := float(p.get("fitness", 1.0))
	fit += 0.25 - minutes / 90.0 * 0.2 - (train - 1.0) * 0.05 - over * 0.12
	p["fitness"] = clampf(fit, 0.3, 1.0)
	if int(p.get("injury", 0)) > 0:
		p["injury"] = int(p["injury"]) - 1
	else:
		var risk := 0.003 + 0.012 * over + (0.004 if minutes > 60.0 else 0.0) + (0.003 if age > 31.0 else 0.0)
		if rng.randf() < risk:
			p["injury"] = 1 + int(rng.randi() % 6)
			p["fitness"] = minf(float(p["fitness"]), 0.6)


static func retire_chance(p: Dictionary) -> float:
	var age := int(p["age"])
	var o := overall(p)
	if age < 32:
		return 0.0
	var c := 0.06 * (age - 31)
	if group(p["role"]) == "GK":
		c *= 0.6
	if o < 50.0:
		c += 0.15
	if age >= 39:
		c = 1.0
	return clampf(c, 0.0, 1.0)
