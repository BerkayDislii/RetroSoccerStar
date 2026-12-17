class_name MatchHud
extends Control
## Skor tabelası, süre, mesaj bandı, güç çubuğu ve mini radar.

var sim: MatchSim
var controls: TouchControls
var kits: Array = []
var world: Node2D             # ekran dışı göstergeler için dünya dönüşümü
var actors: ActorsView
var banner := ""
var banner_sub := ""
var banner_t := 0.0
var show_radar := true
var show_fps := false
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func show_banner(text: String, sub: String = "", t: float = 2.0) -> void:
	banner = text
	banner_sub = sub
	banner_t = t


func _process(dt: float) -> void:
	banner_t -= dt
	queue_redraw()


func _text(pos: Vector2, txt: String, fs: int, col: Color, center: bool = false, outline: bool = true) -> void:
	var p := pos
	if center:
		p.x -= _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	if outline:
		draw_string_outline(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, fs / 6), Color(0, 0, 0, 0.85))
	draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw() -> void:
	if sim == null:
		return
	var t0 := sim.teams[0]
	var t1 := sim.teams[1]
	# skor tabelası
	var x := 14.0
	var y := 10.0
	draw_rect(Rect2(x, y, 250, 34), Color(0.05, 0.06, 0.09, 0.82))
	draw_rect(Rect2(x, y, 250, 34), Color(1, 1, 1, 0.25), false, 1.5)
	draw_rect(Rect2(x + 6, y + 7, 8, 20), kits[0]["shirt"])
	_text(Vector2(x + 20, y + 24), t0.short_name, 19, Color.WHITE, false, false)
	_text(Vector2(x + 96, y + 25), "%d - %d" % [t0.score, t1.score], 21, UI.C_ACCENT, true, false)
	_text(Vector2(x + 128, y + 24), t1.short_name, 19, Color.WHITE, false, false)
	draw_rect(Rect2(x + 174, y + 7, 8, 20), kits[1]["shirt"])
	var gs := int(sim.clock)
	_text(Vector2(x + 190, y + 24), "%02d:%02d" % [gs / 60, gs % 60], 18, Color(0.85, 0.95, 0.85), false, false)
	if show_fps:
		_text(Vector2(x + 4, y + 76), "FPS %d" % Engine.get_frames_per_second(), 14, Color(0.7, 1, 0.7))
	# kontrol edilen oyuncu
	var up := sim.user_player
	if up != null:
		_text(Vector2(x + 4, y + 56), "%d %s" % [up.number, up.name], 16, Color(1, 0.95, 0.6))
	# mesaj bandı
	if banner_t > 0.0 and banner != "":
		var a := clampf(banner_t * 3.0, 0.0, 1.0)
		var c := Vector2(size.x * 0.5, size.y * 0.3)
		_text(c, banner, 46, Color(1.0, 0.9, 0.25, a), true)
		if banner_sub != "":
			_text(c + Vector2(0, 34), banner_sub, 22, Color(1, 1, 1, a), true)
	# güç çubuğu
	if controls != null and controls.charging != "":
		var bw := 180.0
		var bx := size.x * 0.5 - bw * 0.5
		var by := size.y - 120.0
		draw_rect(Rect2(bx - 2, by - 2, bw + 4, 16), Color(0, 0, 0, 0.6))
		var col := Color(0.3, 0.9, 0.35).lerp(Color(0.95, 0.25, 0.2), controls.charge)
		draw_rect(Rect2(bx, by, bw * controls.charge, 12), col)
	_offscreen_marks()
	# radar (üst ortada, küçük ve saydam: oyun alanını kapatmaz)
	if show_radar:
		var rw := 124.0
		var rh := rw * Pitch.HW / Pitch.HL
		var ro := Vector2(size.x * 0.5 - rw * 0.5, 8.0)
		draw_rect(Rect2(ro, Vector2(rw, rh)), Color(0.04, 0.16, 0.08, 0.45))
		draw_rect(Rect2(ro, Vector2(rw, rh)), Color(1, 1, 1, 0.3), false, 1.0)
		draw_line(ro + Vector2(rw * 0.5, 0), ro + Vector2(rw * 0.5, rh), Color(1, 1, 1, 0.25), 1.0)
		for p in sim.players:
			if not p.on_pitch:
				continue
			var rp := ro + Vector2((p.pos.x + Pitch.HL) / (2 * Pitch.HL) * rw, (p.pos.y + Pitch.HW) / (2 * Pitch.HW) * rh)
			var c2: Color = kits[p.team]["shirt"]
			if p == up:
				draw_rect(Rect2(rp - Vector2(2.5, 2.5), Vector2(5, 5)), Color(1, 0.95, 0.2))
			else:
				draw_rect(Rect2(rp - Vector2(1.5, 1.5), Vector2(3, 3)), c2)
		var b := sim.ball.pos
		var rb := ro + Vector2((b.x + Pitch.HL) / (2 * Pitch.HL) * rw, (b.y + Pitch.HW) / (2 * Pitch.HW) * rh)
		draw_rect(Rect2(rb - Vector2(1.5, 1.5), Vector2(3, 3)), Color.WHITE)


## Hücumda ekran dışında kalan takım arkadaşları: ekran kenarında, oyuncuya dönük ok.
## Pas alıcısı (joystick yönündeki) beyaz ve büyük gösterilir.
func _offscreen_marks() -> void:
	if world == null or sim.user_team < 0 or sim.ball.owner == null or sim.ball.owner.team != sim.user_team:
		return
	var rect := Rect2(Vector2.ZERO, size).grow(-4.0)
	var inner := Rect2(Vector2.ZERO, size).grow(-22.0)
	var center := size * 0.5
	var col: Color = kits[sim.user_team]["shirt"]
	var rec: SimPlayer = actors._receiver if actors != null else null
	for q in sim.teams[sim.user_team].players:
		if not q.on_pitch or q.is_gk or q == sim.ball.owner:
			continue
		if q.pos.distance_to(sim.ball.xy()) > 48.0:
			continue
		var sp := world.position + PitchView.w2s(q.pos) * world.scale - Vector2(0, 10)
		if rect.has_point(sp):
			continue
		var d := (sp - center)
		# merkezden oyuncuya giden ışının iç dikdörtgenle kesişimi
		var tx := (inner.size.x * 0.5) / maxf(absf(d.x), 0.001)
		var ty := (inner.size.y * 0.5) / maxf(absf(d.y), 0.001)
		var e := center + d * minf(tx, ty)
		var dir := d.normalized()
		var perp := Vector2(-dir.y, dir.x)
		var big := q == rec
		var L := 13.0 if big else 9.0
		var W := 8.0 if big else 6.0
		var tip := e + dir * L * 0.5
		var pts := PackedVector2Array([tip, e - dir * L * 0.5 + perp * W, e - dir * L * 0.5 - perp * W])
		draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
		var pts2 := PackedVector2Array([tip - dir * 2.0, e - dir * (L * 0.5 - 1.5) + perp * (W - 2.0), e - dir * (L * 0.5 - 1.5) - perp * (W - 2.0)])
		draw_colored_polygon(pts2, Color(1, 1, 1, 0.95) if big else Color(col.r, col.g, col.b, 0.9))
		_text(e - dir * 16.0 + Vector2(-5, 5), str(q.number), 12, Color(1, 1, 1, 0.9))
