class_name PitchView
extends Node2D
## Saha, çizgiler, çevre, reklam panoları, tribün ve yedek kulübeleri. Statiktir; bir kez çizilir.
##
## İzdüşüm: sabit eğik bakış (θ ≈ 44°). Ekran x = dünya x; ekran y = y·sin θ − z·cos θ.
## Futbolcu sprite'ları (FigureAtlas) aynı izdüşümle üretilir; saha, tribün ve oyuncular
## aynı perspektifi ve aynı ışık yönünü (sol-üst) paylaşır.
## Tribün, ekran dışında kalan bölümleri motorun ayıklayabilmesi için ayrı parçalar hâlinde çizilir.

const PPM := 15.0      # metre başına birim
const YS := 0.70       # sin θ: enine sıkıştırma
const ZS := 0.714      # cos θ: yükseklik ölçeği

const STAND_Y := -Pitch.HW - 8.5     # tribünün ilk basamağı (m)
const STAND_ROWS := 14
const ROW_D := 0.85
const ROW_H := 0.45

var quality := 1
var kit_a := Color(0.8, 0.1, 0.1)
var kit_b := Color(0.1, 0.2, 0.8)
var weather := "clear"
var stadium := 0
var _crowd_seed := 1
var _grain: ImageTexture

## 3×5 piksel yazı tipi (pano yazıları; özgün, kodla tanımlı). Her harf 5 satır × 3 bit.
const GLYPHS := {
	"A": [2, 5, 7, 5, 5], "B": [6, 5, 6, 5, 6], "C": [3, 4, 4, 4, 3], "D": [6, 5, 5, 5, 6],
	"E": [7, 4, 6, 4, 7], "F": [7, 4, 6, 4, 4], "G": [3, 4, 5, 5, 3], "H": [5, 5, 7, 5, 5],
	"I": [7, 2, 2, 2, 7], "K": [5, 5, 6, 5, 5], "L": [4, 4, 4, 4, 7], "M": [5, 7, 7, 5, 5],
	"N": [6, 5, 5, 5, 5], "O": [2, 5, 5, 5, 2], "P": [6, 5, 6, 4, 4], "R": [6, 5, 6, 5, 5],
	"S": [3, 4, 2, 1, 6], "T": [7, 2, 2, 2, 2], "U": [5, 5, 5, 5, 7], "V": [5, 5, 5, 5, 2],
	"Y": [5, 5, 2, 2, 2], "Z": [7, 1, 2, 4, 7], "0": [7, 5, 5, 5, 7], "1": [2, 6, 2, 2, 7],
	"2": [6, 1, 2, 4, 7], "3": [6, 1, 2, 1, 6], "4": [5, 5, 7, 1, 1], "5": [7, 4, 6, 1, 6],
	"7": [7, 1, 2, 2, 2], "9": [7, 5, 7, 1, 6], "+": [0, 2, 7, 2, 0], "-": [0, 0, 7, 0, 0], " ": [0, 0, 0, 0, 0],
}
const BRANDS := ["RETRO SPOR", "GOL TV", "KUPA 90", "STAR KOLA", "TAKIM+", "PIKSEL", "ZIRVE", "MAC 24",
	"FUTBOL KART", "ATLAS", "YILDIZ", "TRIBUN"]


## Piksel yazı; dönüş: yazının genişliği (birim).
static func pixel_text(ci: CanvasItem, at: Vector2, txt: String, col: Color, sc: float = 1.0) -> float:
	var x := at.x
	for ch in txt:
		var g: Array = GLYPHS.get(ch, GLYPHS[" "])
		for r in 5:
			var bits: int = g[r]
			for c in 3:
				if bits & (4 >> c):
					ci.draw_rect(Rect2(x + c * sc, at.y + r * sc, sc, sc), col)
		x += 4.0 * sc
	return x - at.x - sc


static func text_w(txt: String, sc: float = 1.0) -> float:
	return txt.length() * 4.0 * sc - sc


static func w2s(p: Vector2) -> Vector2:
	return Vector2(p.x * PPM, p.y * PPM * YS)


static func w2s3(p: Vector3) -> Vector2:
	return Vector2(p.x * PPM, p.y * PPM * YS - p.z * PPM * ZS)


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_grain = _make_grain()
	# tribün parçaları (her biri ayrı çizim öğesi → ekran dışındakiler ayıklanır)
	var x0 := -Pitch.HL - 16.0
	var x1 := Pitch.HL + 16.0
	var n := 12
	for i in n:
		var c := StandChunk.new()
		c.view = self
		c.xa = lerpf(x0, x1, float(i) / n)
		c.xb = lerpf(x0, x1, float(i + 1) / n)
		c.idx = i
		add_child(c)


func _make_grain() -> ImageTexture:
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	img.fill(Color(0, 0, 0, 0))
	for y in 96:
		for x in 96:
			var r := rng.randf()
			if r < 0.07:
				img.set_pixel(x, y, Color(1, 1, 0.85, 0.07))
			elif r < 0.15:
				img.set_pixel(x, y, Color(0, 0.05, 0, 0.07))
	# kısa çim lifleri (dikey 2 piksel)
	for i in 140:
		var x2 := rng.randi_range(0, 95)
		var y2 := rng.randi_range(0, 94)
		var c := Color(0.85, 1.0, 0.7, 0.08) if rng.randf() < 0.5 else Color(0, 0.08, 0, 0.09)
		img.set_pixel(x2, y2, c)
		img.set_pixel(x2, y2 + 1, c)
	return ImageTexture.create_from_image(img)


func _line(a: Vector2, b: Vector2, col: Color, wd: float = 2.0) -> void:
	draw_line(w2s(a), w2s(b), col, wd)


func _ellipse_arc(c: Vector2, r: float, a0: float, a1: float, col: Color, wd: float = 2.0) -> void:
	var pts := PackedVector2Array()
	var n := 40
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		pts.append(w2s(c + Vector2(cos(a), sin(a)) * r))
	draw_polyline(pts, col, wd)


func _soft_patch(c: Vector2, rx: float, ry: float, col: Color, steps: int = 4) -> void:
	for i in steps:
		var k := 1.0 - float(i) / steps
		draw_set_transform(w2s(c), 0.0, Vector2(1.0, ry / rx * YS))
		draw_circle(Vector2.ZERO, rx * PPM * k, Color(col.r, col.g, col.b, col.a / steps))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func grass_colors() -> Array:
	var a := Color(0.25, 0.56, 0.24)
	var b := Color(0.29, 0.61, 0.27)
	if weather == "rain":
		a = Color(0.19, 0.46, 0.22)
		b = Color(0.22, 0.5, 0.24)
	elif weather == "snow":
		a = Color(0.7, 0.78, 0.72)
		b = Color(0.76, 0.83, 0.78)
	return [a, b]


func _draw() -> void:
	var HL := Pitch.HL
	var HW := Pitch.HW
	var gc := grass_colors()
	var ga: Color = gc[0]
	var gb: Color = gc[1]
	# çevre (pist / beton)
	var apron := Color(0.2, 0.34, 0.24) if weather != "snow" else Color(0.66, 0.7, 0.68)
	var r_all := Rect2(w2s(Vector2(-HL - 20, -HW - 9)), w2s(Vector2(2 * HL + 40, 2 * HW + 20)))
	draw_rect(r_all, apron)
	# çim alanı (çizgilerin dışında 3–4,5 m)
	# yürüme yolu (panolarla tribün arası, kale arkaları): beton, ölçek için derz çizgili
	var walk: Color = [Color(0.47, 0.48, 0.47), Color(0.52, 0.43, 0.40), Color(0.44, 0.47, 0.46)][stadium % 3]
	if weather == "rain":
		walk = walk.darkened(0.2)
	elif weather == "snow":
		walk = Color(0.82, 0.84, 0.86)
	draw_rect(Rect2(w2s(Vector2(-HL - 20, STAND_Y)), w2s(Vector2(2 * HL + 40, -STAND_Y - HW - 4.2))), walk)
	draw_rect(Rect2(w2s(Vector2(-HL - 20, HW + 4.2)), w2s(Vector2(2 * HL + 40, 12.0))), walk.darkened(0.08))
	var jx := -HL - 20.0
	while jx < HL + 20.0:
		_line(Vector2(jx, STAND_Y), Vector2(jx, -HW - 4.2), Color(0, 0, 0, 0.10), 1.0)
		_line(Vector2(jx, HW + 4.2), Vector2(jx, HW + 16.0), Color(0, 0, 0, 0.10), 1.0)
		jx += 2.0
	for sx in [-1.0, 1.0]:
		var ex: float = sx * (HL + 3.6)
		var r_end := Rect2(w2s(Vector2(minf(ex, ex + sx * 16.0), -HW - 4.2)), w2s(Vector2(16.0, 2 * HW + 8.4)))
		draw_rect(r_end, walk.darkened(0.05))
	# çim alanı (çizgilerin dışında: yanlarda panolara, kale arkasında 3,6 m)
	var gx0 := -HL - 3.6
	var gy0 := -HW - 4.2
	var gw := 2 * HL + 7.2
	var gh := 2 * HW + 7.8
	draw_rect(Rect2(w2s(Vector2(gx0, gy0)), w2s(Vector2(gw, gh))), ga.darkened(0.06))
	# biçme deseni: boyuna şeritler + enine hafif bantlar (ekose)
	var stripes := 18
	var sw := 2.0 * HL / stripes
	var bands := 8
	var bh := 2.0 * HW / bands
	for i in stripes:
		for j in bands:
			var c: Color = ga if i % 2 == 0 else gb
			if j % 2 == 1:
				c = c.lightened(0.035)
			var r := Rect2(w2s(Vector2(-HL + i * sw, -HW + j * bh)), w2s(Vector2(sw, bh)))
			draw_rect(Rect2(r.position.round(), (r.size + Vector2(1, 1)).round()), c)
	# dokular
	if quality > 0:
		draw_texture_rect(_grain, Rect2(w2s(Vector2(gx0, gy0)), w2s(Vector2(gw, gh))), true)
	# aşınma: kale ağızları, penaltı noktaları, orta yuvarlak
	var wear := Color(0.42, 0.42, 0.22, 0.32) if weather != "snow" else Color(0.5, 0.55, 0.5, 0.2)
	for s in [-1.0, 1.0]:
		_soft_patch(Vector2(s * (HL - 3.0), 0), 4.2, 3.6, wear, 5)
		_soft_patch(Vector2(s * (HL - 1.0), 0), 2.2, 4.0, wear, 3)
		_soft_patch(Vector2(s * (HL - Pitch.PEN_SPOT), 0), 1.4, 1.2, wear, 3)
	_soft_patch(Vector2.ZERO, 3.0, 2.5, Color(wear.r, wear.g, wear.b, wear.a * 0.6), 4)
	# çizgiler
	var lc := Color(0.97, 0.98, 0.94, 0.95)
	_line(Vector2(-HL, -HW), Vector2(HL, -HW), lc)
	_line(Vector2(-HL, HW), Vector2(HL, HW), lc)
	_line(Vector2(-HL, -HW), Vector2(-HL, HW), lc)
	_line(Vector2(HL, -HW), Vector2(HL, HW), lc)
	_line(Vector2(0, -HW), Vector2(0, HW), lc)
	_ellipse_arc(Vector2.ZERO, Pitch.CENTER_R, 0.0, TAU, lc)
	draw_circle(w2s(Vector2.ZERO), 2.2, lc)
	for s in [-1.0, 1.0]:
		var gx: float = s * HL
		_line(Vector2(gx, -Pitch.BOX_HW), Vector2(gx - s * Pitch.BOX_L, -Pitch.BOX_HW), lc)
		_line(Vector2(gx, Pitch.BOX_HW), Vector2(gx - s * Pitch.BOX_L, Pitch.BOX_HW), lc)
		_line(Vector2(gx - s * Pitch.BOX_L, -Pitch.BOX_HW), Vector2(gx - s * Pitch.BOX_L, Pitch.BOX_HW), lc)
		_line(Vector2(gx, -Pitch.SIX_HW), Vector2(gx - s * Pitch.SIX_L, -Pitch.SIX_HW), lc)
		_line(Vector2(gx, Pitch.SIX_HW), Vector2(gx - s * Pitch.SIX_L, Pitch.SIX_HW), lc)
		_line(Vector2(gx - s * Pitch.SIX_L, -Pitch.SIX_HW), Vector2(gx - s * Pitch.SIX_L, Pitch.SIX_HW), lc)
		var ps := Vector2(gx - s * Pitch.PEN_SPOT, 0)
		draw_circle(w2s(ps), 2.0, lc)
		var ang := acos((Pitch.BOX_L - Pitch.PEN_SPOT) / Pitch.CENTER_R)
		if s > 0:
			_ellipse_arc(ps, Pitch.CENTER_R, PI - ang, PI + ang, lc)
		else:
			_ellipse_arc(ps, Pitch.CENTER_R, -ang, ang, lc)
		for cy in [-1.0, 1.0]:
			var c2 := Vector2(gx, cy * HW)
			var a0 := 0.0
			if s > 0 and cy < 0:
				a0 = PI * 0.5
			elif s > 0 and cy > 0:
				a0 = PI
			elif s < 0 and cy > 0:
				a0 = PI * 1.5
			_ellipse_arc(c2, 1.0, a0, a0 + PI * 0.5, lc, 1.5)
	# üst tribünün çime düşen gölgesi (ışık sol-üstten): yumuşak bant
	var sh_a := w2s(Vector2(-HL - 20, -HW - 3.0))
	var sh_b := w2s(Vector2(HL + 20, -HW + 7.0))
	draw_polygon(PackedVector2Array([sh_a, Vector2(sh_b.x, sh_a.y), sh_b, Vector2(sh_a.x, sh_b.y)]),
		PackedColorArray([Color(0.02, 0.05, 0.08, 0.24), Color(0.02, 0.05, 0.08, 0.24), Color(0.02, 0.05, 0.08, 0.0), Color(0.02, 0.05, 0.08, 0.0)]))
	# ön (alt) kenar: reklam panolarının arkası ve yedek kulübeleri
	_draw_near_side()
	_draw_end_walls()
	# korner bayrakları
	for s in [-1.0, 1.0]:
		for cy in [-1.0, 1.0]:
			_corner_flag(Vector2(s * HL, cy * HW))
	# alt pist sınırı (perspektif derinlik çizgisi)
	draw_rect(Rect2(w2s(Vector2(-HL - 20, HW + 3.6)), w2s(Vector2(2 * HL + 40, 0.25))), Color(1, 1, 1, 0.1))


func _corner_flag(c: Vector2) -> void:
	var base := w2s(c)
	var top := w2s3(Vector3(c.x, c.y, 1.5))
	var shd := w2s(c + ActorsView.SHADOW * 1.5)
	draw_line(base, shd, Color(0, 0, 0, 0.25), 1.5)
	draw_line(base + Vector2(1, 0), top + Vector2(1, 0), Color(0.07, 0.08, 0.11), 1.0)
	draw_line(base, top, Color(0.95, 0.95, 0.9), 1.5)
	var fl := kit_a if c.x < 0 else kit_b
	draw_colored_polygon(PackedVector2Array([top, top + Vector2(6, 2), top + Vector2(0, 5)]), fl)


func _draw_near_side() -> void:
	var HL := Pitch.HL
	var HW := Pitch.HW
	# reklam panolarının arkası (kameraya bakmayan yüz): koyu, destek ayaklı, üst kenarı açık
	var by := HW + 4.0
	var x := -HL - 6.0
	while x < HL + 6.0:
		var a := w2s3(Vector3(x + 0.06, by, 0.0))
		var b := w2s3(Vector3(x + 8.94, by, 0.95))
		var r := Rect2(Vector2(a.x, b.y), Vector2(b.x - a.x, a.y - b.y)).abs()
		draw_rect(Rect2(r.position.x + 5.0, r.end.y, r.size.x, 3.0), Color(0, 0, 0, 0.2))
		var tp := w2s3(Vector3(x, by - 0.3, 0.95))
		draw_rect(Rect2(Vector2(r.position.x, tp.y), Vector2(r.size.x, r.position.y - tp.y)), Color(0.36, 0.38, 0.42))
		draw_rect(r, Color(0.17, 0.18, 0.21))
		for k in 3:
			var lx := r.position.x + r.size.x * (0.18 + 0.32 * k)
			draw_rect(Rect2(lx, r.position.y + 2, 2, r.size.y - 2), Color(0.25, 0.26, 0.3))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(0.5, 0.52, 0.56))
		draw_rect(Rect2(r.position + Vector2(r.size.x - 1, 0), Vector2(1, r.size.y)), Color(0.07, 0.08, 0.11))
		x += 9.0
	# yedek kulübeleri: çime gölge, arka duvar (kameraya bakan), saydam çatı; içinde yedekler
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for side in [-1.0, 1.0]:
		var cx: float = side * 12.0
		var kit: Color = kit_a if side < 0 else kit_b
		var y0 := HW + 1.4
		var y1 := y0 + 1.8
		var hz := 1.9
		var xa := cx - 4.5
		var xb := cx + 4.5
		var sh := ActorsView.SHADOW * hz
		draw_colored_polygon(PackedVector2Array([w2s(Vector2(xa, y1)), w2s(Vector2(xb, y1)),
			w2s(Vector2(xb + sh.x, y1 + sh.y)), w2s(Vector2(xa + sh.x, y1 + sh.y))]), Color(0, 0, 0, 0.22))
		# zemin ve oturan yedekler (çatının altında, sahaya dönük)
		draw_colored_polygon(PackedVector2Array([w2s(Vector2(xa, y0)), w2s(Vector2(xb, y0)), w2s(Vector2(xb, y1)), w2s(Vector2(xa, y1))]), Color(0.22, 0.24, 0.27))
		var seat := w2s3(Vector3(xa, y0 + 1.1, 0.45))
		var sx := seat.x + 5.0
		var end_x := w2s(Vector2(xb, 0)).x - 6.0
		while sx < end_x:
			var hy := seat.y - 9.0
			draw_rect(Rect2(sx, hy + 3, 5, 7), kit.darkened(0.15))
			draw_rect(Rect2(sx + 1, hy, 3, 3), Color(0.85, 0.66, 0.5).darkened(rng.randf() * 0.5))
			sx += 8.0
		# arka duvar (kameraya bakan yüz) ve yan çerçeveler
		var bw0 := w2s3(Vector3(xa, y1, 0.0))
		var bw1 := w2s3(Vector3(xb, y1, 1.0))
		draw_rect(Rect2(Vector2(bw0.x, bw1.y), Vector2(bw1.x - bw0.x, bw0.y - bw1.y)), Color(0.15, 0.16, 0.2))
		draw_rect(Rect2(Vector2(bw0.x, bw1.y), Vector2(bw1.x - bw0.x, 1)), Color(0.45, 0.47, 0.52))
		for xx in [xa, xb]:
			draw_line(w2s3(Vector3(xx, y0, hz)), w2s3(Vector3(xx, y1, 0)), Color(0.07, 0.08, 0.11), 2.0)
		# saydam çatı (üst yüz): içerisi görünür
		var roof := PackedVector2Array([w2s3(Vector3(xa, y0, hz)), w2s3(Vector3(xb, y0, hz)), w2s3(Vector3(xb, y1, hz * 0.9)), w2s3(Vector3(xa, y1, hz * 0.9))])
		draw_colored_polygon(roof, Color(0.62, 0.8, 0.95, 0.38))
		draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[3], roof[0]]), Color(0.85, 0.9, 0.95, 0.9), 1.0)
		draw_line(roof[0], roof[1], Color(1, 1, 1, 0.95), 1.5)


func _draw_end_walls() -> void:
	var HL := Pitch.HL
	var HW := Pitch.HW
	# kale arkası: alçak duvar. Bu izdüşümde sahaya bakan yüz kenardan görünür; okunurluk
	# üst yüz (açık), kameraya bakan uç ve çime düşen gölgeyle sağlanır.
	for s in [-1.0, 1.0]:
		var x: float = s * (HL + 3.6)
		var t := 0.35
		var hgt := 0.95
		var y0 := -HW - 4.2
		var y1 := HW + 4.2
		var sh := ActorsView.SHADOW * hgt
		draw_colored_polygon(PackedVector2Array([w2s(Vector2(x, y0)), w2s(Vector2(x, y1)),
			w2s(Vector2(x + sh.x, y1 + sh.y)), w2s(Vector2(x + sh.x, y0 + sh.y))]), Color(0, 0, 0, 0.16))
		var xa := minf(x, x + s * t)
		var xb := maxf(x, x + s * t)
		var top := PackedVector2Array([w2s3(Vector3(xa, y0, hgt)), w2s3(Vector3(xb, y0, hgt)),
			w2s3(Vector3(xb, y1, hgt)), w2s3(Vector3(xa, y1, hgt))])
		draw_colored_polygon(top, Color(0.56, 0.58, 0.62))
		# kameraya bakan uç yüz (yakın uçta)
		draw_colored_polygon(PackedVector2Array([w2s3(Vector3(xa, y1, hgt)), w2s3(Vector3(xb, y1, hgt)),
			w2s3(Vector3(xb, y1, 0)), w2s3(Vector3(xa, y1, 0))]), Color(0.24, 0.26, 0.30))
		draw_line(w2s3(Vector3(xa, y0, hgt)), w2s3(Vector3(xa, y1, hgt)), Color(0.78, 0.8, 0.84), 1.0)
		draw_line(w2s3(Vector3(xb, y0, hgt)), w2s3(Vector3(xb, y1, hgt)), Color(0.07, 0.08, 0.11), 1.0)


# ---------------------------------------------------------------- tribün (parçalar StandChunk ile çizilir)

func draw_stand_part(ci: CanvasItem, xa: float, xb: float, idx: int) -> void:
	var HW := Pitch.HW
	var rng := RandomNumberGenerator.new()
	rng.seed = RngUtil.mix(_crowd_seed * 131 + idx * 9917)
	var concs := [Color(0.42, 0.44, 0.48), Color(0.46, 0.4, 0.38), Color(0.38, 0.44, 0.42)]
	var conc: Color = concs[stadium % 3]
	var seat_a := kit_a.darkened(0.25)
	var seat_b := Color(0.75, 0.75, 0.78)
	# panolar (sahaya bakan yüz): üst kenarı görünen kutu, özgün marka yazısı, çime gölge
	var by := -HW - 4.0
	var bcols := [Color(0.95, 0.82, 0.18), Color(0.16, 0.32, 0.75), Color(0.86, 0.2, 0.2), Color(0.96, 0.96, 0.96), Color(0.1, 0.55, 0.45), Color(0.12, 0.12, 0.16)]
	var pw := 9.0
	var bx := floorf(xa / pw) * pw
	while bx < xb:
		var i := int(floorf(bx / pw)) + 100
		var a := w2s3(Vector3(bx + 0.06, by, 0.0))
		var b := w2s3(Vector3(bx + pw - 0.06, by, 0.95))
		var r := Rect2(Vector2(a.x, b.y), Vector2(b.x - a.x, a.y - b.y)).abs()
		var bg: Color = bcols[i % bcols.size()]
		var fg := Color(1, 1, 1) if bg.get_luminance() < 0.5 else Color(0.08, 0.1, 0.16)
		if i % 4 == 1:
			fg = bcols[(i * 3 + 2) % bcols.size()]
			if absf(fg.get_luminance() - bg.get_luminance()) < 0.3:
				fg = Color(1, 1, 1) if bg.get_luminance() < 0.5 else Color(0.08, 0.1, 0.16)
		# çime düşen gölge (sağ-alt; tek ışık yönü)
		ci.draw_rect(Rect2(r.position.x + 5.0, r.end.y, r.size.x, 3.0), Color(0, 0, 0, 0.2))
		# üst yüz (pano kalınlığı, yukarıdan görünür) ve arka çerçeve
		var tp := w2s3(Vector3(bx, by - 0.3, 0.95))
		ci.draw_rect(Rect2(Vector2(r.position.x, tp.y), Vector2(r.size.x, r.position.y - tp.y)), Color(0.16, 0.17, 0.2))
		ci.draw_rect(Rect2(Vector2(r.position.x, tp.y), Vector2(r.size.x, 1)), Color(0.42, 0.44, 0.48))
		# ön yüz: alt kısım hafif koyu (ışık yukarıdan)
		ci.draw_rect(r, bg)
		ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.62), Vector2(r.size.x, r.size.y * 0.38)), Color(0, 0, 0, 0.12))
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.45))
		ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color(0, 0, 0, 0.4))
		ci.draw_rect(Rect2(r.position + Vector2(r.size.x - 1, 0), Vector2(1, r.size.y)), Color(0, 0, 0, 0.35))
		var name: String = BRANDS[i % BRANDS.size()]
		var tw := text_w(name)
		if tw < r.size.x - 6.0:
			pixel_text(ci, Vector2(roundf(r.get_center().x - tw * 0.5), roundf(r.get_center().y - 2.5)), name, fg)
		bx += pw
	# tribün ön duvarı: kulüp renginde bant + korkuluk
	var w0 := w2s3(Vector3(xa, STAND_Y, 0.0))
	var w1 := w2s3(Vector3(xb, STAND_Y, 1.2))
	var wall := Rect2(Vector2(w0.x, w1.y), Vector2(w1.x - w0.x, w0.y - w1.y))
	ci.draw_rect(Rect2(wall.position.x + 4.0, wall.end.y, wall.size.x, 3.0), Color(0, 0, 0, 0.18))
	ci.draw_rect(wall, conc.darkened(0.35))
	var band_c := kit_a if (xa + xb) * 0.5 < 18.0 else kit_b
	ci.draw_rect(Rect2(wall.position + Vector2(0, 3), Vector2(wall.size.x, 4)), band_c.darkened(0.2))
	ci.draw_rect(Rect2(wall.position, Vector2(wall.size.x, 2)), conc.lightened(0.2))
	# basamaklar: arkadan öne (öndeki sıra arkadakini örter)
	var dens := 0.82 if quality > 0 else 0.55
	var step := 5.0 if quality > 0 else 7.0
	for r2 in range(STAND_ROWS - 1, -1, -1):
		var yb := STAND_Y - r2 * ROW_D
		var zb := 1.2 + r2 * ROW_H
		var t0 := w2s3(Vector3(xa, yb - ROW_D, zb))     # basamak arka kenarı
		var t1 := w2s3(Vector3(xb, yb, zb))             # basamak ön kenarı
		var shade := 1.0 - 0.035 * r2                   # çatı gölgesi yukarı doğru koyulaşır
		if r2 >= STAND_ROWS - 3:
			shade -= 0.18
		var tread := Rect2(Vector2(t0.x, t0.y), Vector2(t1.x - t0.x, t1.y - t0.y + 1))
		ci.draw_rect(tread, Color(conc.r * shade, conc.g * shade, conc.b * shade))
		var riser_top := w2s3(Vector3(xa, yb, zb))
		var riser_bot := w2s3(Vector3(xa, yb, zb - ROW_H))
		ci.draw_rect(Rect2(Vector2(t0.x, riser_top.y), Vector2(t1.x - t0.x, riser_bot.y - riser_top.y + 1)), Color(conc.r * shade * 0.7, conc.g * shade * 0.7, conc.b * shade * 0.72))
		# seyirciler / koltuklar
		var x := t0.x + float((r2 * 3) % 5)
		var seat_y := t1.y - 3.0
		while x < t1.x - 3.0:
			var wx := x / PPM
			var aisle := absf(fmod(absf(wx) + 3.0, 16.0) - 8.0) < 0.7
			if aisle:
				ci.draw_rect(Rect2(x, t0.y, step, t1.y - t0.y + 1), Color(conc.r * shade * 1.12, conc.g * shade * 1.12, conc.b * shade * 1.12))
				x += step
				continue
			if rng.randf() < dens:
				var cc: Color
				var roll := rng.randf()
				var home := wx < 18.0
				if roll < 0.55:
					cc = kit_a if home else kit_b
				elif roll < 0.7:
					cc = Color(0.95, 0.95, 0.95)
				else:
					cc = Color.from_hsv(rng.randf(), 0.35 + rng.randf() * 0.4, 0.35 + rng.randf() * 0.5)
				cc = Color(cc.r * shade, cc.g * shade, cc.b * shade)
				var hy := seat_y - 6.0 - float(rng.randi() % 2)
				ci.draw_rect(Rect2(x, hy + 3.0, 4, 5), cc)
				ci.draw_rect(Rect2(x + 0.5, hy, 3, 3), Color(0.9, 0.72, 0.56).darkened(0.15 + rng.randf() * 0.5) * Color(shade, shade, shade))
				if rng.randf() < 0.06:
					# kolunu kaldıran / atkı sallayan
					ci.draw_rect(Rect2(x + 3.5, hy - 3.0, 1.5, 4), cc.lightened(0.2))
			else:
				var sc: Color = seat_a if (int(wx / 8.0) % 2 == 0) else seat_b
				ci.draw_rect(Rect2(x, seat_y - 3.0, 4, 3), Color(sc.r * shade, sc.g * shade, sc.b * shade))
			x += step
	# çatı kenarı ve gölgesi
	var roof_y := w2s3(Vector3(xa, STAND_Y - STAND_ROWS * ROW_D, 1.2 + STAND_ROWS * ROW_H + 2.2)).y
	ci.draw_rect(Rect2(Vector2(w0.x, roof_y - 10), Vector2(w1.x - w0.x, 10)), Color(0.12, 0.13, 0.16))
	ci.draw_rect(Rect2(Vector2(w0.x, roof_y), Vector2(w1.x - w0.x, 3)), Color(0.05, 0.05, 0.07, 0.6))
	# çatı direkleri
	var colx := ceilf(xa / 24.0) * 24.0
	while colx < xb:
		var c0 := w2s3(Vector3(colx, STAND_Y - 1.0, 1.2))
		ci.draw_rect(Rect2(c0.x - 1, roof_y, 3, c0.y - roof_y), Color(0.18, 0.19, 0.22))
		colx += 24.0


class StandChunk:
	extends Node2D
	var view: PitchView
	var xa := 0.0
	var xb := 0.0
	var idx := 0

	func _draw() -> void:
		view.draw_stand_part(self, xa, xb, idx)
