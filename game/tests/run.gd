extends SceneTree
## Başsız (headless) test koşucusu.
## Kullanım: godot --headless --path game -s res://tests/run.gd -- <test> [parametreler]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var name: String = args[0] if args.size() > 0 else "smoke"
	var ok := true
	var found := false
	for f in ["res://tests/match_tests.gd", "res://tests/scenario_tests.gd", "res://tests/career_tests.gd", "res://tests/asset_tools.gd", "res://tests/response_tests.gd"]:
		if not ResourceLoader.exists(f):
			continue
		var T = load(f).new()
		if T.has_method("t_" + name):
			ok = T.call("t_" + name, args.slice(1))
			found = true
			break
	if not found:
		print("Bilinmeyen test: ", name)
		ok = false
	quit(0 if ok else 1)
