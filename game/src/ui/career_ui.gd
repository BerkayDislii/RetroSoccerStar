extends Control
## Kariyer arayüzü: kayıt yuvaları, yeni kariyer, kulüp merkezi, kadro, puan durumu, fikstür,
## transfer / keşif, antrenman ve tesisler, istatistik, geçmiş.

const SLOTS := 3
const GROUPS := ["", "GK", "DC", "DW", "DM", "MC", "AM", "W", "FW"]
const GROUP_LABELS := ["Tüm mevkiler", "Kaleci", "Stoper", "Bek", "Ön libero", "Orta saha", "On numara", "Kanat", "Forvet"]

var store: SaveStore
var c: Career
var slot := 1
var _body: Control
var _tier_view := 0
var _f_group := ""
var _f_sort := "ovr"
var _f_free := false
var _f_maxage := 40
var _stat_tier := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = UI.C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	store = SaveStore.new("user://saves")
	Sfx.stop_match_ambience()
	if App.debug.has("career_screen") and App.career == null:
		# hata ayıklama: yeni kariyer kur, birkaç hafta simüle et, istenen ekranı aç (kayıt yazmaz)
		store = SaveStore.new("user://debug_saves")
		c = Career.create(4242, 4, 3)
		for w in int(App.debug.get("career_weeks", "8")):
			c.advance_week()
		App.career = c
		var scr: String = App.debug["career_screen"]
		match scr:
			"squad":
				show_squad()
			"table":
				show_table(int(c.user_club()["tier"]))
			"transfers":
				show_transfers()
			"club":
				show_club()
			"stats":
				show_stats(int(c.user_club()["tier"]))
			"history":
				show_history()
			"player":
				show_player(int(c.user_club()["players"][9]), show_squad)
			"summary":
				show_season_summary(int(c.d["season"]) - 1)
			"fixtures":
				show_fixtures()
			"matches":
				show_match_history()
			"cup":
				show_cup()
			"slots":
				App.career = null
				c = null
				show_slots()
			"new":
				show_new(1)
			_:
				show_hub()
		return
	if App.career != null:
		c = App.career
		slot = App.career_slot
		var pending: Dictionary = App.pending_result
		App.pending_result = {}
		if not pending.is_empty() and pending.get("_cup", false):
			c.play_cup_round(pending)
			_save()
			show_hub(str(c.d["news"][0]["t"]) if not c.d["news"].is_empty() else "")
		elif not pending.is_empty():
			_after_match(pending)
		else:
			show_hub()
	else:
		show_slots()


# ---------------------------------------------------------------- yardımcılar

func _set_body(n: Control) -> void:
	if _body != null:
		_body.queue_free()
	_body = n
	add_child(n)


func _page(title: String, back: Callable) -> VBoxContainer:
	var v := UI.vbox(8)
	var m := UI.margin(v, 14)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_set_body(m)
	var head := UI.hbox(12)
	head.add_child(UI.button("◀ Geri", back, 110))
	head.add_child(UI.label(title, 26, UI.C_ACCENT))
	v.add_child(head)
	return v


func _cell(text: String, w: float, size: int = 15, col: Color = UI.C_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UI.label(text, size, col)
	l.custom_minimum_size = Vector2(w, 0)
	l.horizontal_alignment = align
	l.clip_text = true
	return l


func _row(cells: Array, on_tap: Callable = Callable()) -> Control:
	var h := UI.hbox(6)
	for cc in cells:
		h.add_child(cc)
	if not on_tap.is_valid():
		return h
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.03), Color(0, 0, 0, 0), 0, 3, 6))
	b.add_theme_stylebox_override("hover", UI.box(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 0, 3, 6))
	b.add_theme_stylebox_override("pressed", UI.box(Color(1, 0.8, 0.2, 0.25), Color(0, 0, 0, 0), 0, 3, 6))
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in h.get_children():
		(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	b.pressed.connect(on_tap)
	return b


func _money(v: float) -> String:
	var a := absf(v)
	var s := ""
	if a >= 1000000.0:
		s = ("%.2f M" % (a / 1000000.0)).replace(".", ",")
	elif a >= 1000.0:
		s = "%d B" % int(a / 1000.0)
	else:
		s = str(int(a))
	return ("-" if v < 0 else "") + s


func _save() -> void:
	if c != null:
		if not c.save(store, slot):
			push_warning("Kayıt yazılamadı: " + store.last_error)


func _toast(v: VBoxContainer, text: String, good: bool = true) -> void:
	var l := UI.label(text, 16, UI.C_GOOD if good else UI.C_BAD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	v.move_child(l, 1)


# ---------------------------------------------------------------- kayıt yuvaları

func show_slots() -> void:
	var v := _page("Kariyer", func() -> void: App.goto_menu())
	v.add_child(UI.label("Kayıt yuvası seç. Oyun her maçtan sonra kendiliğinden kaydeder; önceki sağlam kayıt yedekte tutulur.", 14, UI.C_DIM))
	for s in range(1, SLOTS + 1):
		var sm := store.summary(s)
		var pc := UI.panel()
		var h := UI.hbox(10)
		pc.add_child(h)
		var info := UI.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if sm.get("exists", false) and sm.get("ok", false):
			var meta: Dictionary = sm["meta"]
			info.add_child(UI.label("Yuva %d — %s" % [s, meta.get("club", "?")], 20))
			var extra := "  •  önceki sağlam kayıttan kurtarıldı" if sm.get("recovered", false) else ""
			info.add_child(UI.label("Sezon %d, hafta %d  •  %d. kademe  •  %s%s" % [int(meta.get("season", 1)), int(meta.get("week", 0)) + 1, int(meta.get("tier", 0)) + 1,
				Time.get_datetime_string_from_unix_time(int(sm.get("saved_at", 0)) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60).replace("T", " "), extra], 14, UI.C_DIM))
			h.add_child(info)
			h.add_child(UI.button("Devam et", func() -> void: _load(s), 150))
			h.add_child(UI.button("Yedek", func() -> void: _backup_menu(s), 90))
			h.add_child(UI.button("Sil", func() -> void: _confirm_delete(s), 70))
		elif sm.get("exists", false):
			info.add_child(UI.label("Yuva %d — kayıt okunamadı" % s, 20, UI.C_BAD))
			info.add_child(UI.label(str(sm.get("error", "")), 13, UI.C_DIM))
			h.add_child(info)
			h.add_child(UI.button("Yedek", func() -> void: _backup_menu(s), 90))
			h.add_child(UI.button("Sil", func() -> void: _confirm_delete(s), 70))
		else:
			info.add_child(UI.label("Yuva %d — boş" % s, 20, UI.C_DIM))
			h.add_child(info)
			h.add_child(UI.button("Yeni kariyer", func() -> void: show_new(s), 170))
		v.add_child(pc)
	v.add_child(UI.label("Veri sürümü: %s — bütün kulüpler ve futbolcular ÜRETİLMİŞTİR; gerçek kulüp/oyuncu verisi değildir." % Career.DATA_VERSION, 13, UI.C_DIM))


func _confirm_delete(s: int) -> void:
	var v := _page("Yuva %d silinsin mi?" % s, show_slots)
	v.add_child(UI.label("Bu yuvadaki kayıt ve yedekleri kalıcı olarak silinir.", 16))
	v.add_child(UI.button("Evet, sil", func() -> void:
		store.delete_slot(s)
		show_slots(), 240))


func _backup_menu(s: int) -> void:
	var v := _page("Yuva %d — yedekler" % s, show_slots)
	v.add_child(UI.button("Şimdi yedek al", func() -> void:
		var n := store.backup(s)
		_backup_menu(s)
		if n == "":
			push_warning(store.last_error), 240))
	var list := UI.vbox(4)
	for b in store.list_backups(s):
		var h := UI.hbox(8)
		h.add_child(_cell(str(b).trim_suffix(".json"), 320, 16))
		h.add_child(UI.button("Bu yedeğe dön", func() -> void:
			store.restore(s, b)
			show_slots(), 200, 16))
		list.add_child(h)
	if store.list_backups(s).is_empty():
		list.add_child(UI.label("Henüz yedek yok.", 15, UI.C_DIM))
	v.add_child(UI.scroll(list))


func _load(s: int) -> void:
	var cc := Career.load_from(store, s)
	if cc == null:
		show_slots()
		return
	c = cc
	slot = s
	App.career = c
	App.career_slot = s
	show_hub()


func show_new(s: int, tier: int = 4) -> void:
	var v := _page("Yeni kariyer — kulüp seç", show_slots)
	var preview := Career.create(int(Time.get_unix_time_from_system()) % 1000000, tier, 0)
	var h := UI.hbox(10)
	h.add_child(UI.label("Kademe", 18))
	h.add_child(UI.cycler([0, 1, 2, 3, 4], ["1. kademe (en üst)", "2. kademe", "3. kademe", "4. kademe", "5. kademe (en alt)"], tier, func(val: Variant) -> void: show_new(s, val), 220))
	v.add_child(h)
	v.add_child(UI.label("En düşük desteklenen kademe 5'tir (5 kademe, 116 kulüp). Dünya her yeni kariyerde yeniden üretilir.", 13, UI.C_DIM))
	var list := UI.vbox(3)
	var ids: Array = preview.d["leagues"][tier]["clubs"]
	for i in ids.size():
		var cl := preview.club(int(ids[i]))
		var row := _row([_cell(cl["name"], 260, 17), _cell("İtibar %d" % int(cl["rep"]), 90), _cell("Güç %.0f" % preview.team_strength(int(ids[i])), 80),
			_cell("Bütçe " + _money(float(cl["budget"])), 130), _cell(str(cl["formation"]), 70, 14, UI.C_DIM)], func() -> void:
				preview.d["user_club"] = int(ids[i])
				c = preview
				slot = s
				App.career = c
				App.career_slot = s
				_save()
				show_hub())
		list.add_child(row)
	v.add_child(UI.scroll(list))


# ---------------------------------------------------------------- kulüp merkezi

func show_hub(msg: String = "") -> void:
	var uc := c.user_club()
	var cid := int(uc["id"])
	var v := UI.vbox(8)
	var m := UI.margin(v, 14)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_set_body(m)
	var head := UI.hbox(14)
	head.add_child(UI.label(uc["name"], 28, UI.C_ACCENT))
	head.add_child(UI.label("Sezon %d • Hafta %d/%d • %s • %d. sıra • Bütçe %s • Menajer sv. %d" % [int(c.d["season"]), int(c.d["week"]) + 1, Career.SEASON_WEEKS,
		c.d["leagues"][int(uc["tier"])]["name"], c.position(cid), _money(float(uc["budget"])), int(c.d["manager"]["level"])], 15, UI.C_DIM))
	v.add_child(head)
	if msg != "":
		v.add_child(UI.label(msg, 16, UI.C_GOOD))
	var exp := c.expiring()
	if not exp.is_empty():
		var auto: bool = uc.get("auto_renew", true)
		v.add_child(UI.label("Sözleşmesi bu sezon sonunda biten %d oyuncu var. %s" % [exp.size(),
			"Yardımcı açık: sezon sonunda kendiliğinden uzatılacak." if auto else "Yardımcı kapalı: yenilemezsen ayrılacaklar (Kadro → oyuncu → Sözleşme uzat)."], 13, UI.C_DIM if auto else UI.C_BAD))
	var body := UI.hbox(14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	# sol: sıradaki maç
	var left := UI.vbox(8)
	left.custom_minimum_size = Vector2(430, 0)
	var pc := UI.panel()
	var mv := UI.vbox(6)
	pc.add_child(mv)
	var uf := c.user_fixture()
	var ct := c.user_cup_tie()
	if not ct.is_empty():
		var ch := c.club(int(ct["home"]))
		var ca := c.club(int(ct["away"]))
		mv.add_child(UI.label("%s — %s  (%s)" % [Career.CUP_NAME, ct["round"], "iç saha" if int(ct["home"]) == cid else "deplasman"], 15, UI.C_ACCENT))
		mv.add_child(UI.label("%s  -  %s" % [ch["name"], ca["name"]], 21))
		mv.add_child(UI.label("Takım gücü %.0f - %.0f   •   %d. kademe - %d. kademe   •   tek maç, eleme" % [c.team_strength(int(ct["home"])), c.team_strength(int(ct["away"])), int(ch["tier"]) + 1, int(ca["tier"]) + 1], 14, UI.C_DIM))
		var bc := UI.hbox(8)
		bc.add_child(UI.button("Kupa maçını oyna", func() -> void: _play_cup(ct), 230, 20))
		bc.add_child(UI.button("Simüle et", func() -> void:
			c.play_cup_round()
			_save()
			show_hub(str(c.d["news"][0]["t"])), 150))
		mv.add_child(bc)
		mv.add_child(UI.label("Lig maçı kupa maçından sonra oynanır.", 13, UI.C_DIM))
	elif uf.is_empty():
		mv.add_child(UI.label("Bu hafta lig maçın yok.", 18))
		mv.add_child(UI.button("Haftayı geç", func() -> void: _sim_week(), 300))
	else:
		var home := c.club(int(uf["home"]))
		var away := c.club(int(uf["away"]))
		mv.add_child(UI.label("Sıradaki maç  (%s)" % ("iç saha" if int(uf["home"]) == cid else "deplasman"), 15, UI.C_DIM))
		mv.add_child(UI.label("%s  -  %s" % [home["name"], away["name"]], 21))
		mv.add_child(UI.label("Takım gücü %.0f - %.0f   •   sıra %d. - %d." % [c.team_strength(int(uf["home"])), c.team_strength(int(uf["away"])), c.position(int(uf["home"])), c.position(int(uf["away"]))], 15, UI.C_DIM))
		var bh := UI.hbox(8)
		bh.add_child(UI.button("Maçı oyna", func() -> void: _play(uf), 200, 22))
		bh.add_child(UI.button("Simüle et", func() -> void: _sim_week(), 170))
		mv.add_child(bh)
	left.add_child(pc)
	var news := UI.vbox(2)
	for n in c.d["news"].slice(0, 7):
		var nl := UI.label("• " + str(n["t"]), 13, UI.C_DIM)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		news.add_child(nl)
	left.add_child(UI.scroll(news))
	body.add_child(left)
	# sağ: menü
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var offers: int = c.d["offers"].size()
	var items := [["Kadro ve taktik", show_squad], ["Puan durumu", func() -> void: show_table(int(uc["tier"]))], ["Fikstür ve sonuçlar", show_fixtures],
		["Transfer" + (" (%d teklif)" % offers if offers > 0 else "") + ("" if c.in_window() else " — dönem kapalı"), show_transfers],
		["Antrenman ve tesisler", show_club], ["İstatistikler", func() -> void: show_stats(int(uc["tier"]))], ["Kupa", show_cup], ["Geçmiş ve rekorlar", show_history],
		["Kaydet ve ana menü", func() -> void:
			_save()
			App.career = null
			App.goto_menu()]]
	for it in items:
		var b := UI.button(it[0], it[1], 0, 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)
	body.add_child(g)


func _play(uf: Dictionary) -> void:
	var cid := int(c.d["user_club"])
	var a := c.match_team(int(uf["home"]))
	var b := c.match_team(int(uf["away"]))
	if a["players"].size() < 11 or b["players"].size() < 11:
		_sim_week()
		return
	var ut := 0 if int(uf["home"]) == cid else 1
	App.pending_result = {}
	App.start_match({"a": a, "b": b, "opts": {"user_team": ut}, "stadium": int(uf["home"]) % 3,
		"on_finish": func(res: Dictionary) -> void:
			App.pending_result = res
			App.goto_career(),
		"on_abort": func() -> void: App.goto_career()})


func _play_cup(ct: Dictionary) -> void:
	var cid := int(c.d["user_club"])
	var a := c.match_team(int(ct["home"]))
	var b := c.match_team(int(ct["away"]))
	if a["players"].size() < 11 or b["players"].size() < 11:
		c.play_cup_round()
		_save()
		show_hub()
		return
	App.pending_result = {}
	App.start_match({"a": a, "b": b, "opts": {"user_team": 0 if int(ct["home"]) == cid else 1, "must_have_winner": true}, "stadium": int(ct["home"]) % 3,
		"on_finish": func(res: Dictionary) -> void:
			res["_cup"] = true
			App.pending_result = res
			App.goto_career(),
		"on_abort": func() -> void: App.goto_career()})


func show_cup() -> void:
	var v := _page(Career.CUP_NAME, func() -> void: show_hub())
	var cup: Dictionary = c.d["cup"]
	var uc := int(c.d["user_club"])
	var weeks := ""
	for w in Career.CUP_WEEKS:
		weeks += str(int(w) + 1) + ". "
	if bool(cup["done"]):
		v.add_child(UI.label("Bu sezonun şampiyonu: %s" % (c.club(int(cup["winner"]))["name"] if int(cup["winner"]) > 0 else "-"), 20, UI.C_GOOD))
	else:
		v.add_child(UI.label("Sıradaki tur: %s • %d kulüp kaldı • sen: %s" % [c.cup_round_name(), cup["alive"].size(), "turnuvadasın" if cup["alive"].has(uc) else "elendin"], 17))
	v.add_child(UI.label("116 kulübün katıldığı tek maçlı eleme turnuvası. Tur haftaları: %s Beraberlikte uzatma ve penaltılar. En itibarlı 12 kulüp ilk turu bay geçer." % weeks, 13, UI.C_DIM))
	var list := UI.vbox(2)
	if not bool(cup["done"]):
		list.add_child(UI.label("Eşleşmeler — " + c.cup_round_name(), 16, UI.C_ACCENT))
		for t in cup["ties"]:
			var col := UI.C_ACCENT if (int(t[0]) == uc or int(t[1]) == uc) else UI.C_TEXT
			list.add_child(_row([_cell(c.club(int(t[0]))["name"], 250, 15, col), _cell("-", 30, 15, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER), _cell(c.club(int(t[1]))["name"], 250, 15, col)]))
	var lg: Array = cup["log"]
	for i in range(lg.size() - 1, -1, -1):
		var rd: Dictionary = lg[i]
		list.add_child(UI.label(str(rd["round"]), 16, UI.C_ACCENT))
		for t in rd["ties"]:
			var mine := int(t[0]) == uc or int(t[1]) == uc
			if rd["ties"].size() > 8 and not mine:
				continue
			var sc := "%d - %d" % [int(t[2]), int(t[3])]
			if t.size() > 6:
				sc += " (p %d-%d)" % [int(t[6][0]), int(t[6][1])]
			list.add_child(_row([_cell(c.club(int(t[0]))["name"], 250, 15, UI.C_ACCENT if int(t[5]) == int(t[0]) else UI.C_DIM), _cell(sc, 110, 15, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER),
				_cell(c.club(int(t[1]))["name"], 250, 15, UI.C_ACCENT if int(t[5]) == int(t[1]) else UI.C_DIM)]))
		if rd["ties"].size() > 8:
			list.add_child(UI.label("  (%d eşleşmenin yalnızca seninki gösteriliyor)" % rd["ties"].size(), 12, UI.C_DIM))
	list.add_child(UI.label("Önceki şampiyonlar", 16, UI.C_ACCENT))
	for rec in c.d["history"]["seasons"]:
		if rec.has("cup") and str(rec["cup"].get("name", "")) != "":
			list.add_child(UI.label("Sezon %d: %s" % [int(rec["s"]), rec["cup"]["name"]], 14))
	v.add_child(UI.scroll(list))


func _after_match(res: Dictionary) -> void:
	var season := int(c.d["season"])
	c.advance_week(res)
	_save()
	_post_week(season)


func _sim_week() -> void:
	var season := int(c.d["season"])
	var uf := c.user_fixture()
	c.advance_week()
	_save()
	if uf.is_empty():
		_post_week(season)
		return
	# kullanıcının maç sonucu: geçmişten göster
	var hm: Array = c.d["history"]["matches"]
	var last: Dictionary = hm[hm.size() - 1]
	_post_week(season, "Simüle edildi: %s %d - %d %s" % [last["hn"], int(last["score"][0]), int(last["score"][1]), last["an"]])


func _post_week(prev_season: int, msg: String = "") -> void:
	if int(c.d["season"]) != prev_season:
		show_season_summary(prev_season)
	else:
		show_hub(msg)


func show_season_summary(season: int) -> void:
	var rec: Dictionary = {}
	for r in c.d["history"]["seasons"]:
		if int(r["s"]) == season:
			rec = r
	var v := _page("Sezon %d sona erdi" % season, func() -> void: show_hub())
	var ur: Dictionary = rec.get("user", {})
	v.add_child(UI.label("%s: %d. kademede %d. sıra, %d puan" % [ur.get("club", ""), int(ur.get("tier", 0)) + 1, int(ur.get("pos", 0)), int(ur.get("pts", 0))], 20))
	var uc := int(c.d["user_club"])
	for p in rec.get("promoted", []):
		if int(p["id"]) == uc:
			v.add_child(UI.label("YÜKSELDİN! Yeni sezonda %d. kademedesin." % (int(p["to"]) + 1), 22, UI.C_GOOD))
	for p in rec.get("relegated", []):
		if int(p["id"]) == uc:
			v.add_child(UI.label("Küme düştün. Yeni sezonda %d. kademedesin." % (int(p["to"]) + 1), 22, UI.C_BAD))
	var list := UI.vbox(3)
	for ch in rec.get("champions", []):
		list.add_child(UI.label("%d. kademe şampiyonu: %s (%d puan)" % [int(ch["tier"]) + 1, ch["name"], int(ch["pts"])], 16))
	for ts in rec.get("top_scorers", []):
		list.add_child(UI.label("%d. kademe gol: %s (%s) — %d" % [int(ts["tier"]) + 1, ts["name"], ts["club"], int(ts["goals"])], 14, UI.C_DIM))
	if rec.has("cup") and str(rec["cup"].get("name", "")) != "":
		list.add_child(UI.label("%s şampiyonu: %s" % [Career.CUP_NAME, rec["cup"]["name"]], 16))
	list.add_child(UI.label("Emekli olan: %d • Altyapıdan gelen: %d" % [int(rec.get("retired", 0)), int(rec.get("youths", 0))], 14, UI.C_DIM))
	v.add_child(UI.scroll(list))


# ---------------------------------------------------------------- kadro

func show_squad() -> void:
	var uc := c.user_club()
	var cid := int(uc["id"])
	var v := _page("Kadro ve taktik", func() -> void: show_hub())
	var th := UI.hbox(10)
	th.add_child(UI.label("Diziliş", 16))
	th.add_child(UI.cycler(Formations.names(), Formations.names(), uc["formation"], func(val: Variant) -> void:
		uc["formation"] = val
		show_squad(), 110))
	th.add_child(UI.label("Oyun stili", 16))
	var styles: Array = TeamFactory.STYLES.keys()
	var sl := ["Dengeli", "Pasçı", "Kontra", "Kanat", "Pres", "Uzun top", "Otobüs"]
	th.add_child(UI.cycler(styles, sl, uc["style"], func(val: Variant) -> void:
		uc["style"] = val
		uc["tactics"] = TeamFactory.STYLES[val].duplicate(), 120))
	v.add_child(th)
	v.add_child(UI.label("● ilk 11, ○ yedek, ★ ilk 11'e sabitlenmiş. Sabitlemediğin yerleri en uygun ve en fit oyuncular doldurur. Oyuncuya dokun: ayrıntı ve sabitleme.", 13, UI.C_DIM))
	var sel := c.pick_lineup(cid)
	var xi := {}
	var bn := {}
	for e in sel["lineup"]:
		xi[int(e["p"]["uid"])] = e["role"]
	for p in sel["bench"]:
		bn[int(p["uid"])] = true
	v.add_child(_row([_cell("", 22), _cell("Mevki", 74, 13, UI.C_DIM), _cell("İsim", 190, 13, UI.C_DIM), _cell("Yaş", 36, 13, UI.C_DIM), _cell("Güç", 40, 13, UI.C_DIM),
		_cell("Pot.", 70, 13, UI.C_DIM), _cell("Kond.", 50, 13, UI.C_DIM), _cell("Maç", 40, 13, UI.C_DIM), _cell("Gol", 36, 13, UI.C_DIM), _cell("Asist", 44, 13, UI.C_DIM),
		_cell("Puan", 44, 13, UI.C_DIM), _cell("Maaş", 70, 13, UI.C_DIM), _cell("", 80, 13)]))
	var ps := c.squad(cid)
	var order := {"G": 0, "D": 1, "M": 2, "A": 3}
	ps.sort_custom(func(a, b):
		var la: int = order[PlayerModel.GROUP_LINE[PlayerModel.group(a["role"])]]
		var lb: int = order[PlayerModel.GROUP_LINE[PlayerModel.group(b["role"])]]
		if la != lb:
			return la < lb
		return PlayerModel.overall(a) > PlayerModel.overall(b))
	var list := UI.vbox(2)
	for p in ps:
		var uid := int(p["uid"])
		var sr := _season_stats(p)
		var sv := c.scout_view(uid)
		var mark := "●" if xi.has(uid) else ("○" if bn.has(uid) else "")
		if uc.get("must", []).has(uid):
			mark = "★"
		var st := ""
		if int(p.get("injury", 0)) > 0:
			st = "sakat %dh" % int(p["injury"])
		elif int(p.get("susp", 0)) > 0:
			st = "cezalı"
		elif c.d["listed"].has(uid):
			st = "satılık"
		elif int(p["contract_end"]) <= int(c.d["season"]):
			st = "sözl. bitiyor"
		list.add_child(_row([_cell(mark, 22, 15, UI.C_ACCENT), _cell(str(xi.get(uid, p["role"])) if xi.has(uid) else str(p["role"]), 74, 14, UI.C_DIM), _cell(p["name"], 190, 15),
			_cell(str(int(p["age"])), 36), _cell("%.0f" % PlayerModel.overall(p), 40, 15, UI.C_ACCENT), _cell("%.0f–%.0f" % [sv["pot_lo"], sv["pot_hi"]], 70, 14, UI.C_DIM),
			_cell("%%%d" % int(float(p["fitness"]) * 100.0), 50, 14, UI.C_GOOD if float(p["fitness"]) > 0.7 else UI.C_BAD),
			_cell(str(int(sr["apps"])), 40), _cell(str(int(sr["goals"])), 36), _cell(str(int(sr["ast"])), 44),
			_cell(("%.2f" % (float(sr["rat"]) / maxf(1.0, sr["apps"]))).replace(".", ",") if int(sr["apps"]) > 0 else "-", 44),
			_cell(_money(float(p["wage"])), 70, 14, UI.C_DIM), _cell(st, 80, 13, UI.C_BAD)], func() -> void: show_player(uid, show_squad)))
	v.add_child(UI.scroll(list))


func _season_stats(p: Dictionary) -> Dictionary:
	var t := {"apps": 0, "min": 0, "goals": 0, "ast": 0, "rat": 0.0, "yel": 0, "red": 0}
	for r in p["seasons"]:
		if int(r["s"]) == int(c.d["season"]):
			for k in t.keys():
				t[k] += r.get(k, 0)
	return t


func show_player(uid: int, back: Callable, note: String = "", good: bool = true) -> void:
	if not c.d["players"].has(str(uid)):
		back.call()
		return
	var p := c.player(uid)
	var mine := int(p["club"]) == int(c.d["user_club"])
	var v := _page(p["name"], back)
	if note != "":
		_toast(v, note, good)
	var sv := c.scout_view(uid)
	var cn: String = c.club(int(p["club"]))["name"] if int(p["club"]) > 0 else "Serbest"
	var origin := {"uretilmis": "üretilmiş oyuncu", "altyapi": "üretilmiş (altyapı)"}
	v.add_child(UI.label("%s • %d yaş • %s • %s ayak • Güç %.0f • Tahmini potansiyel %.0f–%.0f%s" % [PlayerModel.GROUP_TR[PlayerModel.group(p["role"])], int(p["age"]), cn,
		"sağ" if int(p["foot"]) == 1 else "sol", sv["ovr"], sv["pot_lo"], sv["pot_hi"], ("  • etiket: " + ", ".join(p["traits"])) if not p["traits"].is_empty() else ""], 16))
	v.add_child(UI.label("Değer %s • Maaş %s/hafta • Sözleşme: sezon %d sonu • Kaynak: %s%s" % [_money(float(PlayerModel.value(p))), _money(float(p["wage"])), int(p["contract_end"]),
		origin.get(p.get("origin", ""), str(p.get("origin", ""))), "  • Potansiyel aralığı keşif süresi ve gözlemci seviyesiyle daralır." if not mine else ""], 13, UI.C_DIM))
	for tr in p["traits"]:
		var tl := UI.label("Etiket — %s: %s" % [tr, PlayerModel.TRAITS.get(tr, "")], 13, UI.C_ACCENT)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(tl)
	var body := UI.hbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ag := GridContainer.new()
	ag.columns = 4
	ag.add_theme_constant_override("h_separation", 10)
	var names := {"pace": "Hız", "accel": "İvmelenme", "agility": "Çeviklik", "control": "Top kontrolü", "passing": "Pas", "vision": "Görüş", "crossing": "Orta",
		"finishing": "Bitiricilik", "shot_power": "Şut gücü", "heading": "Kafa", "defending": "Savunma", "positioning": "Pozisyon", "strength": "Güç", "stamina": "Dayanıklılık", "keeping": "Kalecilik"}
	for k in PlayerModel.ATTRS:
		var val := float(p["attrs"][k])
		ag.add_child(_cell(names[k], 110, 14, UI.C_DIM))
		ag.add_child(_cell("%.0f" % val, 34, 16, UI.C_GOOD if val >= 75.0 else (UI.C_TEXT if val >= 55.0 else UI.C_BAD)))
	body.add_child(ag)
	var hist := UI.vbox(2)
	hist.add_child(_row([_cell("Sezon", 50, 13, UI.C_DIM), _cell("Kulüp", 170, 13, UI.C_DIM), _cell("Maç", 40, 13, UI.C_DIM), _cell("Dk", 50, 13, UI.C_DIM), _cell("Gol", 36, 13, UI.C_DIM),
		_cell("Asist", 44, 13, UI.C_DIM), _cell("Puan", 44, 13, UI.C_DIM)]))
	for r in p["seasons"]:
		var rc := int(r["club"])
		var rn: String = c.club(rc)["name"] if c.d["clubs"].has(str(rc)) else "?"
		hist.add_child(_row([_cell(str(int(r["s"])), 50), _cell(rn, 170, 14), _cell(str(int(r["apps"])), 40), _cell(str(int(r["min"])), 50), _cell(str(int(r["goals"])), 36), _cell(str(int(r["ast"])), 44),
			_cell(("%.2f" % (float(r["rat"]) / maxf(1.0, r["apps"]))).replace(".", ",") if int(r["apps"]) > 0 else "-", 44)]))
	var tot := Career.career_totals(p)
	hist.add_child(_row([_cell("Toplam", 50, 14, UI.C_ACCENT), _cell("%d kulüp" % p["clubs"].size(), 170, 14, UI.C_ACCENT), _cell(str(int(tot["apps"])), 40), _cell(str(int(tot["min"])), 50),
		_cell(str(int(tot["goals"])), 36), _cell(str(int(tot["ast"])), 44), _cell(("%.2f" % (float(tot["rat"]) / maxf(1.0, tot["apps"]))).replace(".", ",") if int(tot["apps"]) > 0 else "-", 44)]))
	body.add_child(UI.scroll(hist))
	v.add_child(body)
	var act := UI.hbox(8)
	if mine:
		var pinned: bool = c.user_club().get("must", []).has(uid)
		act.add_child(UI.button("Sabitlemeyi kaldır" if pinned else "İlk 11'e sabitle", func() -> void:
			var before := pinned
			var now := c.pin(uid)
			show_player(uid, back, "" if (now or before) else "En çok 11 oyuncu sabitlenebilir.", false), 200, 16))
		var rd := c.renew_demand(p)
		act.add_child(UI.button("Sözleşme uzat (+2 yıl • %s/hf)" % _money(float(rd)), func() -> void:
			var r := c.renew(uid, 2)
			if r["ok"]:
				_save()
			show_player(uid, back, "Sözleşme sezon %d sonuna uzatıldı." % int(p["contract_end"]) if r["ok"] else str(r["why"]), r["ok"]), 260, 16))
		var listed: bool = c.d["listed"].has(uid)
		act.add_child(UI.button("Satış listesinden çıkar" if listed else "Satış listesine koy", func() -> void:
			c.list_player(uid, not listed)
			show_player(uid, back), 250, 16))
		act.add_child(UI.button("Serbest bırak", func() -> void:
			if c.user_club()["players"].size() > 14:
				c.release(uid)
				_save()
				back.call()
			else:
				show_player(uid, back, "Kadro 14 oyuncunun altına inemez.", false), 170, 16))
	else:
		var ask := c.asking_price(p)
		var wd := c.wage_demand(p, int(c.d["user_club"]))
		var free := int(p["club"]) <= 0
		act.add_child(UI.label("İstenen bedel ≈ %s • maaş talebi %s" % ["yok (serbest)" if free else _money(float(ask)), _money(float(wd))], 15))
		for mult in ([1.0] if free else [0.85, 1.0, 1.15]):
			var fee := int(float(ask) * float(mult) / 1000.0) * 1000
			act.add_child(UI.button("Sözleşme öner" if free else ("Teklif: " + _money(float(fee))), func() -> void:
				var r := c.bid(uid, fee, wd, 3)
				if r["ok"]:
					_save()
					show_player(uid, back, "Transfer tamamlandı: %s artık kadronda." % p["name"], true)
				else:
					show_player(uid, back, str(r["why"]), false), 170, 16))
		act.add_child(UI.button("Keşfe gönder", func() -> void:
			var ok := c.scout_assign(uid)
			show_player(uid, back, "Gözlemci görevlendirildi; her hafta potansiyel aralığı daralır." if ok else "Gözlemci kapasitesi dolu.", ok), 160, 16))
	v.add_child(act)


# ---------------------------------------------------------------- puan durumu, fikstür

func show_table(tier: int) -> void:
	var v := _page("Puan durumu", func() -> void: show_hub())
	var names: Array = []
	for lg in c.d["leagues"]:
		names.append(lg["name"])
	v.add_child(UI.cycler([0, 1, 2, 3, 4], names, tier, func(val: Variant) -> void: show_table(val), 260))
	v.add_child(_row([_cell("#", 30, 13, UI.C_DIM), _cell("Kulüp", 250, 13, UI.C_DIM), _cell("O", 34, 13, UI.C_DIM), _cell("G", 34, 13, UI.C_DIM), _cell("B", 34, 13, UI.C_DIM),
		_cell("M", 34, 13, UI.C_DIM), _cell("A", 40, 13, UI.C_DIM), _cell("Y", 40, 13, UI.C_DIM), _cell("Av", 44, 13, UI.C_DIM), _cell("P", 40, 13, UI.C_DIM)]))
	var list := UI.vbox(1)
	var st := c.standings(tier)
	var uc := int(c.d["user_club"])
	for i in st.size():
		var r: Dictionary = st[i]
		var col := UI.C_TEXT
		if int(r["id"]) == uc:
			col = UI.C_ACCENT
		elif i < Career.PROMOTE and tier > 0:
			col = UI.C_GOOD
		elif i >= st.size() - Career.PROMOTE and tier < 4:
			col = UI.C_BAD
		list.add_child(_row([_cell(str(i + 1), 30, 15, col), _cell(r["name"], 250, 15, col), _cell(str(int(r["p"])), 34), _cell(str(int(r["w"])), 34), _cell(str(int(r["d"])), 34),
			_cell(str(int(r["l"])), 34), _cell(str(int(r["gf"])), 40), _cell(str(int(r["ga"])), 40), _cell(str(int(r["gf"]) - int(r["ga"])), 44), _cell(str(int(r["pts"])), 40, 16, col)]))
	v.add_child(UI.scroll(list))
	v.add_child(UI.label("Yeşil: yükselme hattı (ilk 3) • Kırmızı: düşme hattı (son 3) • En alt kademeden düşme yok.", 13, UI.C_DIM))


func show_fixtures() -> void:
	var v := _page("Fikstür ve sonuçlar", func() -> void: show_hub())
	v.add_child(UI.button("Maç geçmişi (golcülerle)", show_match_history, 300, 16))
	var uc := int(c.d["user_club"])
	var lg := c.league_of(uc)
	var list := UI.vbox(1)
	for w in lg["fixtures"].size():
		for f in lg["fixtures"][w]:
			if int(f[0]) == uc or int(f[1]) == uc:
				var played := int(f[4]) == 1
				var sc := "%d - %d" % [int(f[2]), int(f[3])] if played else "—"
				var col := UI.C_DIM
				if played:
					var mine := int(f[2]) if int(f[0]) == uc else int(f[3])
					var opp := int(f[3]) if int(f[0]) == uc else int(f[2])
					col = UI.C_GOOD if mine > opp else (UI.C_BAD if mine < opp else UI.C_TEXT)
				list.add_child(_row([_cell("Hafta %d" % (w + 1), 80, 14, UI.C_DIM), _cell(c.club(int(f[0]))["name"], 240, 15, UI.C_ACCENT if int(f[0]) == uc else UI.C_TEXT),
					_cell(sc, 70, 16, col, HORIZONTAL_ALIGNMENT_CENTER), _cell(c.club(int(f[1]))["name"], 240, 15, UI.C_ACCENT if int(f[1]) == uc else UI.C_TEXT)]))
	v.add_child(UI.scroll(list))


# ---------------------------------------------------------------- transfer

func show_transfers() -> void:
	var v := _page("Transfer ve keşif", func() -> void: show_hub())
	var uc := c.user_club()
	v.add_child(UI.label("Bütçe %s • Kadro %d/28 • Transfer dönemi: %s (haftalar 1–7 ve 23–27) • Serbest oyuncular her zaman alınabilir." % [_money(float(uc["budget"])), uc["players"].size(),
		"AÇIK" if c.in_window() else "kapalı"], 14, UI.C_DIM))
	if not c.d["offers"].is_empty():
		for i in c.d["offers"].size():
			var o: Dictionary = c.d["offers"][i]
			var p := c.player(int(o["uid"]))
			var h := UI.hbox(8)
			h.add_child(UI.label("Teklif: %s için %s → %s (değeri %s)" % [p["name"], o["cn"], _money(float(o["fee"])), _money(float(PlayerModel.value(p)))], 15, UI.C_GOOD))
			h.add_child(UI.button("Kabul et", func() -> void:
				c.accept_offer(i)
				_save()
				show_transfers(), 120, 15))
			v.add_child(h)
	var fh := UI.hbox(8)
	fh.add_child(UI.cycler(GROUPS, GROUP_LABELS, _f_group, func(val: Variant) -> void:
		_f_group = val
		show_transfers(), 130))
	fh.add_child(UI.cycler(["ovr", "pot", "value", "age"], ["Güce göre", "Potansiyele göre", "Ucuzdan pahalıya", "Gençten yaşlıya"], _f_sort, func(val: Variant) -> void:
		_f_sort = val
		show_transfers(), 160))
	fh.add_child(UI.cycler([40, 21, 24, 28, 32], ["Her yaş", "21 yaş altı", "24 yaş altı", "28 yaş altı", "32 yaş altı"], _f_maxage, func(val: Variant) -> void:
		_f_maxage = val
		show_transfers(), 120))
	fh.add_child(UI.cycler([false, true], ["Tüm oyuncular", "Yalnızca serbest"], _f_free, func(val: Variant) -> void:
		_f_free = val
		show_transfers(), 150))
	v.add_child(fh)
	var cands: Array = []
	var ucid := int(uc["id"])
	var budget := float(uc["budget"])
	for key in c.d["players"].keys():
		var p: Dictionary = c.d["players"][key]
		if int(p["club"]) == ucid:
			continue
		if _f_free and int(p["club"]) > 0:
			continue
		if _f_group != "" and PlayerModel.group(p["role"]) != _f_group:
			continue
		if int(p["age"]) > _f_maxage:
			continue
		var val := float(PlayerModel.value(p))
		if int(p["club"]) > 0 and val > budget * 1.6:
			continue
		if not c.willing(p, ucid)["ok"]:
			continue      # gelmeyi kabul etmeyecek oyuncular listeyi doldurmasın
		cands.append(p)
	match _f_sort:
		"ovr":
			cands.sort_custom(func(a, b): return PlayerModel.overall(a) > PlayerModel.overall(b))
		"pot":
			cands.sort_custom(func(a, b): return float(c.scout_view(int(a["uid"]))["pot_hi"]) > float(c.scout_view(int(b["uid"]))["pot_hi"]))
		"value":
			cands.sort_custom(func(a, b): return PlayerModel.value(a) < PlayerModel.value(b))
		"age":
			cands.sort_custom(func(a, b): return int(a["age"]) < int(b["age"]))
	v.add_child(_row([_cell("Mevki", 60, 13, UI.C_DIM), _cell("İsim", 190, 13, UI.C_DIM), _cell("Yaş", 36, 13, UI.C_DIM), _cell("Güç", 40, 13, UI.C_DIM), _cell("Pot. (tahmin)", 100, 13, UI.C_DIM),
		_cell("Kulüp", 200, 13, UI.C_DIM), _cell("Değer", 90, 13, UI.C_DIM), _cell("Maaş", 70, 13, UI.C_DIM)]))
	var list := UI.vbox(2)
	for i in mini(60, cands.size()):
		var p: Dictionary = cands[i]
		var uid := int(p["uid"])
		var sv := c.scout_view(uid)
		var cn: String = c.club(int(p["club"]))["name"] if int(p["club"]) > 0 else "Serbest"
		list.add_child(_row([_cell(str(p["role"]), 60, 14, UI.C_DIM), _cell(p["name"], 190, 15), _cell(str(int(p["age"])), 36), _cell("%.0f" % sv["ovr"], 40, 15, UI.C_ACCENT),
			_cell("%.0f–%.0f" % [sv["pot_lo"], sv["pot_hi"]], 100, 14, UI.C_DIM), _cell(cn, 200, 14, UI.C_DIM), _cell(_money(float(PlayerModel.value(p))), 90),
			_cell(_money(float(p["wage"])), 70, 14, UI.C_DIM)], func() -> void: show_player(uid, show_transfers)))
	v.add_child(UI.scroll(list))
	v.add_child(UI.label("%d oyuncu bulundu (ilk 60 gösteriliyor). Bütçenin çok üstündekiler ve kulübüne gelmeyi düşünmeyecek oyuncular listelenmez." % cands.size(), 13, UI.C_DIM))


# ---------------------------------------------------------------- antrenman, tesis

func show_club(note: String = "", good: bool = true) -> void:
	var v := _page("Antrenman ve tesisler", func() -> void: show_hub())
	if note != "":
		_toast(v, note, good)
	var uc := c.user_club()
	v.add_child(UI.label("Bütçe %s • Haftalık gelir %s • Haftalık gider (maaş + tesis) %s" % [_money(float(uc["budget"])), _money(float(uc.get("last_income", 0.0))), _money(float(uc.get("last_wages", 0.0)))], 16))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 8)
	g.add_child(UI.label("Antrenman yoğunluğu", 17))
	g.add_child(UI.cycler([0.5, 1.0, 2.0], ["Hafif (dinlendirir)", "Normal", "Ağır (gelişim ↑, yorgunluk ve sakatlık ↑)"], float(uc["train"]["intensity"]), func(val: Variant) -> void:
		uc["train"]["intensity"] = val, 330))
	g.add_child(UI.label("Antrenman odağı", 17))
	g.add_child(UI.cycler(["", "fizik", "teknik", "savunma"], ["Dengeli (mevkiye göre)", "Fizik", "Teknik", "Savunma"], uc["train"]["focus"], func(val: Variant) -> void:
		uc["train"]["focus"] = val, 330))
	g.add_child(UI.label("Sözleşme yardımcısı", 17))
	g.add_child(UI.cycler([true, false], ["Açık: bitenleri kendiliğinden uzat", "Kapalı: yenilemeyi ben yaparım"], bool(uc.get("auto_renew", true)), func(val: Variant) -> void:
		uc["auto_renew"] = val, 330))
	v.add_child(g)
	v.add_child(UI.label("Gelişim haftalara ve sezonlara yayılır; yaş, oynama süresi, yoğunluk, tesis ve potansiyelle sınırlıdır. Ağır antrenmanın getirisi azalır, bedeli artar.", 13, UI.C_DIM))
	var fg := GridContainer.new()
	fg.columns = 3
	fg.add_theme_constant_override("h_separation", 14)
	fg.add_theme_constant_override("v_separation", 8)
	var kinds := [["training", "Antrenman tesisi", "oyuncu gelişimini hızlandırır"], ["youth", "Altyapı", "gelen gençlerin sayısı ve kalitesi"],
		["stadium", "Stat", "haftalık geliri artırır"], ["scout", "Gözlemci ağı", "potansiyel tahminini daraltır, keşif kapasitesi"]]
	for k in kinds:
		var lvl := int(uc["facilities"][k[0]]) if k[0] != "scout" else int(uc.get("scout", 1))
		fg.add_child(UI.label("%s — seviye %d/5" % [k[1], lvl], 17))
		fg.add_child(UI.label(k[2], 13, UI.C_DIM))
		var cost := c.upgrade_cost(k[0])
		if cost < 0:
			fg.add_child(UI.label("en üst seviye", 14, UI.C_DIM))
		else:
			var kk: String = k[0]
			fg.add_child(UI.button("Yükselt: " + _money(float(cost)), func() -> void:
				var ok := c.upgrade(kk)
				if ok:
					_save()
				show_club("Tesis yükseltildi." if ok else "Bütçe yetersiz.", ok), 200, 16))
	v.add_child(fg)


# ---------------------------------------------------------------- istatistik, geçmiş

func show_stats(tier: int) -> void:
	var v := _page("İstatistikler — sezon %d" % int(c.d["season"]), func() -> void: show_hub())
	var names: Array = []
	for lg in c.d["leagues"]:
		names.append(lg["name"])
	v.add_child(UI.cycler([0, 1, 2, 3, 4], names, tier, func(val: Variant) -> void: show_stats(val), 260))
	var rows: Array = []
	var season := int(c.d["season"])
	for cid in c.d["leagues"][tier]["clubs"]:
		for u in c.club(int(cid))["players"]:
			var p := c.player(int(u))
			var g := 0
			var a := 0
			var ap := 0
			var rt := 0.0
			for r in p["seasons"]:
				if int(r["s"]) == season and int(r["tier"]) == tier:
					g += int(r["goals"])
					a += int(r["ast"])
					ap += int(r["apps"])
					rt += float(r["rat"])
			if ap > 0:
				rows.append({"uid": int(u), "name": p["name"], "club": c.club(int(cid))["name"], "g": g, "a": a, "apps": ap, "rat": rt / ap})
	var body := UI.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for spec in [["Gol", "g"], ["Asist", "a"], ["Ortalama puan (en az 5 maç)", "rat"]]:
		var col := UI.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UI.label(spec[0], 17, UI.C_ACCENT))
		var key: String = spec[1]
		var rs := rows.duplicate()
		if key == "rat":
			rs = rs.filter(func(x): return int(x["apps"]) >= 5)
		rs.sort_custom(func(x, y): return float(x[key]) > float(y[key]))
		for i in mini(15, rs.size()):
			var r: Dictionary = rs[i]
			var uid := int(r["uid"])
			var valtxt := ("%.2f" % float(r[key])).replace(".", ",") if key == "rat" else str(int(r[key]))
			col.add_child(_row([_cell(valtxt, 44, 15, UI.C_ACCENT), _cell(r["name"], 150, 14), _cell(r["club"], 120, 12, UI.C_DIM)], func() -> void:
				show_player(uid, func() -> void: show_stats(tier))))
		body.add_child(UI.scroll(col))
	v.add_child(body)


func show_history() -> void:
	var v := _page("Geçmiş ve rekorlar", func() -> void: show_hub())
	var body := UI.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := UI.vbox(3)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(UI.label("Sezonlar", 17, UI.C_ACCENT))
	var seasons: Array = c.d["history"]["seasons"]
	for i in range(seasons.size() - 1, -1, -1):
		var rec: Dictionary = seasons[i]
		var ur: Dictionary = rec["user"]
		left.add_child(UI.label("Sezon %d: %s — %d. kademe %d. sıra (%d puan) • 1. kademe şampiyonu %s" % [int(rec["s"]), ur.get("club", ""), int(ur.get("tier", 0)) + 1,
			int(ur.get("pos", 0)), int(ur.get("pts", 0)), rec["champions"][0]["name"]], 14))
	if seasons.is_empty():
		left.add_child(UI.label("Henüz tamamlanan sezon yok.", 14, UI.C_DIM))
	left.add_child(UI.label("Kulüp efsaneleri (30+ maç, emekli)", 17, UI.C_ACCENT))
	for lgd in c.d["records"].get("legends", []):
		left.add_child(UI.label("%s (%s) — %d maç, %d gol, emeklilik sezonu %d" % [lgd["name"], lgd["role"], int(lgd["apps"]), int(lgd["goals"]), int(lgd["retired"])], 14))
	body.add_child(UI.scroll(left))
	var right := UI.vbox(3)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(UI.label("Son transferler (dünya)", 17, UI.C_ACCENT))
	var trs: Array = c.d["history"]["transfers"]
	var uc := int(c.d["user_club"])
	for i in range(trs.size() - 1, maxi(-1, trs.size() - 41), -1):
		var t: Dictionary = trs[i]
		var col := UI.C_ACCENT if (int(t["from"]) == uc or int(t["to"]) == uc) else UI.C_DIM
		right.add_child(UI.label("S%d H%d  %s: %s → %s%s" % [int(t["s"]), int(t["w"]) + 1, t["name"], t["fn"], t["tn"], ("  (" + _money(float(t["fee"])) + ")") if int(t["fee"]) > 0 else ""], 13, col))
	body.add_child(UI.scroll(right))
	v.add_child(body)


func show_match_history() -> void:
	var v := _page("Maç geçmişi", show_fixtures)
	var list := UI.vbox(3)
	var hm: Array = c.d["history"]["matches"]
	var uc := int(c.d["user_club"])
	for i in range(hm.size() - 1, maxi(-1, hm.size() - 81), -1):
		var m: Dictionary = hm[i]
		var mine := int(m["score"][0]) if int(m["home"]) == uc else int(m["score"][1])
		var opp := int(m["score"][1]) if int(m["home"]) == uc else int(m["score"][0])
		var col := UI.C_GOOD if mine > opp else (UI.C_BAD if mine < opp else UI.C_TEXT)
		var goals := ""
		for e in m.get("events", []):
			goals += "%d' %s (%s)   " % [int(e["m"]), e["n"], m["hn"] if int(e["t"]) == 0 else m["an"]]
		list.add_child(_row([_cell("S%d H%d" % [int(m["s"]), int(m["w"]) + 1], 70, 13, UI.C_DIM), _cell(m["hn"], 200, 15), _cell("%d - %d" % [int(m["score"][0]), int(m["score"][1])], 60, 16, col, HORIZONTAL_ALIGNMENT_CENTER),
			_cell(m["an"], 200, 15), _cell("oynandı" if m.get("played", false) else "simüle", 70, 12, UI.C_DIM)]))
		if goals != "":
			var gl := UI.label("      " + goals, 12, UI.C_DIM)
			gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(gl)
	if hm.is_empty():
		list.add_child(UI.label("Henüz oynanan maç yok.", 15, UI.C_DIM))
	v.add_child(UI.scroll(list))
