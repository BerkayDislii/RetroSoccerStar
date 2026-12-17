class_name SimPlayer
extends RefCounted
## Maç içi futbolcu durumu. Görselden bağımsızdır.

enum St { NORMAL, KICK, SLIDE, DOWN, STUN, JUMP, DIVE, HOLD, CELEBRATE, SENT_OFF }

# kimlik
var uid: int = 0              # kalıcı oyuncu kimliği (kariyer)
var name: String = ""
var number: int = 0
var team: int = 0             # 0 / 1
var idx: int = 0              # takım içi sıra (0 = kaleci)
var gid: int = 0              # maç içi genel sıra 0..21
var is_gk: bool = false
var line: String = "M"        # G D M A
var role: String = "MC"
var slot_u: float = 0.5       # diziliş derinliği 0..1
var slot_v: float = 0.0       # diziliş yanal -1..1
var traits: Array = []
var foot: int = 1             # 1 sağ, -1 sol
var weak_foot: int = 3        # 1..5

# özellikler 0..100
var pace := 60.0
var accel := 60.0
var agility := 60.0
var control := 60.0
var passing := 60.0
var vision := 60.0
var crossing := 60.0
var finishing := 60.0
var shot_power := 60.0
var heading := 60.0
var defending := 60.0
var positioning := 60.0
var strength := 60.0
var stamina_attr := 60.0
var keeping := 20.0

# dinamik durum
var pos := Vector2.ZERO
var prev_pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := Vector2.RIGHT
var stamina := 1.0
var state: int = St.NORMAL
var state_t := 0.0
var z := 0.0                  # sıçrama/dalış yüksekliği (görsel + kafa erişimi)
var on_pitch := true

# hareket isteği (yapay zekâ ya da kullanıcı)
var want_dir := Vector2.ZERO  # 0..1 büyüklük
var want_sprint := false
var target := Vector2.ZERO
var use_target := true        # true: target'a koş; false: want_dir kullan
var arrive_slow := true

# top ilişkisi
var touch_cd := 0.0
var no_touch_t := 0.0         # vuruş sonrası topa yeniden dokunamama
var kick_buf: Dictionary = {} # bekleyen vuruş komutu
var kick_buf_t := 0.0
var offside_flag := false
var offside_pos := Vector2.ZERO

# yapay zekâ
var intent: int = 0
var decide_t := 0.0
var react_t := 0.0
var dribble_dir := Vector2.ZERO
var run_t := 0.0              # arkaya/verkaç koşusu kalan süre
var run_target := Vector2.ZERO
var mark: SimPlayer = null
var sup_target := Vector2.ZERO
var sup_valid := false
var tackle_cd := 0.0
var hold_t := 0.0
var own_t := 0.0               # topa sahip olma süresi
var last_dec := ""
var last_pass_from: SimPlayer = null

# görsel animasyon ipuçları
var anim := "idle"
var anim_t := 0.0
var kick_anim := ""           # son vuruş türü
var slide_dir := Vector2.ZERO
var dive_dir := Vector2.ZERO
var stride := 0.0             # koşu döngüsü fazı
var touch_at := -9.0          # son top sürme / ilk kontrol dokunuşunun simülasyon zamanı (yalnızca görsel)

# disiplin
var yellow := 0
var red := false

# maç istatistikleri
var minutes := 0.0
var dist_run := 0.0
var sprint_time := 0.0
var slide_done := true
var st := {
	"goals": 0, "assists": 0, "shots": 0, "on_target": 0,
	"passes": 0, "pass_ok": 0, "key_passes": 0, "tackles": 0, "tackle_ok": 0,
	"interceptions": 0, "saves": 0, "fouls": 0, "dribbles": 0, "lost": 0,
	"conceded": 0, "crosses": 0, "headers_won": 0,
}


func setup_attrs(a: Dictionary) -> void:
	pace = a.get("pace", pace)
	accel = a.get("accel", accel)
	agility = a.get("agility", agility)
	control = a.get("control", control)
	passing = a.get("passing", passing)
	vision = a.get("vision", vision)
	crossing = a.get("crossing", crossing)
	finishing = a.get("finishing", finishing)
	shot_power = a.get("shot_power", shot_power)
	heading = a.get("heading", heading)
	defending = a.get("defending", defending)
	positioning = a.get("positioning", positioning)
	strength = a.get("strength", strength)
	stamina_attr = a.get("stamina", stamina_attr)
	keeping = a.get("keeping", keeping)


func speed() -> float:
	return vel.length()


func busy() -> bool:
	return state != St.NORMAL and state != St.HOLD


func can_act() -> bool:
	return on_pitch and (state == St.NORMAL or state == St.HOLD)


func has_trait(t: String) -> bool:
	return traits.has(t)
