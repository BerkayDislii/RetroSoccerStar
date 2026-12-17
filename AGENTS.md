# Retro Soccer Star — oturum notları (Codex için)

Kullanıcıyla Türkçe konuş. Proje tanımı: `Retro_Soccer_Star_Claude_Prompt.md` (kullanıcının ana talimatı).

## Yeni oturumda ilk yapılacaklar

1. `docs/DURUM.md` oku: aşama durumu, bilinen kusurlar, sıradaki işler. Projeyi **yeniden üretme**; mevcut kaynakla devam et.
2. `docs/TEST_OZETI.md` oku: ölçüm tabanı ve neyin doğrulanmadığı.
3. Araç zinciri `.toolchain/` içinde (git dışı). Yoksa `tools/setup_toolchain.sh [emu]`.

## Komutlar

- `tools/check.sh` — BÜTÜN betiklerin derleme denetimi (sınıf önbelleğini yeniler, sonra oyunu `--rss-compile` ile başsız açar). Her düzenlemeden sonra çalıştır.
- `tools/snap.sh <png> --rss-career_screen=hub|squad|player|transfers|table|club|stats|history|slots|new` — kariyer ekranı görüntüsü.
- `tools/test.sh <test> [parametre]` — başsız test (`game/tests/*.gd` içindeki `t_<ad>` işlevleri; ör. `smoke`, `trace`, `subs`, `save_store`, `shot_skill`, `career_season`, `career_long`, `career_played`, `career_cup`, `career_contracts`, `traits`, `extra_time`, `training`, `aging`).
- `tools/series.py N RA RB STIL_A STIL_B [ZA ZB]` — paralel yapay zekâ maç serisi.
- `tools/run_acceptance.sh` — kabul testlerinin tamamı → `docs/test_out/`.
- `tools/run_visual.sh <klasör> <sn> --rss-auto=quick|watch` — Xvfb'de çizim + ekran görüntüsü.
- `tools/build_apk.sh [emu]`, `tools/emu.sh start|install|run|shot|airplane|stop`.

## Dikkat edilecekler (bu projede yaşananlar)

- GDScript'te `:=` ile Variant'tan tür çıkarımı hata verir (uyarılar hata sayılıyor); sözlük / dizi
  erişimlerinde türü açık yaz (`var x: float = d["k"]`).
- Tam ekran Control için `set_anchors_and_offsets_preset` kullan (`set_anchors_preset` boyutu sıfır bırakır).
- Rastgele üreteç tohumlarını `RngUtil.mix` ile karıştır (ardışık küçük tohumlar benzer dizi üretiyordu).
- `pkill -f` ile kendi komut satırını eşleyen desen kullanma (kabuk kendini öldürür); `pkill -x` kullan.
- Emülatör `-gpu host` ile penceresiz çöküyor, `swiftshader_indirect` Godot gölgelendiricisini derleyemiyor;
  `tools/emu.sh` varsayılanı olan `swangle_indirect` çalışıyor.
- Denge değerleri `game/data/balance.json` içinde; koda sabit gömme.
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
