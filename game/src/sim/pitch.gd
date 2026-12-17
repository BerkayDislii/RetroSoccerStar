class_name Pitch
## Saha ölçüleri (metre). Merkez orijin; x boyuna, y enine.

const HL := 52.5
const HW := 34.0
const GOAL_HW := 3.66
const GOAL_H := 2.44
const BOX_L := 16.5
const BOX_HW := 20.16
const SIX_L := 5.5
const SIX_HW := 9.16
const PEN_SPOT := 11.0
const CENTER_R := 9.15
const POST_R := 0.06


## dir yönüne hücum eden takımın KENDİ ceza sahası içinde mi?
static func in_own_box(p: Vector2, dir: int) -> bool:
	var a := p.x * dir
	return a < -HL + BOX_L and a >= -HL and absf(p.y) < BOX_HW


static func in_opp_box(p: Vector2, dir: int) -> bool:
	var a := p.x * dir
	return a > HL - BOX_L and a <= HL and absf(p.y) < BOX_HW


static func inside(p: Vector2, margin: float = 0.0) -> bool:
	return absf(p.x) <= HL - margin and absf(p.y) <= HW - margin


static func clamp_in(p: Vector2, margin: float = 0.5) -> Vector2:
	return Vector2(clampf(p.x, -HL + margin, HL - margin), clampf(p.y, -HW + margin, HW - margin))


## Rakip kaleye (dir yönündeki) göre saha değeri 0..1. Karar verme için kullanılır.
static func value(p: Vector2, dir: int) -> float:
	var a := p.x * dir
	var prog := clampf((a + HL) / (2.0 * HL), 0.0, 1.0)
	var gx := HL - a
	var d := sqrt(gx * gx + p.y * p.y)
	var cosang := gx / maxf(d, 0.01)
	return 0.04 + 0.7 * pow(prog, 1.3) + 0.46 * exp(-d / 15.0) * maxf(cosang, 0.0)
