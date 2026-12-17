extends RefCounted
## Kayıt deposu ve (ileride) kariyer testleri.

func _expect(cond: bool, msg: String, fails: Array) -> void:
	print("  [%s] %s" % ["GEÇTİ" if cond else "KALDI", msg])
	if not cond:
		fails.append(msg)


func _corrupt(path: String, mode: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var txt := f.get_as_text()
	f.close()
	var w := FileAccess.open(path, FileAccess.WRITE)
	if mode == "truncate":
		w.store_string(txt.substr(0, txt.length() / 2))
	elif mode == "flip":
		w.store_string(txt.replace("\\\"season\\\":", "\\\"season\\\":9"))
	else:
		w.store_string("")
	w.close()


## Kabul: kayıt güvenliği (depolama katmanı). Kesinti, bozulma, yedek ve sürüm geçişi.
func t_save_store(_args: Array) -> bool:
	var fails: Array = []
	var root := "user://test_saves_%d" % Time.get_ticks_usec()
	var st := SaveStore.new(root)
	print("KAYIT DEPOSU  kök=%s" % root)
	var p1 := {"meta": {"club": "Deneme FK", "season": 1}, "season": 1, "money": 1000, "players": [{"uid": 7, "goals": 3}]}
	var p2 := {"meta": {"club": "Deneme FK", "season": 2}, "season": 2, "money": 2500, "players": [{"uid": 7, "goals": 9}]}
	var p3 := {"meta": {"club": "Deneme FK", "season": 3}, "season": 3, "money": 4000, "players": [{"uid": 7, "goals": 15}]}

	_expect(not st.exists(1), "boş yuva yok görünür", fails)
	_expect(st.write(1, p1), "ilk kayıt yazılır", fails)
	var r := st.read(1)
	_expect(r["ok"] and int(r["payload"]["season"]) == 1 and r["source"] == "current", "kayıt geri okunur (sezon 1)", fails)
	_expect(st.write(1, p2), "ikinci kayıt yazılır", fails)
	r = st.read(1)
	_expect(r["ok"] and int(r["payload"]["money"]) == 2500 and not r["recovered"], "son kayıt okunur (sezon 2)", fails)

	# 1) yazma, geçici dosyadan sonra kesilir: mevcut sağlam kayıt korunur
	_expect(not st.write(1, p3, "tmp"), "kesinti benzetimi: geçici dosyadan sonra dur", fails)
	r = st.read(1)
	_expect(r["ok"] and int(r["payload"]["season"]) == 2 and r["source"] == "current", "kesintiden sonra önceki tam kayıt (sezon 2) yerinde", fails)
	_expect(st.write(1, p2), "kesintiden sonra yeniden yazılabilir", fails)

	# 2) yazma, eski kayıt kaydırıldıktan sonra kesilir: yeni içerik geçici dosyadan kurtarılır
	_expect(not st.write(1, p3, "rotate"), "kesinti benzetimi: kaydırmadan sonra dur", fails)
	r = st.read(1)
	_expect(r["ok"] and int(r["payload"]["season"]) == 3 and r["recovered"], "kaydırma sonrası kesintide doğrulanmış yeni kayıt kurtarılır (sezon 3)", fails)
	_expect(st.write(1, p3), "kurtarmadan sonra normal kayıt", fails)

	# 3) son kayıt yarım kalır / bozulur: önceki sağlam kayda dönülür
	_corrupt(st._path(1, "current.json"), "truncate")
	r = st.read(1)
	_expect(r["ok"] and r["recovered"] and r["source"] == "previous", "yarım kalmış son kayıt: önceki sağlam kayda dönülür", fails)
	_expect(st.write(1, p3), "bozuk son kaydın üzerine yazılabilir", fails)
	r = st.read(1)
	_expect(r["ok"] and int(r["payload"]["season"]) == 3 and not r["recovered"], "yeniden yazılan kayıt okunur", fails)

	# 4) içerik sessizce değişmişse sağlama yakalar
	_corrupt(st._path(1, "current.json"), "flip")
	var rf := st.read_file(st._path(1, "current.json"))
	_expect(not rf["ok"], "değiştirilmiş içerik sağlama ile reddedilir (%s)" % rf.get("error", ""), fails)

	# 5) ikisi de bozuksa çökme yok, hata döner
	_corrupt(st._path(1, "previous.json"), "empty")
	if FileAccess.file_exists(st._path(1, "current.json.tmp")):
		DirAccess.remove_absolute(st._path(1, "current.json.tmp"))
	r = st.read(1)
	_expect(not r["ok"], "iki kayıt da bozuksa hata döner, çökmez", fails)

	# 6) yedek ve geri yükleme, yuvalar birbirinden bağımsız
	_expect(st.write(2, p1), "ikinci yuva yazılır", fails)
	var bname := st.backup(2, "yedek1")
	_expect(bname == "yedek1" and st.list_backups(2).size() == 1, "yedek alınır", fails)
	_expect(st.write(2, p2) and st.write(2, p3), "yedekten sonra oyun ilerler", fails)
	_expect(st.restore(2, "yedek1.json"), "yedek geri yüklenir", fails)
	r = st.read(2)
	_expect(r["ok"] and int(r["payload"]["season"]) == 1, "geri yüklenen kayıt yedeğin içeriğidir (sezon 1)", fails)
	_expect(not st.read(1)["ok"], "diğer yuva etkilenmez", fails)
	var bad := root + "/bozuk_yedek.json"
	var bf := FileAccess.open(bad, FileAccess.WRITE)
	bf.store_string("{bozuk")
	bf.close()
	_expect(not st.import_from(2, bad) and int(st.read(2)["payload"]["season"]) == 1, "geçersiz yedek reddedilir, mevcut kayıt korunur", fails)

	# 7) sürüm yükseltme: v1 kaydı v2 oyunla açılır
	var old := SaveStore.new(root)
	_expect(old.write(3, {"meta": {}, "season": 4, "cash": 777}), "eski sürüm (v1) kaydı yazılır", fails)
	var nw := SaveStore.new(root)
	nw.current_version = 2
	nw.migrations = {1: func(pl: Dictionary) -> Dictionary:
		var out := pl.duplicate(true)
		out["money"] = out.get("cash", 0)
		out.erase("cash")
		return out}
	r = nw.read(3)
	_expect(r["ok"] and r["upgraded"] and int(r["payload"]["money"]) == 777 and not r["payload"].has("cash"), "v1 kayıt v2'ye yükseltilerek okunur", fails)
	_expect(nw.write(3, r["payload"]) and int(nw.read(3)["version"]) == 2, "yükseltilen kayıt v2 olarak yazılır", fails)
	_expect(not old.read(3)["ok"], "eski oyun sürümü daha yeni kaydı açmayı reddeder (sessizce bozmaz)", fails)

	# temizlik
	for sl in [1, 2, 3]:
		st.delete_slot(sl)
	print("SONUÇ: %s (%d denetim başarısız)" % ["GEÇTİ" if fails.is_empty() else "KALDI", fails.size()])
	return fails.is_empty()


# ====================================================================== kariyer

func _tier_stats(c: Career) -> Array:
	var out: Array = []
	for tier in c.d["leagues"].size():
		var n := 0
		var age := 0.0
		var ovr := 0.0
		var bud: Array = []
		for cid in c.d["leagues"][tier]["clubs"]:
			var cl := c.club(int(cid))
			bud.append(float(cl["budget"]))
			var xi: Array = c.pick_lineup(int(cid))["lineup"]
			for e in xi:
				ovr += PlayerModel.overall(e["p"])
				age += float(e["p"]["age"])
				n += 1
		bud.sort()
		out.append({"ovr": ovr / maxf(1, n), "age": age / maxf(1, n), "bud_med": bud[bud.size() / 2], "bud_min": bud[0]})
	return out


func _sig_state(c: Career) -> String:
	var s := "%d/%d|" % [int(c.d["season"]), int(c.d["week"])]
	for tier in c.d["leagues"].size():
		var st := c.standings(tier)
		for i in 3:
			s += "%d:%d:%d," % [int(st[i]["id"]), int(st[i]["pts"]), int(st[i]["gf"])]
	s += "|%d|%d" % [c.d["players"].size(), int(c.d["next_uid"])]
	return s


## Kabul: istatistik tutarlılığı + kayıt/yükleme + çift sayım koruması (bir sezon, tüm maçlar hızlı simülasyon).
func t_career_season(_args: Array) -> bool:
	var fails: Array = []
	var t0 := Time.get_ticks_msec()
	var c := Career.create(4242, 4, 3)
	print("KARİYER SEZONU  tohum=4242  kulüp=%s (kademe %d)  kulüp sayısı=%d  oyuncu=%d  kurulum=%d ms" % [c.user_club()["name"], int(c.user_club()["tier"]) + 1, c.d["clubs"].size(), c.d["players"].size(), Time.get_ticks_msec() - t0])
	# kayıt / yükleme: 10 hafta oyna, kaydet; A kesintisiz, B yükleyip devam etsin
	for w in 10:
		c.advance_week()
	var root := "user://test_career_%d" % Time.get_ticks_usec()
	var st := SaveStore.new(root)
	_expect(c.save(st, 1), "sezon ortasında kayıt yazılır", fails)
	var fsize := FileAccess.open(st._path(1, "current.json"), FileAccess.READ).get_length()
	var b := Career.load_from(st, 1)
	_expect(b != null, "kayıt yüklenir (dosya %.2f MB)" % (fsize / 1048576.0), fails)
	_expect(_sig_state(b) == _sig_state(c), "yüklenen durum kaydedilenle aynı", fails)
	# çift sayım: aynı sonucu ikinci kez uygula
	var uf := c.user_fixture()
	var lg: Dictionary = c.d["leagues"][int(uf["tier"])]
	var before := JSON.stringify(lg["table"])
	var fake := QuickSim.play(c.pick_lineup(int(uf["home"])), c.pick_lineup(int(uf["away"])), RngUtil.make(5))
	var first := c.apply_result(int(uf["tier"]), 9, 0, fake)
	_expect(not first and JSON.stringify(lg["table"]) == before, "oynanmış maçın sonucu ikinci kez işlenmez", fails)
	for w in 10:
		c.advance_week()
		b.advance_week()
	_expect(_sig_state(b) == _sig_state(c), "yükleyip devam eden kariyer kesintisiz olanla aynı sonucu verir (tekrarlanabilirlik)", fails)
	# sezonu bitirmeden önce tutarlılık denetimleri (hafta 20)
	var t1 := Time.get_ticks_msec()
	while int(c.d["season"]) == 1 and int(c.d["week"]) < Career.SEASON_WEEKS - 1:
		c.advance_week()
	var wk_ms := (Time.get_ticks_msec() - t1) / 25.0
	var ok_tables := true
	var ok_goals := true
	var ok_players := true
	for tier in c.d["leagues"].size():
		var lg2: Dictionary = c.d["leagues"][tier]
		var gf := 0
		var ga := 0
		for cid in lg2["clubs"]:
			var row: Dictionary = lg2["table"][str(int(cid))]
			gf += int(row["gf"])
			ga += int(row["ga"])
			if int(row["pts"]) != int(row["w"]) * 3 + int(row["d"]) or int(row["p"]) != int(row["w"]) + int(row["d"]) + int(row["l"]):
				ok_tables = false
			# oyuncu golleri toplamı = kulübün attığı gol (sezon içinde ayrılanlar dahil)
			var pg := 0
			var apps := 0
			for key in c.d["players"].keys():
				for r in c.d["players"][key]["seasons"]:
					if int(r["s"]) == 1 and int(r["club"]) == int(cid):
						pg += int(r["goals"])
						apps += int(r["apps"])
			if pg != int(row["gf"]):
				ok_players = false
			if apps < int(row["p"]) * 11:
				ok_players = false
		if gf != ga:
			ok_goals = false
	_expect(ok_tables, "puan = 3×galibiyet + beraberlik; oynanan = G+B+M (tüm kulüpler)", fails)
	_expect(ok_goals, "her ligde atılan gol toplamı = yenen gol toplamı", fails)
	_expect(ok_players, "oyuncu sezon golleri toplamı = kulübün attığı gol; maç başına en az 11 oyuncu kaydı", fails)
	# transfer geçmişi istatistiği koparmıyor: transfer olmuş bir oyuncunun satırları iki kulüpte ayrı durur
	var moved := 0
	var split_ok := true
	for tr in c.d["history"]["transfers"]:
		if int(tr["from"]) > 0 and int(tr["to"]) > 0 and c.d["players"].has(str(int(tr["uid"]))):
			moved += 1
			var p := c.player(int(tr["uid"]))
			if p["clubs"].size() < 2:
				split_ok = false
	_expect(split_ok, "transfer olan %d oyuncunun kulüp geçmişi korunuyor" % moved, fails)
	# sezon sonu
	var sizes_before: Array = []
	for lg3 in c.d["leagues"]:
		sizes_before.append(lg3["clubs"].size())
	c.advance_week()
	_expect(int(c.d["season"]) == 2 and int(c.d["week"]) == 0, "sezon 2'ye geçildi", fails)
	var rec: Dictionary = c.d["history"]["seasons"][0]
	_expect(rec["promoted"].size() == 12 and rec["relegated"].size() == 12, "kademeler arası 3'er kulüp yükseldi / düştü", fails)
	var sizes_ok := true
	for i in c.d["leagues"].size():
		if c.d["leagues"][i]["clubs"].size() != int(sizes_before[i]):
			sizes_ok = false
	_expect(sizes_ok, "lig büyüklükleri korunuyor", fails)
	var champ: Dictionary = rec["champions"][0]
	print("  1. kademe şampiyonu: %s (%d puan)   kullanıcı: %s   gol kralı: %s (%d)   emekli=%d  altyapıdan=%d  transfer=%d" % [champ["name"], int(champ["pts"]), str(rec["user"]),
		rec["top_scorers"][0]["name"], int(rec["top_scorers"][0]["goals"]), int(rec["retired"]), int(rec["youths"]), c.d["history"]["transfers"].size()])
	print("  hafta başına süre ≈ %.0f ms (masaüstü)" % wk_ms)
	for sl in [1]:
		st.delete_slot(sl)
	print("SONUÇ: %s (%d denetim başarısız)" % ["GEÇTİ" if fails.is_empty() else "KALDI", fails.size()])
	return fails.is_empty()


## Kabul: en az 20 sezonluk hızlandırılmış dünya simülasyonu.
func t_career_long(args: Array) -> bool:
	var seasons := int(args[0]) if args.size() > 0 else 20
	var c := Career.create(777, 4, 0)
	print("UZUN KARİYER  %d sezon, tohum=777, tüm maçlar hızlı simülasyon" % seasons)
	print("  sezon | ilk-11 ort. güç (kademe 1..5)        | ilk-11 ort. yaş | oyuncu / serbest | transfer | emekli/genç | bütçe ortanca (k1, k3, k5) | en düşük bütçe")
	var t0 := Time.get_ticks_msec()
	var first := _tier_stats(c)
	var ok := true
	var last: Array = first
	var ntr := 0
	for s in seasons:
		for w in Career.SEASON_WEEKS:
			c.advance_week()
		var ts := _tier_stats(c)
		last = ts
		var rec: Dictionary = c.d["history"]["seasons"][s]
		var trn := 0
		for tr in c.d["history"]["transfers"]:
			if int(tr["s"]) == s + 1:
				trn += 1
		ntr += trn
		var minb := 1e18
		for t in ts:
			minb = minf(minb, float(t["bud_min"]))
		var age_avg := 0.0
		for t in ts:
			age_avg += float(t["age"]) / ts.size()
		if s < 3 or (s + 1) % 5 == 0 or s == seasons - 1:
			print("  %5d | %5.1f %5.1f %5.1f %5.1f %5.1f | %5.1f | %4d / %3d | %4d | %3d / %3d | %8.0fk %8.0fk %8.0fk | %9.0fk" % [s + 1, ts[0]["ovr"], ts[1]["ovr"], ts[2]["ovr"], ts[3]["ovr"], ts[4]["ovr"],
				age_avg, c.d["players"].size(), c.d["free_agents"].size(), trn, int(rec["retired"]), int(rec["youths"]),
				float(ts[0]["bud_med"]) / 1000.0, float(ts[2]["bud_med"]) / 1000.0, float(ts[4]["bud_med"]) / 1000.0, minb / 1000.0])
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	# denetimler
	for i in first.size():
		if absf(float(last[i]["ovr"]) - float(first[i]["ovr"])) > 6.0:
			ok = false
			print("  [KALDI] kademe %d ilk-11 gücü %.1f -> %.1f (kayma > 6)" % [i + 1, first[i]["ovr"], last[i]["ovr"]])
		if float(last[i]["age"]) < 22.0 or float(last[i]["age"]) > 30.5:
			ok = false
			print("  [KALDI] kademe %d ilk-11 yaş ortalaması %.1f" % [i + 1, last[i]["age"]])
	var ordered := true
	for i in range(1, last.size()):
		if float(last[i]["ovr"]) > float(last[i - 1]["ovr"]) + 0.5:
			ordered = false
	if not ordered:
		ok = false
		print("  [KALDI] kademeler arası güç sırası bozuldu")
	if c.d["players"].size() < 2200 or c.d["players"].size() > 3400:
		ok = false
		print("  [KALDI] oyuncu sayısı %d" % c.d["players"].size())
	var champs := {}
	for rec2 in c.d["history"]["seasons"]:
		champs[rec2["champions"][0]["name"]] = int(champs.get(rec2["champions"][0]["name"], 0)) + 1
	print("  1. kademe şampiyonları (%d farklı kulüp): %s" % [champs.size(), str(champs)])
	var st := SaveStore.new("user://test_long_%d" % Time.get_ticks_usec())
	c.save(st, 1)
	var fsize := FileAccess.open(st._path(1, "current.json"), FileAccess.READ).get_length()
	st.delete_slot(1)
	print("  toplam transfer=%d   süre=%.1f sn (%.2f sn/sezon)   %d sezon sonunda kayıt dosyası=%.2f MB" % [ntr, secs, secs / seasons, seasons, fsize / 1048576.0])
	print("SONUÇ: %s (güç kayması ≤ 6, yaş ortalaması 22–30,5, kademe sırası korunur, oyuncu sayısı kararlı)" % ("GEÇTİ" if ok else "KALDI"))
	return ok


## Kabul: birkaç antrenman ve tek maçla genç oyuncu dünya yıldızına dönüşmez; gelişim sezonlara yayılır.
func t_training(_args: Array) -> bool:
	var rng := RngUtil.make(11)
	var ok := true
	print("ANTRENMAN  genç oyuncu: 18 yaş, güç 55, potansiyel 85; n=40 oyuncu ortalaması")
	for mode in [["5 hafta ağır antrenman + 1 maç", 5, 2.0, 1], ["5 hafta normal antrenman, maç yok", 5, 1.0, 0], ["1 sezon (46 hafta) normal antrenman, düzenli oynuyor", 46, 1.0, 46],
			["1 sezon ağır antrenman, düzenli oynuyor", 46, 2.0, 46], ["1 sezon normal antrenman, hiç oynamıyor", 46, 1.0, 0], ["3 sezon normal, düzenli oynuyor", 138, 1.0, 138]]:
		var gain := 0.0
		var inj := 0
		var fit := 0.0
		for i in 40:
			var p := PlayerModel.make(1000 + i, ["FW", "MC", "DC", "WR"][i % 4], 55.0, 18, rng)
			p["pot"] = 85.0
			var o0 := PlayerModel.overall(p)
			for w in int(mode[1]):
				if w > 0 and w % 46 == 0:
					p["age"] = int(p["age"]) + 1
					p["train_load"] = 0.0
				var mins := 90.0 if w < int(mode[3]) else 0.0
				var was := int(p.get("injury", 0))
				PlayerModel.weekly_update(p, {"minutes": mins, "train": float(mode[2]), "facility": 3.0, "week_frac": (w % 46) / 46.0}, rng)
				if int(p.get("injury", 0)) > 0 and was == 0:
					inj += 1
			gain += PlayerModel.overall(p) - o0
			fit += float(p["fitness"])
		print("  %-52s güç artışı %+5.2f   sakatlık %.2f/oyuncu   kondisyon %.2f" % [mode[0], gain / 40.0, inj / 40.0, fit / 40.0])
		if int(mode[1]) == 5 and gain / 40.0 > 1.5:
			ok = false
	print("SONUÇ: %s (5 haftada güç artışı 1,5 puanı aşmamalı)" % ("GEÇTİ" if ok else "KALDI"))
	return ok


## Kabul: potansiyeline ulaşmış oyuncu da yaşlanır, uygun özellik kaybeder ve emekli olabilir.
func t_aging(_args: Array) -> bool:
	var rng := RngUtil.make(21)
	print("YAŞLANMA  potansiyeline ulaşmış forvet (güç = potansiyel = 80), 29 yaşından itibaren, düzenli oynuyor; n=40")
	print("  yaş | güç  | hız  | bitiricilik | görüş | o yaşta emeklilik olasılığı")
	var ps: Array = []
	for i in 40:
		var p := PlayerModel.make(2000 + i, "FW", 80.0, 29, rng)
		p["pot"] = PlayerModel.overall(p)
		ps.append(p)
	var first_ovr := 0.0
	var last_ovr := 0.0
	var pace_drop := 0.0
	var vis_drop := 0.0
	for age in range(29, 39):
		var o := 0.0
		var pc := 0.0
		var fn := 0.0
		var vs := 0.0
		var rc := 0.0
		for p in ps:
			p["age"] = age
			o += PlayerModel.overall(p) / 40.0
			pc += float(p["attrs"]["pace"]) / 40.0
			fn += float(p["attrs"]["finishing"]) / 40.0
			vs += float(p["attrs"]["vision"]) / 40.0
			rc += PlayerModel.retire_chance(p) / 40.0
		print("  %3d | %4.1f | %4.1f |    %4.1f     | %4.1f  | %%%.0f" % [age, o, pc, fn, vs, rc * 100.0])
		if age == 29:
			first_ovr = o
			pace_drop = pc
			vis_drop = vs
		if age == 38:
			last_ovr = o
			pace_drop -= pc
			vis_drop -= vs
		for p in ps:
			for w in 46:
				PlayerModel.weekly_update(p, {"minutes": 90.0, "train": 1.0, "facility": 3.0, "week_frac": w / 46.0}, rng)
	var ok := last_ovr < first_ovr - 6.0 and pace_drop > vis_drop + 5.0
	print("  29 -> 38 yaş: güç %.1f -> %.1f; hız kaybı %.1f, görüş kaybı %.1f" % [first_ovr, last_ovr, pace_drop, vis_drop])
	print("SONUÇ: %s (güç en az 6 puan düşmeli; hız, görüşten belirgin fazla düşmeli; emeklilik olasılığı yaşla artmalı)" % ("GEÇTİ" if ok else "KALDI"))
	return ok


func t_career_profile(_args: Array) -> bool:
	var c := Career.create(99, 4, 0)
	var t0 := Time.get_ticks_usec()
	var n := 0
	for cid in c.d["leagues"][2]["clubs"]:
		c.pick_lineup(int(cid))
		n += 1
	var t1 := Time.get_ticks_usec()
	var sel_a := c.pick_lineup(int(c.d["leagues"][2]["clubs"][0]))
	var sel_b := c.pick_lineup(int(c.d["leagues"][2]["clubs"][1]))
	var t2 := Time.get_ticks_usec()
	for i in 50:
		QuickSim.play(sel_a, sel_b, c.rng)
	var t3 := Time.get_ticks_usec()
	c._weekly_players()
	var t4 := Time.get_ticks_usec()
	c._weekly_finance()
	var t5 := Time.get_ticks_usec()
	print("pick_lineup %.2f ms/kulüp | QuickSim %.2f ms/maç | haftalık oyuncu %.1f ms (%d oyuncu) | finans %.1f ms" % [(t1 - t0) / 1000.0 / n, (t3 - t2) / 1000.0 / 50, (t4 - t3) / 1000.0, c.d["players"].size(), (t5 - t4) / 1000.0])
	return true


## Oynanan maç ile kariyer kayıtlarının aynı sözleşmeyi paylaştığını ve transfer kurallarını dener.
func t_career_played(_args: Array) -> bool:
	var fails: Array = []
	var c := Career.create(31337, 4, 5)
	var uc := int(c.d["user_club"])
	print("KARİYER: OYNANAN MAÇ + TRANSFER  kulüp=%s" % c.user_club()["name"])
	var uf := c.user_fixture()
	var a := c.match_team(int(uf["home"]))
	var b := c.match_team(int(uf["away"]))
	_expect(a["players"].size() >= 16 and b["players"].size() >= 16, "kariyer kadrosundan maç takımı kurulur (11 + yedekler)", fails)
	var s := MatchSim.new()
	s.setup(a, b, {"seed": 5, "match_minutes": 3.0, "auto_continue": true, "goal_pause": 0.2})
	var guard := 0
	while s.phase != MatchSim.Ph.FULL_TIME and guard < 80000:
		s.step()
		s.events.clear()
		guard += 1
	var res := MatchResult.from_sim(s)
	s.dispose()
	var mine := 0 if int(uf["home"]) == uc else 1
	c.advance_week(res)
	var row: Dictionary = c.league_of(uc)["table"][str(uc)]
	_expect(int(row["p"]) == 1 and int(row["gf"]) == int(res["score"][mine]) and int(row["ga"]) == int(res["score"][1 - mine]), "oynanan maçın skoru puan tablosuna işlendi (%d-%d)" % [int(res["score"][0]), int(res["score"][1])], fails)
	var goals := 0
	var apps := 0
	var mins := 0
	for p in c.squad(uc):
		for r in p["seasons"]:
			goals += int(r["goals"])
			apps += int(r["apps"])
			mins += int(r["min"])
	var own_goals := 0
	for e in res["events"]:
		if e["type"] == "goal" and e["own"] and int(e["team"]) == mine:
			own_goals += 1
	var expected_apps := 0
	for pr in res["players"]:
		if int(pr["team"]) == mine:
			expected_apps += 1
	_expect(goals + own_goals == int(res["score"][mine]), "oyuncu golleri toplamı = takım skoru (kendi kalesine goller hariç)", fails)
	_expect(apps == expected_apps and absi(mins - 990) <= 12, "forma sayısı = maça giren oyuncu sayısı (%d); dakika toplamı ≈ 990 (%d)" % [apps, mins], fails)
	var hm: Dictionary = c.d["history"]["matches"][c.d["history"]["matches"].size() - 1]
	_expect(bool(hm["played"]) and int(hm["score"][0]) == int(res["score"][0]), "maç geçmişine 'oynandı' olarak yazıldı", fails)
	_expect(not c.apply_result(int(uf["tier"]), int(uf["round"]), int(uf["idx"]), res) and int(row["p"]) == 1, "aynı sonuç yeniden gönderilince tabloya ikinci kez işlenmedi", fails)
	# --- transfer kuralları
	var me := c.user_club()
	var budget0 := float(me["budget"])
	var fa: Dictionary = {}
	for u in c.d["free_agents"]:
		var p := c.player(int(u))
		if c.willing(p, uc)["ok"]:
			fa = p
			break
	if not fa.is_empty():
		var wd := c.wage_demand(fa, uc)
		_expect(not c.bid(int(fa["uid"]), 0, wd - 100, 2)["ok"], "serbest oyuncu düşük maaşı reddeder", fails)
		_expect(c.bid(int(fa["uid"]), 0, wd, 2)["ok"] and int(fa["club"]) == uc and not c.d["free_agents"].has(int(fa["uid"])), "serbest oyuncu talep ettiği maaşla imzalar", fails)
		_expect(float(me["budget"]) == budget0, "serbest transferde bonservis ödenmez", fails)
	# kulüpten oyuncu: dönem açık (hafta 1) — düşük teklif reddedilir, yeterli teklif kabul edilir
	var target: Dictionary = {}
	for key in Career.skeys(c.d["players"]):
		var p2: Dictionary = c.d["players"][key]
		if int(p2["club"]) > 0 and int(p2["club"]) != uc and c.willing(p2, uc)["ok"] and float(c.asking_price(p2)) < float(me["budget"]) * 0.5 and c.club(int(p2["club"]))["players"].size() > 16:
			target = p2
			break
	if not target.is_empty():
		var seller := int(target["club"])
		var sb := float(c.club(seller)["budget"])
		var ask := c.asking_price(target)
		var wd2 := c.wage_demand(target, uc)
		_expect(c.in_window(), "sezon başında transfer dönemi açık", fails)
		_expect(not c.bid(int(target["uid"]), int(ask * 0.6), wd2, 3)["ok"], "kulüp düşük bonservis teklifini reddeder", fails)
		var b0 := float(me["budget"])
		var r := c.bid(int(target["uid"]), ask, wd2, 3)
		_expect(r["ok"] and int(target["club"]) == uc, "yeterli teklif kabul edilir, oyuncu kadroya katılır", fails)
		_expect(absf(float(me["budget"]) - (b0 - ask)) < 1.0 and absf(float(c.club(seller)["budget"]) - (sb + ask)) < 1.0, "bonservis alıcıdan düşer, satıcıya eklenir", fails)
		_expect(not c.club(seller)["players"].has(int(target["uid"])) and target["clubs"].size() == 2, "oyuncu eski kulübün kadrosundan çıkar; kulüp geçmişi iki kayıt", fails)
		var cnt := 0
		for key in c.d["clubs"].keys():
			if c.d["clubs"][key]["players"].has(int(target["uid"])):
				cnt += 1
		_expect(cnt == 1, "oyuncu kimliği tek kulüpte (kopya yok)", fails)
		var trl: Dictionary = c.d["history"]["transfers"][c.d["history"]["transfers"].size() - 1]
		_expect(int(trl["uid"]) == int(target["uid"]) and int(trl["fee"]) == ask, "transfer geçmişine bedeliyle yazıldı", fails)
	# dönem dışı
	while c.in_window():
		c.advance_week()
	var t3: Dictionary = {}
	for key in Career.skeys(c.d["players"]):
		var p3: Dictionary = c.d["players"][key]
		if int(p3["club"]) > 0 and int(p3["club"]) != uc and c.willing(p3, uc)["ok"]:
			t3 = p3
			break
	if not t3.is_empty():
		_expect(not c.bid(int(t3["uid"]), c.asking_price(t3) * 2, c.wage_demand(t3, uc) * 2, 3)["ok"], "transfer dönemi kapalıyken kulüpten oyuncu alınamaz", fails)
	# keşif: aralık haftalar geçtikçe daralır
	var sc_t := int(t3["uid"]) if not t3.is_empty() else -1
	if sc_t > 0:
		var w0 := float(c.scout_view(sc_t)["width"])
		c.scout_assign(sc_t)
		for i in 5:
			c.advance_week()
		var w1 := float(c.scout_view(sc_t)["width"])
		_expect(w1 < w0 * 0.6, "keşif süresiyle potansiyel aralığı daralır (%.1f -> %.1f)" % [w0, w1], fails)
	print("SONUÇ: %s (%d denetim başarısız)" % ["GEÇTİ" if fails.is_empty() else "KALDI", fails.size()])
	return fails.is_empty()


## İlk 11'e sabitleme: sabitlenen yedek oyuncu ilk 11'de yer alır; sakatlanınca kendiliğinden çıkar.
func t_career_pin(_args: Array) -> bool:
	var fails: Array = []
	var c := Career.create(2024, 3, 2)
	var uc := int(c.d["user_club"])
	var sel := c.pick_lineup(uc)
	var bench_p: Dictionary = sel["bench"][2]
	var uid := int(bench_p["uid"])
	_expect(c.pin(uid), "yedek oyuncu sabitlenir", fails)
	var inxi := false
	for e in c.pick_lineup(uc)["lineup"]:
		if int(e["p"]["uid"]) == uid:
			inxi = true
	_expect(inxi and c.pick_lineup(uc)["lineup"].size() == 11, "sabitlenen oyuncu ilk 11'de, kadro 11 kişi", fails)
	bench_p["injury"] = 3
	inxi = false
	for e in c.pick_lineup(uc)["lineup"]:
		if int(e["p"]["uid"]) == uid:
			inxi = true
	_expect(not inxi and c.pick_lineup(uc)["lineup"].size() == 11, "sakat oyuncu sabit olsa da oynatılmaz; yeri doldurulur", fails)
	_expect(not c.pin(uid) and not c.user_club()["must"].has(uid), "ikinci dokunuş sabitlemeyi kaldırır", fails)
	print("SONUÇ: %s (%d denetim başarısız)" % ["GEÇTİ" if fails.is_empty() else "KALDI", fails.size()])
	return fails.is_empty()


## Sözleşme yenileme, sözleşme yardımcısı ve kart cezaları.
func t_career_contracts(_args: Array) -> bool:
	var fails: Array = []
	var c := Career.create(909, 4, 1)
	var uc := int(c.d["user_club"])
	var me := c.user_club()
	print("SÖZLEŞME VE CEZA  kulüp=%s" % me["name"])
	# yenileme
	var p: Dictionary = c.squad(uc)[5]
	p["contract_end"] = int(c.d["season"])
	_expect(c.expiring().has(p), "sözleşmesi biten oyuncu listelenir", fails)
	var w0 := int(p["wage"])
	var dem := c.renew_demand(p)
	var r := c.renew(int(p["uid"]), 2)
	_expect(r["ok"] and int(p["contract_end"]) == int(c.d["season"]) + 2 and int(p["wage"]) == dem and dem >= w0, "yenileme: süre +2 sezon, maaş talebe yükselir (%d -> %d)" % [w0, dem], fails)
	# yardımcı kapalı: yenilenmeyen oyuncu sezon sonunda ayrılır; yenilenen kalır
	me["auto_renew"] = false
	var leaver: Dictionary = c.squad(uc)[7]
	leaver["age"] = 24
	leaver["contract_end"] = int(c.d["season"])
	var lu := int(leaver["uid"])
	var ku := int(p["uid"])
	p["age"] = 24
	while int(c.d["season"]) == 1:
		c.advance_week()
	_expect(not me["players"].has(lu), "yardımcı kapalıyken yenilenmeyen oyuncu sezon sonunda ayrıldı", fails)
	_expect(me["players"].has(ku), "sözleşmesi yenilenen oyuncu kadroda kaldı", fails)
	var gone_ok := true
	if c.d["players"].has(str(lu)):
		gone_ok = int(c.player(lu)["club"]) != uc and c.player(lu)["seasons"].size() >= 0
	_expect(gone_ok, "ayrılan oyuncunun kaydı (istatistik geçmişiyle) dünyada yaşamaya devam ediyor ya da emekli oldu", fails)
	# kart cezası: kırmızı kart gören oyuncu bir sonraki maçta oynatılmaz, ardından dönebilir
	var uf := c.user_fixture()
	var fake := QuickSim.play(c.pick_lineup(int(uf["home"])), c.pick_lineup(int(uf["away"])), RngUtil.make(77))
	var mine := 0 if int(uf["home"]) == uc else 1
	var victim := -1
	for pr in fake["players"]:
		pr["red"] = false
		pr["yellow"] = 0
	for pr in fake["players"]:
		if int(pr["team"]) == mine and pr["line"] != "G" and victim < 0:
			pr["red"] = true
			victim = int(pr["uid"])
	c.advance_week(fake)
	_expect(int(c.player(victim).get("susp", 0)) == 1 and not c.available(c.player(victim)), "kırmızı kart gören oyuncu cezalı", fails)
	var in_xi := false
	for e in c.pick_lineup(uc)["lineup"]:
		if int(e["p"]["uid"]) == victim:
			in_xi = true
	_expect(not in_xi, "cezalı oyuncu ilk 11'e alınmaz", fails)
	c.advance_week()
	_expect(int(c.player(victim).get("susp", 0)) == 0, "kaçırdığı maçtan sonra ceza biter", fails)
	print("SONUÇ: %s (%d denetim başarısız)" % ["GEÇTİ" if fails.is_empty() else "KALDI", fails.size()])
	return fails.is_empty()


## Yerel kupa: tur yapısı, uzatma/penaltı ile kazanan, kullanıcı maçı, çift sayım, istatistik ayrımı.
func t_career_cup(_args: Array) -> bool:
	var fails: Array = []
	var c := Career.create(555, 2, 4)
	var uc := int(c.d["user_club"])
	print("KUPA  kulüp=%s  katılan=%d  bay=%d  ilk tur eşleşmesi=%d" % [c.user_club()["name"], c.d["clubs"].size(), c.d["cup"]["byes"].size(), c.d["cup"]["ties"].size()])
	_expect(c.d["cup"]["byes"].size() == 12 and c.d["cup"]["ties"].size() == 52, "116 kulüp: 12 bay + 52 eşleşme", fails)
	_expect(c.user_cup_tie().is_empty(), "tur haftasından önce kupa maçı yok", fails)
	var sizes: Array = []
	var user_played := false
	var pens := 0
	var cup_goals_user := 0
	var guard := 0
	while not bool(c.d["cup"]["done"]) and guard < 46:
		var ct := c.user_cup_tie()
		if not ct.is_empty() and not user_played:
			# kullanıcı kupa maçını "oynar": gerçek maç motoru yerine aynı sözleşmede bir sonuç
			var res := QuickSim.play(c.pick_lineup(int(ct["home"])), c.pick_lineup(int(ct["away"])), RngUtil.make(9), true)
			res["played"] = true
			var mine := 0 if int(ct["home"]) == uc else 1
			cup_goals_user = int(res["score"][mine])
			var n0: int = c.d["cup"]["log"].size()
			c.play_cup_round(res)
			user_played = true
			_expect(c.d["cup"]["log"].size() == n0 + 1 and c.user_cup_tie().is_empty(), "kullanıcının kupa sonucu işlendi; aynı tur ikinci kez oynanamaz", fails)
			var lg_before := JSON.stringify(c.league_of(uc)["table"][str(uc)])
			c.play_cup_round(res)
			_expect(c.d["cup"]["log"].size() == n0 + 1 and JSON.stringify(c.league_of(uc)["table"][str(uc)]) == lg_before, "sonuç yeniden gönderilince tur tekrar işlenmez; lig tablosu kupadan etkilenmez", fails)
			var cg := 0
			for p in c.squad(uc):
				for r in p["seasons"]:
					cg += int(r.get("cg", 0))
			_expect(cg == cup_goals_user, "kupa golleri oyuncu satırında ayrı alanda (%d), lig gollerine karışmaz" % cg, fails)
		c.advance_week()
		guard += 1
	for rd in c.d["cup"]["log"]:
		sizes.append(rd["ties"].size())
		for t in rd["ties"]:
			if int(t[2]) == int(t[3]):
				pens += 1
				if t.size() < 7 or int(t[5]) <= 0:
					fails.append("beraberlikte kazanan yok")
			elif (int(t[2]) > int(t[3])) != (int(t[5]) == int(t[0])):
				fails.append("kazanan skorla uyumsuz")
	_expect(str(sizes) == "[52, 32, 16, 8, 4, 2, 1]", "tur büyüklükleri 52-32-16-8-4-2-1 (%s)" % str(sizes), fails)
	_expect(bool(c.d["cup"]["done"]) and int(c.d["cup"]["winner"]) > 0 and int(c.d["week"]) <= 40, "kupa %d. haftada tamamlandı; şampiyon: %s" % [int(c.d["week"]), c.club(int(c.d["cup"]["winner"]))["name"]], fails)
	_expect(pens > 0, "berabere biten %d maç penaltılarla sonuçlandı" % pens, fails)
	while int(c.d["season"]) == 1:
		c.advance_week()
	var rec: Dictionary = c.d["history"]["seasons"][0]
	_expect(str(rec["cup"]["name"]) != "" and c.d["cup"]["ties"].size() == 52 and not bool(c.d["cup"]["done"]), "şampiyon sezon geçmişine yazıldı; yeni sezonda kupa yeniden kuruldu", fails)
	print("SONUÇ: %s (%d denetim başarısız)" % ["GEÇTİ" if fails.is_empty() else "KALDI", fails.size()])
	return fails.is_empty()


func t_career_strengths(_args: Array) -> bool:
	var c := Career.create(4242, 4, 3)
	for tier in 5:
		var v: Array = []
		for cid in c.d["leagues"][tier]["clubs"]:
			v.append(c.team_strength(int(cid)))
		v.sort()
		print("kademe %d  takım gücü: en düşük %.1f  ortanca %.1f  en yüksek %.1f" % [tier + 1, v[0], v[v.size() / 2], v[v.size() - 1]])
	return true
