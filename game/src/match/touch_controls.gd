class_name TouchControls
extends Control
## Dokunmatik kontroller: yüzen sanal joystick + eylem düğmeleri. Çoklu dokunma desteklenir;
## her parmak (touch index) basıldığı anda bir kontrole atanır ve kalkana dek onda kalır.
## Joystick ile düğmeler aynı anda çalışır.
##
## Düzenler (Ayarlar → Kontrol düzeni):
##   "simple"  İki düğme (varsayılan): PAS + ŞUT. Sprint = joystick'i sonuna kadar itmek.
##   "three"   Üç düğme: PAS + ŞUT + ARA/KAY (ara pası ve kayarak müdahale ayrı düğmede).
##   "classic" Klasik dört düğme (önceki sürümlerle aynı; KOŞ düğmesi ve çalım burada).
##
## Hareketler (iki ve üç düğmede ortak; düğmenin üstünde parmakla):
##   dokun / basılı tut-bırak : temel eylem (bırakınca çıkar; basılı tutma süresi = güç)
##   yukarı kaydır            : ikinci eylem, eşik aşıldığı anda çıkar (bırakmayı beklemez)
##   aşağı kaydır             : İPTAL (hiçbir şey çıkmaz)
##   yana kayan parmak        : yok sayılır (temel eylem bozulmaz)
##
##           HÜCUM / DURAN TOP                    SAVUNMA
##   PAS     dokun: pas, tut: güçlü pas           bas: oyuncu değiştir (joystick yönündeki)
##           ↑: ara pası                          basılı tut: baskı
##   ŞUT     dokun / tut-bırak: şut (güç)         dokun: ayakta müdahale
##           ↑: orta / aşırtma / uzun top         ↑: kayarak müdahale
##              (konuma göre; düğmenin üstünde yazar)
##   Vuruştan hemen sonra joystick: falso (aftertouch)

signal act(name: String, data: Dictionary)

const TAP_T := 0.22
const SWIPE := 34.0          # kaydırma eşiği (piksel, ölçekle çarpılır)
const SPRINT_ON := 0.93
const SPRINT_OFF := 0.85

var move := Vector2.ZERO
var sprint := false
var press_hold := false
var context := "attack"
var air_hint := "ORTA"       # ŞUT ↑ ne yapar (maç ekranı her karede günceller)
var charging := ""
var charge := 0.0
var enabled := true

var scale_f := 1.0
var opacity := 0.55
var offset := Vector2.ZERO
var auto_sprint := true
var scheme := "simple"

var _joy_idx := -1
var _joy_base := Vector2.ZERO
var _joy_pos := Vector2.ZERO
var _btn := {}
var _font: Font
var _key_move := Vector2.ZERO
var _sprint_btn := false
var _sprint_on := false
var _flash := ""
var _flash_t := 0.0
var _flash_at := Vector2.ZERO
var _help_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	init_state()
	# ayarlar sahne ağacındaki App düğümünden okunur (başsız testlerde autoload yüklenmez)
	var app := get_node_or_null("/root/App")
	var st: Dictionary = app.get("settings") if app != null else {}
	scale_f = float(st.get("btn_scale", 1.0))
	opacity = float(st.get("btn_opacity", 0.55))
	offset = Vector2(float(st.get("btn_offset_x", 0.0)), float(st.get("btn_offset_y", 0.0)))
	scheme = str(st.get("control_scheme", "simple"))
	if not ["simple", "three", "classic"].has(scheme):
		scheme = "simple"
	if not bool(st.get("controls_help_seen", false)):
		_help_t = 9.0


## Düğme durumları (ayarlara dokunmaz; başsız testler de bunu çağırır).
func init_state() -> void:
	_font = ThemeDB.fallback_font
	for n in ["A", "B", "C", "S", "P"]:
		_btn[n] = {"idx": -1, "t": 0.0, "start": Vector2.ZERO, "pos": Vector2.ZERO, "fired": false, "gest": ""}


func buttons() -> Array:
	match scheme:
		"simple":
			return ["A", "B"]
		"three":
			return ["A", "B", "C"]
	return ["A", "B", "C", "S"]


func _layout(n: String) -> Array:
	var s := size
	var k := scale_f
	var o := offset
	if n == "P":
		return [Vector2(s.x - 34, 30), 24.0]
	if scheme == "simple":
		match n:
			"B":
				return [Vector2(s.x - 96 * k, s.y - 104 * k) + o, 64.0 * k]
			"A":
				return [Vector2(s.x - 246 * k, s.y - 74 * k) + o, 58.0 * k]
		return [Vector2(-999, -999), 0.0]
	if scheme == "three":
		match n:
			"B":
				return [Vector2(s.x - 96 * k, s.y - 104 * k) + o, 62.0 * k]
			"A":
				return [Vector2(s.x - 240 * k, s.y - 72 * k) + o, 56.0 * k]
			"C":
				return [Vector2(s.x - 128 * k, s.y - 250 * k) + o, 44.0 * k]
		return [Vector2(-999, -999), 0.0]
	match n:
		"B":
			return [Vector2(s.x - 86 * k, s.y - 92 * k) + o, 50.0 * k]
		"A":
			return [Vector2(s.x - 208 * k, s.y - 70 * k) + o, 46.0 * k]
		"C":
			return [Vector2(s.x - 168 * k, s.y - 178 * k) + o, 42.0 * k]
		"S":
			return [Vector2(s.x - 62 * k, s.y - 208 * k) + o, 40.0 * k]
	return [Vector2(-999, -999), 0.0]


func _hit(pos: Vector2) -> String:
	var best := ""
	var bd := 1e9
	var names: Array = buttons()
	names.append("P")
	for n in names:
		var l := _layout(n)
		var d := pos.distance_to(l[0])
		if d <= float(l[1]) * 1.22 and d < bd:
			bd = d
			best = n
	return best


func _attack() -> bool:
	return context == "attack" or context == "restart"


func _gestures() -> bool:
	return scheme != "classic"


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _help_t > 0.0 and _help_t < 7.0:
				_dismiss_help()   # en az 3 sn okunur; sonra ilk dokunuş kapatır
			var n := _hit(event.position)
			if n != "":
				if _btn[n]["idx"] == -1:
					_press(n, event.index, event.position)
			elif event.position.x < size.x * 0.55 and _joy_idx == -1:
				_joy_idx = event.index
				_joy_base = event.position
				_joy_pos = event.position
		else:
			if event.index == _joy_idx:
				_joy_idx = -1
				move = Vector2.ZERO
			for n in _btn.keys():
				if _btn[n]["idx"] == event.index:
					_release(n)
	elif event is InputEventScreenDrag:
		if event.index == _joy_idx:
			_joy_pos = event.position
			var r := 62.0 * scale_f
			var v := (_joy_pos - _joy_base)
			if v.length() > r * 1.35:
				_joy_base = _joy_pos - v.normalized() * r * 1.35
				v = _joy_pos - _joy_base
			move = (v / r).limit_length(1.0)
			if move.length() < 0.16:
				move = Vector2.ZERO
		else:
			for n in _btn.keys():
				if _btn[n]["idx"] == event.index:
					_btn[n]["pos"] = event.position
					_track(n)
	elif event is InputEventKey and not event.echo:
		_key(event)


## Klavye (masaüstü denemesi): J = PAS, K = ŞUT, L = ARA/KAY, Shift = KOŞ,
## U = PAS ↑ kaydır, I = ŞUT ↑ kaydır, O = iptal (son basılı düğmede aşağı kaydır).
func _key(e: InputEventKey) -> void:
	var map := {KEY_J: "A", KEY_K: "B", KEY_L: "C", KEY_SHIFT: "S", KEY_ESCAPE: "P"}
	if map.has(e.keycode):
		var n: String = map[e.keycode]
		if e.pressed and _btn[n]["idx"] == -1:
			_press(n, 99, _layout(n)[0])
		elif not e.pressed and _btn[n]["idx"] == 99:
			_release(n)
	elif e.pressed and (e.keycode == KEY_U or e.keycode == KEY_I):
		var n2 := "A" if e.keycode == KEY_U else "B"
		var c: Vector2 = _layout(n2)[0]
		_press(n2, 98, c)
		_btn[n2]["pos"] = c + Vector2(0, -SWIPE * scale_f * 1.5)
		_track(n2)
		_release(n2)


func _press(n: String, idx: int, pos: Vector2) -> void:
	var b: Dictionary = _btn[n]
	b["idx"] = idx
	b["t"] = 0.0
	b["start"] = pos
	b["pos"] = pos
	b["fired"] = false
	b["gest"] = ""
	match n:
		"P":
			act.emit("pause", {})
		"S":
			_sprint_btn = true
		"A":
			if context == "defend":
				# değiştirme basışta (gecikmesiz); basılı kalırsa baskı
				act.emit("switch", {})
				_show("DEĞİŞ", n)
		"B":
			if context == "defend" and not _gestures():
				act.emit("tackle", {})
				b["fired"] = true
		"C":
			if context == "defend":
				act.emit("slide", {})
				b["fired"] = true
				_show("KAY", n)


## Parmak hareketi: yukarı kaydırma eşiği aşıldığı anda ikinci eylem; aşağı = iptal.
func _track(n: String) -> void:
	if not _gestures() or n == "P" or n == "S":
		return
	var b: Dictionary = _btn[n]
	if b["fired"]:
		return
	var d: Vector2 = (b["pos"] as Vector2) - (b["start"] as Vector2)
	var th := SWIPE * scale_f
	if d.length() < th or absf(d.x) > absf(d.y) * 1.2:
		return   # kısa ya da yana kayma: yok sayılır
	b["fired"] = true
	if d.y > 0.0:
		b["gest"] = "cancel"
		_show("İPTAL", n)
		return
	b["gest"] = "up"
	var t: float = b["t"]
	match n:
		"A":
			if _attack():
				act.emit("pass", {"kind": "through", "power": clampf(0.45 + t / 0.8, 0.45, 1.0)})
				_show("ARA PASI", n)
		"B":
			if _attack():
				act.emit("air", {"power": clampf(0.55 + t / 0.6, 0.55, 1.0)})
				_show(air_hint, n)
			elif context == "defend":
				act.emit("slide", {})
				_show("KAY", n)
		"C":
			if _attack():
				act.emit("air", {"power": clampf(0.55 + t / 0.6, 0.55, 1.0)})
				_show(air_hint, n)


func _release(n: String) -> void:
	var b: Dictionary = _btn[n]
	var t: float = b["t"]
	var dy: float = (b["pos"] as Vector2).y - (b["start"] as Vector2).y
	b["idx"] = -1
	if charging == n:
		charging = ""
	if _gestures() and not b["fired"] and n != "S" and n != "P":
		# parmak düğmeden çok uzakta kaldırıldı: iptal (yanlış eylem üretmez)
		var lay := _layout(n)
		if (b["pos"] as Vector2).distance_to(lay[0]) > float(lay[1]) * 2.2:
			b["fired"] = true
			b["gest"] = "cancel"
			press_hold = false
			_show("İPTAL", n)
			return
	match n:
		"S":
			_sprint_btn = false
			if t < 0.2 and context == "attack":
				act.emit("skill", {})
		"A":
			press_hold = false
			if not b["fired"] and _attack():
				if t < TAP_T:
					act.emit("pass", {"kind": "ground", "power": 0.4})
				elif _gestures():
					act.emit("pass", {"kind": "ground", "power": clampf(0.4 + (t - TAP_T) / 0.6 * 0.6, 0.4, 1.0)})
					_show("GÜÇLÜ PAS", n)
				else:
					act.emit("pass", {"kind": "lob", "power": clampf((t - TAP_T) / 0.7, 0.1, 1.0)})
		"B":
			if not b["fired"]:
				if _attack():
					var mod := ""
					if not _gestures():
						if dy < -28.0 * scale_f:
							mod = "chip"
						elif dy > 28.0 * scale_f:
							mod = "low"
						act.emit("shot", {"power": clampf(t / 0.7, 0.12, 1.0), "mod": mod})
					else:
						act.emit("shot", {"power": _shot_power(t), "mod": ""})
						_show("ŞUT", n)
				elif context == "defend" and _gestures():
					act.emit("tackle", {})
		"C":
			if not b["fired"] and _attack():
				if t < TAP_T:
					act.emit("pass", {"kind": "through", "power": 0.5})
					_show("ARA PASI", n)
				else:
					act.emit("air", {"power": clampf(0.45 + (t - TAP_T) / 0.6, 0.45, 1.0)})
					_show(air_hint, n)


## Sade düzende kısa dokunuş da kullanılabilir bir şut verir; basılı tutmak gücü artırır.
func _shot_power(t: float) -> float:
	return clampf(0.4 + t / 0.6 * 0.6, 0.4, 1.0)


func _show(txt: String, n: String) -> void:
	_flash = txt
	_flash_t = 0.6
	_flash_at = _layout(n)[0]


func _dismiss_help() -> void:
	_help_t = 0.0
	var app := get_node_or_null("/root/App")
	if app != null:
		var st: Dictionary = app.get("settings")
		st["controls_help_seen"] = true
		app.call("save_settings")


func _process(dt: float) -> void:
	charging = ""
	if _flash_t > 0.0:
		_flash_t -= dt
	if _help_t > 0.0 and enabled:
		_help_t -= dt
		if _help_t <= 0.0:
			_dismiss_help()
	for n in _btn.keys():
		var b: Dictionary = _btn[n]
		if b["idx"] != -1:
			b["t"] += dt
			if _attack() and not b["fired"]:
				if n == "B":
					charging = "B"
					charge = clampf(b["t"] / 0.7, 0.0, 1.0) if not _gestures() else (_shot_power(b["t"]) - 0.4) / 0.6
				elif n == "A" and b["t"] >= TAP_T:
					charging = n
					charge = clampf((b["t"] - TAP_T) / (0.6 if _gestures() else 0.7), 0.0, 1.0)
				elif n == "C" and b["t"] >= TAP_T:
					charging = n
					charge = clampf((b["t"] - TAP_T) / 0.7, 0.0, 1.0)
			if n == "A" and context == "defend" and b["t"] > 0.3:
				press_hold = true
	# klavye (masaüstü denemesi)
	var km := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		km.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		km.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		km.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		km.y += 1
	if km != Vector2.ZERO:
		move = km.normalized()
		_key_move = move
	elif _key_move != Vector2.ZERO:
		_key_move = Vector2.ZERO
		if _joy_idx == -1:
			move = Vector2.ZERO
	# joystick ucunda sprint (eşikte titremesin diye açma/kapama eşikleri ayrı)
	var ml := move.length()
	if ml >= SPRINT_ON:
		_sprint_on = true
	elif ml < SPRINT_OFF:
		_sprint_on = false
	var edge := auto_sprint or scheme != "classic"
	sprint = _sprint_btn or (edge and _sprint_on)
	queue_redraw()


func reset() -> void:
	_joy_idx = -1
	move = Vector2.ZERO
	press_hold = false
	_sprint_btn = false
	_sprint_on = false
	for n in _btn.keys():
		_btn[n]["idx"] = -1


## Düğme yazıları: [ana etiket, yukarı kaydırma ipucu]
func _labels(n: String) -> Array:
	var def := context == "defend"
	match n:
		"A":
			if def:
				return ["DEĞİŞ", "tut: BASKI"]
			return ["PAS", "" if scheme == "classic" else "↑ ARA"]
		"B":
			if def:
				return ["BAS", "" if scheme == "classic" else "↑ KAY"]
			return ["ŞUT", "" if scheme == "classic" else "↑ " + air_hint]
		"C":
			if def:
				return ["KAY", ""]
			return ["ARA", "" if scheme == "classic" else "tut: " + air_hint]
		"S":
			return ["KOŞ", ""]
	return ["", ""]


func _draw() -> void:
	if not enabled:
		return
	var al := opacity
	# joystick
	var r := 62.0 * scale_f
	var base := _joy_base if _joy_idx != -1 else Vector2(120 * scale_f, size.y - 120 * scale_f)
	draw_circle(base, r, Color(1, 1, 1, 0.1 * al * 1.6))
	draw_arc(base, r, 0, TAU, 40, Color(1, 1, 1, 0.5 * al), 2.5)
	var knob := base + move * r
	draw_circle(knob, r * 0.42, Color(1, 1, 1, 0.55 * al))
	if _sprint_on and (auto_sprint or scheme != "classic"):
		draw_arc(base, r + 5, 0, TAU, 40, Color(1, 0.85, 0.2, 0.85 * al), 3.0)
	var cols := {"A": Color(0.25, 0.75, 0.35), "B": Color(0.9, 0.25, 0.2), "C": Color(0.25, 0.55, 0.95), "S": Color(0.95, 0.8, 0.2)}
	if context == "defend":
		cols["A"] = Color(0.3, 0.6, 0.95)
		cols["B"] = Color(0.95, 0.55, 0.15)
	for n in buttons():
		var l := _layout(n)
		var c: Vector2 = l[0]
		var rr: float = l[1]
		var b: Dictionary = _btn[n]
		var down: bool = b["idx"] != -1
		var col: Color = cols[n]
		var fill_a := (0.75 if down else 0.38) * al * 1.5
		draw_circle(c, rr, Color(col.r, col.g, col.b, fill_a))
		draw_arc(c, rr, 0, TAU, 36, Color(1, 1, 1, 0.75 * al), 2.5)
		var lab := _labels(n)
		var txt: String = lab[0]
		var fs := int(19 * scale_f)
		var tw := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		var ty := c.y + fs * 0.36 - (5.0 * scale_f if lab[1] != "" else 0.0)
		draw_string(_font, Vector2(c.x - tw * 0.5, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, minf(1.0, al * 1.7)))
		var hint: String = lab[1]
		if hint != "":
			var hs := int(11 * scale_f)
			var hw := _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1, hs).x
			draw_string(_font, Vector2(c.x - hw * 0.5, c.y + rr * 0.55), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(1, 1, 1, minf(1.0, al * 1.4)))
		if charging == n:
			draw_arc(c, rr + 6, -PI * 0.5, -PI * 0.5 + TAU * charge, 36, Color(1, 1, 1, 0.95), 5.0)
		# basılıyken: kaydırma önizlemesi (yukarı = ikinci eylem, aşağı = iptal)
		if down and not b["fired"] and _gestures():
			var d: Vector2 = (b["pos"] as Vector2) - (b["start"] as Vector2)
			var th := SWIPE * scale_f
			var prev := ""
			var pc := Color(1, 1, 1, 0.9)
			if d.length() > th * 0.45 and absf(d.x) <= absf(d.y) * 1.2:
				if d.y < 0.0 and hint != "" and not hint.begins_with("tut"):
					prev = hint.substr(2)
				elif d.y > 0.0:
					prev = "İPTAL"
					pc = Color(0.75, 0.75, 0.75, 0.9)
			if prev == "" and _attack() and charging == n:
				prev = "%s %d%%" % [txt, int(round(charge * 100.0))]
			if prev != "":
				_pill(Vector2(c.x, c.y - rr - 22.0 * scale_f), prev, pc)
	if _flash_t > 0.0 and _flash != "":
		var fa := clampf(_flash_t / 0.25, 0.0, 1.0)
		_pill(_flash_at + Vector2(0, -_layout("B")[1] - 46.0 * scale_f), _flash, Color(1, 0.95, 0.5, fa))
	# duraklat
	var pl := _layout("P")
	var pcn: Vector2 = pl[0]
	draw_circle(pcn, pl[1], Color(0, 0, 0, 0.35))
	draw_rect(Rect2(pcn.x - 8, pcn.y - 9, 5, 18), Color(1, 1, 1, 0.8))
	draw_rect(Rect2(pcn.x + 3, pcn.y - 9, 5, 18), Color(1, 1, 1, 0.8))
	if _help_t > 0.0:
		_draw_help()


func _pill(at: Vector2, txt: String, col: Color) -> void:
	var fs := int(15 * scale_f)
	var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x + 16.0
	var rect := Rect2(at.x - w * 0.5, at.y - fs * 0.8, w, fs * 1.5)
	draw_rect(rect, Color(0, 0, 0, 0.55 * col.a))
	draw_string(_font, Vector2(rect.position.x + 8.0, at.y + fs * 0.3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## İlk maçta kısa kontrol kartı (ilk dokunuşta ya da 9 sn sonra kapanır; bir kez gösterilir).
func _draw_help() -> void:
	var lines: Array
	if scheme == "classic":
		lines = ["KONTROLLER (Klasik)", "PAS dokun: yerden, tut: havadan  •  ŞUT tut-bırak: güç",
			"ARA dokun: ara pası, tut: orta  •  KOŞ tut: sprint", "Duraklat → Kontrol ile düzen değiştirilir"]
	else:
		lines = ["KONTROLLER", "Joystick: hareket — sonuna kadar it: SPRINT",
			"PAS  dokun: pas   •  tut: güçlü pas   •  ↑ kaydır: ARA PASI",
			"ŞUT  dokun/tut-bırak: şut (güç)  •  ↑ kaydır: ORTA / AŞIRTMA / UZUN",
			"Savunmada  PAS = DEĞİŞ (tut: baskı)  •  ŞUT = BAS (↑ kaydır: KAY)",
			"Düğmede aşağı kaydır: İPTAL   •   Ayrıntı: Duraklat menüsü"]
	var fs := 15
	var lh := 22.0
	var w := 0.0
	for ln in lines:
		w = maxf(w, _font.get_string_size(str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var rect := Rect2(size.x * 0.5 - w * 0.5 - 16.0, size.y * 0.18, w + 32.0, lines.size() * lh + 18.0)
	draw_rect(rect, Color(0.02, 0.05, 0.03, 0.82))
	draw_rect(rect, Color(1, 1, 1, 0.5), false, 1.5)
	for i in lines.size():
		var col := Color(1, 0.9, 0.4) if i == 0 else Color(1, 1, 1, 0.95)
		draw_string(_font, Vector2(rect.position.x + 16.0, rect.position.y + 24.0 + i * lh), str(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
