# Retro Soccer Star

Tamamen çevrimdışı, tek oyunculu, dokunmatik kontrollü, yatay ekranlı retro Android futbol oyunu.
Kişisel proje; mağazada yayımlanmaz. Reklam, hesap, satın alma, telemetri ve Android izni yoktur.

> **Durum (2026-11-14):** Geliştirme sürümü **0.4.0** (deneme sürümü; nihai değil). Android derleme hattı kurulu ve doğrulandı;
> hızlı maç ve **kariyer** (üretilmiş 5 kademeli dünya, lig ve kupa, transfer, sözleşme, gelişim,
> yaşlanma, istatistik, kayıt) oynanabilir. Maç motoru ayarı sürüyor; gerçek kadro verisi yok.
> Ayrıntılı ve dürüst durum: [docs/DURUM.md](docs/DURUM.md) • Testler: [docs/TEST_OZETI.md](docs/TEST_OZETI.md)

## Teslim edilenler

| Ne | Nerede |
| --- | --- |
| Kurulabilir APK (telefon: arm64-v8a + armeabi-v7a) | `build/RetroSoccerStar.apk` |
| Emülatör deneme APK'sı (x86_64, aynı içerik) | `build/RetroSoccerStar-emu-x86_64.apk` |
| Oyun kaynak projesi (Godot) | `game/` |
| Derleme / test betikleri | `tools/` |
| Kullanım kılavuzu | [docs/KULLANIM_KILAVUZU.md](docs/KULLANIM_KILAVUZU.md) |
| Özellik durumu ve kalan işler | [docs/DURUM.md](docs/DURUM.md) |
| Test özeti ve ham çıktılar | [docs/TEST_OZETI.md](docs/TEST_OZETI.md), `docs/test_out/` |
| Veri sürümü ve kapsamı | [docs/VERI.md](docs/VERI.md) |

## APK bilgisi

- Paket kimliği: `com.retrosoccerstar.game` (güncellemelerde değişmez)
- Sürüm: 0.4.0 (versionCode 4)
- En düşük Android: **7.0 (API 24)**; hedef API 36
- Mimariler: arm64-v8a, armeabi-v7a (telefon APK'sı); x86_64 (emülatör APK'sı)
- İmza: APK Signature Scheme v2 + v3, bu makinede üretilmiş **kişisel, kendinden imzalı sürüm anahtarı**
  (`.signing/release.keystore`; depoya girmez). Play Store imzası değildir; telefonda "bilinmeyen kaynak"
  kurulumu izni gerekir.
- **Önemli:** `.signing/` klasörünü yedekleyin. Aynı anahtarla imzalanan yeni sürümler eskisinin üzerine
  kurulur ve kayıtlar korunur. Anahtar kaybolursa yeni APK ancak eskisi kaldırılarak kurulabilir.
- Android izni: yok. İnternet gerekmez (ilk açılış dahil).

## Telefona kurulum

1. `build/RetroSoccerStar.apk` dosyasını telefona kopyala (USB, Bluetooth vb.).
2. Dosyayı aç; istenirse "bu kaynaktan yüklemeye izin ver" seçeneğini onayla.
3. Oyun yatay açılır. İnternet ya da hesap istemez.

USB hata ayıklama açıksa bilgisayardan: `source tools/env.sh && $ADB install -r build/RetroSoccerStar.apk`

## Motor ve araç sürümleri (sabit)

| Araç | Sürüm | Kaynak |
| --- | --- | --- |
| Godot Engine | 4.7.2-stable (GL Compatibility çizici, GDScript) | github.com/godotengine/godot (SHA-512 doğrulandı) |
| Dışa aktarma şablonu | 4.7.2.stable, hazır APK şablonu (Gradle derlemesi yok) | aynı sürüm |
| OpenJDK | Temurin 17.0.21+9 | adoptium.net |
| Android SDK | platform-tools 37.0.1, build-tools 35.0.1, platform android-35, cmdline-tools 23.0 | dl.google.com |
| Emülatör (yalnızca test) | emulator 37.2.13, Android 15 (API 35) "default" x86_64 imajı | dl.google.com |

Gereksinimler Godot 4.7 resmî belgesinden doğrulandı ("Exporting for Android": OpenJDK 17,
build-tools 35.0.1, platform 35). Hazır şablonla dışa aktarımda NDK/CMake gerekmez.

## Yeniden derleme

```bash
tools/setup_toolchain.sh        # araçları .toolchain/ içine indirir (sudo gerekmez; ~2 GB)
tools/setup_toolchain.sh emu    # ek olarak emülatör + sanal ekran (test için)
tools/build_apk.sh              # build/RetroSoccerStar.apk  (telefon)
tools/build_apk.sh emu          # build/RetroSoccerStar-emu-x86_64.apk
```

Sürüm numarası üç yerde tutulur: `game/src/core/app.gd` (VERSION), `game/project.godot`
(config/version) ve `game/export_presets.cfg` (version/code, version/name).

## Testler

```bash
tools/check.sh                              # bütün betiklerin derleme denetimi
tools/test.sh smoke 1                       # tek yapay zekâ - yapay zekâ maçı
tools/series.py 56 65 65 dengeli dengeli    # paralel maç serisi (n, güç A, güç B, stil A, stil B)
tools/run_acceptance.sh                     # kabul senaryolarının tamamı -> docs/test_out/
tools/run_visual.sh /tmp/cikti 20 --rss-auto=quick   # ekran dışı çizim + otomatik pilot + ekran görüntüsü
tools/snap.sh /tmp/kadro.png --rss-career_screen=squad   # tek ekran görüntüsü (kariyer ekranları)
tools/emu.sh start|install|run|shot|airplane|stop    # emülatör
```

## Klasör yapısı

```
game/
  project.godot, export_presets.cfg
  data/balance.json        Denge parametreleri (koddan ayrı, ayarlanabilir)
  src/sim/                 Maç simülasyonu: görselden bağımsız, sabit adımlı (60 Hz), tohumlanabilir
    match_sim.gd           çekirdek: hareket, top kontrolü, müdahale, kaleci, kurallar, duran toplar
    match_ai.gd            takım şekli, pres/markaj, karar verme, kaleci, duran top yapay zekâsı
    kicks.gd               pas / ara pası / orta / şut hesapları (beceri etkileri)
    sim_ball.gd            top fiziği (yuvarlanma, sıçrama, yükseklik, falso) ve yol tahmini
    match_result.gd        maç sonucu sözleşmesi + oyuncu maç puanları
  src/career/              Kariyer: oyuncu modeli (overall, gelişim, yaşlanma), dünya ve sezon döngüsü,
                           transfer / keşif / ekonomi, hızlı maç simülasyonu, isim üreteci
  src/match/               Görsel katman: saha, piksel futbolcular, kamera, HUD, dokunmatik kontroller
  src/ui/                  Menü, ayarlar, kariyer ekranları, sonuç ekranı, ortak arayüz stili
  src/core/                Uygulama durumu/ayarlar (App), ses üretimi (Sfx), kayıt deposu (SaveStore)
  tests/                   Başsız testler (APK'ya dahil edilmez)
tools/                     Kurulum, derleme, test, emülatör betikleri
docs/                      Durum, test özeti, kılavuz, veri notları, ham test çıktıları
.toolchain/  .signing/     Yerel araçlar ve imza anahtarları (git dışı)
```
