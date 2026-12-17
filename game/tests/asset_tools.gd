extends RefCounted
## Varlık üretim araçları (başsız). Kodla üretilen özgün görseller depoya PNG olarak yazılır;
## oyun çalışırken yeniden üretilmez.

## Futbolcu atlasını üretir: tools/test.sh bake_figures [önizleme.png]
func t_bake_figures(args: Array) -> bool:
	var t0 := Time.get_ticks_msec()
	var img := FigureAtlas.bake()
	var path := ProjectSettings.globalize_path(FigureAtlas.ATLAS_PATH)
	var err := img.save_png(path)
	print("ATLAS %dx%d  süre %d ms  -> %s (%s)" % [img.get_width(), img.get_height(), Time.get_ticks_msec() - t0, path, error_string(err)])
	if args.size() > 0:
		_preview(img, str(args[0]))
	return err == OK


## Atlası takım renkleriyle birleştirip büyütülmüş önizleme çıkarır.
func _preview(img: Image, out: String) -> void:
	var anims := ["idle", "walk", "run", "sprint", "touch", "pass", "kick", "tackle", "jump", "volley", "bicycle", "slide", "down", "gk_ready", "gk_hold", "dive_l", "dive_r", "celebrate", "throw"]
	var cols := [Color(0.07, 0.08, 0.11), Color(0.9, 0.7, 0.55), Color(0.3, 0.2, 0.1), Color(0.85, 0.15, 0.15), Color(0.95, 0.95, 0.95), Color(0.85, 0.15, 0.15)]
	var C := FigureAtlas.CELL
	var D := FigureAtlas.DIRS
	var rows := 0
	for a in anims:
		rows += FigureAtlas.frames(a)
	var pv := Image.create(D * C, rows * C, false, Image.FORMAT_RGBA8)
	pv.fill(Color(0.22, 0.55, 0.25))
	var r := 0
	for a in anims:
		for fr in FigureAtlas.frames(a):
			for di in D:
				for layer in FigureAtlas.LAYERS:
					var rg := FigureAtlas.region(a, fr, di, layer)
					for y in C:
						for x in C:
							var c := img.get_pixel(int(rg.position.x) + x, int(rg.position.y) + y)
							if c.a < 0.5:
								continue
							if layer > 0:
								var k: Color = cols[layer]
								c = Color(k.r * c.r, k.g * c.g, k.b * c.b)
							pv.set_pixel(di * C + x, r * C + y, c)
			r += 1
	pv.resize(pv.get_width() * 3, pv.get_height() * 3, Image.INTERPOLATE_NEAREST)
	pv.save_png(out)
	print("önizleme -> " + out)
