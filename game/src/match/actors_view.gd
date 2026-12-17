class_name ActorsView
extends Node2D
## Futbolcular, top, kaleler ve saha üstü işaretlerin çizimi.
##
## Futbolcular FigureAtlas'taki kodla üretilmiş piksel sprite'larıdır (9 yön + ayna, renk
## katmanları çalışma anında takım / oyuncu rengiyle çarpılır). Canlandırma doğrudan
## simülasyon durumuna bağlıdır: koşu fazı kat edilen mesafeden, vuruş karesi vuruş anından,
## top sürme dokunuşu simülasyondaki dokunuş anından gelir. Böylece görüntü ile top teması
## aynı olaydır.
##
## Ortak görsel dil: tek ışık yönü (sol-üst). Futbolcu, top ve kale gölgeleri sağ-alta düşer;
## sprite'lardaki gölge tonu da aynı ışığa göredir.

const PPM := PitchView.PPM
const YS := PitchView.YS
const ZS := PitchView.ZS
const St := SimPlayer.St
const SHADOW := Vector2(0.42, 0.22)       # 1 m yükseklik başına gölge kayması (dünya, sağ-alt)
const OUTLINE := Color(0.07, 0.08, 0.11)

var sim: MatchSim
var alpha := 1.0
var kits: Array = []          # [{shirt, shorts, socks, gk}]
var show_names := true
var show_receiver := true
var time := 0.0
var ball_roll := 0.0
var atlas: Texture2D
var _order: Array = []
var _font: Font
var _phase := {}              # gid -> koşu döngüsü fazı (0..1); yürüyüş/koşu/sprint arasında süreklidir
var _skin := {}
var _hair := {}
var _receiver: SimPlayer = null
var goals: Array = [GoalArt.new(-1.0), GoalArt.new(1.0)]


func _ready() -> void:
	_font = ThemeDB.fallback_font


func setup(s: MatchSim) -> void:
	sim = s
	atlas = load(FigureAtlas.ATLAS_PATH)
	kits.clear()
	for t in s.teams:
		var c: Dictionary = t.colors
		kits.append({
			"shirt": Color.html(c.get("shirt", "cc2222")), "shorts": Color.html(c.get("shorts", "ffffff")),
			"socks": Color.html(c.get("socks", "ffffff")), "gk": Color.html(c.get("gk", "f2c230")),
		})
	_fix_kit_clash()


static func _cdist(a: Color, b: Color) -> float:
	return sqrt((a.r - b.r) * (a.r - b.r) + (a.g - b.g) * (a.g - b.g) + (a.b - b.b) * (a.b - b.b))


## Forma çakışması: deplasman takımı benzer renkteyse yedek formaya geçer; kaleciler iki takımdan
## ve sahadan ayırt edilir.
func _fix_kit_clash() -> void:
	if kits.size() < 2:
		return
	var grass := Color(0.2, 0.5, 0.22)
	# çim rengine yakın forma sahada kaybolur: tonu koruyup açıklığını değiştir
	for ti0 in 2:
		var sh0: Color = kits[ti0]["shirt"]
		if _cdist(sh0, grass) < 0.3:
			var adj := Color.from_hsv(sh0.h, clampf(sh0.s * 0.75, 0.0, 1.0), 0.97) if sh0.get_luminance() > 0.28 else sh0.darkened(0.55)
			if _cdist(adj, grass) < 0.3:
				adj = Color(0.85, 0.95, 0.55)
			kits[ti0]["shirt"] = adj
			kits[ti0]["socks"] = adj
	if _cdist(kits[0]["shirt"], kits[1]["shirt"]) < 0.42:
		var alts := [Color(0.95, 0.95, 0.95), Color(0.12, 0.12, 0.16), Color(0.95, 0.85, 0.2), Color(0.85, 0.2, 0.2), Color(0.2, 0.35, 0.85)]
		var best: Color = alts[0]
		var bd := -1.0
		for c in alts:
			var dd := minf(_cdist(c, kits[0]["shirt"]), _cdist(c, grass))
			if dd > bd:
				bd = dd
				best = c
		kits[1]["shirt"] = best
		kits[1]["socks"] = best
		if _cdist(kits[1]["shorts"], best) < 0.25:
			kits[1]["shorts"] = best.darkened(0.6) if best.get_luminance() > 0.5 else Color(0.9, 0.9, 0.9)
	var gk_alts := [Color(0.95, 0.76, 0.19), Color(0.95, 0.45, 0.75), Color(0.35, 0.9, 0.9), Color(0.6, 0.6, 0.65), Color(0.95, 0.5, 0.15), Color(0.6, 0.3, 0.8)]
	var used: Array = [kits[0]["shirt"], kits[1]["shirt"], grass]
	for ti in 2:
		var bestg: Color = gk_alts[0]
		var bg := -1.0
		for c in gk_alts:
			var dmin := 9.0
			for u in used:
				dmin = minf(dmin, _cdist(c, u))
			if dmin > bg:
				bg = dmin
				bestg = c
		kits[ti]["gk"] = bestg
		used.append(bestg)


func _process(dt: float) -> void:
	time += dt
	for g in goals:
		(g as GoalArt).update(dt)
	if sim != null:
		for p in sim.players:
			if not p.on_pitch:
				continue
			var sp := p.vel.length()
			var cyc := 1.5 if sp < 2.6 else (2.5 if sp < 6.0 else 3.3)   # metre / adım döngüsü
			var ph: float = _phase.get(p.gid, float(p.gid) * 0.37)
			_phase[p.gid] = fmod(ph + sp * dt / cyc, 1.0)
	queue_redraw()


func _draw() -> void:
	if sim == null or atlas == null:
		return
	for g in goals:
		(g as GoalArt).draw_back(self)
	var b := sim.ball
	var bp := b.prev_pos.lerp(b.pos, alpha)
	# iniş işareti
	if bp.z > 2.2 and not b.held:
		b.ensure_pred()
		for i in b.pred.size():
			var q := b.pred[i]
			if q.z <= 0.05:
				var lp := PitchView.w2s(Vector2(q.x, q.y))
				_ellipse_ring(lp, 8.0, Color(1, 1, 1, 0.5), 1.5)
				_ellipse_ring(lp, 3.5, Color(1, 0.95, 0.4, 0.7), 1.5)
				break
	_order.clear()
	for p in sim.players:
		if p.on_pitch:
			_order.append(p)
	_order.sort_custom(func(x, y): return x.pos.y < y.pos.y)
	# gölgeler ve zemin işaretleri (herkesin altında)
	for p in _order:
		_draw_shadow(p)
	_draw_ball_shadow(bp)
	_update_receiver()
	for p in _order:
		_draw_ground_marks(p)
	# derinlik sırası: oyuncular, top ve kalelerin ön katmanı (yakın direk, tavan ve yakın yan ağ).
	# Kale içindeki top / kaleci ağın arkasında, kalenin yakın tarafındaki oyuncu direğin önünde kalır.
	var gkey := Pitch.GOAL_HW + 0.02
	var ball_drawn := false
	var goal_drawn := false
	for p in _order:
		var py: float = p.pos.y
		if not ball_drawn and bp.y < py and (goal_drawn or bp.y <= gkey):
			_draw_ball(bp)
			ball_drawn = true
		if not goal_drawn and gkey < py:
			for g in goals:
				(g as GoalArt).draw_front(self)
			goal_drawn = true
		if not ball_drawn and bp.y < py:
			_draw_ball(bp)
			ball_drawn = true
		_draw_player(p)
	if not ball_drawn and bp.y <= gkey:
		_draw_ball(bp)
		ball_drawn = true
	if not goal_drawn:
		for g in goals:
			(g as GoalArt).draw_front(self)
	if not ball_drawn:
		_draw_ball(bp)
	for p in _order:
		_draw_overhead(p)


func _ellipse_ring(c: Vector2, r: float, col: Color, w: float) -> void:
	draw_set_transform(c, 0.0, Vector2(1.0, YS))
	draw_arc(Vector2.ZERO, r, 0, TAU, 24, col, w / YS * 0.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	draw_set_transform(c, 0.0, Vector2(1.0, ry / rx))
	draw_circle(Vector2.ZERO, rx, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- kale

## Görsel ağ tepkisi (MatchSim "net" olayı). Simülasyonu etkilemez.
func net_hit(pos: Vector3, speed: float) -> void:
	(goals[0 if pos.x < 0.0 else 1] as GoalArt).hit(pos, speed)


# ---------------------------------------------------------------- top

func _draw_ball_shadow(bp: Vector3) -> void:
	var g := PitchView.w2s(Vector2(bp.x, bp.y))
	var sh := clampf(1.0 - bp.z * 0.07, 0.4, 1.0)
	_ellipse(g + Vector2(0.8, 0.6), 3.4 * sh, 1.7 * sh, Color(0, 0, 0, 0.34 * sh))


func _draw_ball(bp: Vector3) -> void:
	var g := PitchView.w2s(Vector2(bp.x, bp.y))
	var p := (g - Vector2(0, bp.z * PPM * ZS + 2.4)).round()
	var r := 2.4 + minf(bp.z * 0.09, 0.9)
	draw_circle(p, r + 1.0, OUTLINE)
	draw_circle(p, r, Color(0.98, 0.98, 0.95))
	draw_circle(p + Vector2(0.6, 0.6), r * 0.55, Color(0.8, 0.82, 0.86))
	draw_circle(p + Vector2(-0.4, -0.4), r * 0.5, Color(1, 1, 1))
	var sp := sim.ball.hspeed()
	ball_roll += sp * 0.03
	var a := ball_roll
	draw_rect(Rect2((p + Vector2(cos(a), sin(a) * 0.8) * r * 0.5 - Vector2(0.75, 0.75)), Vector2(1.5, 1.5)), Color(0.15, 0.15, 0.2))


# ---------------------------------------------------------------- futbolcu

func _skin_of(p: SimPlayer) -> Color:
	if not _skin.has(p.gid):
		var tones := [Color(0.98, 0.82, 0.68), Color(0.93, 0.72, 0.56), Color(0.8, 0.58, 0.42), Color(0.6, 0.41, 0.28), Color(0.43, 0.29, 0.2)]
		_skin[p.gid] = tones[(p.uid * 7 + 3) % tones.size()]
	return _skin[p.gid]


func _hair_of(p: SimPlayer) -> Color:
	if not _hair.has(p.gid):
		var cols := [Color(0.14, 0.11, 0.09), Color(0.35, 0.22, 0.12), Color(0.8, 0.64, 0.3), Color(0.55, 0.24, 0.12), Color(0.22, 0.22, 0.25), Color(0.86, 0.86, 0.82)]
		_hair[p.gid] = cols[(p.uid * 13 + 5) % cols.size()]
	return _hair[p.gid]


func _pos_of(p: SimPlayer) -> Vector2:
	return p.prev_pos.lerp(p.pos, alpha)


func _draw_shadow(p: SimPlayer) -> void:
	var o := PitchView.w2s(_pos_of(p))
	var st := p.state
	if st == St.SLIDE or st == St.DOWN:
		var d := p.slide_dir if st == St.SLIDE else p.facing
		var c := o + Vector2(d.x, d.y * YS) * -3.0 + Vector2(2, 1)
		_ellipse(c, 11.0, 5.0, Color(0, 0, 0, 0.26))
	elif st == St.DIVE:
		_ellipse(o + Vector2(2, 1), 10.0, 5.0, Color(0, 0, 0, 0.24 * clampf(1.0 - p.z * 0.4, 0.4, 1.0)))
	else:
		var k := clampf(1.0 - p.z * 0.35, 0.5, 1.0)
		_ellipse(o + Vector2(2.5 + p.z * SHADOW.x * PPM, 1.0 + p.z * SHADOW.y * PPM * YS), 6.5 * k, 2.8 * k, Color(0, 0, 0, 0.3 * k))


## Seçili oyuncu halkası ve pas alıcısı işareti (futbolcuların altında, zeminde).
func _draw_ground_marks(p: SimPlayer) -> void:
	var o := PitchView.w2s(_pos_of(p))
	if p == sim.user_player and sim.user_team >= 0:
		_ellipse_ring(o, 9.0, Color(0, 0, 0, 0.45), 3.2)
		_ellipse_ring(o, 9.0, Color(1.0, 0.9, 0.2, 0.95), 1.8)
	elif p == _receiver:
		var pulse := 0.65 + 0.35 * sin(time * 9.0)
		_ellipse_ring(o, 8.0, Color(0, 0, 0, 0.35), 3.0)
		_ellipse_ring(o, 8.0, Color(1, 1, 1, 0.85 * pulse), 1.6)
	elif sim.user_team >= 0 and sim.ball.intended == p and p.team == sim.user_team:
		_ellipse_ring(o, 8.0, Color(1, 1, 1, 0.45), 1.4)


## Kullanıcı topu ayağındayken joystick yönüne göre pasın gideceği oyuncu (pasla aynı seçim kuralı).
func _update_receiver() -> void:
	_receiver = null
	if not show_receiver or sim.user_team < 0 or sim.user_player == null:
		return
	var u := sim.user_player
	if sim.ball.owner != u or u.team != sim.user_team:
		return
	if sim.phase != MatchSim.Ph.PLAY and not (sim.phase == MatchSim.Ph.DEAD and sim.restart.get("ready", false)):
		return
	var dir := sim.user_move if sim.user_move.length() > 0.2 else u.facing
	_receiver = sim.kicks.pick_receiver(u, dir, "ground")


func _anim_for(p: SimPlayer) -> Array:
	## [canlandırma, kare, bakış yönü]
	var st := p.state
	var f := p.facing
	var sp := p.vel.length()
	match st:
		St.SLIDE:
			var tot := float(sim.tk.slide_time)
			return ["slide", 0 if p.state_t > tot * 0.5 else 1, p.slide_dir if p.slide_dir.length() > 0.1 else f]
		St.DOWN:
			return ["down", 0, p.slide_dir if p.slide_dir.length() > 0.1 and p.kick_anim == "slide" else f]
		St.DIVE:
			var left := Vector2(f.y, -f.x)
			var to_left := p.dive_dir.dot(left) > 0.0
			var fr := 0 if p.anim_t < 0.12 else 1
			return ["dive_l" if to_left else "dive_r", fr, f]
		St.HOLD:
			if sim.restart.get("type", "") == "throw_in":
				return ["throw", 0, f]
			if p.is_gk:
				return ["gk_hold", 0, f]
			return ["idle", 0, f]
		St.CELEBRATE:
			return ["celebrate", int(time * 4.0 + p.gid) % 2, f if sp < 0.8 else p.vel / sp]
		St.JUMP:
			var ka := p.kick_anim
			if p.anim_t < 0.25 and (ka == "header"):
				return ["jump", 1, f]
			return ["jump", 0, f]
	# vuruş canlandırması: vuruş anında başlar (temas karesi), devamı vuruştan sonra oynar
	var at := p.anim_t
	if st == St.KICK or at < 0.3:
		match p.kick_anim:
			"pass":
				if at < 0.21:
					return ["pass", int(at / 0.07), f]
			"lob", "shot", "clear":
				if at < 0.28:
					return ["kick", int(at / 0.07), f]
			"volley":
				if at < 0.26:
					return ["volley", int(at / 0.13), f]
			"bicycle":
				if at < 0.36:
					return ["bicycle", int(at / 0.18), f]
			"header":
				if at < 0.22:
					return ["jump", 1, f]
			"tackle":
				if at < 0.3:
					return ["tackle", int(at / 0.15), f]
			"skill":
				if at < 0.2:
					return ["touch", int(at / 0.1), f]
	if st == St.STUN:
		return ["touch", 0, f]
	var since_touch := sim.real_t - p.touch_at
	if since_touch < 0.14 and sim.ball.owner == p and sp > 0.6:
		return ["touch", 0 if since_touch < 0.07 else 1, f]
	if sp < 0.45:
		if p.is_gk and sim.ball.xy().distance_to(p.pos) < 32.0 and sim.ball.owner != p:
			return ["gk_ready", int(time * 2.0 + p.gid) % 2, f]
		return ["idle", int(time * 1.3 + p.gid * 0.3) % 2, f]
	var ph: float = _phase.get(p.gid, 0.0)
	var fr2 := int(ph * 8.0) % 8
	var mf := p.vel / sp
	if sp < 2.6:
		return ["walk", fr2, mf]
	if sp < 6.0 or not p.want_sprint:
		return ["run", fr2, mf]
	return ["sprint", fr2, mf]


func _draw_player(p: SimPlayer) -> void:
	var o := PitchView.w2s(_pos_of(p)).round()
	var kit: Dictionary = kits[p.team]
	var shirt: Color = kit["gk"] if p.is_gk else kit["shirt"]
	var shorts: Color = kit["shorts"]
	var socks: Color = kit["socks"]
	if p.is_gk:
		shorts = Color(0.14, 0.14, 0.16)
		socks = shirt.darkened(0.15)
	var a := _anim_for(p)
	var anim: String = a[0]
	var fr: int = a[1]
	var fdir: Vector2 = a[2]
	var di := FigureAtlas.dir_index(fdir)
	var ay := FigureAtlas.anchor_y(anim)
	var zoff := roundf(p.z * PPM * ZS)
	if p.state == St.DIVE:
		zoff = roundf((0.3 + p.z) * PPM * ZS)
	draw_set_transform(Vector2(o.x, o.y - zoff), 0.0, Vector2(-1.0 if di[1] else 1.0, 1.0))
	var dst := Rect2(-16, -ay, FigureAtlas.CELL, FigureAtlas.CELL)
	var mods := [Color.WHITE, _skin_of(p), _hair_of(p), shirt, shorts, socks]
	for layer in FigureAtlas.LAYERS:
		draw_texture_rect_region(atlas, dst, FigureAtlas.region(anim, fr, di[0], layer), mods[layer])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Baş üstü işaretler: seçili oyuncu oku ve kondisyonu, kart.
func _draw_overhead(p: SimPlayer) -> void:
	var o := PitchView.w2s(_pos_of(p)).round()
	var top := o + Vector2(0, -26.0 - roundf(p.z * PPM * ZS))
	if p == sim.user_player and sim.user_team >= 0:
		var t := top + Vector2(0, -2.0 + sin(time * 6.0) * 1.0)
		draw_colored_polygon(PackedVector2Array([t + Vector2(-4.5, -5), t + Vector2(4.5, -5), t + Vector2(0, 0.5)]), OUTLINE)
		draw_colored_polygon(PackedVector2Array([t + Vector2(-3, -4), t + Vector2(3, -4), t + Vector2(0, -0.6)]), Color(1.0, 0.9, 0.2))
		var bw := 16.0
		draw_rect(Rect2(o.x - bw * 0.5 - 1, o.y + 6, bw + 2, 4), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(o.x - bw * 0.5, o.y + 7, bw * p.stamina, 2), Color(0.35, 0.92, 0.35) if p.stamina > 0.35 else Color(0.95, 0.45, 0.2))
	if p.yellow > 0 and not p.red:
		draw_rect(Rect2(top.x + 6, top.y + 2, 3, 5), Color(1, 0.88, 0.1))
