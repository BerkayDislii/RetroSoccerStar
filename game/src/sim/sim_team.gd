class_name SimTeam
extends RefCounted
## Maç içi takım durumu ve taktik değerleri.

var id := 0
var index := 0                 # 0 / 1
var name := ""
var short_name := ""
var colors := {}
var dir := 1                   # hücum yönü (+1: +x'e)
var formation := "4-4-2"
var players: Array[SimPlayer] = []
var bench: Array = []          # oyuncu sözlükleri
var subs_left := 5
var is_user := false
var difficulty := 2            # yapay zekâ karar kalitesi (özellik bonusu DEĞİL)

# taktikler 0..1
var press := 0.5
var line := 0.5
var width := 0.5
var directness := 0.5
var tempo := 0.5
var risk := 0.5
var cross_bias := 0.5
var long_shots := 0.4
var counter := 0.5
var dribble := 0.5
var marking := 0.5
var base_tactics := {}

# maç içi uyarlama ile değişen etkin değerler
var e_press := 0.5
var e_line := 0.5
var e_risk := 0.5
var e_tempo := 0.5

var score := 0
var stats := {
	"shots": 0, "on_target": 0, "poss": 0, "passes": 0, "pass_ok": 0, "fouls": 0,
	"corners": 0, "offsides": 0, "yellows": 0, "reds": 0, "saves": 0, "tackles": 0,
	"attacks_center": 0, "attacks_wing": 0, "crosses": 0, "long_balls": 0, "back_passes": 0,
	"through": 0, "final_third_entries": 0, "pass_seq_sum": 0, "pass_seq_n": 0, "pass_seq_max": 0,
	"dribble_out": 0, "sprint_time": 0.0, "press_time": 0.0,
	"through_ok": 0, "cross_ok": 0, "lob_ok": 0, "shots_box": 0, "shot_dist": 0.0, "goals_box": 0,
	"lost_tackle": 0, "lost_intercept": 0, "headers": 0, "first_time": 0, "blocked": 0,
	"ft_lost_tackle": 0, "ft_lost_pass": 0, "ft_keeper": 0, "ft_out": 0, "box_entries": 0, "ft_shots": 0, "ft_time": 0,
}

# yapay zekâ çalışma durumu
var ai_t := 0.0
var has_ball := false
var chaser: SimPlayer = null
var presser: SimPlayer = null
var presser2: SimPlayer = null
var def_line_a := -30.0
var off_line_a := 30.0         # rakibin ofsayt çizgisi (bu takım hücum ederken)
var transition_t := 0.0        # top kazanıldıktan sonraki kontra penceresi
var user_press := false
var seq_passes := 0
var entered_final_third := false
var in_box_flag := false


func set_tactics(t: Dictionary) -> void:
	base_tactics = t.duplicate()
	press = t.get("press", 0.5)
	line = t.get("line", 0.5)
	width = t.get("width", 0.5)
	directness = t.get("directness", 0.5)
	tempo = t.get("tempo", 0.5)
	risk = t.get("risk", 0.5)
	cross_bias = t.get("cross", 0.5)
	long_shots = t.get("long_shots", 0.4)
	counter = t.get("counter", 0.5)
	dribble = t.get("dribble", 0.5)
	marking = t.get("marking", 0.5)
	e_press = press
	e_line = line
	e_risk = risk
	e_tempo = tempo


func keeper() -> SimPlayer:
	for p in players:
		if p.is_gk and p.on_pitch:
			return p
	return null


func on_pitch_count() -> int:
	var n := 0
	for p in players:
		if p.on_pitch:
			n += 1
	return n


## Takım-göreli (a: hücum yönü, l: yanal) -> dünya
func w(a: float, l: float) -> Vector2:
	return Vector2(a * dir, l * dir)


func rel(p: Vector2) -> Vector2:
	return p * float(dir)
