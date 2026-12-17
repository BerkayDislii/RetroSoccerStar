extends Node
## Uygulama genel durumu (autoload "App").
## Sürüm bilgisi, ayarlar ve ekranlar arası geçiş burada tutulur.

const VERSION := "0.6.1"
const BUILD_STAGE := "Deneme sürümü — hareket tepkisi, iki düğmeli kontrol, kale ve çevre"

const SETTINGS_PATH := "user://settings.json"

var settings: Dictionary = {}
var debug: Dictionary = {}       # komut satırı hata ayıklama seçenekleri (--rss-anahtar=değer)
var career: Career = null        # açık kariyer (maç ekranına gidip dönerken korunur)
var career_slot := 1
var pending_result: Dictionary = {}   # oynanan kariyer maçının sonucu (kariyer ekranı işler)

const DEFAULT_SETTINGS := {
	"camera": "classic",          # classic | dynamic
	"camera_shake": 0.5,
	"camera_auto_zoom": 0.5,
	"camera_zoom": 1.0,           # 0.85 geniş .. 1.2 yakın
	"control_scheme": "simple",   # simple (2 düğme) | three (3 düğme) | classic (4 düğme)
	"match_minutes": 6.0,         # gerçek dakika (toplam maç)
	"game_speed": 1.0,            # 0.7 .. 1.4
	"dribble_assist": 2,          # 0 kapalı .. 3 yüksek
	"pass_assist": 2,
	"switch_mode": "mixed",       # auto | manual | mixed
	"difficulty": 2,              # 0 kolay .. 4 efsane
	"btn_scale": 1.0,
	"btn_opacity": 0.55,
	"btn_offset_x": 0.0,
	"btn_offset_y": 0.0,
	"vol_master": 0.8,
	"vol_crowd": 0.6,
	"vol_sfx": 1.0,
	"vol_ui": 0.6,
	"gfx_quality": 1,             # 0 düşük, 1 orta, 2 yüksek
	"show_fps": false,
}


func _ready() -> void:
	load_settings()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rss-"):
			var kv := a.substr(6).split("=", true, 1)
			debug[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if debug.has("snap"):
		get_tree().create_timer(float(debug.get("snap_t", "2.0"))).timeout.connect(func() -> void:
			get_viewport().get_texture().get_image().save_png(str(debug["snap"])))
	if debug.has("quit"):
		get_tree().create_timer(float(debug["quit"])).timeout.connect(func() -> void: get_tree().quit())


func goto_menu() -> void:
	goto_scene(load("res://src/ui/menu.gd").new())


func goto_career() -> void:
	goto_scene(load("res://src/ui/career_ui.gd").new())


func start_match(cfg: Dictionary) -> void:
	Sfx.start_match_ambience()
	goto_scene(MatchScreen.create(cfg))


func load_settings() -> void:
	settings = DEFAULT_SETTINGS.duplicate(true)
	if FileAccess.file_exists(SETTINGS_PATH):
		var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				for k in parsed.keys():
					if DEFAULT_SETTINGS.has(k) and typeof(parsed[k]) == typeof(DEFAULT_SETTINGS[k]):
						settings[k] = parsed[k]
					elif DEFAULT_SETTINGS.has(k) and parsed[k] is float and DEFAULT_SETTINGS[k] is int:
						settings[k] = int(parsed[k])


func save_settings() -> void:
	var tmp := SETTINGS_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(settings, "  "))
	f.close()
	DirAccess.rename_absolute(tmp, SETTINGS_PATH)


func goto_scene(node: Node) -> void:
	var tree := get_tree()
	var old := tree.current_scene
	tree.root.add_child(node)
	tree.current_scene = node
	if old:
		old.queue_free()
