class_name MatchScreen
extends Node
## Oynanan maç ekranı. Simülasyon sabit adımla ilerler; çizim kare hızından bağımsızdır
## (kareler arası enterpolasyon). Oyun hızı adım sayısını ölçekler, fizik adımı sabit kalır.

var cfg: Dictionary = {}
var sim: MatchSim
var world: Node2D
var pitch: PitchView
var actors: ActorsView
var hud: MatchHud
var controls: TouchControls
var overlay: Control
var acc := 0.0
# Kameranın kale çizgisinin ötesine gidebildiği yatay pay (m). 7 m iken telefonda kale ve kaleci
# sol alttaki joystick'in altında kalıyordu (0.6.0 telefon denemesi); 12 m kaleyi joystick şeridinin sağına alır.
const CAM_END_X := 12.0

var cam := Vector2.ZERO
var zoom := 1.0
var shake := 0.0
var paused := false
var speed := 1.0
var cam_mode := "classic"
var _look := Vector2.ZERO
var _ht_shown := false
var _ft_shown := false
var _shot_t := 0.0
var _shot_n := 0
var _elapsed := 0.0
var _panel: Control


static func create(c: Dictionary) -> MatchScreen:
	var m := MatchScreen.new()
	m.cfg = c
	return m


func _ready() -> void:
	var st: Dictionary = App.settings
	speed = float(st.get("game_speed", 1.0))
	cam_mode = st.get("camera", "classic")
	var o: Dictionary = cfg.get("opts", {}).duplicate()
	if not o.has("match_minutes"):
		o["match_minutes"] = float(st.get("match_minutes", 6.0))
	if not o.has("difficulty"):
		o["difficulty"] = int(st.get("difficulty", 2))
	o["switch_mode"] = st.get("switch_mode", "mixed")
	o["dribble_assist"] = int(st.get("dribble_assist", 2))
	o["pass_assist"] = int(st.get("pass_assist", 2))
	if not o.has("user_team"):
		o["user_team"] = 0
	sim = MatchSim.new()
	sim.setup(cfg["a"], cfg["b"], o)

	world = Node2D.new()
	add_child(world)
	pitch = PitchView.new()
	pitch.quality = int(st.get("gfx_quality", 1))
	pitch.kit_a = Color.html(cfg["a"].get("colors", {}).get("shirt", "cc2222"))
	pitch.kit_b = Color.html(cfg["b"].get("colors", {}).get("shirt", "2244cc"))
	pitch.weather = cfg.get("weather", "clear")
	pitch.stadium = int(cfg.get("stadium", 0))
	world.add_child(pitch)
	actors = ActorsView.new()
	actors.setup(sim)
	world.add_child(actors)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = MatchHud.new()
	hud.sim = sim
	hud.kits = actors.kits
	hud.world = world
	hud.actors = actors
	hud.show_fps = bool(st.get("show_fps", false))
	layer.add_child(hud)
	controls = TouchControls.new()
	layer.add_child(controls)
	hud.controls = controls
	controls.act.connect(_on_act)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.theme = UI.theme()
	layer.add_child(overlay)
	if sim.user_team < 0:
		controls.enabled = false
	cam = PitchView.w2s(Vector2.ZERO)
	if cfg.get("autopilot", false):
		var ap = load("res://src/debug/autopilot.gd").new()
		ap.screen = self
		add_child(ap)
	hud.show_banner(sim.teams[0].name + " - " + sim.teams[1].name, "Başlama vuruşu", 2.2)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not paused and sim != null and sim.phase != MatchSim.Ph.FULL_TIME and not cfg.get("autopilot", false):
			_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not paused:
			_pause()


func _on_act(n: String, d: Dictionary) -> void:
	if paused and n != "pause":
		return
	match n:
		"pause":
			_pause()
		"pass":
			sim.user_pass(d["kind"], d["power"])
		"shot":
			sim.user_shot(d["power"], d["mod"])
		"air":
			sim.user_air(d["power"])
		"tackle":
			sim.user_tackle()
		"slide":
			sim.user_slide()
		"switch":
			sim.user_switch()
		"skill":
			sim.user_skill()


func _process(delta: float) -> void:
	_elapsed += delta
	_debug_shots(delta)
	if App.debug.get("panel", "") == "tactics" and _elapsed > 5.0 and not paused:
		App.debug.erase("panel")
		_pause()
		_sub_out = sim.teams[sim.user_team].players[9].uid
		_show_tactics()
	if paused:
		return
	_debug_scene()
	if sim.user_team >= 0:
		sim.user_move = controls.move
		sim.user_sprint = controls.sprint
		sim.teams[sim.user_team].user_press = controls.press_hold
		controls.context = sim.user_context()
		if controls.context == "wait":
			controls.context = "attack"
		controls.air_hint = {"chip": "AŞIRT", "cross": "ORTA", "lob": "UZUN"}.get(sim.air_action(sim.user_player), "ORTA")
	acc += minf(delta, 0.1) * speed
	var steps := 0
	while acc >= MatchSim.DT and steps < 8:
		sim.step()
		if sim.user_team >= 0:
			sim.user_aftertouch(controls.move, MatchSim.DT)
		_consume_events()
		acc -= MatchSim.DT
		steps += 1
	if steps >= 8:
		acc = 0.0
	actors.alpha = clampf(acc / MatchSim.DT, 0.0, 1.0)
	_update_camera(delta)
	if sim.phase == MatchSim.Ph.HALF_TIME and not _ht_shown:
		_ht_shown = true
		_show_halftime()
	elif sim.phase == MatchSim.Ph.FULL_TIME and not _ft_shown:
		_ft_shown = true
		_show_fulltime()


func _consume_events() -> void:
	for e in sim.events:
		match e["t"]:
			"goal":
				var who := ""
				if e["p"] != null:
					who = e["p"].name + (" (k.k.)" if e["own"] else "")
				hud.show_banner("GOOOL!", who, 2.8)
				shake = 1.0
				Sfx.play("goal")
				Sfx.crowd_boost(1.0)
			"whistle":
				var names := {"throw_in": "Taç", "corner": "Korner", "goal_kick": "Aut", "free_kick": "Serbest vuruş", "penalty": "PENALTI!", "half": "Düdük"}
				var ty: String = e["type"]
				if names.has(ty) and ty != "half":
					hud.show_banner(names[ty], "", 1.1)
				Sfx.play("whistle")
			"offside":
				hud.show_banner("Ofsayt", e["p"].name, 1.4)
			"advantage":
				hud.show_banner("Avantaj", "", 0.9)
			"card":
				hud.show_banner("Sarı kart" if e["card"] == "yellow" else "KIRMIZI KART", e["p"].name, 1.8)
			"kick":
				Sfx.play_kick(float(e["v"]))
			"bounce":
				if float(e["v"]) > 2.0:
					Sfx.play("bounce", clampf(float(e["v"]) / 10.0, 0.2, 1.0))
			"net":
				actors.net_hit(e["pos"], float(e["v"]))
				Sfx.play("bounce", 0.25)
			"post":
				Sfx.play("post")
				shake = 0.6
				Sfx.crowd_boost(0.6)
			"save":
				Sfx.play("save")
				Sfx.crowd_boost(0.5)
			"shot":
				Sfx.crowd_boost(0.35)
			"tackle", "slide":
				Sfx.play("tackle", 0.7)
			"trap":
				Sfx.play("trap", 0.35)
			"fulltime":
				Sfx.play("whistle_long")
	sim.events.clear()


func _update_camera(dt: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var b := sim.ball
	var bp := b.prev_pos.lerp(b.pos, actors.alpha)
	var tgt := Vector2(bp.x, bp.y)
	var zt := 1.0
	var k := 5.0
	# ileri bakış: topa sahip takımın hücum yönü + kullanıcının top sürdüğü yön + topun hızı.
	# Ayrı ve yavaş yumuşatılır; top el değiştirince kamera sıçramaz. Pas seçenekleri ekranda kalır.
	var look := Vector2.ZERO
	var pt := b.last_team
	if b.owner != null:
		pt = b.owner.team
	var dyn := cam_mode == "dynamic"
	if pt >= 0 and sim.phase == MatchSim.Ph.PLAY:
		look.x = sim.teams[pt].dir * (9.0 if dyn else 6.0)
	if sim.user_team >= 0 and b.owner != null and b.owner == sim.user_player:
		look += sim.user_move * (6.0 if dyn else 4.0)
	look += Vector2(b.vel.x, b.vel.y) * (0.3 if dyn else 0.18)
	look = look.limit_length(12.0 if dyn else 9.0)
	_look = _look.lerp(look, 1.0 - exp(-dt * 1.6))
	tgt += _look
	if dyn:
		var az := float(App.settings.get("camera_auto_zoom", 0.5))
		var sp := b.hspeed()
		zt = 1.06 - az * (clampf(sp / 30.0, 0.0, 1.0) * 0.16 + clampf(bp.z / 8.0, 0.0, 1.0) * 0.1)
		zt = clampf(zt, 0.84, 1.08)
		k = 3.6
	zt *= float(App.settings.get("camera_zoom", 1.0))
	if App.debug.has("cam"):
		# hata ayıklama: kamerayı sabit bir dünya noktasına kilitle (--rss-cam=x,y)
		var cs := str(App.debug["cam"]).split(",")
		tgt = Vector2(float(cs[0]), float(cs[1]))
		k = 100.0
	var ts := PitchView.w2s(tgt)
	cam = cam.lerp(ts, 1.0 - exp(-dt * k))
	zoom = lerpf(zoom, zt, 1.0 - exp(-dt * 2.5))
	var hx := vp.x * 0.5 / zoom
	var hy := vp.y * 0.5 / zoom
	var minx := (-Pitch.HL - CAM_END_X) * PitchView.PPM + hx
	var maxx := (Pitch.HL + CAM_END_X) * PitchView.PPM - hx
	var miny := (-Pitch.HW - 16.0) * PitchView.PPM * PitchView.YS + hy
	var maxy := (Pitch.HW + 6.5) * PitchView.PPM * PitchView.YS - hy
	cam.x = clampf(cam.x, minx, maxx) if minx < maxx else 0.0
	cam.y = clampf(cam.y, miny, maxy) if miny < maxy else (miny + maxy) * 0.5
	var sh := Vector2.ZERO
	if shake > 0.01:
		shake = maxf(0.0, shake - dt * 2.2)
		var amt := shake * 7.0 * float(App.settings.get("camera_shake", 0.5)) * 2.0
		sh = Vector2(randf_range(-amt, amt), randf_range(-amt, amt))
	world.scale = Vector2(zoom, zoom)
	world.position = (vp * 0.5 - cam * zoom + sh).round()


# ---------------------------------------------------------------- paneller

func _clear_panel() -> void:
	if _panel != null:
		_panel.queue_free()
		_panel = null
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _make_panel(title: String) -> VBoxContainer:
	_clear_panel()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	_panel = dim
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var pc := UI.panel()
	center.add_child(pc)
	var v := UI.vbox(10)
	pc.add_child(v)
	var tl := UI.label(title, 28, UI.C_ACCENT)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	return v


func _pause() -> void:
	if sim.phase == MatchSim.Ph.FULL_TIME:
		return
	paused = true
	controls.reset()
	controls.enabled = false
	var v := _make_panel("Duraklatıldı")
	v.add_child(UI.label("%s %d - %d %s   •   %d. dakika" % [sim.teams[0].name, sim.teams[0].score, sim.teams[1].score, sim.teams[1].name, sim.minute()], 18))
	# Telefonda mantıksal yükseklik 540: "Maçtan çık" en altta ekran dışına düşüyordu (0.6.0, telefonda görüldü).
	var top := UI.hbox(12)
	top.add_child(UI.button("Devam et", _resume, 300))
	top.add_child(UI.button("Maçtan çık", _quit_match, 200))
	v.add_child(top)
	var cams := UI.hbox()
	cams.add_child(UI.label("Kamera", 18))
	cams.add_child(UI.cycler(["classic", "dynamic"], ["Klasik", "Dinamik"], cam_mode, func(val: Variant) -> void:
		cam_mode = val
		App.settings["camera"] = val
		App.save_settings(), 120))
	cams.add_child(UI.label("   Yakınlık", 18))
	cams.add_child(UI.cycler([0.85, 1.0, 1.2], ["Geniş", "Normal", "Yakın"], float(App.settings.get("camera_zoom", 1.0)), func(val: Variant) -> void:
		App.settings["camera_zoom"] = val
		App.save_settings(), 120))
	v.add_child(cams)
	var cs := UI.hbox()
	cs.add_child(UI.label("Kontrol", 18))
	cs.add_child(UI.cycler(["simple", "three", "classic"], ["İki düğme", "Üç düğme", "Klasik (4 düğme)"], controls.scheme, func(val: Variant) -> void:
		controls.scheme = val
		App.settings["control_scheme"] = val
		App.save_settings()))
	v.add_child(cs)
	if sim.user_team >= 0:
		v.add_child(UI.button("Taktik ve oyuncu değişikliği", _show_tactics, 320))
	v.add_child(UI.label(_controls_help(), 14, UI.C_DIM))


# ---------------------------------------------------------------- taktik / değişiklik

var _sub_out := -1


func _tac_row(g: GridContainer, title: String, key: String, t: SimTeam) -> void:
	g.add_child(UI.label(title, 17))
	var vals := [0.1, 0.3, 0.5, 0.7, 0.9]
	var labs := ["Çok düşük", "Düşük", "Orta", "Yüksek", "Çok yüksek"]
	var cur: float = t.get(key)
	var ci := 0
	for i in vals.size():
		if absf(float(vals[i]) - cur) < absf(float(vals[ci]) - cur):
			ci = i
	g.add_child(UI.cycler(vals, labs, vals[ci], func(val: Variant) -> void:
		t.set(key, val)
		t.base_tactics[key] = val, 150))


func _show_tactics() -> void:
	var t := sim.teams[sim.user_team]
	_clear_panel()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var root := UI.root()
	overlay.add_child(root)
	_panel = root
	var outer := UI.vbox(8)
	var m := UI.margin(outer, 14)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(m)
	var head := UI.hbox(12)
	head.add_child(UI.button("◀ Maça dön", _resume, 170))
	head.add_child(UI.label("Taktik ve oyuncu değişikliği", 26, UI.C_ACCENT))
	outer.add_child(head)
	var body := UI.hbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)
	# sol: taktik
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 6)
	g.add_child(UI.label("Diziliş", 17))
	g.add_child(UI.cycler(Formations.names(), Formations.names(), t.formation, func(val: Variant) -> void:
		sim.set_formation(sim.user_team, val), 150))
	_tac_row(g, "Pres yüksekliği", "press", t)
	_tac_row(g, "Savunma çizgisi", "line", t)
	_tac_row(g, "Genişlik", "width", t)
	_tac_row(g, "Direkt oyun", "directness", t)
	_tac_row(g, "Tempo", "tempo", t)
	_tac_row(g, "Risk", "risk", t)
	var left := UI.vbox(6)
	left.add_child(g)
	var note := UI.label("Yüksek pres top kazandırır ama kondisyon tüketir ve arkada alan bırakır. Yüksek çizgi rakibi kalenden uzak tutar, arkaya atılan toplara açıktır.", 13, UI.C_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(380, 0)
	left.add_child(note)
	body.add_child(left)
	# sağ: değişiklik
	var right := UI.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var queued := 0
	for q in sim.pending_subs:
		if int(q["team"]) == sim.user_team:
			queued += 1
	right.add_child(UI.label("Değişiklik hakkı: %d   (sıradaki: %d — ilk duran topta yapılır)" % [t.subs_left - queued, queued], 16))
	right.add_child(UI.label("Önce çıkacak oyuncuya, sonra girecek yedeğe dokun.", 13, UI.C_DIM))
	var lists := UI.hbox(10)
	var lv := UI.vbox(3)
	for i in t.players.size():
		var p := t.players[i]
		if not p.on_pitch:
			continue
		var txt := "%s  %s  %%%d" % [p.role, p.name, int(p.stamina * 100.0)]
		var b := UI.button(txt, func() -> void:
			_sub_out = p.uid
			_show_tactics(), 250, 15)
		b.custom_minimum_size = Vector2(250, 34)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if p.uid == _sub_out:
			b.add_theme_color_override("font_color", UI.C_ACCENT)
		lv.add_child(b)
	lists.add_child(lv)
	var rv := UI.vbox(3)
	for bd in t.bench:
		var uid := int(bd.get("uid", -1))
		var txt2 := "%s  %s" % [bd.get("role", "?"), bd.get("name", "?")]
		var b2 := UI.button(txt2, func() -> void:
			if _sub_out >= 0:
				sim.queue_sub(sim.user_team, _sub_out, uid)
				_sub_out = -1
				_show_tactics(), 230, 15)
		b2.custom_minimum_size = Vector2(230, 34)
		b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for q in sim.pending_subs:
			if int(q["in_uid"]) == uid:
				b2.disabled = true
		rv.add_child(b2)
	lists.add_child(rv)
	right.add_child(UI.scroll(lists))
	body.add_child(right)


func _controls_help() -> String:
	if controls.scheme == "classic":
		return "HÜCUM  PAS: dokun = yerden, basılı tut = havadan  •  ŞUT: basılı tut = güç, yukarı kaydır = aşırtma, aşağı = alçak\n" + \
			"ARA: dokun = ara pası, basılı tut = orta  •  KOŞ: basılı tut = sprint, kısa dokun = çalım  •  Vuruş sonrası joystick = falso\n" + \
			"SAVUNMA  DEĞİŞ: oyuncu değiştir (joystick yönüne; basılı tut = takım presi)  •  BAS: ayakta müdahale  •  KAY: kayarak müdahale"
	var extra := "\nÜÇÜNCÜ DÜĞME  ARA: dokun = ara pası, basılı tut = orta/uzun  •  savunmada KAY" if controls.scheme == "three" else ""
	return "Joystick: hareket; sonuna kadar it = SPRINT  •  Vuruştan hemen sonra joystick = falso\n" + \
		"PAS  dokun = pas, basılı tut = güçlü pas, YUKARI kaydır = ara pası\n" + \
		"ŞUT  dokun / basılı tut-bırak = şut (güç), YUKARI kaydır = orta / aşırtma / uzun top (düğmede yazar)\n" + \
		"SAVUNMA  PAS → DEĞİŞ (basılı tut = baskı)  •  ŞUT → BAS: dokun = müdahale, YUKARI kaydır = kayarak\n" + \
		"Düğmede AŞAĞI kaydır = iptal; yana kayan parmak eylemi değiştirmez" + extra


func _resume() -> void:
	paused = false
	controls.enabled = sim.user_team >= 0
	_clear_panel()


func _quit_match() -> void:
	_clear_panel()
	var cb: Callable = cfg.get("on_abort", Callable())
	sim.dispose()
	if cb.is_valid():
		cb.call()
	else:
		App.goto_menu()


func _show_halftime() -> void:
	controls.reset()
	var title := "Devre arası"
	if sim.extra_time and sim.half == 2:
		title = "Uzatmalar"
	var v := _make_panel(title)
	v.add_child(UI.label("%s %d - %d %s" % [sim.teams[0].name, sim.teams[0].score, sim.teams[1].score, sim.teams[1].name], 24))
	v.add_child(_stats_grid())
	v.add_child(UI.button("Devam", func() -> void:
		_clear_panel()
		_ht_shown = false
		sim.start_second_half(), 320))
	if cfg.get("autopilot", false):
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			if _panel != null:
				_clear_panel()
				_ht_shown = false
				sim.start_second_half())


func _stats_grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 26)
	var s0: Dictionary = sim.teams[0].stats
	var s1: Dictionary = sim.teams[1].stats
	var tot: float = maxf(1.0, s0.poss + s1.poss)
	var rows := [
		["Topla oynama", "%%%d" % int(100.0 * s0.poss / tot), "%%%d" % int(100.0 * s1.poss / tot)],
		["Şut (isabetli)", "%d (%d)" % [s0.shots, s0.on_target], "%d (%d)" % [s1.shots, s1.on_target]],
		["Pas (başarılı)", "%d (%d)" % [s0.passes, s0.pass_ok], "%d (%d)" % [s1.passes, s1.pass_ok]],
		["Korner", str(s0.corners), str(s1.corners)],
		["Faul", str(s0.fouls), str(s1.fouls)],
		["Ofsayt", str(s0.offsides), str(s1.offsides)],
	]
	for r in rows:
		var a := UI.label(r[1], 18)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		a.custom_minimum_size = Vector2(110, 0)
		g.add_child(a)
		var m := UI.label(r[0], 16, UI.C_DIM)
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m.custom_minimum_size = Vector2(150, 0)
		g.add_child(m)
		var b := UI.label(r[2], 18)
		b.custom_minimum_size = Vector2(110, 0)
		g.add_child(b)
	return g


func _show_fulltime() -> void:
	controls.reset()
	controls.enabled = false
	var res := MatchResult.from_sim(sim)
	var names := [sim.teams[0].name, sim.teams[1].name]
	_clear_panel()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var rv := ResultView.build(res, names, func() -> void:
		var cb: Callable = cfg.get("on_finish", Callable())
		sim.dispose()
		if cb.is_valid():
			cb.call(res)
		else:
			App.goto_menu())
	overlay.add_child(rv)
	_panel = rv
	if cfg.get("autopilot", false):
		print("RSS_MATCH_DONE %d-%d" % [res["score"][0], res["score"][1]])


var _scene_done := false


## Görsel deneme sahnesi (--rss-scene=attack): topu kullanıcı takımının forvetine, rakip yarıda verir.
func _debug_scene() -> void:
	var sc: String = App.debug.get("scene", "")
	if _scene_done or (sc != "attack" and sc != "goal") or _elapsed < 3.0 or sim.user_team < 0:
		return
	if sc == "goal" and sim.phase == MatchSim.Ph.DEAD and _elapsed > 3.0:
		sim.phase = MatchSim.Ph.PLAY   # yalnızca hata ayıklama: başlama vuruşunu atla
		sim.restart = {}
	if sim.phase != MatchSim.Ph.PLAY:
		return
	_scene_done = true
	var t := sim.teams[sim.user_team]
	if sc == "goal":
		# görsel deneme: kaleye 14 m'den şut (ağ tepkisi / çizim sırası). --rss-goal_aim=y (köşe)
		var sh := t.players[9]
		sh.pos = Vector2(t.dir * (Pitch.HL - 14.0), 2.0)
		sh.prev_pos = sh.pos
		sh.vel = Vector2.ZERO
		sh.facing = Vector2(t.dir, 0)
		var gk := sim.teams[1 - sim.user_team].keeper()
		if gk != null:
			gk.pos = Vector2(t.dir * (Pitch.HL - 0.5), -2.6)
			gk.prev_pos = gk.pos
		sim.ball.pos = Vector3(sh.pos.x + t.dir * 0.6, sh.pos.y, 0.0)
		sim.ball.prev_pos = sim.ball.pos
		sim.ball.vel = Vector3.ZERO
		sim._set_owner(sh)
		sim.user_player = sh
		sim.user_move = Vector2(t.dir, float(App.debug.get("goal_aim", 0.18))).normalized()
		sim.user_shot(0.95, "")
		return
	var p := t.players[9]
	p.pos = Vector2(t.dir * 12.0, -14.0)
	p.prev_pos = p.pos
	p.vel = Vector2.ZERO
	sim.ball.pos = Vector3(p.pos.x + t.dir * 0.6, p.pos.y, 0.0)
	sim.ball.prev_pos = sim.ball.pos
	sim.ball.vel = Vector3.ZERO
	sim._set_owner(p)
	sim.user_player = p


func _debug_shots(dt: float) -> void:
	var dir: String = App.debug.get("shots", "")
	if dir == "":
		return
	_shot_t -= dt
	if _shot_t <= 0.0:
		_shot_t = float(App.debug.get("shot_every", 2.0))
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/m_%03d.png" % [dir, _shot_n])
		_shot_n += 1
