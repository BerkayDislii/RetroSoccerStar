extends Node
## Açılış: hata ayıklama seçeneklerine göre menüye ya da doğrudan maça geçer.

func _ready() -> void:
	print("RSS_BOOT_OK version=%s" % App.VERSION)
	call_deferred("_go")


func _scan(dir: String, out: Array) -> void:
	var dd := DirAccess.open(dir)
	if dd == null:
		return
	for f in dd.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in dd.get_directories():
		_scan(dir + "/" + sub, out)


func _go() -> void:
	if App.debug.has("compile"):
		# hata ayıklama: bütün betikleri yükleyip derleme hatalarını ortaya çıkar (tools/check.sh)
		var files: Array = []
		_scan("res://src", files)
		_scan("res://tests", files)
		var bad := 0
		for f in files:
			var sc = load(f)
			if sc == null or not (sc is GDScript) or not (sc as GDScript).can_instantiate():
				print("DERLENEMEDİ: ", f)
				bad += 1
		print("RSS_COMPILE %d dosya, %d hatalı" % [files.size(), bad])
		get_tree().quit(0 if bad == 0 else 1)
		return
	var auto: String = App.debug.get("auto", "")
	if auto == "quick" or auto == "watch" or auto == "play":
		var a := TeamFactory.make("Çınar United", 68.0, 9002, "dengeli", {"shirt": "2e7d32", "shorts": "ffffff", "socks": "2e7d32", "gk": "f2c230"})
		var b := TeamFactory.make("Marmara Athletic", 68.0, 9006, "pasci", {"shirt": "c62828", "shorts": "1a1a1a", "socks": "c62828", "gk": "66bb6a"})
		var o := {"user_team": -1 if auto == "watch" else 0, "seed": int(App.debug.get("seed", "5"))}
		if App.debug.has("minutes"):
			o["match_minutes"] = float(App.debug["minutes"])
		App.start_match({"a": a, "b": b, "opts": o, "autopilot": auto == "quick", "weather": App.debug.get("weather", "clear")})
	elif App.debug.has("career_screen"):
		App.goto_career()
	else:
		App.goto_menu()
