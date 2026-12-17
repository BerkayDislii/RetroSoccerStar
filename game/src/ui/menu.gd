extends Control
## Ana menü, hızlı maç kurulumu ve ayarlar.

const QUICK_TEAMS := [
	["Kuzey Yıldızı", 78, "pasci", "1f4fbf", "ffffff"], ["Liman Gücü", 74, "pres", "c62828", "1a1a1a"],
	["Çınar United", 70, "dengeli", "2e7d32", "ffffff"], ["Bozkır FK", 66, "kontra", "f9a825", "1a237e"],
	["Körfez City", 72, "kanat", "6a1b9a", "ffffff"], ["Yayla Rovers", 62, "uzun_top", "ef6c00", "212121"],
	["Marmara Athletic", 68, "dengeli", "00838f", "ffffff"], ["Karaçam Town", 58, "otobus", "4e342e", "ffecb3"],
	["Ada Wanderers", 64, "kanat", "ad1457", "ffffff"], ["Poyraz FC", 60, "kontra", "37474f", "ffeb3b"],
	["Tepe Albion", 55, "uzun_top", "eeeeee", "0d47a1"], ["Dere Vadisi SK", 52, "dengeli", "558b2f", "fff59d"],
]

var _body: Control
var _sel_a := 2
var _sel_b := 6
var _weather := "clear"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = UI.C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	Sfx.stop_match_ambience()
	show_main()


func _set_body(c: Control) -> void:
	if _body != null:
		_body.queue_free()
	_body = c
	add_child(c)


func _page(title: String, back: Callable = Callable()) -> VBoxContainer:
	var v := UI.vbox(10)
	var m := UI.margin(v, 18)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_set_body(m)
	var head := UI.hbox(12)
	if back.is_valid():
		head.add_child(UI.button("◀ Geri", back, 110))
	head.add_child(UI.label(title, 30, UI.C_ACCENT))
	v.add_child(head)
	return v


func show_main() -> void:
	var v := UI.vbox(12)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(v)
	_set_body(c)
	var t := UI.label("RETRO SOCCER STAR", 52, UI.C_ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := UI.label("Çevrimdışı • tek oyunculu • reklamsız", 16, UI.C_DIM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	v.add_child(UI.spacer(10))
	v.add_child(UI.button("Kariyer", func() -> void: App.goto_career(), 340, 24))
	v.add_child(UI.button("Hızlı Maç", show_quick, 340, 24))
	v.add_child(UI.button("Ayarlar", show_settings, 340, 24))
	v.add_child(UI.button("Nasıl Oynanır", show_help, 340, 24))
	var ver := UI.label("Sürüm %s  •  %s" % [App.VERSION, App.BUILD_STAGE], 13, UI.C_DIM)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ver)


func _team_dict(i: int) -> Dictionary:
	var q: Array = QUICK_TEAMS[i]
	return TeamFactory.make(q[0], float(q[1]), 9000 + i, q[2], {"shirt": q[3], "shorts": q[4], "socks": q[3], "gk": "f2c230" if q[3] != "f9a825" else "7cb342"})


func show_quick() -> void:
	var v := _page("Hızlı Maç", show_main)
	var names: Array = []
	var idxs: Array = []
	for i in QUICK_TEAMS.size():
		names.append("%s  (%d)" % [QUICK_TEAMS[i][0], QUICK_TEAMS[i][1]])
		idxs.append(i)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 10)
	g.add_child(UI.label("Takımın", 20))
	g.add_child(UI.cycler(idxs, names, _sel_a, func(val: Variant) -> void: _sel_a = val, 300))
	g.add_child(UI.label("Rakip", 20))
	g.add_child(UI.cycler(idxs, names, _sel_b, func(val: Variant) -> void: _sel_b = val, 300))
	g.add_child(UI.label("Zorluk", 20))
	g.add_child(UI.cycler([0, 1, 2, 3, 4], ["Kolay", "Normal", "Zor", "Çok zor", "Efsane"], int(App.settings["difficulty"]), func(val: Variant) -> void:
		App.settings["difficulty"] = val
		App.save_settings(), 300))
	g.add_child(UI.label("Maç süresi", 20))
	g.add_child(UI.cycler([3.0, 4.0, 6.0, 8.0, 10.0, 14.0, 20.0], ["3 dk", "4 dk", "6 dk", "8 dk", "10 dk", "14 dk", "20 dk"], float(App.settings["match_minutes"]), func(val: Variant) -> void:
		App.settings["match_minutes"] = val
		App.save_settings(), 300))
	g.add_child(UI.label("Hava", 20))
	g.add_child(UI.cycler(["clear", "rain", "snow"], ["Açık", "Yağmur", "Kar"], _weather, func(val: Variant) -> void: _weather = val, 300))
	v.add_child(g)
	v.add_child(UI.label("Bu takımlar üretilmiş örnek takımlardır; gerçek kulüp verisi değildir. Parantez içi: ortalama güç.", 14, UI.C_DIM))
	v.add_child(UI.spacer(6, true))
	var h := UI.hbox(12)
	h.add_child(UI.button("Maça başla", func() -> void: _start_quick(false), 260, 24))
	h.add_child(UI.button("İzle (YZ - YZ)", func() -> void: _start_quick(true), 220))
	v.add_child(h)


func _start_quick(watch: bool) -> void:
	var a := _team_dict(_sel_a)
	var b := _team_dict(_sel_b)
	if _sel_a == _sel_b:
		b["name"] += " B"
		b["colors"] = {"shirt": "f5f5f5", "shorts": "222222", "socks": "f5f5f5", "gk": "66bb6a"}
	var cfg := {"a": a, "b": b, "weather": _weather, "stadium": _sel_a % 3, "opts": {"user_team": -1 if watch else 0}}
	App.start_match(cfg)


func show_help() -> void:
	var v := _page("Nasıl Oynanır", show_main)
	var txt := "SOL TARAF — Sanal joystick: ekranın sol yarısında dokunduğun yerde belirir. Sonuna kadar itersen futbolcu sprint atar (halka sarı yanar). Bırakınca oyuncu durur; topa kendiliğinden yürümez.\n\n" + \
		"KONTROL DÜZENİ (Ayarlar): İki düğme (varsayılan) = PAS + ŞUT; her şey bu iki düğmenin dokunma, basılı tutma ve YUKARI kaydırma hareketiyle yapılır. Üç düğme = ek ARA/KAY düğmesi. Klasik = eski dört düğme.\n\n" + \
		"HER DÜĞMEDE: dokun / basılı tut-bırak = temel eylem (bırakınca çıkar, süre = güç). YUKARI kaydır = ikinci eylem (eşik geçilince hemen çıkar). AŞAĞI kaydır = İPTAL. Yana kayan parmak eylemi değiştirmez. Düğmenin altındaki küçük yazı ikinci eylemi gösterir.\n\n" + \
		"HÜCUM\n" + \
		"• PAS — dokun: yerden pas (joystick yönündeki arkadaşa; alacak oyuncu beyaz halkayla gösterilir).  Basılı tut: daha sert yerden pas.  YUKARI kaydır: ara pası (koşu yoluna).\n" + \
		"• ŞUT — dokun ya da basılı tut-bırak: şut, süre gücü belirler. Joystick yönü köşeyi seçer.  YUKARI kaydır: konuma göre ORTA (son bölgede kanattan), AŞIRTMA (kale önünde) ya da UZUN top; hangisi olacağı düğmede yazar.\n" + \
		"• FALSO — vuruşun hemen ardından joystick'i yana çek: top o yöne kıvrılır.\n" + \
		"• Top sana gelirken PAS/ŞUT'a basarsan tek vuruş (vole, kafa) yaparsın.\n" + \
		"• Pastan sonra joystick'i hiç oynatmazsan alıcı topa gelir; joystick'i oynattığın anda kontrol sende.\n" + \
		"• Ekran dışındaki arkadaşların kenarda okla gösterilir.\n\n" + \
		"SAVUNMA\n" + \
		"• DEĞİŞ (PAS düğmesi) — bas: topa en uygun oyuncuya geç. Joystick bir yöne itiliyken basarsan o yöndeki oyuncuya geçer.  Basılı tut: baskı (takım arkadaşın da prese çıkar).\n" + \
		"• BAS (ŞUT düğmesi) — dokun: ayakta müdahale.  YUKARI kaydır: kayarak müdahale (etkili ama riskli; arkadan girersen faul / kart).\n\n" + \
		"KLASİK DÜZEN — PAS (tut: havadan), ŞUT (yukarı: aşırtma, aşağı: alçak), ARA (tut: orta), KOŞ (tut: sprint, dokun: çalım).\n\n" + \
		"DURAN TOPLAR — Joystick ile nişan al; PAS, ara pası ya da ŞUT / YUKARI kaydır (korner ve uzak serbest vuruşta orta) ile kullan."
	var l := UI.label(txt, 16)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(UI.scroll(l))


func _setting_row(g: GridContainer, title: String, ctrl: Control) -> void:
	g.add_child(UI.label(title, 18))
	g.add_child(ctrl)


func _cyc(key: String, values: Array, labels: Array) -> Control:
	return UI.cycler(values, labels, App.settings[key], func(val: Variant) -> void:
		App.settings[key] = val
		App.save_settings()
		Sfx.apply_volumes(), 230)


func show_settings() -> void:
	var v := _page("Ayarlar", show_main)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 8)
	var pct := [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
	var pctl := ["Kapalı", "%20", "%40", "%60", "%80", "%100"]
	_setting_row(g, "Kontrol düzeni", _cyc("control_scheme", ["simple", "three", "classic"], ["İki düğme", "Üç düğme", "Klasik (4 düğme)"]))
	_setting_row(g, "Kamera", _cyc("camera", ["classic", "dynamic"], ["Klasik yan", "Dinamik yan"]))
	_setting_row(g, "Kamera yakınlığı", _cyc("camera_zoom", [0.85, 1.0, 1.2], ["Geniş", "Normal", "Yakın"]))
	_setting_row(g, "Kamera sarsıntısı", _cyc("camera_shake", [0.0, 0.25, 0.5, 1.0], ["Kapalı", "Az", "Orta", "Çok"]))
	_setting_row(g, "Otomatik yakınlaştırma (dinamik)", _cyc("camera_auto_zoom", [0.0, 0.25, 0.5, 1.0], ["Kapalı", "Az", "Orta", "Çok"]))
	_setting_row(g, "Maç süresi", _cyc("match_minutes", [3.0, 4.0, 6.0, 8.0, 10.0, 14.0, 20.0], ["3 dk", "4 dk", "6 dk", "8 dk", "10 dk", "14 dk", "20 dk"]))
	_setting_row(g, "Oyun hızı", _cyc("game_speed", [0.7, 0.85, 1.0, 1.15, 1.3], ["Yavaş (0,70×)", "Sakin (0,85×)", "Normal (1,00×)", "Hızlı (1,15×)", "Çok hızlı (1,30×)"]))
	_setting_row(g, "Zorluk", _cyc("difficulty", [0, 1, 2, 3, 4], ["Kolay", "Normal", "Zor", "Çok zor", "Efsane"]))
	_setting_row(g, "Top sürme yardımı", _cyc("dribble_assist", [0, 1, 2, 3], ["Kapalı", "Az", "Orta", "Yüksek"]))
	_setting_row(g, "Pas / nişan yardımı", _cyc("pass_assist", [0, 1, 2, 3], ["Kapalı", "Az", "Orta", "Yüksek"]))
	_setting_row(g, "Oyuncu değiştirme", _cyc("switch_mode", ["auto", "mixed", "manual"], ["Otomatik", "Karma", "Manuel"]))
	_setting_row(g, "Düğme boyutu", _cyc("btn_scale", [0.8, 0.9, 1.0, 1.15, 1.3], ["Küçük", "Orta-küçük", "Normal", "Büyük", "Çok büyük"]))
	_setting_row(g, "Düğme saydamlığı", _cyc("btn_opacity", [0.3, 0.42, 0.55, 0.7, 0.9], ["Çok saydam", "Saydam", "Normal", "Belirgin", "Opak"]))
	_setting_row(g, "Düğme konumu (yatay)", _cyc("btn_offset_x", [-80.0, -40.0, 0.0, 30.0], ["Çok içeride", "İçeride", "Normal", "Kenarda"]))
	_setting_row(g, "Düğme konumu (dikey)", _cyc("btn_offset_y", [-80.0, -40.0, 0.0, 30.0], ["Çok yukarıda", "Yukarıda", "Normal", "Aşağıda"]))
	_setting_row(g, "Ana ses", _cyc("vol_master", pct, pctl))
	_setting_row(g, "Tribün sesi", _cyc("vol_crowd", pct, pctl))
	_setting_row(g, "Efekt sesi", _cyc("vol_sfx", pct, pctl))
	_setting_row(g, "Arayüz sesi", _cyc("vol_ui", pct, pctl))
	_setting_row(g, "Görsel kalite", _cyc("gfx_quality", [0, 1, 2], ["Düşük", "Orta", "Yüksek"]))
	_setting_row(g, "FPS göstergesi", _cyc("show_fps", [false, true], ["Kapalı", "Açık"]))
	v.add_child(UI.scroll(g))
