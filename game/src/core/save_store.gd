class_name SaveStore
extends RefCounted
## Kesintiye dayanıklı kayıt deposu (kariyer kayıtları için depolama katmanı).
##
## Her kayıt yuvası bir klasördür:  <kök>/slot_<n>/
##   current.json    son kayıt
##   previous.json   bir önceki sağlam kayıt (current bozulursa buna dönülür)
##   current.json.tmp  yazma sırasında geçici dosya
##   backups/<ad>.json  elle alınan yedekler
##
## Yazma sırası: geçici dosyaya yaz → geri oku ve sağlamasını doğrula → current'ı previous yap →
## geçiciyi current yap. Herhangi bir adımda kesilirse en az bir sağlam kayıt yerinde kalır.
## Zarf: {format, version, saved_at, checksum (payload JSON'unun SHA-256'sı), payload}

const FORMAT := "rss-save"
const CURRENT_VERSION := 1

var root := "user://saves"
## Sürüm yükseltmeleri: {eski_sürüm: Callable(payload) -> payload (bir üst sürüm)}
var migrations: Dictionary = {}
var current_version := CURRENT_VERSION
var last_error := ""


func _init(root_dir: String = "user://saves") -> void:
	root = root_dir


func slot_dir(slot: int) -> String:
	return "%s/slot_%d" % [root, slot]


func _path(slot: int, name: String) -> String:
	return "%s/%s" % [slot_dir(slot), name]


func _ensure(slot: int) -> bool:
	var d := slot_dir(slot) + "/backups"
	if DirAccess.dir_exists_absolute(d):
		return true
	return DirAccess.make_dir_recursive_absolute(d) == OK


static func _envelope(payload: Dictionary, version: int) -> String:
	var body := JSON.stringify(payload)
	var env := {"format": FORMAT, "version": version, "saved_at": int(Time.get_unix_time_from_system()),
		"checksum": body.sha256_text(), "payload_json": body}
	return JSON.stringify(env)


## Dosyayı okur ve doğrular. Dönen: {ok, payload, version, saved_at, error}
func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "dosya yok"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "açılamadı"}
	var txt := f.get_as_text()
	f.close()
	var js := JSON.new()
	if js.parse(txt) != OK or not (js.data is Dictionary):
		return {"ok": false, "error": "bozuk zarf"}
	var env: Dictionary = js.data
	if env.get("format", "") != FORMAT or not env.has("payload_json") or not env.has("checksum"):
		return {"ok": false, "error": "tanınmayan biçim"}
	var body: String = env["payload_json"]
	if body.sha256_text() != env["checksum"]:
		return {"ok": false, "error": "sağlama tutmuyor"}
	var pj := JSON.new()
	if pj.parse(body) != OK or not (pj.data is Dictionary):
		return {"ok": false, "error": "bozuk içerik"}
	var version := int(env.get("version", 0))
	if version > current_version:
		return {"ok": false, "newer": true, "error": "kayıt daha yeni bir oyun sürümüne ait (v%d > v%d)" % [version, current_version]}
	var payload: Dictionary = pj.data
	# sürüm yükseltme (dosyaya dokunmadan, bellekte)
	var v := version
	while v < current_version:
		if not migrations.has(v):
			return {"ok": false, "error": "v%d için yükseltme yolu yok" % v}
		payload = (migrations[v] as Callable).call(payload)
		v += 1
	return {"ok": true, "payload": payload, "version": version, "upgraded": version != current_version,
		"saved_at": int(env.get("saved_at", 0))}


## Kaydı yazar. Başarısız olursa mevcut kayıtlar olduğu gibi kalır.
## fail_after: test için kesinti benzetimi ("tmp" = geçici dosyadan sonra dur, "rotate" = eski kayıt kaydırıldıktan sonra dur)
func write(slot: int, payload: Dictionary, fail_after: String = "") -> bool:
	last_error = ""
	if not _ensure(slot):
		last_error = "klasör oluşturulamadı"
		return false
	var cur := _path(slot, "current.json")
	var prev := _path(slot, "previous.json")
	var tmp := cur + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_error = "geçici dosya açılamadı"
		return false
	f.store_string(_envelope(payload, current_version))
	f.flush()
	f.close()
	var chk := read_file(tmp)
	if not chk["ok"]:
		last_error = "yazılan dosya doğrulanamadı: " + str(chk["error"])
		DirAccess.remove_absolute(tmp)
		return false
	if fail_after == "tmp":
		return false
	if FileAccess.file_exists(cur):
		# yalnızca sağlam bir current, previous'ın yerini alabilir
		if read_file(cur)["ok"]:
			if DirAccess.rename_absolute(cur, prev) != OK:
				last_error = "önceki kayıt kaydırılamadı"
				return false
		else:
			DirAccess.remove_absolute(cur)
	if fail_after == "rotate":
		return false
	if DirAccess.rename_absolute(tmp, cur) != OK:
		last_error = "kayıt yerine konamadı"
		return false
	return true


## Kaydı yükler: önce current, bozuksa previous. Dönen: {ok, payload, source, recovered, error}
func read(slot: int) -> Dictionary:
	var a := read_file(_path(slot, "current.json"))
	if a["ok"]:
		a["source"] = "current"
		a["recovered"] = false
		return a
	if a.get("newer", false):
		return a     # daha yeni sürümün kaydı: eski kayda sessizce dönme
	var b := read_file(_path(slot, "previous.json"))
	# yazma, eski kayıt kaydırıldıktan sonra kesildiyse doğrulanmış geçici dosya daha yenidir
	var c := read_file(_path(slot, "current.json.tmp"))
	if c["ok"] and (not b["ok"] or int(c["saved_at"]) >= int(b["saved_at"])):
		c["source"] = "tmp"
		c["recovered"] = true
		c["current_error"] = a["error"]
		return c
	if b["ok"]:
		b["source"] = "previous"
		b["recovered"] = true
		b["current_error"] = a["error"]
		return b
	return {"ok": false, "error": "kayıt okunamadı (son: %s, önceki: %s)" % [a["error"], b["error"]]}


func exists(slot: int) -> bool:
	return FileAccess.file_exists(_path(slot, "current.json")) or FileAccess.file_exists(_path(slot, "previous.json"))


func delete_slot(slot: int) -> void:
	var d := slot_dir(slot)
	for n in ["current.json", "previous.json", "current.json.tmp"]:
		if FileAccess.file_exists(d + "/" + n):
			DirAccess.remove_absolute(d + "/" + n)
	for b in list_backups(slot):
		DirAccess.remove_absolute(d + "/backups/" + b)


## Yuva özeti (menü için): {slot, exists, saved_at, meta}
func summary(slot: int) -> Dictionary:
	if not exists(slot):
		return {"slot": slot, "exists": false}
	var r := read(slot)
	if not r["ok"]:
		return {"slot": slot, "exists": true, "ok": false, "error": r["error"]}
	return {"slot": slot, "exists": true, "ok": true, "saved_at": r["saved_at"], "recovered": r["recovered"],
		"meta": (r["payload"] as Dictionary).get("meta", {})}


# ---------------------------------------------------------------- yedekler

func backup(slot: int, name: String = "") -> String:
	var r := read(slot)
	if not r["ok"]:
		last_error = str(r["error"])
		return ""
	if name == "":
		name = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	_ensure(slot)
	var dst := "%s/backups/%s.json" % [slot_dir(slot), name]
	if not export_to(slot, dst):
		return ""
	return name


func list_backups(slot: int) -> Array:
	var out: Array = []
	var d := DirAccess.open(slot_dir(slot) + "/backups")
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".json"):
			out.append(f)
	out.sort()
	return out


func restore(slot: int, backup_file: String) -> bool:
	return import_from(slot, "%s/backups/%s" % [slot_dir(slot), backup_file])


## Kaydı herhangi bir yerel dosyaya dışa aktarır (yerel yedek).
func export_to(slot: int, path: String) -> bool:
	var r := read(slot)
	if not r["ok"]:
		last_error = str(r["error"])
		return false
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		last_error = "hedef açılamadı"
		return false
	f.store_string(_envelope(r["payload"], current_version))
	f.close()
	return read_file(path)["ok"]


## Yerel dosyadan geri yükler. Dosya doğrulanmadan mevcut kayda dokunulmaz.
func import_from(slot: int, path: String) -> bool:
	var r := read_file(path)
	if not r["ok"]:
		last_error = "yedek geçersiz: " + str(r["error"])
		return false
	return write(slot, r["payload"])
