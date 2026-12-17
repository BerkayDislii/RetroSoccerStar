class_name ResultView
## Maç sonu ekranı: skor, olaylar, takım istatistikleri ve oyuncu bazında maç puanları.
## Oynanan ve simüle edilen maçlar için aynı sonuç sözleşmesini (MatchResult) gösterir.

static func rating_color(r: float) -> Color:
	if r >= 8.0:
		return Color(0.3, 0.95, 0.5)
	if r >= 7.0:
		return Color(0.65, 0.9, 0.45)
	if r >= 6.0:
		return UI.C_TEXT
	if r >= 5.0:
		return Color(0.95, 0.7, 0.4)
	return UI.C_BAD


static func _team_col(res: Dictionary, ti: int, name: String) -> Control:
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.label(name, 19, UI.C_ACCENT))
	var arr: Array = []
	for p in res["players"]:
		if int(p["team"]) == ti:
			arr.append(p)
	var order := {"G": 0, "D": 1, "M": 2, "A": 3}
	arr.sort_custom(func(a, b):
		var oa: int = order.get(a["line"], 2)
		var ob: int = order.get(b["line"], 2)
		if oa != ob:
			return oa < ob
		return float(a["min"]) > float(b["min"]))
	for p in arr:
		var h := UI.hbox(6)
		var rt: float = p["rating"]
		var rl := UI.label(("%.1f" % rt).replace(".", ","), 17, rating_color(rt))
		rl.custom_minimum_size = Vector2(38, 0)
		h.add_child(rl)
		var extra := ""
		if int(p["goals"]) > 0:
			extra += "  • %d gol" % int(p["goals"])
		if int(p["assists"]) > 0:
			extra += "  • %d asist" % int(p["assists"])
		if p["red"]:
			extra += "  • kırmızı"
		elif int(p["yellow"]) > 0:
			extra += "  • sarı"
		var nm := UI.label("%s%s%s" % [p["name"], "*" if p["short"] else "", extra], 16)
		nm.clip_text = true
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		var rr := UI.label(str(p["role"]), 13, UI.C_DIM)
		h.add_child(rr)
		v.add_child(h)
	return v


static func build(res: Dictionary, names: Array, on_close: Callable) -> Control:
	var root := UI.root()
	var outer := UI.vbox(8)
	var m := UI.margin(outer, 14)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(m)
	var sc: Array = res["score"]
	var title := "%s  %d - %d  %s" % [names[0], sc[0], sc[1], names[1]]
	var tl := UI.label(title, 30, UI.C_ACCENT)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(tl)
	var so: Dictionary = res.get("shootout", {})
	if not so.is_empty():
		var pl := UI.label("Penaltılar: %d - %d" % [so["score"][0], so["score"][1]], 18)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		outer.add_child(pl)
	var gl := ""
	for e in res["events"]:
		if e["type"] == "goal":
			gl += "%d' %s%s (%s)    " % [e["min"], e["name"], " k.k." if e["own"] else "", names[int(e["team"])]]
	if gl != "":
		var gll := UI.label(gl, 15, UI.C_DIM)
		gll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		outer.add_child(gll)
	var body := UI.hbox(14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inner := UI.hbox(14)
	inner.add_child(_team_col(res, 0, names[0]))
	# takım istatistikleri
	var mid := UI.vbox(3)
	mid.custom_minimum_size = Vector2(250, 0)
	var ts: Array = res["team_stats"]
	if ts.size() == 2:
		var rows := [
			["Topla oynama", "%%%d" % int(ts[0].get("possession", 50)), "%%%d" % int(ts[1].get("possession", 50))],
			["Şut", str(int(ts[0].get("shots", 0))), str(int(ts[1].get("shots", 0)))],
			["İsabetli şut", str(int(ts[0].get("on_target", 0))), str(int(ts[1].get("on_target", 0)))],
			["Pas", str(int(ts[0].get("passes", 0))), str(int(ts[1].get("passes", 0)))],
			["Başarılı pas", str(int(ts[0].get("pass_ok", 0))), str(int(ts[1].get("pass_ok", 0)))],
			["Korner", str(int(ts[0].get("corners", 0))), str(int(ts[1].get("corners", 0)))],
			["Faul", str(int(ts[0].get("fouls", 0))), str(int(ts[1].get("fouls", 0)))],
			["Ofsayt", str(int(ts[0].get("offsides", 0))), str(int(ts[1].get("offsides", 0)))],
			["Kurtarış", str(int(ts[0].get("saves", 0))), str(int(ts[1].get("saves", 0)))],
		]
		for r in rows:
			var h := UI.hbox(4)
			var a := UI.label(r[1], 16)
			a.custom_minimum_size = Vector2(54, 0)
			a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(a)
			var c := UI.label(r[0], 14, UI.C_DIM)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(c)
			var b := UI.label(r[2], 16)
			b.custom_minimum_size = Vector2(54, 0)
			h.add_child(b)
			mid.add_child(h)
	inner.add_child(mid)
	inner.add_child(_team_col(res, 1, names[1]))
	body.add_child(UI.scroll(inner))
	outer.add_child(body)
	var foot := UI.hbox(10)
	var note := UI.label("Puanlar maç içi olaylara göre, mevkiye duyarlı hesaplanır (overall değildir).  * 15 dakikadan az oynadı: puan sınırlıdır.", 13, UI.C_DIM)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(note)
	foot.add_child(UI.button("Devam", on_close, 200))
	outer.add_child(foot)
	return root
