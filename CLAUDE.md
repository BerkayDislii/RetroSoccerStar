# Retro Soccer Star — oturum notları (Claude için)

Kullanıcıyla Türkçe konuş. Proje tanımı: `Retro_Soccer_Star_Claude_Prompt.md` (kullanıcının ana talimatı).

## Yeni oturumda ilk yapılacaklar

1. `docs/DURUM.md` oku: aşama durumu, bilinen kusurlar, sıradaki işler. Projeyi **yeniden üretme**; mevcut kaynakla devam et.
2. `docs/TEST_OZETI.md` oku: ölçüm tabanı ve neyin doğrulanmadığı.
3. Araç zinciri `.toolchain/` içinde (git dışı). Yoksa `tools/setup_toolchain.sh [emu]`.

## Komutlar

- `tools/check.sh` — BÜTÜN betiklerin derleme denetimi (sınıf önbelleğini yeniler, sonra oyunu `--rss-compile` ile başsız açar). Her düzenlemeden sonra çalıştır.
- `tools/snap.sh <png> --rss-career_screen=hub|squad|player|transfers|table|club|stats|history|slots|new` — kariyer ekranı görüntüsü.
- `tools/test.sh <test> [parametre]` — başsız test (`game/tests/*.gd` içindeki `t_<ad>` işlevleri; ör. `smoke`, `trace`, `subs`, `save_store`, `shot_skill`, `career_season`, `career_long`, `career_played`, `career_cup`, `career_contracts`, `traits`, `extra_time`, `training`, `aging`, `penalty_layout`, `controls`, `response strict` (hareket tepkisi
  önce/sonra), `gestures` (dokunma / kaydırma / iptal), `idle_press 400` (hareketsiz taşıyıcıya baskı)).
- `tools/test.sh bake_figures [önizleme.png]` — futbolcu sprite atlasını (`game/assets/sprites/figures.png`)
  `FigureAtlas` tanımından yeniden üretir. Poz / izdüşüm değişince çalıştır, sonra `tools/check.sh` (içe aktarma).
- Görsel hata ayıklama seçenekleri: `--rss-cam=x,y` (kamerayı dünya noktasına kilitler), `--rss-scene=attack`
  (topu kullanıcının forvetine verir), `--rss-scene=goal` (14 m'den şut; ağ / kale çizimi),
  `--rss-auto=play` (kullanıcı takımı, otomatik pilotsuz), `--rss-dribble=1` (otomatik pilot topu daha uzun sürer), `--rss-shot_every=0.5`.
- `tools/series.py N RA RB STIL_A STIL_B [ZA ZB]` — paralel yapay zekâ maç serisi.
- `tools/run_acceptance.sh` — kabul testlerinin tamamı → `docs/test_out/`.
- `tools/run_visual.sh <klasör> <sn> --rss-auto=quick|watch` — Xvfb'de çizim + ekran görüntüsü.
- `tools/build_apk.sh [emu]`, `tools/emu.sh start|install|run|shot|airplane|stop`.
- Telefon: `.toolchain/android-sdk/platform-tools/adb install -r build/RetroSoccerStar.apk`; etkinlik
  `com.retrosoccerstar.game/com.godot.game.GodotAppLauncher`. Kare hızı: `dumpsys SurfaceFlinger --timestats -clear -enable` → `-dump`.

## Dikkat edilecekler (bu projede yaşananlar)

- GDScript'te `:=` ile Variant'tan tür çıkarımı hata verir (uyarılar hata sayılıyor); sözlük / dizi
  erişimlerinde türü açık yaz (`var x: float = d["k"]`).
- Tam ekran Control için `set_anchors_and_offsets_preset` kullan (`set_anchors_preset` boyutu sıfır bırakır).
- Rastgele üreteç tohumlarını `RngUtil.mix` ile karıştır (ardışık küçük tohumlar benzer dizi üretiyordu).
- Yeni `class_name` ekledikten sonra testten ÖNCE `tools/check.sh` çalıştır: sınıf önbelleği yenilenmeden
  başsız test hata ayıklayıcıda takılıp bekler (CPU harcamadan).
- Görünüm izdüşümü tek yerde: `PitchView.PPM / YS / ZS`; `FigureAtlas.YS / ZS` aynı olmalı (atlası yeniden üret).
- `pkill -f` ile kendi komut satırını eşleyen desen kullanma (kabuk kendini öldürür); `pkill -x` kullan.
  `pkill -x` 15 karakterden uzun süreç adlarını eşleyemez (Godot ikilisi): PID ile `kill` kullan.
- Emülatör `-gpu host` ile penceresiz çöküyor, `swiftshader_indirect` Godot gölgelendiricisini derleyemiyor;
  `tools/emu.sh` varsayılanı olan `swangle_indirect` çalışıyor.
- Denge değerleri `game/data/balance.json` içinde; koda sabit gömme. Hareket / sürme değişince
  `response strict` + `user_pass` + seri koştur (ivme yapay zekâ temposunu da değiştirir).
- Başsız testte autoload (`App`) yok: test edilen sınıflar `App`'e doğrudan değil `/root/App` düğümüyle erişmeli.
- Kariyer durumu JSON'a gider: sözlük anahtarları METİN olmalı, sayılar `int()` / `float()` ile okunmalı.
  Yüklemede tam değerli float'lar int'e çevrilir (`Career._fix`); `Array.has/erase` tür duyarlıdır.
- Rastgele sayı tüketen kariyer döngülerinde sözlükleri `Career.skeys()` ile sıralı dolaş; yoksa
  kayıt/yükleme sonrası sonuçlar değişir (tekrarlanabilirlik testi bunu yakalar).
- Kariyer dengesinde değişiklik yaptıktan sonra `career_long 20` çalıştır (güç şişmesi / bütçe patlaması burada görünür).
- Düşük gollü maçlarda küçük örneklemle (n<100) taraf / takım yanlılığı sonucu çıkarma; gürültü büyük.
- `.signing/` ve `.toolchain/` depoya girmez; sürüm anahtarını yeniden üretme (kurulu oyunun güncellenmesini bozar).

## Çalışma biçimi

- Kullanıcı aşamalı ilerleme ve dürüst raporlama istiyor: çalıştırılmayan / doğrulanmayan hiçbir şey
  tamamlanmış diye sunulmaz. Her oturum sonunda `docs/DURUM.md` ve `docs/TEST_OZETI.md` güncellenir.
- Rutin teknik kararlarda onay isteme; kapsamı etkileyen varsayımları kısa bildir.
- Oturuma dönüldüğünde: önce yarım kalan işlemi denetle, kısa durum özeti ver (çalışanlar, eksikler,
  sıradaki iş), sonra geliştirmeye devam et; yalnızca rapor yazıp durma.
- Geçmiş testleri yalnızca ilgili kod değiştiyse ya da çözülmemiş sorun varsa yeniden koştur.
- Her anlamlı aşamada telefonda denenebilir bir APK üret (`build/RetroSoccerStar.apk`); hiçbir ara
  sürümü "nihai" diye adlandırma. Konumunu, içerdiklerini ve bilinen eksiklerini belirt.
