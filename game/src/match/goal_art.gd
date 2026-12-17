class_name GoalArt
extends RefCounted
## Kale çizimi (bir kale). Sahayla aynı eğik izdüşüm (PitchView.w2s3) ve aynı ışık yönü (sol-üst).
##
## Not: bu izdüşümde kale ağzı düzlemi (x = kale çizgisi) kameraya tam yandan bakar; direkler ve
## üst direk ekranda aynı dikey çizgiye düşer. Hacim bu yüzden kalın / gölgeli çerçeve, arka
## destek çubukları, dünya koordinatında örülmüş ve hafif sarkan ağ, içi gölgeli kutu ve çime
## düşen tek yönlü gölge ile verilir.
##
## Ağ tepkisi YALNIZCA görseldir: top ağa değdiğinde (MatchSim "net" olayı) temas noktası
## çevresinde kısa, sönümlü bir esneme. Boştayken ağ hareketsizdir. Gol kararını ve top
## fiziğini etkilemez.

const W := Pitch.GOAL_HW
const H := Pitch.GOAL_H
const D := 2.0               # zemin derinliği
const HB := Pitch.GOAL_H * 0.75   # arka üst yükseklik
const MESH := 0.36           # ağ göz aralığı (m)
const SAG := 0.12            # tavan ağının sarkması
const BULGE := 0.08          # yan ağların dışa şişmesi
const RIPPLE_LIFE := 0.9
const SHADOW := Vector2(0.42, 0.22)
const OUTLINE := Color(0.07, 0.08, 0.11)
const FRAME_HI := Color(1.0, 1.0, 1.0)
const FRAME_MID := Color(0.90, 0.91, 0.92)
const FRAME_LO := Color(0.62, 0.64, 0.68)
const SUPPORT := Color(0.70, 0.72, 0.76)

var s := 1.0                 # +1 sağ kale, -1 sol kale
var gx := 0.0
var ripples: Array = []      # [{face, c: Vector3, age, amp}]
var _cache := {}             # face -> PackedVector2Array (ripple yokken)


func _init(side: float) -> void:
	s = side
	gx = side * Pitch.HL


static func p3(v: Vector3) -> Vector2:
	return PitchView.w2s3(v)


func roof_z(u: float) -> float:
	return lerpf(H, HB, u) - SAG * sin(PI * u)


## Yüz üzerindeki nokta (u, v ∈ 0..1) ve dışa normal.
func face_point(face: String, u: float, v: float) -> Vector3:
	match face:
		"back":
			return Vector3(gx + s * D, lerpf(-W, W, u), v * HB)
		"roof":
			return Vector3(gx + s * D * u, lerpf(-W, W, v), roof_z(u))
		"far":
			return Vector3(gx + s * D * u, -W - BULGE * sin(PI * u) * sin(PI * v), v * roof_z(u))
		"near":
			return Vector3(gx + s * D * u, W + BULGE * sin(PI * u) * sin(PI * v), v * roof_z(u))
	return Vector3.ZERO


func face_normal(face: String) -> Vector3:
	match face:
		"back":
			return Vector3(s, 0, 0)
		"roof":
			return Vector3(s * 0.3, 0, 1).normalized()
		"far":
			return Vector3(0, -1, 0)
		"near":
			return Vector3(0, 1, 0)
	return Vector3.UP


func _dims(face: String) -> Vector2i:
	match face:
		"back":
			return Vector2i(int(ceil(2.0 * W / MESH)), int(ceil(HB / MESH)))
		"roof":
			return Vector2i(int(ceil(D / MESH)), int(ceil(2.0 * W / MESH)))
	return Vector2i(int(ceil(D / MESH)), int(ceil(H / MESH)))


func _disp(face: String, p: Vector3) -> float:
	var d := 0.0
	for r in ripples:
		if r["face"] != face:
			continue
		var c: Vector3 = r["c"]
		var dist := p.distance_to(c)
		if dist > 1.7:
			continue
		var age: float = r["age"]
		var k := pow(1.0 - dist / 1.7, 2.0)
		d += float(r["amp"]) * k * exp(-age / 0.26) * cos(age * 24.0 - dist * 7.0)
	return d


## Ağ çizgileri (çift nokta dizisi, draw_multiline için). Esneme yoksa önbellekten.
func net_lines(face: String) -> PackedVector2Array:
	var active := false
	for r in ripples:
		if r["face"] == face:
			active = true
	if not active and _cache.has(face):
		return _cache[face]
	var dm := _dims(face)
	var nu := dm.x
	var nv := dm.y
	var nrm := face_normal(face)
	var pts := []
	for j in nv + 1:
		var row := []
		for i in nu + 1:
			var wp := face_point(face, float(i) / nu, float(j) / nv)
			if active:
				# kenarlar çerçeveye bağlı: esneme kenarda sıfır
				var edge := sin(PI * float(i) / nu) * sin(PI * float(j) / nv)
				wp += nrm * _disp(face, wp) * clampf(edge * 2.5, 0.0, 1.0)
			row.append(p3(wp))
		pts.append(row)
	var out := PackedVector2Array()
	for j in nv + 1:
		for i in nu:
			out.append(pts[j][i])
			out.append(pts[j][i + 1])
	for i in nu + 1:
		for j in nv:
			out.append(pts[j][i])
			out.append(pts[j + 1][i])
	if not active:
		_cache[face] = out
	return out


func face_poly(face: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := 8
	for i in n + 1:
		out.append(p3(face_point(face, float(i) / n, 0.0)))
	for i in n + 1:
		out.append(p3(face_point(face, float(n - i) / n, 1.0)))
	return out


func hit(pos: Vector3, speed: float) -> void:
	var dx := absf(pos.x) - Pitch.HL
	var face := "back"
	if dx < D - 0.45:
		if pos.z > roof_z(clampf(dx / D, 0.0, 1.0)) - 0.4:
			face = "roof"
		elif pos.y < -W + 0.45:
			face = "far"
		elif pos.y > W - 0.45:
			face = "near"
	var c := pos
	match face:
		"back":
			c.x = gx + s * D
		"roof":
			c.z = roof_z(clampf(dx / D, 0.0, 1.0))
		"far":
			c.y = -W
		"near":
			c.y = W
	if ripples.size() > 3:
		ripples.pop_front()
	ripples.append({"face": face, "c": c, "age": 0.0, "amp": clampf(speed * 0.045, 0.1, 0.5)})


func update(dt: float) -> void:
	for r in ripples:
		r["age"] = float(r["age"]) + dt
	while ripples.size() > 0 and float(ripples[0]["age"]) > RIPPLE_LIFE:
		ripples.pop_front()


func _shadow_pt(x: float, y: float, z: float) -> Vector2:
	return PitchView.w2s(Vector2(x + SHADOW.x * z, y + SHADOW.y * z))


## Silindir çubuk: dış hat + orta ton + ışık tarafında açık, karşı tarafta koyu çizgi.
static func bar(ci: CanvasItem, a: Vector2, b: Vector2, w: float, hi: Color, mid: Color, lo: Color) -> void:
	var dir := (b - a)
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	var nrm := Vector2(-dir.y, dir.x)
	# ışık sol-üstten: normalin ışığa bakan yanı açık
	if nrm.dot(Vector2(-0.8, -0.6)) < 0.0:
		nrm = -nrm
	ci.draw_line(a, b, OUTLINE, w + 2.0)
	ci.draw_line(a, b, mid, w)
	var o := nrm * (w * 0.5 - 0.6)
	ci.draw_line(a + o, b + o, hi, 1.2)
	ci.draw_line(a - o, b - o, lo, 1.2)


## Arka katman: oyunculardan ÖNCE (kalenin içi, uzak yüzler, uzak direk, gölge).
func draw_back(ci: CanvasItem) -> void:
	# kale içindeki çim: ağın altında hafif gölgeli
	ci.draw_colored_polygon(PackedVector2Array([p3(Vector3(gx, -W, 0)), p3(Vector3(gx + s * D, -W, 0)),
		p3(Vector3(gx + s * D, W, 0)), p3(Vector3(gx, W, 0))]), Color(0.0, 0.04, 0.0, 0.16))
	# çime düşen gölge (çerçeve + ağ tavanı), tek ışık yönü
	var sc := Color(0, 0, 0, 0.24)
	var roof := PackedVector2Array()
	for i in 9:
		var u := i / 8.0
		roof.append(_shadow_pt(gx + s * D * u, -W, roof_z(u)))
	for i in 9:
		var u2 := (8 - i) / 8.0
		roof.append(_shadow_pt(gx + s * D * u2, W, roof_z(u2)))
	ci.draw_colored_polygon(roof, Color(0, 0, 0, 0.10))
	ci.draw_line(PitchView.w2s(Vector2(gx, -W)), _shadow_pt(gx, -W, H), sc, 3.0)
	ci.draw_line(PitchView.w2s(Vector2(gx, W)), _shadow_pt(gx, W, H), sc, 3.0)
	ci.draw_line(_shadow_pt(gx, -W, H), _shadow_pt(gx, W, H), sc, 3.0)
	# uzak yüzlerin içi gölgeli (kutunun derinliği okunur)
	ci.draw_colored_polygon(face_poly("back"), Color(0.02, 0.05, 0.04, 0.20))
	ci.draw_colored_polygon(face_poly("far"), Color(0.02, 0.05, 0.04, 0.26))
	ci.draw_multiline(net_lines("back"), Color(0.93, 0.95, 0.96, 0.22), 1.0)
	ci.draw_multiline(net_lines("far"), Color(0.93, 0.95, 0.96, 0.26), 1.0)
	# arka destek çerçevesi (gri, ince)
	var rb0 := p3(Vector3(gx + s * D, -W, 0))
	var rb1 := p3(Vector3(gx + s * D, W, 0))
	var rt0 := p3(Vector3(gx + s * D, -W, HB))
	var rt1 := p3(Vector3(gx + s * D, W, HB))
	bar(ci, rb0, rb1, 2.0, FRAME_MID, SUPPORT, FRAME_LO.darkened(0.2))
	bar(ci, rt0, rt1, 2.0, FRAME_MID, SUPPORT, FRAME_LO.darkened(0.2))
	bar(ci, rb0, rt0, 2.0, FRAME_MID, SUPPORT, FRAME_LO.darkened(0.2))
	bar(ci, p3(Vector3(gx, -W, 0)), rb0, 1.6, FRAME_MID, SUPPORT, FRAME_LO)
	_side_top(ci, -W)
	# uzak direk (zeminde temas gölgesi)
	var fp0 := p3(Vector3(gx, -W, 0))
	var fp1 := p3(Vector3(gx, -W, H))
	ci.draw_line(fp0 + Vector2(-2, 0.5), fp0 + Vector2(3, 0.5), Color(0, 0, 0, 0.3), 2.0)
	bar(ci, fp0, fp1, 3.0, FRAME_HI, FRAME_MID, FRAME_LO)


func _side_top(ci: CanvasItem, y: float) -> void:
	var prev := p3(Vector3(gx, y, H))
	for i in range(1, 7):
		var u := i / 6.0
		var cur := p3(Vector3(gx + s * D * u, y, roof_z(u) + SAG * sin(PI * u)))
		bar(ci, prev, cur, 1.6, FRAME_MID, SUPPORT, FRAME_LO)
		prev = cur
	bar(ci, prev, p3(Vector3(gx + s * D, y, 0)), 2.0, FRAME_MID, SUPPORT, FRAME_LO.darkened(0.2))


## Ön katman: derinlik sırasına göre, kale içindeki top / kaleciden SONRA, kalenin önündeki
## (yakın taraftaki) oyunculardan ÖNCE çizilir.
func draw_front(ci: CanvasItem) -> void:
	ci.draw_colored_polygon(face_poly("roof"), Color(1, 1, 1, 0.07))
	ci.draw_multiline(net_lines("roof"), Color(0.96, 0.97, 0.98, 0.42), 1.0)
	ci.draw_colored_polygon(face_poly("near"), Color(1, 1, 1, 0.05))
	ci.draw_multiline(net_lines("near"), Color(0.96, 0.97, 0.98, 0.36), 1.0)
	var rb1 := p3(Vector3(gx + s * D, W, 0))
	bar(ci, p3(Vector3(gx, W, 0)), rb1, 1.6, FRAME_MID, SUPPORT, FRAME_LO)
	bar(ci, p3(Vector3(gx + s * D, W, 0)), p3(Vector3(gx + s * D, W, HB)), 2.0, FRAME_MID, SUPPORT, FRAME_LO.darkened(0.2))
	_side_top(ci, W)
	# üst direk ve yakın direk (önde, kalın)
	var c0 := p3(Vector3(gx, -W, H))
	var c1 := p3(Vector3(gx, W, H))
	var np0 := p3(Vector3(gx, W, 0))
	ci.draw_line(np0 + Vector2(-2, 0.5), np0 + Vector2(3, 0.5), Color(0, 0, 0, 0.3), 2.0)
	bar(ci, c0 + Vector2(0, -1), c1, 3.4, FRAME_HI, FRAME_MID, FRAME_LO)
	bar(ci, c1, np0, 3.4, FRAME_HI, FRAME_MID, FRAME_LO)
	# köşe birleşimleri
	ci.draw_rect(Rect2(c1 - Vector2(1.5, 1.5), Vector2(3, 3)), FRAME_HI)
	ci.draw_rect(Rect2(c0 - Vector2(1.5, 1.5), Vector2(3, 3)), FRAME_HI)
