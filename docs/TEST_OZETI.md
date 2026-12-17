# Test özeti

Son güncelleme: **2026-12-06** (0.6.1 telefon testi; 0.6.0 hareket / kontrol / kale testleri: 2026-12-02) • Ham çıktılar: `docs/test_out/` • Paket günlüğü: `docs/test_out/_ozet.log`

Hangi sürümde ölçüldüğü her bölümde yazılıdır. Sonraki sürümlerde yalnızca ilgili kod değiştiyse
testler yeniden koşturulur; değişmeyen testlerin eski sonucu geçerli sayılır ve burada öyle belirtilir.

## Ortam

| | |
| --- | --- |
| Geliştirme makinesi | Linux Mint 22.3, x86_64, 16 çekirdek |
| Başsız testler | Godot 4.7.2 `--headless`, sabit tohumlar; `tools/run_acceptance.sh` |
| Görsel test | Xvfb sanal ekran + Mesa llvmpipe (yazılımsal GL), 1200×540 |
| Android | **Emülatör**: Android 15 (API 35) "default" x86_64 imajı, Pixel 6 profili (1080×2400), KVM, ANGLE/SwiftShader yazılımsal çizim |
| Gerçek cihaz | **OnePlus 15R (CPH2769)**: 2026-11-22 tarihinde 0.4.0 ARM64 kurulumu, açılış ve ana menü doğrulandı; oynanış testi bekliyor. |

## 1. Android hattı ve çevrimdışı çalışma (emülatör, uçak modu açık)

| Deneme | Sürüm | Sonuç |
| --- | --- | --- |
| APK üretimi (hazır şablon, Gradle'sız) | her sürüm | Geçti: telefon APK'sı ~52,6 MB (arm64-v8a + armeabi-v7a), emülatör APK'sı ~28,1 MB (x86_64) |
| İmza doğrulaması (`apksigner verify`) | her sürüm | Geçti: v2 + v3, tek imzacı (kişisel anahtar) |
| Paket bilgisi (`aapt2`) | her sürüm | `com.retrosoccerstar.game`, minSdk 24, targetSdk 36, **izin sayısı 0** |
| Taze kurulum, uçak modunda ilk açılış | 0.2.0 | Geçti: menü açıldı, `RSS_BOOT_OK`, betik hatası yok |
| Menü → Hızlı Maç → maç başlatma (dokunmayla) | 0.2.0 | Geçti |
| Joystick sürükleme + aynı anda düğme dokunuşu (`adb input`) | 0.2.0 | Geçti (ekran görüntüsünde joystick konumu ve düğme tepkisi) |
| Duraklatma menüsü; arka plana alıp geri dönme | 0.2.0 | Geçti: maç kendiliğinden duraklatıldı, süreç yaşadı, "Devam et" ile sürdü |
| Baştan sona maç (izleme kipi, 6 dk ayarı) | 0.2.0 | Geçti: devre arası, ikinci yarı, maç sonu ekranı (kadrolar + maç puanları). İlk yarı yazılımsal çizim yüzünden ağır çekimde geçti |
| Aynı anahtarla güncelleme kurulumu (`adb install -r`) | 0.2.0 → 0.3.0 | Geçti: kaldırmadan kuruldu; **kariyer kaydı güncellemeden sonra yerinde** |
| Yeni kariyer oluşturma (kademe + kulüp seçimi) | 0.3.0 | Geçti: kulüp merkezi açıldı |
| Hafta simüle etme → otomatik kayıt → uygulamayı zorla kapatma → yeniden açma | 0.3.0 | Geçti: yuva ekranında "Sezon 1, hafta 2" kaydı geri geldi |
| Kayıttan devam → kariyerden **maçı oyna** | 0.3.0 | Geçti: maç kariyer kadrolarıyla başladı |
| Kadro ekranı (sezon istatistikleriyle) | 0.3.0 | Geçti |
| Türkçe karakterler | 0.2.0 | Geçti |

**Doğrulanamayanlar (2026-11-14 emülatör oturumu; sonraki telefon kurulumu aşağıda):** gerçek telefonda kurulum ve performans; 60 FPS; ısınma / pil; donanımsal çoklu
dokunma; farklı ekran oranları ve çentikler; ses (emülatör sessiz çalıştırıldı); sistemin uygulamayı
arka planda sonlandırması; armeabi-v7a / arm64 ikilileri (emülatör x86_64 ikilisini çalıştırdı, oyun
içeriği aynıdır); kariyerden oynanan maçın emülatörde sonuna kadar oynanıp sonucun kaydedilmesi (bu
adım başsız testte doğrulandı: `career_played`).

## 2. Oynanış hattı (ekran dışı çizim)

- Otomatik pilot gerçek `InputEventScreenTouch` / `ScreenDrag` olayları üretir: joystick (parmak 0)
  basılıyken düğmeler (parmak 1) kullanılır. 1,6 dakikalık maç baştan sona oynandı; devre arası, maç
  sonu ve sonuç ekranı görüntülendi; betik hatası yok. (0.2.0)
- Taktik / değişiklik paneli ve kariyer ekranlarının tamamı (yuvalar, yeni kariyer, merkez, kadro,
  oyuncu, transfer, puan durumu, fikstür, tesisler, istatistik, geçmiş, sezon özeti) ekran dışı
  çizimle açıldı; çalışma zamanı hatası yok. (0.3.0)
- Bunlar **hattı** doğrular; oyun **hissini** doğrulamaz (insan testi yapılmadı).

## 3. Kabul senaryoları — maç motoru (0.3.0 kodu)

Hepsi otomatik ve tekrarlanabilir. "n" hücre başına deneme sayısıdır.

| Alan | Test | Koşullar | Sonuç |
| --- | --- | --- | --- |
| Koşu yoluna orta | `cross_lead` | n=60; ortacı orta 70; forvet hızı 50/70/90; ön direk / penaltı noktası / arka direk koşusu | **Geçti.** Savunmasız temas %67–92; kafa yüksekliğinde ortalama sapma −0,65…+0,65 m (sistematik arkaya düşme yok; arkaya düşen %0–23). Savunmacılı temas %27–83. |
| Şut becerisi | `shot_skill` | n=200; güç 0,7; uzak köşe; kaleci 65; bitiricilik 60'a karşı 80 | **Geçti.** İsabet 10 m: %59,5 → %70,5; 16 m: %45 → %59,5; 22 m: %38 → %48,5; 28 m: %35,5 → %42,5. Gol 10 m: %40 → %57,5; 16 m: %17,5 → %23,5. Koşarken (7 m/sn) isabet %37,5 → %48,5. |
| Uzak köşe açığı | `far_corner` | n=200; şutör 75; tam güç; uzak köşe; 8–38 m; iki açı | **Geçti.** Gol 8 m: %54,5 → 12 m: %46,5 → 18 m: %24,5 → 25 m: %16 → 32 m: %9,5 → 38 m: %8. Garanti gol yok. Not: 32–38 m için %8–9 hâlâ yüksek sayılabilir. |
| Hız dengesi | `speed_balance` | n=100; 1'e 1; dört hücumcu × iki savunmacı | **Geçti (koşul olarak).** İyi savunmacıya karşı: hızlı-tekniği zayıf %4, dengeli %24, teknik %24, yavaş-tekniği zayıf %1. Zayıf savunmacıya karşı: %23 / %43 / %55 / %4. Hız tek başına kazandırmıyor; aynı teknikte hızlı oyuncu yavaştan belirgin iyi (zayıf savunmacıya %23'e %4), iyi savunmacıya karşı fark küçük. |
| Kullanıcı pası | `user_pass` | n=100; baskısız; alıcı 16 m, 0/4/7 m/sn; joystick pas yönünde basılı | **Geçti.** Yerden pas %100 / %100 / %100; ara pası %81 / %86 / %94. |
| Takım gücü bağımsızlığı | `strength_independence` | Sabit rakip kadro; karşı taraf 55 ve 88 güçte | **Geçti.** Rakibin tüm kadro özellik toplamı (9594,44), zorluğu, taktik değerleri, karar gürültüsü ve karar aralığı iki durumda özdeş. |
| Rakip oyun kurma | `series` (denk) | n=112; 65'e 65; dengeli; 6 dk | **Kısmen.** Son bölgeye giriş: merkezden 7,2, kanattan 5,2 (takım başı); pas isabeti %80; ortalama pas dizisi 2,8, en uzun ortalama 6,9; geri pas 7,5; ara pası 3,2; havadan pas 9,4; orta 2,1. Çeşitlilik ve geri kurulum var; pozisyon üretimi hedefin altında. Yapay eşitleme yok. |
| Sınır farkındalığı | `series` (denk) | aynı | Topu sürerken çizgi dışına çıkarma takım başı 0,8 / maç. Baskı / konum kaydıyla ayrıntılı inceleme **yapılmadı**. |
| Taktik etkisi | `series` (pres – otobüs) | n=56; aynı kadro gücü | **Geçti.** Yüksek pres: son bölgeye giriş 24,8'e 6,8; şut 9,1'e 2,4; sprint süresi 917'ye 690 sn; maç sonu kondisyon 0,62'ye 0,70 (yapay zekâ değişiklikleri farkı küçültüyor). |
| Oyuncu değişikliği | `subs` | 3 dk maç; 10. dakikada sıraya alınan değişiklik | **Geçti.** İlk duran topta uygulandı; sonuçta 12 oyuncu; takım dakika toplamı tam 990,0. |

### Ölçüm tabanı (yapay zekâ – yapay zekâ, 6 dakikalık maç, zorluk "Zor")

| Seri | n | A galibiyet / berabere / B galibiyet | Gol ort. | Şut ort. |
| --- | --- | --- | --- | --- |
| 65 – 65, dengeli – dengeli | 112 | 43 / 29 / 40 | 0,78 – 0,79 | 4,8 – 5,2 |
| 75 – 62 | 84 | 63 / 16 / 5 | 1,92 – 0,35 | 7,9 – 3,1 |
| 62 – 75 (ters kurulum) | 84 | 2 / 18 / 64 | 0,29 – 1,95 | 2,9 – 8,0 |
| pres – otobüs | 56 | 32 / 20 / 4 | 1,21 – 0,32 | 9,1 – 2,4 |
| kanat – pasçı | 56 | 15 / 24 / 17 | 0,66 – 0,68 | 3,7 – 4,7 |
| kontra – uzun top | 56 | 23 / 20 / 13 | 1,00 – 0,79 | 6,7 – 6,1 |
| aynı kadro, zorluk Kolay – Efsane | 56 | 16 / 17 / 23 | 0,77 – 0,93 | 3,7 – 7,1 |

Önceki tabana (0.2.0) göre: denk seride gol 0,60 → 0,79, beraberlik %46 → %26, pas isabeti %75 → %80,
ceza sahası şutu 2,0 → 3,0, şut bloğu 0,4 → 0,6.

Okuma:
- Kadro kalitesi belirleyici; 13 puanlık güç farkında zayıf takım maçların %2–6'sını kazanıyor, %19–21'inde
  berabere kalıyor. Güç farkı testi iki yönde simetrik (takım sırası / saha yönü yanlılığı yok).
- Zorluk, özellikler aynıyken yalnızca karar kalitesiyle şut sayısını neredeyse ikiye katlıyor.
- **Hedefin altında kalanlar:** gol (hedef ~1,2–1,6) ve şut (hedef 7–10); korner 0,15 / takım; kırmızı
  kart 0,12 / takım (hedef ~0,05); "otobüs" stili fazla zayıf, yüksek pres fazla güçlü.

Not: seriler, "süre dolunca saat ve oyuncu dakikası ilerlemez" düzeltmesinden hemen önceki kodla
koşturuldu. Düzeltme maç sonucunu değil yalnızca dakika sayımını etkiler; `subs` ve `career_played`
düzeltmeden sonra yeniden koşturuldu.

## 4. Kabul senaryoları — kariyer (0.3.0 kodu)

| Alan | Test | Koşullar | Sonuç |
| --- | --- | --- | --- |
| Antrenman | `training` | 18 yaş, güç 55, potansiyel 85; n=40 | **Geçti.** 5 hafta ağır antrenman + 1 maç: +0,25 güç. 1 sezon normal + düzenli oynama: +3,2; ağır: +3,8 (kondisyon 0,30'a düşer); hiç oynamadan: +1,0; 3 sezon: +8,9. Birkaç seansla yıldız olunmuyor; gelişim sezonlara yayılıyor. |
| Yaşlanma | `aging` | Potansiyeline ulaşmış forvet (80), 29 → 38 yaş; n=40 | **Geçti.** Güç 80,0 → 65,9; hız −23,5, bitiricilik −8,9, görüş −2,8. Emeklilik olasılığı 32 yaşında %6 → 38 yaşında %42. |
| Uzun kariyer | `career_long` | 20 sezon, 116 kulüp, lig + kupa, tüm maçlar hızlı simülasyon (0.4.0 kodu) | **Geçti.** İlk 11 ortalama gücü kademe 1: 76,1 → 76,7; kademe 3: 64,1 → 62,9; kademe 5: 52,4 → 49,7 (en alt kademede hafif aşağı kayma). İlk 11 yaş ortalaması 25,8–27,2. Oyuncu sayısı 2830 → 2930 (kararlı). Sezon başına ~295–335 genç, ~115–195 emekli, ~110–280 transfer. Bütçe ortancası kademe 1: 9,8 M → 16,8 M; kademe 5: 0,9 M → 2,5 M (patlama yok); en borçlu kulüp borç tavanında (−4,4 M). 20 sezonda 10 farklı lig şampiyonu. Süre 12,9 sn / sezon; 20 sezon sonunda kayıt 5,1 MB. Bu test oyun zevkinin kanıtı değildir. |
| İstatistik tutarlılığı | `career_season` | 1 sezon; 12 denetim | **Geçti.** Puan = 3G + B; ligde atılan = yenen; oyuncu sezon golleri toplamı = kulüp golü; transfer olan oyuncunun kulüp geçmişi korunuyor; 3 çıkar / 3 düşer; lig büyüklükleri sabit. |
| Çift sayım | `career_season`, `career_played` | Aynı maç sonucu iki kez gönderilir | **Geçti.** İkinci gönderim yok sayılır. |
| Oynanan maç sözleşmesi | `career_played` | Kariyer kadrosuyla gerçek maç motoru; 18 denetim | **Geçti.** Skor tabloya, goller ve dakikalar oyunculara işlendi; dakika toplamı 990; maç geçmişine "oynandı" olarak yazıldı. |
| Transfer kuralları | `career_played` | Serbest oyuncu, kulüpten oyuncu, dönem dışı | **Geçti.** Düşük maaş / düşük bonservis reddedilir; yeterli teklif kabul edilir; bedel alıcıdan düşer satıcıya eklenir; oyuncu tek kulüpte (kopya yok); geçmişe yazılır; dönem kapalıyken alınamaz. |
| Keşif | `career_played` | 5 hafta keşif | **Geçti.** Potansiyel aralığı 13,0 → 3,8 puana daraldı. |
| Kadro sabitleme | `career_pin` | 4 denetim | **Geçti.** |
| Kayıt güvenliği | `save_store` | 27 denetim; masaüstü dosya sistemi | **Geçti.** Yazma ortasında kesinti (iki noktada), yarım dosya, değiştirilmiş içerik, iki kaydın da bozulması, yedek / geri yükleme, geçersiz yedek, yuva bağımsızlığı, v1 → v2 yükseltme, daha yeni sürüm kaydının reddi. |
| Kayıt / yükleme tekrarlanabilirliği | `career_season` | 10 hafta → kaydet → yükle → 10 hafta | **Geçti.** Yüklenen kariyer kesintisiz olanla aynı sonucu üretti (2,45 MB dosya). |

**Kısmen karşılanan / test edilemeyen:** sezon geçişi ve ödül *sırasında* kesinti (depolama katmanı
kesintiye dayanıklı; sezon geçişi tek bir kayıt işlemidir, ama geçişin ortasında süreç öldürme testi
yapılmadı); Android dosya sisteminde bozulma senaryoları; paketler (sistem yok); editör sonrası
istatistik tutarlılığı (editör yok).

## 4b. 0.4.0'da eklenen testler

| Alan | Test | Koşullar | Sonuç |
| --- | --- | --- | --- |
| Karakter etiketleri | `traits` | Aynı oyuncu etiketli / etiketsiz | **Geçti.** Nişancı: şut sapması baskısızken 4,92° → 4,18°; tek vuruşta ve baskı altında değişmez. Zehirli: ceza sahasında tek vuruşta 6,65° → 5,45°; dışında değişmez. Hızlı: ilk 1 sn'de 5,45 m → 5,77 m; en yüksek hız aynı (7,57 m/sn). Joker: kendi mevkiinde 70,0 → 70,0; mevki dışında 56,2 → 61,6. Gözcü, kalkan, oyun kurucu, esnek bilek ayrı ölçülmedi. |
| Uzatma / penaltı | `extra_time` | 14 maç, kazananı olmalı, denk kadrolar | **Geçti.** 4 maç uzatmaya gitti (2×15 dk, dört devre), 4'ü penaltılarla bitti; dakikalar 120'yi aşmadı; her maçın kazananı var. |
| Yerel kupa | `career_cup` | 1 sezon; 9 denetim | **Geçti.** 12 bay + 52 eşleşme; tur büyüklükleri 52-32-16-8-4-2-1; 40. haftada tamamlandı; berabere biten 22 maç penaltılarla sonuçlandı; kullanıcının sonucu bir kez işlendi; lig tablosu kupadan etkilenmedi; kupa golleri ayrı alanda; yeni sezonda yeniden kuruldu. |
| Sözleşme ve ceza | `career_contracts` | 8 denetim | **Geçti.** Yenileme süre ve maaşı günceller; yardımcı kapalıyken yenilenmeyen oyuncu sezon sonunda ayrılır, yenilenen kalır; kırmızı kart gören oyuncu bir sonraki maçta oynatılmaz, sonra döner. |
| Maç dengesi (etiketlerden sonra) | `series` | n=84; 65'e 65 | Değişmedi: 32 / 19 / 33, gol 0,79 – 0,81 (üretilmiş test takımlarında etiket yok). Tam seri paketi 0.4.0'da yeniden koşturulmadı; maç motorunda etiket dışı değişiklik yok. |
| Eski kayıt uyumu | emülatör | 0.3.0 ile oluşturulan kariyer 0.4.0'da | **Geçti.** Kayıt açıldı; kupa alanı yerinde tamamlandı; kupa turu oynandı. |

`career_season`, `career_played`, `career_pin` 0.4.0 koduyla yeniden koşturuldu: geçti.
`career_long` (20 sezon) kupa eklendikten sonra yeniden koşturuldu: geçti (yukarıdaki satır son koşunun sonucudur).

## 5. Performans

- Maç simülasyonu: 6 dakikalık maç (21 600 adım) masaüstünde tek çekirdekte ~7,4 sn (adım başına
  ~0,34 ms; bütçe 16,7 ms). Telefonda ölçülmedi.
- Kariyer: bir hafta (58 maç + 2900 oyuncu güncellemesi) masaüstünde ~0,2 sn. Telefonda ölçülmedi.
- Kare hızı: ölçülmedi (OnePlus üzerinde kurulum ve ana menü doğrulandı).

## 6. OnePlus 15R — 2026-11-22 (0.4.0)

- Mevcut telefon APK'sı ADB ile kuruldu (`install -r`, incremental): **Success**, çıkış kodu 0.
- Kurulu paketten okunan bilgiler: `com.retrosoccerstar.game`, `versionName=0.4.0`, `versionCode=4`,
  `primaryCpuAbi=arm64-v8a`, minSdk 24, targetSdk 36.
- Başlatma: `am start -W` → `Status: ok`, WaitTime 3016 ms. Bu süre oyun menüsünün hazır olma ölçümü değildir.
- Uygulama süreci görüldü; ön planda arama ekranı, oyun etkinliği arka plandaydı. Ekran görüntüsü siyahtı;
  oyun menüsü ve `RSS_BOOT_OK` doğrulanmadı. Görüşmeyi bölmemek için başka ekran işlemi yapılmadı.
- Yalnızca uygulama sürecine ait açılış kayıtları `test_out/oneplus15r_boot_2026-11-22.log` içinde.
  Bu kayıtta `RSS_BOOT_OK` yok; oyun motorunun açılışını başarılı saymak için yeterli kanıt yok.
- Henüz ölçülmeyenler: gerçek cihazda oynanış, FPS, ses, çoklu dokunma, kariyer ve kayıt süreleri.
- Kaynak/APK değiştirilmedi, mevcut otomatik testler tekrar çalıştırılmadı.

### 6b. Aynı gün takip kontrolü

- Aktif profil: kullanıcı 0; oyun aynı profilde kurulu, gizlenmemiş ve askıya alınmamış.
- MAIN/LAUNCHER çözümlemesi: `com.retrosoccerstar.game/com.godot.game.GodotAppLauncher`.
- Normal başlatma isteği ile oyun ön plana geldi. `RSS_BOOT_OK version=0.4.0` ve
  `OnGodotMainLoopStarted` kayıtları alındı; ana menü 2800×1272 ekran görüntüsünde doğrulandı.
- Bu oturumun uygulama günlüğünde `SCRIPT ERROR` veya `FATAL` görülmedi.
- Kanıt: `test_out/oneplus15r_launch_2026-11-22.log`, `test_out/oneplus15r_menu_2026-11-22.png`.
- Uygulama çekmecesindeki simgenin kullanıcı tarafından bulunması henüz doğrulanmadı.
  Oyunlar uygulamasının simge gizleme ayarı olası açıklama; ayarın durumu ölçülmedi.
- Maç, kariyer, FPS ve ses test edilmedi; kaynak/APK değişmedi, eski testler tekrarlanmadı.

## 7. Kullanıcı videosu — 2026-11-23 (0.4.0)

- OnePlus kullanıcı kaydı: 105,87 sn; hızlı maç, Zor, 6 dk seçimi; yaklaşık 19 maç dakikası.
- İnceleme yalnızca çıkarılan karelerle: tüm süre 4 sn aralıkla, 54–70 ve 99–103 sn bölümleri
  1 sn aralıkla. Ses ve kesintisiz oynatma incelenmedi.
- Gözlenen akış: ana menü → hızlı maç → maç → penaltı/aut → duraklatma → ana menü.
- 59 sn penaltı, 61–63 sn ceza sahası sınırında dar çizgide oyuncu yığılması, 64 sn aut.
  Bu görsel bulgu için ayrı tekrarlanabilir motor testi henüz çalıştırılmadı.
- Top/oyuncu okunurluğu ve kontrol alanlarının saha ile örtüşmesi iyileştirme adayı.
- Kanıt kareleri: `test_out/video_2026-11-23/059s.jpg`, `062s.jpg`, `064s.jpg`.
- FPS, giriş gecikmesi, ses, pil/ısınma, tam maç, kariyer ve kayıt doğrulanmadı. Kaynak/APK
  değişmedi; geçmiş başarılı testler tekrarlanmadı. Bu inceleme tam kabul testi yerine geçmez.

## 8. SSC22 referans karşılaştırması — 2026-11-28

- Kullanıcının 0.4.0 için mekanik/grafik kalite değerlendirmesi olumsuz. Otomatik test başarıları
  bu geri bildirimi geçersiz kılmaz; maç deneyimi kalite kabulünden geçmedi.
- Referans MP4 süresi: 102,816 sn; görüntüde SSC22 kimliği. Genel örnekleme 0–100 sn / 4 sn.
- Ayrıntılı örnekler: 4–5,4, 8–9,4, 38–39,4 sn / 0,2 sn ve 78–80,8 sn / 0,4 sn.
- Karşılaştırma: RSS kullanıcı videosu 40. saniye ile referans 38. saniye; aynı 1280×583
  inceleme boyutuna getirilmiş kareler. Pozisyonlar eşlenmiş bir fizik deneyi değildir.
- Görsel bulgular: küçük fakat yöne göre değişen oyuncu pozları; daha ayrıntılı saha/stadyum;
  iki temel düğme; serbest vuruşta noktalı hedef göstergesi. Bunlar geliştirme referansı.
- Sınırlamalar: kesintisiz oynatma/ses yok; tepki gecikmesi, gerçek FPS, hareket ivmesi, vuruş
  fiziği veya yapay zekâ üstünlüğü ölçülmedi. Kodda yumuşatma ve animasyon mevcut; kalite sorunu
  bu mekanizmaların hiç olmaması diye açıklanamaz.
- Kanıtlar ve örnekleme zamanları: `test_out/reference_2026-11-28/`.
- Oyun kaynağı/APK değiştirilmedi; otomatik testler ve APK derlemesi tekrarlanmadı.

## 7. 0.5.0 — maç deneyimi yenileme (2026-11-28)

Bu bölüm yalnızca değişen kodla ilgili testleri içerir. Kariyer kodu değişmediği için kariyer testleri
yeniden koşturulmadı (eski sonuçlar geçerli). **Hiçbiri oyun hissinin ya da görsel kalitenin kanıtı değildir;
kabul telefonda kullanıcı tarafından yapılacak.**

| Alan | Test / yöntem | Koşullar | Sonuç |
| --- | --- | --- | --- |
| Penaltı yerleşimi (yeniden üretim) | `penalty_layout` — **0.4.0 yerleşim koduyla** | 6 durum: iki takım, iki saha yönü | **KALDI** (hatayı yakaladı): ceza sahası çevresindeki oyuncuların boyuna yayılımı 3,1–3,3 m (tek dikey şerit), her durumda 1–2 oyuncu penaltı yayının içinde. Videodaki 00:59–01:04 görüntüsüyle aynı dizilim (ASCII çizimi `test_out/penalty_layout.txt`). |
| Penaltı yerleşimi (düzeltme) | `penalty_layout` — 0.5.0 | aynı 6 durum | **Geçti.** Kural dışı oyuncu 0; en yakın iki oyuncu ≥ 2,22 m; 2 m içinde komşu 0; boyuna yayılım 5,2–5,4 m, enine −15,3…+15,3 m; ceza sahası çizgisi boyunca iki takım dönüşümlü. |
| Kontrol mantığı | `controls` | sabit sahne | **Geçti.** Sade düzende havadan top: son bölge kanat → orta, son bölge merkez → uzun pas, kendi yarı kanat → uzun pas. DEĞİŞ joystick yukarı/aşağı → o yöndeki aday; yönsüz → topa en uygun. Karma kipte serbest top: uzaktaki kullanıcı yakın arkadaşa geçer, zaten yakınsa değişmez. |
| Kullanıcı pası (gerileme) | `user_pass` | n=100 | **Geçti**, sonuçlar 0.4.0 ile aynı (yerden %100/%100/%100; ara pası %81/%86/%94). |
| Oyuncu değişikliği (gerileme) | `subs` | 3 dk | **Geçti** (dakika toplamı 990,0). |
| Tam maç (gerileme) | `smoke 1` | 6 dk | **Geçti**, maç sonuna ulaştı. |
| YZ serisi (penaltı değişikliği sonrası) | `series` 65–65 dengeli | n=64 | 26 / 16 / 22; gol 0,78 – 0,73; şut 4,6 – 5,2; pas %79 – %80; zaman aşımı 0. 0.3.0/0.4.0 tabanıyla tutarlı (gol 0,78–0,81). Ham çıktı `test_out/seri_denk_0.5.0.txt`. |
| Derleme | `tools/check.sh` | 35 betik | 0 hata. |
| Atlas üretimi | `bake_figures` | 19 canlandırma × 9 yön | 1728×1824 PNG, masaüstünde ~1 sn; önizleme görüntüleriyle denetlendi. |
| Gerçek oyun görüntüleri | `run_visual.sh` (Xvfb, llvmpipe, 1200×540), otomatik pilot | hızlı maç; `--rss-cam`, `--rss-scene=attack` | Figürler, yön / koşu / vuruş kareleri, seçim halkası, alıcı halkası, ekran dışı oklar, tribün / panolar / kale ağı ve gölgesi / kulübeler görüntülendi; betik hatası yok. `test_out/visual_0.5.0/` |
| Android paketi | `build_apk.sh` | telefon + emülatör | Geçti: 0.5.0 / versionCode 5, arm64-v8a + armeabi-v7a, ~52,8 MB; v2+v3 imza, sertifika SHA-256 `59:82:3E:CC…` = depodaki kişisel sürüm anahtarı. |
| Emülatör (Android 15, 2400×1080, uçak modu) | elle `adb` | 0.4.0 kuruluyken `install -r` | Geçti: güncelleme olarak kuruldu, `RSS_BOOT_OK version=0.5.0`; hızlı maç açıldı, atlas ve saha doğru çizildi, dokunmayla joystick + PAS çalıştı, bağlam savunmaya geçince etiketler DEĞİŞ/BAS/KAY oldu; 0.3.0'da oluşturulan kariyer kaydı listelendi ve açıldı. Betik hatası yok. |

**Doğrulanmayanlar:** OnePlus 15R'de 0.5.0 kurulumu ve oynanışı; FPS (özellikle tribün parçaları açıkken),
ısınma; insan eliyle kontrol hissi (gecikme, düğme yerleşimi, sade düzende yanlış basma); figürlerin telefon
ekranında okunurluğu; kamera ileri bakışının rahatsız edip etmediği. Emülatör yazılımsal çizdiğinden
performans ölçümü yapılmadı.


## 9. 0.5.0 telefon geri bildirimi ve kontrol teşhisi — 2026-11-28

Kullanıcı telefonunda kurulum/oynanış yaptığını, futbolcu grafiklerini iyi bulduğunu; hareketin
gecikmeli / buzda kayar gibi olduğunu bildirdi. Önceki 0.5.0 bölümünün “telefonda denenmedi” kaydı
bu geri bildirimle güncellenmiştir. Bu oturumda ADB kurulumu, FPS ya da dokunma gecikmesi ölçülmedi.

**Video:** 156,446 sn; 0–150 sn her 6 sn, 18–21 sn her 0,2 sn. Kesintisiz oynatma ve ses incelenmedi.
19,4–20,6 sn joystick yönü ve oyuncunun devam eden hareketi inceleme adayı; temas/kamera etkileri var.
SSC22 ile eşlenmiş giriş kaydı olmadığı için karşılaştırmalı gecikme sayısı verilemez.

**Teşhis:** `test_out/response_0.5.0/probe.gd`, gerçek MatchSim yöntemlerini çağırır; oyun kodunu
ya da ayarlarını değiştirmez. 60 Hz, özellikler 65, kondisyon 1, sprint, topsuz, çarpışmasız; hız 7,57 m/sn.
Bu bir tam maç / cihaz testi veya düzeltme kabulü değildir. Sonuçlar `probe.txt` içinde:

| Durum | Ölçüt | Sonuç |
| --- | --- | --- |
| Duruştan hızlanma | azami hızın %90'ı | 0,533 sn |
| Tam koşudan bırakma | hız ≤0,1 m/sn | 0,317 sn, 1,111 m ilerleme |
| 180° ters komut | ters yönde ilk hareket / %90 hız | 0,317 sn / 0,850 sn |
| 90° dönüş | yeni yönden sapma ≤10° | 0,383 sn |
| Top durağan, 1,5 m sağda; sola komut | ilk adım hızı | yardım 0: −0,257; yardım 1/2/3: +0,257 m/sn (ters komut bastırılıyor) |
| Aynı top konumu; yön bırakılmış | ilk adım hızı | bütün yardım düzeyleri: sağa +0,257 m/sn |
| Hareket sola, başlangıç bakışı sağa | 60 güncelleme sonraki bakış | hâlâ sağa, hız ile bakış çarpımı −1 |

Sürme ölçümleri tek adımlı: top fizik adımı, sahiplik değişimi, temas veya giriş cihazı çalıştırılmadı.
Normal maçta görülme sıklığı ölçülmedi. Yön takılması tam 180° özel durumu için yeniden üretildi.
İlk teşhis koşusunda günlük yazma izni ve kapanış referans uyarıları vardı; betiğin günlük yolu ve
teşhis nesnelerinin temizliği düzeltildi, ölçüm tekrarlandı; nihai çıktı `probe.txt` içindedir.
Kaynak hash'leri ve örnek zamanları `evidence.json`, bildirim içermeyen ayrıntı kareleri
`video_18_21_sheet_*.jpg` altında. Oyun kaynakları / APK değişmedi; geçmiş başarılı kabul testleri
tekrarlanmadı. Mekanik düzeltmesi ve telefonda önce/sonra değerlendirmesi henüz yapılmadı.

Ek doğrulama: `tools/check.sh` çalıştırıldı: `RSS_COMPILE 35 dosya, 0 hatalı`.


## 10. 0.6.0 — hareket tepkisi, kontrol, kale (2026-12-02)

Ham çıktılar: `test_out/response_0.6.0/`, görüntüler: `test_out/visual_0.6.0/`. Bütün süreler simülasyonun
girdiye tepkisidir (60 Hz); telefon dokunma gecikmesi, FPS ve his ölçülmedi.

**a) Tam simülasyon tepki testi** — `tools/test.sh response strict` (yeni, `game/tests/response_tests.gd`).
Gerçek `MatchSim.step()`: kullanıcı girdisi, yardım, top fiziği, çarpışma, vuruş tamponu birlikte. Özellikler 65,
kondisyon 1, diğer 21 oyuncu ≥20 m uzakta, joystick tam (sprint). Topsuz senaryoda top uzakta sabit tutulur
(ilk koşuda serbest top taca çıkıp ölçümü bozmuştu; düzeltildi, oyun durursa ölçüm geçersiz sayılır).
Aynı test önce eski kodda (`response_once.txt`), sonra yeni kodda (`response_sonra.txt`) koşturuldu:

| Ölçüt (sn / m) | 0.5.0 | 0.6.0 |
| --- | --- | --- |
| Topsuz duruştan %90 hız | 0,533 | 0,300 |
| Topsuz bırakma: durma / fren mesafesi | 0,317 / 1,11 | 0,200 / 0,66 |
| Topsuz 180°: ters yöne ilk hareket / %90 / eski yönde kayma | 0,317 / 0,850 / 1,11 | 0,150 / 0,450 / 0,49 |
| Topsuz 180° bakış dönüşü | 0,467 | 0,233 |
| Topsuz 90° (±10°) | 0,383 | 0,217 |
| Toplu 180° ilk hareket, yardım 1/2/3 | **2 sn içinde hiç** (6–9 m eski yönde) | 0,133 / 0,133 / 0,133 |
| Toplu bırakma: durma / mesafe, yardım 2 | 1,283 / 5,50 | 0,183 / 0,52 |
| Toplu zikzak en kötü tepki, yardım 1–3 | 0,350 | 0,100 |
| Toplu 180° sonrası top bizde, yardım 0/1/2/3 | evet (dönmeden) | evet / evet / evet / evet |
| Toplu 90° / zikzakta top kaybı, yardım 0/1/2/3 | ölçülmedi | 1 / 0 / 0 / 0 |
| Sürme sırasında top uzaklığı ort. (zikzak), yardım 0/1/2/3 | — / 1,54 / 1,30 / 1,11 | 1,87 / 1,14 / 0,87 / 0,46 |
| Pas sonrası 40° yeni yöne alıcı tepkisi | 0,767 | 0,167 |
| Sprintte şut isteği → top çıkışı (12 evre) | ort 0,667, en çok 0,783, **4/12 hiç çıkmadı** | 0 / 0 / 0 çıkmayan |

**b) Codex sondası, değiştirilmeden** (`response_0.5.0/probe.gd` → `response_0.6.0/probe_0.6.0.txt`, ayrı
yöntem çağrısı, topsuz, çarpışmasız): durma 0,317→0,200 sn (1,11→0,66 m); ters yöne ilk hareket 0,317→0,150;
ters %90 0,850→0,450; 90° 0,383→0,217; top 1,5 m sağda, sola komut: yardım 1/2/3 ilk adım +0,257 (sağa) →
−0,456 (sola); komut yok: +0,257 (topa yürüme) → 0; sola koşan sağa bakan figür 1 sn sonra: bakış·hız −1 → +1.

**c) Dokunma hareketleri** — `tools/test.sh gestures` (22 durum, GEÇTİ): PAS dokun / tut / ↑ (ara pası, kaydırma
anında) / ↓ iptal / yana kayma; ŞUT dokun / ↑ (şut ÇIKMAZ, yalnız orta-aşırtma-uzun) / tutup ↑ / ↓ iptal /
küçük titreme / yana kayma; savunmada DEĞİŞ basışta, BAS dokun, BAS ↑ kayarak (müdahale ÇIKMAZ), ↓ iptal;
üç düğme ARA/KAY; Klasik eski davranış; şut gücü dokunuş 0,56 / 0,6 sn 1,00; çoklu dokunma (joystick tam sağ +
ŞUT: joystick bozulmaz, sprint açık); düğmeden joystick alanına kayan parmak: joystick oynamaz, eylem çıkmaz;
sprint eşiği histerezisi. Bu test `TouchControls`'a sentetik dokunma olayı verir; telefondaki parmak değildir.

**d) Etkilenen eski testler (yeni kodla):** user_pass GEÇTİ — ara pası alıcı dururken ilk koşuda %69'a düşmüştü
(ağır ilk dokunuş: hızlanan alıcı topu çok hızlı noktada karşılıyordu); karşılama noktası düzeltildi →
yerden 100/100/100, ara pası 99/86/95 (0.5.0: 81/86/94). controls, speed_balance, shot_skill, far_corner,
cross_lead, traits, strength_independence, smoke GEÇTİ. Kariyer / kayıt testleri koşturulmadı (ilgili kod değişmedi).

**e) Yapay zekâ serisi** `series.py 112 65 65 dengeli dengeli` (`seri_denk_0.6.0.txt`): 36/40/36, gol 1,01–0,99,
şut 6,2–6,5, pas %78,5–78,8, zaman aşımı 0. 0.5.0 öncesi taban (112 maç): gol 0,78–0,79. Hızlanan oyuncular
iki takımda da tempoyu artırdı; simetri korunuyor.

**f) Görsel:** Xvfb'de gol sahnesi (`--rss-auto=play --rss-scene=goal`), ağ teması 4× büyütülmüş kare dizisi,
üst panolar / kulübeler / kale arkası, otomatik pilotla 40 sn maç (betik hatası yok). Emülatör (Android 15,
2400×1080, uçak modu): 0.5.0 üzerine güncelleme olarak kuruldu, `RSS_BOOT_OK version=0.6.0`, hızlı maç açıldı,
ilk maç kontrol kartı göründü, PAS ile başlama vuruşu, joystick sürükleme ve savunmada DEĞİŞ/BAS yazıları
çalıştı. Emülatör yazılımsal çizim ve tek parmaklı `adb input` kullandığı için his / gecikme kanıtı değildir.

**g) APK:** `tools/build_apk.sh` → versionCode 6 / 0.6.0, arm64-v8a + armeabi-v7a, v2+v3 imza, sertifika
SHA-256 `59823ecc…9b3f` (önceki sürümlerle aynı). Derleme denetimi: 37 betik, 0 hata.

**Doğrulanmayanlar:** telefonda his ve FPS; iki parmakla gerçek eşzamanlı kullanım; kaydırma eşiğinin parmakta
yanlış eylem oranı; ağ esnemesinin telefonda görünürlüğü.

## 11. 0.6.1 — telefonda kurulum ve test (2026-12-06)

Cihaz: OnePlus CPH2769, Android 17, Adreno 829, OpenGL ES 3.2 (gl_compatibility), 2800×1272, ekran 60 Hz modu.
Görüntüler: `docs/test_out/phone_0.6.1/`.

| Denetim | Yöntem | Sonuç |
| --- | --- | --- |
| Güncelleme kurulumu | `adb install -r` 0.5.0 → 0.6.0 → 0.6.1 | Başarılı; `RSS_BOOT_OK version=0.6.1`; Yuva 1 kariyer kaydı yerinde |
| Kare hızı | SurfaceFlinger timestats, 4 ölçüm (16–56 sn) | Her kare 16 ms (60 Hz), atlanan kare 0, betik hatası yok |
| Duraklatma paneli | Ekran görüntüsü + "Maçtan çık" dokunuşu | 0.6.0'da düğme ekran dışı (KALDI) → 0.6.1'de görünür, menüye dönüyor |
| Kale ucu kamera | 30 görüntülük maç dizisi | 0.6.0'da kaleci joystick altında → 0.6.1'de joystick'in sağında |
| Hareketsiz kullanıcı | Telefonda 30 görüntü; başsız `idle_press 400` | 0.6.0: oyun 10+ dk donuk görünüm, başsız 106,9 sn → 0.6.1: oyun akıyor, en uzun 11,9 sn (eşik 15 sn, GEÇTİ) |
| Etkilenen testler | `response strict`, `user_pass`, `controls`, `gestures`, `smoke` | GEÇTİ |
| Yapay zekâ serisi | `series.py 112 65 65 dengeli dengeli` | 0.6.0 ile bayt bayt aynı (36/40/36, gol 1,01–0,99) |

Doğrulanmayan: gerçek parmakla kaydırma eşiği ve iki parmak; 120 Hz modunda kare hızı; uzun oturumda ısınma / pil.
