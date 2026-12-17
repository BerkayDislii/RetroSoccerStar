class_name Names
## Üretilmiş (gerçek olmayan) isimler. Gerçek kulüp ya da futbolcuları temsil etmez.

const FIRST := ["Adam", "Alfie", "Archie", "Ben", "Billy", "Callum", "Charlie", "Connor", "Dan", "Dylan", "Eddie", "Elliot",
	"Finn", "Frank", "George", "Harry", "Harvey", "Isaac", "Jack", "Jake", "Jamie", "Joe", "Jude", "Kai", "Kieran", "Kyle",
	"Leo", "Lewis", "Liam", "Louis", "Luke", "Marcus", "Mason", "Max", "Nathan", "Noah", "Ollie", "Oscar", "Owen", "Reece",
	"Riley", "Rob", "Ryan", "Sam", "Seth", "Theo", "Toby", "Tom", "Tyler", "Will", "Zak",
	"Ali", "Arda", "Baran", "Can", "Deniz", "Emre", "Kaan", "Mert", "Ozan", "Sarp", "Tuna", "Umut", "Yiğit",
	"Luca", "Mateo", "Hugo", "Jonas", "Niko", "Rafa", "Sven", "Tariq", "Kofi", "Idris", "Milan", "Andrei"]
const LAST := ["Ashdown", "Banks", "Barlow", "Blackwood", "Brennan", "Calder", "Carrow", "Dunmore", "Easton", "Fenwick",
	"Garrow", "Hale", "Hartley", "Holloway", "Ingram", "Keane", "Kirby", "Langford", "Marsh", "Mercer", "Merrick", "Norwood",
	"Oakes", "Pryce", "Quill", "Radley", "Ravens", "Rowe", "Sefton", "Sharpe", "Stroud", "Tanner", "Thorne", "Tolley",
	"Underhill", "Vance", "Wardle", "Whitlock", "Winter", "Yardley", "Aldous", "Beckett", "Crane", "Drake", "Ellery",
	"Frost", "Greaves", "Hobbs", "Jessop", "Knott", "Lomax", "Maddox", "Nash", "Orton", "Penrose", "Rudd", "Stokes", "Trent",
	"Aksoy", "Bulut", "Çelik", "Demir", "Erdem", "Güneş", "Kaya", "Koç", "Polat", "Şahin", "Tekin", "Yıldız",
	"Okoro", "Mensah", "Novak", "Petrov", "Silva", "Moreau", "Lindqvist", "Haddad", "Costa", "Varga"]

const TOWN_A := ["Ash", "Black", "Brook", "Cold", "Crow", "Elm", "Fair", "Fen", "Glen", "Green", "Hart", "Hazel", "High", "King",
	"Lang", "Long", "Marsh", "Mill", "Nor", "Oak", "Red", "Rush", "Stan", "Stone", "Thorn", "Wald", "West", "Whit", "Wind", "Wolf",
	"Amber", "Birch", "Cray", "Dun", "Ever", "Fox", "Gold", "Heron", "Iron", "Kes", "Lark", "Moss", "Otter", "Pen", "Quarry", "Raven", "Silver", "Tarn"]
const TOWN_B := ["bury", "by", "combe", "dale", "den", "field", "ford", "gate", "ham", "holme", "hurst", "leigh", "ley", "mere",
	"mouth", "stead", "stoke", "ton", "wick", "worth", "bridge", "cliff", "moor", "well", "wood"]
const SUFFIX := ["Town", "United", "City", "Rovers", "Athletic", "Wanderers", "Albion", "County", "Borough", "Park Rangers", "FC", "Argyle", "Vale", "Orient"]


static func person(rng: RandomNumberGenerator) -> String:
	return "%s %s" % [FIRST[rng.randi() % FIRST.size()], LAST[rng.randi() % LAST.size()]]


static func short(full: String) -> String:
	var parts := full.split(" ", false, 1)
	if parts.size() < 2:
		return full
	return "%s. %s" % [parts[0].substr(0, 1), parts[1]]


static func club(rng: RandomNumberGenerator, used: Dictionary) -> String:
	for i in 200:
		var town: String = TOWN_A[rng.randi() % TOWN_A.size()] + TOWN_B[rng.randi() % TOWN_B.size()]
		if used.has(town):
			continue
		used[town] = true
		return "%s %s" % [town, SUFFIX[rng.randi() % SUFFIX.size()]]
	return "Kulüp %d" % used.size()


static func abbrev(name: String) -> String:
	## Kasaba adının ilk iki harfi + son sözcüğün ilk harfi (ör. "Wolfbury City" -> "WOC").
	var parts := name.split(" ", false)
	var t := parts[0].to_upper()
	if parts.size() < 2:
		return t.substr(0, 3)
	return t.substr(0, 2) + parts[parts.size() - 1].to_upper().substr(0, 1)
