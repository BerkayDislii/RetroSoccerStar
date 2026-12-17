class_name FigureAtlas
extends RefCounted
## Futbolcu sprite atlası: tanımı, üretimi ve çalışma anında bölge seçimi.
##
## Futbolcular kodla tanımlanan basit bir 3B iskeletten (eklem açıları) üretilir; iskelet saha
## ile AYNI eğik izdüşümle (PitchView.YS / ZS) piksel piksel taranır: derinlik tamponu,
## sol-üstten gelen ışıkla iki ton, parçalar arası iç kontur ve 1 piksellik dış çerçeve.
## Özgün varlıktır; başka oyunun çizimi kullanılmaz.
##
## Atlas, renk katmanlarına ayrılmıştır: 0 = sabit renkler (çerçeve, krampon, göz),
## 1 = ten, 2 = saç, 3 = forma, 4 = şort, 5 = tozluk. Maske katmanları gri tonludur;
## çalışma anında takım / oyuncu rengiyle çarpılarak (modulate) çizilir.
## Üretim: tools/test.sh bake_figures  →  res://assets/sprites/figures.png

const CELL := 32
const DIRS := 9               # 0° (sırtı kameraya, yukarı bakış) .. 180° (kameraya bakış); sol yarı aynalanır
const LAYERS := 6
const ATLAS_PATH := "res://assets/sprites/figures.png"

# görünüm izdüşümü (PitchView ile aynı)
const YS := 0.70
const ZS := 0.714

# canlandırma: ad -> [ilk satır, kare sayısı, çapa y]
const ANIMS := {
	"idle": [0, 2, 26], "walk": [2, 8, 26], "run": [10, 8, 26], "sprint": [18, 8, 26],
	"touch": [26, 2, 26], "pass": [28, 3, 26], "kick": [31, 4, 26], "tackle": [35, 2, 26],
	"jump": [37, 2, 26], "volley": [39, 2, 26], "bicycle": [41, 2, 22], "slide": [43, 2, 18],
	"down": [45, 1, 18], "gk_ready": [46, 2, 26], "gk_hold": [48, 1, 26], "dive_l": [49, 2, 17],
	"dive_r": [51, 2, 17], "celebrate": [53, 2, 26], "throw": [55, 2, 26],
}
const ROWS := 57

# malzeme kodları
const M_NONE := 0
const M_SKIN := 1
const M_HAIR := 2
const M_SHIRT := 3
const M_SHORTS := 4
const M_SOCKS := 5
const M_BOOT := 6
const M_EYE := 7
const M_OUT := 8

const LIGHT := Vector3(-0.55, -0.62, 0.56)   # ekran x, ekran y (aşağı +), kameraya doğru


# ====================================================================== çalışma anı

## Bakış yönünden [yön indeksi, aynalı mı]. facing dünya düzleminde (y ekranda aşağı).
static func dir_index(f: Vector2) -> Array:
	var a := atan2(absf(f.x), -f.y)          # 0 = yukarı, PI = aşağı (sağ yarı)
	var i := clampi(int(roundf(a / PI * (DIRS - 1))), 0, DIRS - 1)
	return [i, f.x < -0.001 and i != 0 and i != DIRS - 1]


static func region(anim: String, frame: int, dir: int, layer: int) -> Rect2:
	var a: Array = ANIMS[anim]
	var row := int(a[0]) + clampi(frame, 0, int(a[1]) - 1)
	return Rect2((layer * DIRS + dir) * CELL, row * CELL, CELL, CELL)


static func anchor_y(anim: String) -> int:
	var a: Array = ANIMS[anim]
	return int(a[2])


static func frames(anim: String) -> int:
	var a: Array = ANIMS[anim]
	return int(a[1])


# ====================================================================== üretim

var _depth := PackedFloat32Array()
var _mat := PackedByteArray()
var _tone := PackedByteArray()     # 0 açık, 1 gölge, 2 koyu
var _part := PackedInt32Array()
var _fwd := Vector3.ZERO           # dünya: bakış
var _left := Vector3.ZERO
var _anchor := Vector2.ZERO
var _facing := Vector2.ZERO


static func bake() -> Image:
	var b := FigureAtlas.new()
	return b._bake_all()


func _bake_all() -> Image:
	var img := Image.create(LAYERS * DIRS * CELL, ROWS * CELL, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for anim in ANIMS.keys():
		var a: Array = ANIMS[anim]
		var n := int(a[1])
		for fr in n:
			var pose := _pose(anim, fr, n)
			for di in DIRS:
				var ang := PI * float(di) / float(DIRS - 1)
				_render(pose, ang, Vector2(16, int(a[2])))
				_write(img, int(a[0]) + fr, di)
	return img


func _clear() -> void:
	var n := CELL * CELL
	_depth.resize(n)
	_mat.resize(n)
	_tone.resize(n)
	_part.resize(n)
	_depth.fill(-1e9)
	_mat.fill(0)
	_tone.fill(0)
	_part.fill(-1)


# ---------------------------------------------------------------- pozlar

func _base() -> Dictionary:
	return {
		"lean": 0.08, "pitch": 0.0, "roll": 0.0, "rz": 0.0, "rf": 0.0, "nod": 0.0,
		"aR": 0.0, "kR": 0.12, "bR": 0.06, "fR": 0.0,
		"aL": 0.0, "kL": 0.12, "bL": 0.06, "fL": 0.0,
		"sR": 0.05, "eR": 0.3, "cR": 0.14,
		"sL": 0.05, "eL": 0.3, "cL": 0.14,
	}


func _gait(p: Dictionary, ph: float, amp: float, knee: float, arm: float, elbow: float, lean: float, bob: float) -> void:
	p["aR"] = amp * sin(ph)
	p["kR"] = 0.12 + knee * maxf(0.0, cos(ph))
	p["aL"] = amp * sin(ph + PI)
	p["kL"] = 0.12 + knee * maxf(0.0, cos(ph + PI))
	p["fR"] = -0.25 * maxf(0.0, -sin(ph))
	p["fL"] = -0.25 * maxf(0.0, sin(ph))
	p["sR"] = -arm * sin(ph)
	p["sL"] = -arm * sin(ph + PI)
	p["eR"] = elbow
	p["eL"] = elbow
	p["lean"] = lean
	p["rz"] = bob * (absf(cos(ph)) - 0.6)


func _pose(anim: String, fr: int, n: int) -> Dictionary:
	var p := _base()
	var f := float(fr) / float(maxi(1, n - 1))
	match anim:
		"idle":
			p["kR"] = 0.16 + 0.06 * f
			p["kL"] = 0.16 + 0.06 * f
			p["aR"] = 0.06
			p["aL"] = 0.02
			p["rz"] = -0.25 * f
			p["cR"] = 0.2
			p["cL"] = 0.2
		"walk":
			_gait(p, TAU * fr / n, 0.42, 0.6, 0.32, 0.35, 0.06, 0.5)
		"run":
			_gait(p, TAU * fr / n, 0.72, 1.3, 0.6, 1.35, 0.16, 0.9)
		"sprint":
			_gait(p, TAU * fr / n, 0.95, 1.6, 0.85, 1.45, 0.3, 1.1)
		"touch":
			p["aR"] = 0.55 + 0.2 * f
			p["kR"] = 0.4 - 0.25 * f
			p["fR"] = 0.15
			p["aL"] = -0.28
			p["kL"] = 0.35
			p["cR"] = 0.35
			p["cL"] = 0.35
			p["sR"] = -0.3
			p["sL"] = 0.3
			p["eR"] = 0.9
			p["eL"] = 0.9
			p["lean"] = 0.14
		"pass":
			var pa: Array = [[0.6, 0.15, 0.05], [0.95, 0.08, -0.05], [0.35, 0.5, 0.04]]
			var q: Array = pa[fr]
			p["aR"] = q[0]
			p["kR"] = q[1]
			p["lean"] = q[2]
			p["aL"] = -0.08
			p["kL"] = 0.28
			p["cR"] = 0.55
			p["cL"] = 0.55
			p["sL"] = 0.35
			p["sR"] = -0.2
		"kick":
			var ka: Array = [[0.75, 0.08, -0.06, 0.0], [1.4, 0.04, -0.22, 0.5], [1.0, 0.45, -0.1, 0.2], [0.3, 0.75, 0.05, 0.0]]
			var q2: Array = ka[fr]
			p["aR"] = q2[0]
			p["kR"] = q2[1]
			p["lean"] = q2[2]
			p["rz"] = q2[3]
			p["aL"] = -0.12
			p["kL"] = 0.3
			p["cR"] = 0.95
			p["cL"] = 0.95
			p["sL"] = 0.5
			p["sR"] = -0.4
			p["eR"] = 0.4
			p["eL"] = 0.4
		"tackle":
			p["aR"] = 1.05 - 0.15 * f
			p["bR"] = 0.35
			p["kR"] = 0.05
			p["aL"] = -0.35
			p["kL"] = 0.75
			p["lean"] = -0.08
			p["rz"] = -1.2
			p["cR"] = 0.7
			p["cL"] = 0.7
		"jump":
			p["aR"] = 0.25
			p["aL"] = -0.1
			p["kR"] = 0.95
			p["kL"] = 0.85
			p["cR"] = 1.0
			p["cL"] = 1.0
			p["sR"] = 0.4 - 0.7 * f
			p["sL"] = 0.4 - 0.7 * f
			p["eR"] = 0.6
			p["eL"] = 0.6
			p["lean"] = -0.12 + 0.5 * f
			p["nod"] = -0.2 + 0.5 * f
		"volley":
			p["aR"] = 1.55 - 0.3 * f
			p["kR"] = 0.15 + 0.25 * f
			p["aL"] = 0.0
			p["kL"] = 0.25
			p["lean"] = -0.45 + 0.15 * f
			p["cR"] = 1.15
			p["cL"] = 1.15
			p["rz"] = 0.8
		"bicycle":
			p["pitch"] = -2.2
			p["rz"] = 2.0
			p["aR"] = 1.4 if fr == 0 else 0.5
			p["kR"] = 0.2
			p["aL"] = 0.3 if fr == 0 else 1.5
			p["kL"] = 0.9 if fr == 0 else 0.1
			p["cR"] = 1.3
			p["cL"] = 1.3
			p["eR"] = 0.2
			p["eL"] = 0.2
		"slide":
			p["pitch"] = -1.22
			p["lean"] = 0.15
			p["rz"] = -8.2
			p["aR"] = 0.05 + 0.1 * f
			p["kR"] = 0.0
			p["aL"] = 0.55
			p["kL"] = 1.5
			p["sR"] = -0.9
			p["cR"] = 0.5
			p["eR"] = 0.1
			p["sL"] = 0.6
			p["cL"] = 0.7
			p["eL"] = 0.7
		"down":
			p["pitch"] = -1.5
			p["lean"] = 0.0
			p["rz"] = -9.4
			p["aR"] = 0.15
			p["kR"] = 0.5
			p["aL"] = 0.05
			p["kL"] = 0.1
			p["cR"] = 0.7
			p["cL"] = 0.5
			p["sR"] = 0.3
		"gk_ready":
			p["aR"] = 0.3
			p["aL"] = 0.3
			p["kR"] = 0.62
			p["kL"] = 0.62
			p["bR"] = 0.2
			p["bL"] = 0.2
			p["lean"] = 0.32
			p["rz"] = -1.1 + 0.25 * f
			p["sR"] = 0.55
			p["sL"] = 0.55
			p["cR"] = 0.55 + 0.1 * f
			p["cL"] = 0.55 + 0.1 * f
			p["eR"] = 0.55
			p["eL"] = 0.55
		"gk_hold":
			p["sR"] = 1.05
			p["sL"] = 1.05
			p["cR"] = 0.25
			p["cL"] = 0.25
			p["eR"] = 1.35
			p["eL"] = 1.35
			p["lean"] = 0.15
		"dive_l", "dive_r":
			var sg := 1.0 if anim == "dive_l" else -1.0
			p["roll"] = sg * (1.0 + 0.4 * f)
			p["rz"] = -6.0
			p["lean"] = 0.0
			p["cR"] = 2.5 if sg < 0.0 else 2.2
			p["cL"] = 2.5 if sg > 0.0 else 2.2
			p["sR"] = 0.2
			p["sL"] = 0.2
			p["eR"] = 0.1
			p["eL"] = 0.1
			p["bR"] = 0.2
			p["bL"] = 0.2
			p["kR"] = 0.15
			p["kL"] = 0.35
		"celebrate":
			p["cR"] = 2.5
			p["cL"] = 2.5
			p["eR"] = 0.2
			p["eL"] = 0.2
			p["sR"] = 0.1
			p["sL"] = 0.1
			p["rz"] = 1.4 * f
			p["kR"] = 0.2 + 0.5 * f
			p["kL"] = 0.2 + 0.5 * f
			p["lean"] = -0.1
		"throw":
			p["sR"] = 2.9 - 0.9 * f
			p["sL"] = 2.9 - 0.9 * f
			p["eR"] = 1.2 - 1.0 * f
			p["eL"] = 1.2 - 1.0 * f
			p["cR"] = 0.25
			p["cL"] = 0.25
			p["lean"] = -0.25 + 0.45 * f
			p["aL"] = 0.35
			p["kL"] = 0.25
	return p


# ---------------------------------------------------------------- iskelet

## Gövde çerçevesi (ileri, sol, yukarı) → kök dönüşümü (pitch / roll pelvis çevresinde).
func _root(v: Vector3, p: Dictionary) -> Vector3:
	var pel := Vector3(0, 0, 11.2)
	var r := v - pel
	var be: float = p["pitch"]
	if be != 0.0:
		r = Vector3(r.x * cos(be) + r.z * sin(be), r.y, -r.x * sin(be) + r.z * cos(be))
	var ga: float = p["roll"]
	if ga != 0.0:
		r = Vector3(r.x, r.y * cos(ga) + r.z * sin(ga), -r.y * sin(ga) + r.z * cos(ga))
	return pel + r + Vector3(float(p["rf"]), 0.0, float(p["rz"]))


## Üst gövde öne eğilimi (pelvis çevresinde).
func _upper(v: Vector3, lean: float) -> Vector3:
	var pel := Vector3(0, 0, 11.2)
	var r := v - pel
	return pel + Vector3(r.x * cos(lean) + r.z * sin(lean), r.y, -r.x * sin(lean) + r.z * cos(lean))


func _to_world(v: Vector3) -> Vector3:
	return _fwd * v.x + _left * v.y + Vector3(0, 0, v.z)


func _proj(w: Vector3) -> Vector3:
	# x, y: hücre pikseli; z: kameraya yakınlık (büyük = önde)
	return Vector3(_anchor.x + w.x, _anchor.y + w.y * YS - w.z * ZS, w.y * ZS + w.z * YS)


func _render(p: Dictionary, ang: float, anchor: Vector2) -> void:
	_clear()
	_anchor = anchor
	_facing = Vector2(sin(ang), -cos(ang))
	_fwd = Vector3(_facing.x, _facing.y, 0.0)
	_left = Vector3(_facing.y, -_facing.x, 0.0)
	var segs: Array = []    # [A(gövde), B(gövde), yarıçap, malzeme, parça]
	var lean: float = p["lean"]
	var part := 0
	# bacaklar
	for side in [-1.0, 1.0]:
		var k := "R" if side < 0.0 else "L"
		var a: float = p["a" + k]
		var kn: float = p["k" + k]
		var ab: float = p["b" + k]
		var fp: float = p["f" + k]
		var hip := Vector3(0, side * 1.35, 10.8)
		var d1 := Vector3(sin(a) * cos(ab), side * sin(ab), -cos(a) * cos(ab))
		var knee := hip + d1 * 5.0
		var a2 := a - kn
		var d2 := Vector3(sin(a2) * cos(ab), side * sin(ab), -cos(a2) * cos(ab))
		var ankle := knee + d2 * 4.8
		var toe := ankle + Vector3(cos(a2 + fp), 0, sin(a2 + fp)) * 2.0 + Vector3(0, 0, 0.2)
		segs.append([hip, hip.lerp(knee, 0.48), 1.75, M_SHORTS, part])
		segs.append([hip.lerp(knee, 0.48), knee, 1.3, M_SKIN, part])
		part += 1
		segs.append([knee, knee.lerp(ankle, 0.2), 1.2, M_SKIN, part])
		segs.append([knee.lerp(ankle, 0.2), ankle, 1.25, M_SOCKS, part])
		part += 1
		segs.append([ankle, toe, 1.1, M_BOOT, part])
		part += 1
	# gövde, şort
	var pel := Vector3(0, 0, 11.2)
	segs.append([pel + Vector3(0, -1.25, -1.0), pel + Vector3(0, -1.25, 0.8), 2.3, M_SHORTS, part])
	segs.append([pel + Vector3(0, 1.25, -1.0), pel + Vector3(0, 1.25, 0.8), 2.3, M_SHORTS, part])
	var torso_part := part + 1
	segs.append([_upper(pel + Vector3(0, -1.15, 1.3), lean), _upper(pel + Vector3(0, -1.35, 6.3), lean), 2.4, M_SHIRT, torso_part])
	segs.append([_upper(pel + Vector3(0, 1.15, 1.3), lean), _upper(pel + Vector3(0, 1.35, 6.3), lean), 2.4, M_SHIRT, torso_part])
	segs.append([_upper(pel + Vector3(0.45, 0, 1.6), lean), _upper(pel + Vector3(0.35, 0, 6.0), lean), 2.5, M_SHIRT, torso_part])
	part += 2
	# boyun, baş
	segs.append([_upper(pel + Vector3(0, 0, 7.0), lean), _upper(pel + Vector3(0, 0, 8.9), lean), 1.15, M_SKIN, part])
	part += 1
	var nod: float = p["nod"]
	var head := _upper(pel + Vector3(0.35 + nod * 1.6, 0, 11.7), lean)
	# kollar
	for side2 in [-1.0, 1.0]:
		var k2 := "R" if side2 < 0.0 else "L"
		var sw: float = p["s" + k2]
		var ab2: float = p["c" + k2]
		var el: float = p["e" + k2]
		var sh := pel + Vector3(0, side2 * 3.25, 7.2)
		var d3 := Vector3(sin(sw) * cos(ab2), side2 * sin(ab2), -cos(sw) * cos(ab2))
		var elb := sh + d3 * 3.6
		var sw2 := sw + el
		var d4 := Vector3(sin(sw2) * cos(ab2), side2 * sin(ab2), -cos(sw2) * cos(ab2))
		var hand := elb + d4 * 3.3
		part += 1
		segs.append([_upper(sh, lean), _upper(sh.lerp(elb, 0.55), lean), 1.3, M_SHIRT, part])
		segs.append([_upper(sh.lerp(elb, 0.55), lean), _upper(elb, lean), 1.0, M_SKIN, part])
		part += 1
		segs.append([_upper(elb, lean), _upper(hand, lean), 0.95, M_SKIN, part])
		segs.append([_upper(hand, lean), _upper(hand, lean), 1.1, M_SKIN, part])
	part += 1
	for s in segs:
		var a3: Vector3 = _proj(_to_world(_root(s[0], p)))
		var b3: Vector3 = _proj(_to_world(_root(s[1], p)))
		_capsule(a3, b3, float(s[2]), int(s[3]), int(s[4]))
	var hc := _proj(_to_world(_root(head, p)))
	_head(hc, 3.05, part)
	_finish()


func _capsule(a: Vector3, b: Vector3, r: float, mat: int, part: int) -> void:
	var x0 := maxi(0, int(floorf(minf(a.x, b.x) - r - 1.0)))
	var x1 := mini(CELL - 1, int(ceilf(maxf(a.x, b.x) + r + 1.0)))
	var y0 := maxi(0, int(floorf(minf(a.y, b.y) - r - 1.0)))
	var y1 := mini(CELL - 1, int(ceilf(maxf(a.y, b.y) + r + 1.0)))
	var abx := b.x - a.x
	var aby := b.y - a.y
	var l2 := abx * abx + aby * aby
	var r2 := r * r
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var px := x + 0.5
			var py := y + 0.5
			var t := 0.0
			if l2 > 0.0001:
				t = clampf(((px - a.x) * abx + (py - a.y) * aby) / l2, 0.0, 1.0)
			var cx := a.x + abx * t
			var cy := a.y + aby * t
			var ox := px - cx
			var oy := py - cy
			var d2 := ox * ox + oy * oy
			if d2 > r2:
				continue
			var nz := sqrt(r2 - d2)
			var dep := lerpf(a.z, b.z, t) + nz
			var i := y * CELL + x
			if dep <= _depth[i]:
				continue
			_depth[i] = dep
			_mat[i] = mat
			_part[i] = part
			var lit := (ox * LIGHT.x + oy * LIGHT.y + nz * LIGHT.z) / r
			_tone[i] = 0 if lit > 0.12 else 1


func _head(c: Vector3, r: float, part: int) -> void:
	var r2 := r * r
	for y in range(maxi(0, int(c.y - r - 1.0)), mini(CELL - 1, int(c.y + r + 1.0)) + 1):
		for x in range(maxi(0, int(c.x - r - 1.0)), mini(CELL - 1, int(c.x + r + 1.0)) + 1):
			var ox := x + 0.5 - c.x
			var oy := y + 0.5 - c.y
			var d2 := ox * ox + oy * oy
			if d2 > r2:
				continue
			var nd := sqrt(r2 - d2)
			var dep := c.z + nd
			var i := y * CELL + x
			if dep <= _depth[i]:
				continue
			# görünüm normalinden dünya normali (izdüşüm bir dönmedir)
			var nx := ox / r
			var ny := oy / r
			var nn := nd / r
			var wy := ny * YS + nn * ZS
			var wz := -ny * ZS + nn * YS
			var fwd := nx * _facing.x + wy * _facing.y
			var lat := nx * _left.x + wy * _left.y
			var m := M_SKIN
			if wz > 0.5 or (fwd < -0.22 and wz > -0.5) or (fwd < 0.12 and wz > 0.3):
				m = M_HAIR
			elif fwd > 0.55 and absf(lat) > 0.18 and absf(lat) < 0.62 and wz > -0.05 and wz < 0.32:
				m = M_EYE
			_depth[i] = dep
			_mat[i] = m
			_part[i] = part
			var lit := (ox * LIGHT.x + oy * LIGHT.y + nd * LIGHT.z) / r
			_tone[i] = 0 if lit > 0.12 else 1


## İç kontur (öndeki parçanın arkasındaki piksel koyulaşır) ve dış çerçeve.
func _finish() -> void:
	var n := CELL * CELL
	var dark := PackedByteArray()
	dark.resize(n)
	dark.fill(0)
	for y in CELL:
		for x in CELL:
			var i := y * CELL + x
			if _mat[i] == M_NONE:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var xx: int = x + o.x
				var yy: int = y + o.y
				if xx < 0 or yy < 0 or xx >= CELL or yy >= CELL:
					continue
				var j := yy * CELL + xx
				if _mat[j] != M_NONE and _part[j] != _part[i] and _depth[j] > _depth[i] + 1.6:
					dark[i] = 1
					break
	for i in n:
		if dark[i] == 1:
			_tone[i] = 2
	var out := PackedByteArray()
	out.resize(n)
	out.fill(0)
	for y in CELL:
		for x in CELL:
			var i := y * CELL + x
			if _mat[i] != M_NONE:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var xx: int = x + o.x
				var yy: int = y + o.y
				if xx >= 0 and yy >= 0 and xx < CELL and yy < CELL and _mat[yy * CELL + xx] != M_NONE and _mat[yy * CELL + xx] != M_OUT:
					out[i] = 1
					break
	for i in n:
		if out[i] == 1:
			_mat[i] = M_OUT


func _write(img: Image, row: int, di: int) -> void:
	var tones := [1.0, 0.74, 0.52]
	for y in CELL:
		for x in CELL:
			var i := y * CELL + x
			var m := _mat[i]
			if m == M_NONE:
				continue
			var layer := 0
			var c := Color(0, 0, 0, 1)
			var tv: float = tones[_tone[i]]
			match m:
				M_OUT:
					c = Color(0.07, 0.08, 0.11, 1)
				M_BOOT:
					c = Color(0.16, 0.16, 0.19) if _tone[i] == 0 else Color(0.07, 0.07, 0.09)
				M_EYE:
					c = Color(0.12, 0.08, 0.07)
				M_SKIN:
					layer = 1
				M_HAIR:
					layer = 2
				M_SHIRT:
					layer = 3
				M_SHORTS:
					layer = 4
				M_SOCKS:
					layer = 5
			if layer > 0:
				c = Color(tv, tv, tv, 1)
			img.set_pixel((layer * DIRS + di) * CELL + x, row * CELL + y, c)
