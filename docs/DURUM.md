# Retro Soccer Star — Proje durumu

Son güncelleme: **2026-12-06** (0.6.1: telefonda kurulum/test, duraklatma paneli, kamera, hareketsiz taşıyıcıya baskı) • Sürüm **0.6.1** • Veri sürümü `0-uretilmis`

**Deneme APK'sı:** `build/RetroSoccerStar.apk` (0.6.1, versionCode 7, telefon: arm64-v8a + armeabi-v7a,
aynı kişisel sürüm anahtarı — sertifika SHA-256 59:82:3E:CC…). Nihai sürüm değildir.
2026-12-06: telefona (OnePlus CPH2769, Android 17) ADB ile 0.5.0 → 0.6.0 → 0.6.1 olarak veri silinmeden kuruldu,
açıldı, ADB dokunma girdisiyle hızlı maç oynatıldı; eski kariyer kaydı (Yuva 1) yerinde. Oynanış hissi kullanıcı kabulü bekliyor.

**Kullanıcı kalite değerlendirmesi:** 0.4.0, hedeflenen Super Soccer Champs seviyesinin mekanik ve görsel olarak belirgin altında bulundu. 0.5.0 bu geri bildirime yanıt veren ilk denemedir (yeni futbolcu çizimleri, saha/tribün, sade kontroller, kamera, penaltı düzeltmesi). **Kullanıcı 0.5.0'ı telefonunda kurup oynadığını bildirdi; futbolcu grafiklerini iyi buldu. Oynanışı ham, joystick tepkisini gecikmeli / buzda kayar gibi buldu; mekanik kalite kabul edilmedi.** Yeni videoda 0.5.0 menüsü ve maç görülüyor; kurulum bu oturumda ADB ile doğrulanmadı. Teknik testlerin geçmesi oynanış/görsel kabulü anlamına gelmiyor. Kariyer kapsamı bu süreçte genişletilmiyor.

Bu belge her oturumun sonunda güncellenir. "Tamam" yalnızca çalıştırılıp doğrulanmış işler için
kullanılır; nasıl doğrulandığı [TEST_OZETI.md](TEST_OZETI.md) içinde yazılıdır.

## Aşama durumu

| Aşama | Durum | Not |
| --- | --- | --- |
| 1. Ortam ve Android hattı | **Tamam** | APK üretildi, imzalandı, Android 15 emülatöründe uçak modunda kurulup çalıştırıldı. OnePlus 15R üzerinde 0.4.0 kurulumu, açılış kaydı ve ana menü doğrulandı; oynanış testi bekliyor. |
| 2. Oynanabilir maç temeli | **Tamam (emülatör + otomatik pilot düzeyinde)** | Saha, 11'e 11, top, yan kamera, dokunmatik kontroller, kurallar, baştan sona tamamlanan maç. Kullanıcının OnePlus oynanış videosu incelendi; tam maç ve kontrol hissi değerlendirmesi bekliyor. |
| 3. Maçın kalitesi | **Yenileniyor — 0.6.1 telefon kabulü bekliyor** | 0.5.0 mekanik kabulü olumsuzdu. 0.6.0: hareket/fren/dönüş/sürme yardımı/pas sonrası kilit/vuruş çıkışı düzeltildi (ölçümle), iki düğmeli kontrol, kale ve çevre görseli. His telefonda değerlendirilmedi. |
| 4. Bütünleşik ilk kariyer | **Büyük ölçüde çalışıyor** | Üretilmiş 5 kademeli dünya, lig döngüsü, yükselme/düşme, yerel kupa, transfer, keşif, sözleşme yenileme, kart cezası, gelişim, yaşlanma, sezon/kariyer istatistikleri, kayıt. Kiralama ve ayrıntılı pazarlık yok. |
| 5. Tam kariyer ve içerik | **Başlanmadı** | Gerçek kadro verisi, düzenleyici, kulüp kurma, menajer teklifleri, millî takım, paketler yok. |
| 6. Sunum ve nihai teslim | **Kısmen (görsel temel)** | 0.5.0'da futbolcu atlası, saha ve tribün yeni ortak görsel dille yeniden yapıldı (kodla üretilmiş özgün varlık). Sesler, tekrar, törenler, farklı statlar nihai değil. |

## Özellik durumu

### Tamamlandı (çalıştırılıp doğrulandı)

**Derleme ve teknik temel**
- Android derleme hattı: Godot 4.7.2 hazır şablonuyla APK, kişisel anahtarla v2+v3 imza, sürümler sabit,
  betiklerle yeniden derlenebilir. İzin yok, internet gereksinimi yok.
- Maç simülasyonu görselden bağımsız; sabit 60 Hz adım; tohumla tekrarlanabilir. Oynanan maç, test
  maçları ve kariyer maçları aynı kodu kullanır. Çizim kareler arası enterpolasyonludur.
- Denge değerleri koddan ayrı: `game/data/balance.json`.
- Kayıt deposu: atomik yazma, 3 kayıt yuvası, önceki sağlam kayda dönüş, SHA-256 sağlama, yerel yedek /
  geri yükleme, sürüm yükseltme zinciri, daha yeni sürümün kaydını reddetme.

**Maç**
- Top fiziği: yuvarlanma, sıçrama, yükseklik, falso, direk sekmesi; gölge ve iniş işareti.
- Oyuncu hareketi: ivmelenme, fren, dönüş ataleti; hız, top kontrolü, çeviklik ayrı etkiler.
- Top sürme: top ayrı nesnedir; dokunuş mesafesi sprint, beceri, yardım düzeyi ve üstüne gelen rakibe
  göre değişir. Dört kademeli sürme yardımı.
- Pas: yerden, ara pası, havadan pas, orta; joystick yönü esas; koşu yoluna hesaplanır. Pas sonrası
  joystick kilidi (alıcı topa gelir).
- Şut: güç, yön, falso, aşırtma, alçak vuruş, tek vuruş, vole, kafa. İsabet beceri, güç, baskı, koşu
  hızı, zayıf ayak ve vuruş türüne bağlı. Yakın savunmacının şut bloğu (pozisyon alma becerisine bağlı).
- Savunma: ayakta / kayarak müdahale (beceri, top mesafesi, açı, hız farkı), pas arası (tepki süreli),
  takım presi, faul, avantaj, kartlar, oyuncu atılması.
- Kaleci: açı kapatma, tepki süresi, erişim alanına ve süreye bağlı kurtarış, tutma / çelme, orta
  toplama, karşı karşıyada çıkış, geri pas kuralı, oyun kurma.
- Kurallar: santra, taç, aut, korner, serbest vuruş (baraj), penaltı, ofsayt, devre arası.
- Yapay zekâ: takım şekli, savunma çizgisi, bölge + adam markajı, pres tetikleme, erişim süresine göre
  tek kovalayıcı, destek noktası arama, arkaya koşu, verkaç koşusu, fayda temelli karar (şut / pas / ara
  pası / havadan / orta / sürme / bekleme / uzaklaştırma), kaleye yaklaşmanın şut değerini hesaba katma,
  üstüne gelen savunmacıya karşı topu yakın tutma, çizgi farkındalığı, skor-süre-kondisyona göre
  uyarlama, yedi oyun stili, kondisyona göre oyuncu değişikliği.
- Zorluk: yalnızca karar sıklığı, karar gürültüsü, tepki süresi ve markaj sıkılığı. Özellik bonusu yok.
- **Karakter etiketleri (8 adet) tanımlı ve etkili:** gözcü, nişancı, zehirli, kalkan, oyun kurucu, hızlı, esnek
  bilek, joker. Her biri belirli bir durumda geçerli sınırlı bir davranış farkıdır (tanımlar oyuncu
  ekranında ve `PlayerModel.TRAITS` içinde); koşulsuz güç artışı değildir, overall'a katılmaz.
- Uzatma (2×15) ve penaltı serisi mantığı test edildi (seri hesapla çözülür, sahada oynatılmaz).
- Dokunmatik kontroller (çoklu dokunma, bağlama göre etiket, güç göstergesi, boyut / saydamlık / konum).
- İki kamera, HUD, mini radar, duraklatma; arka plana alınınca kendiliğinden duraklama.
- Maç içi taktik ekranı (diziliş + 6 taktik değeri) ve oyuncu değişikliği (5 hak, ilk duran topta).
- Maç sonu ekranı: iki kadro, mevkiye duyarlı maç performans puanları, takım istatistikleri.
- Forma çakışması çözümü (deplasman yedek renge geçer; kaleciler ayırt edilir).
- Ses: kodla üretilmiş efektler ve tribün; ayrı ses kanalları.

**Kariyer (ilk dilim)**
- Üretilmiş dünya: 5 kademe, 116 kulüp, ~2600 futbolcu; her kulübün itibarı, bütçesi, tesisleri, dizilişi
  ve oyun stili var. **En düşük desteklenen kademe: 5.** En alt kademeden düşme yok.
- Lig döngüsü: çift devreli fikstür (38 / 46 hafta), puan durumu, kademeler arası 3 yükselme / 3 düşme,
  sezon geçişi, sezon özeti.
- Hızlı maç simülasyonu: oynanmayan bütün maçlar kadro özelliklerinden, tam maç motoru çalıştırılmadan
  üretilir ve **oynanan maçlarla aynı sonuç sözleşmesini** (skor, olaylar, oyuncu satırları, maç puanı) kullanır.
- Maçı oynama ya da simüle etme; oynanan maçın sonucu tabloya, oyuncu istatistiklerine ve geçmişe işlenir.
  Aynı maç iki kez sayılamaz (fikstür bayrağı).
- **Yerel kupa:** 116 kulüplü tek maçlı eleme (7 tur; en itibarlı 12 kulüp ilk turu bay geçer), takvime
  bağlı tur haftaları, beraberlikte uzatma / penaltı, tur ve şampiyonluk ödülü, kupa ekranı, sezon
  geçmişinde şampiyon. Kupa maçı oynanabilir ya da simüle edilebilir; kupa istatistikleri lig
  istatistiklerinden ayrı tutulur.
- **Sözleşme yenileme** (oyuncunun maaş talebiyle; üst seviyeyi hedefleyen oyuncu reddedebilir) ve isteğe
  bağlı **sözleşme yardımcısı** (açıkken bitenleri kendiliğinden uzatır; kapalıyken yenilenmeyen oyuncu ayrılır).
- **Kart cezası:** kırmızı kart ya da her 5. sarı kart bir maç ceza; cezalı oyuncu kadroya alınmaz.
- **Maç geçmişi ekranı:** kulübün lig ve kupa maçları, skor, golcüler, oynandı / simüle edildi bilgisi.
- Kadro: ilk 11'e oyuncu sabitleme (★), diziliş ve oyun stili; sakat oyuncu oynatılmaz.
- Gelişim haftalara yayılır: yaş, oynama süresi, antrenman yoğunluğu ve odağı, antrenman tesisi,
  potansiyel açığı. Ağır antrenmanda getiri azalır, kondisyon düşer, sakatlık artar.
- Yaşlanma: 30'dan sonra önce fizik, 32'den sonra teknik, 35'ten sonra zihinsel özellikler geriler;
  potansiyel yaşlanmayı durdurmaz; emeklilik 32'den itibaren artan olasılıkla.
- Kondisyon, form ve sakatlık kalıcı yetenekten ayrı tutulur.
- Transfer: arama (mevki, yaş, sıralama, yalnızca serbest), doğrudan teklif, kulübün bedel beklentisi
  (ilk 11'de mi, sözleşme süresi, kadro genişliği), oyuncunun maaş talebi ve gelme isteği (itibar farkı),
  transfer dönemleri, serbest oyuncular, satış listesi, gelen teklifler, serbest bırakma. Yapay zekâ
  kulüpleri de birbirinden ve serbest havuzdan transfer yapar.
- Keşif: görülen potansiyel bir **aralıktır**; gözlemci seviyesi ve keşif süresiyle daralır.
- Altyapı: her sezon her kulübe gençler gelir (sayı ve kalite altyapı tesisine bağlı).
- Ekonomi: haftalık gelir (kademe, itibar, stat), maaşlar, tesis gideri, sezon ödülü; tesis yükseltme
  (antrenman, altyapı, stat, gözlemci ağı). Yapay zekâ kulüpleri de yatırım yapar, borçlanınca maaş azaltır.
- İstatistik ve geçmiş: oyuncu başına sezon × kulüp satırları (maç, dakika, gol, asist, ortalama puan,
  kart), kariyer toplamı, kulüp geçmişi; kademe bazında gol / asist / puan sıralaması; sezon geçmişi
  (şampiyonlar, yükselen / düşenler, gol kralları); dünya transfer geçmişi; kulüp efsaneleri.
- Kimlikler kalıcı: oyuncu `uid`, kulüp `id`; transfer geçmişi istatistiği koparmaz.
- Otomatik kayıt: her haftadan (maçtan) ve her transfer / tesis işleminden sonra. Kayıt/yükleme sonrası
  simülasyon aynı sonucu verir (tekrarlanabilirlik testli).
- Menajer seviyesi / deneyim puanı tutulur (henüz bir etkisi yok).

### Kısmi

- **Yapay zekâ oyun kalitesi:** çeşitli atak yolları ve geri kurulum var; pozisyon ve gol üretimi hedefin altında.
- **Stil dengesi:** yüksek pres fazla güçlü, "otobüs" fazla zayıf.
- **Hız / teknik dengesi:** hız zayıf savunmacıya karşı fark yaratıyor, iyi savunmacıya karşı neredeyse hiç.
- **Verkaç:** yapay zekâ yapıyor; kullanıcı için ayrı komut yok. **Çalım:** tek tür.
- **Akrobatik vuruş:** yalnızca koşullu animasyon etiketi.
- **Uzatma / penaltı serisi:** mantık yazıldı, oynanarak denenmedi; seri hesapla çözülüyor.
- **Hava durumu:** yalnızca saha renginde görsel fark. **Stat:** tek düzen, üç renk.
- **Animasyon ve görseller (0.5.0):** kodla üretilmiş 3B iskeletten piksel sprite atlası (9 yön + ayna; durma, yürüme, koşu, sprint, top dokunuşu, pas, vuruş, müdahale, kafa, vole, rövaşata, kayma, yerde, kaleci duruşu / tutuş / iki yöne dalış, sevinç, taç). Telefonda görsel kabulü yapılmadı; rövaşata ve dalış kareleri kaba.
- **Karakter etiketleri:** tanımlı ve etkili, ancak oyunculara rastgele atanıyor (%12) ve büyüklükleri
  oynanarak dengelenmedi. Dördünün (nişancı, zehirli, hızlı, joker) etkisi testle ölçüldü; diğer dördü
  (gözcü, kalkan, oyun kurucu, esnek bilek) kodda tanımlı ama ayrı ölçülmedi. Etiketler senin önerdiğin
  örnek isimlerdir; tanımlar benim önerimdir, kesinleşmiş karar değildir.
- **Pazarlık:** transfer teklifinde bedel üç hazır düzeyden biri, süre sabit 3 yıl; yenilemede süre sabit
  2 yıl. Karşı teklif, bonus, serbest kalma bedeli yok.
- **Hızlı simülasyon ile oynanan maçın gol düzeyi farklı:** simülasyon takım başı ~1,15 gole indirildi
  (önce ~1,4), yapay zekâ maç motorunda ~0,8. İstatistik sözleşmesi aynı, ama düzeyler henüz eşitlenmedi (gol krallığı gibi
  karşılaştırmaları etkiler).
- **Menajer seviyesi:** birikiyor, karşılığı (paket vb.) yok.
- **Moral:** alan var, kullanılmıyor.

### Eksik (henüz yok)

- Kıtasal turnuvalar, play-off; kiralama.
- Kulüp kurma, menajerlik teklifleri / kulüp değiştirme, millî takım.
- Paket açma sistemi.
- **Gerçek veri ve düzenleyici:** güncel kadrolar, gerçek ligler, takım / oyuncu düzenleme, veri paketi
  içe / dışa aktarma. Bkz. [VERI.md](VERI.md).
- Oyuncular arası karşılaştırma ekranı, rekorlar tablosu.
- Tekrar (replay), kupa töreni, farklı statlar, gerçek hava etkileri, nihai piksel sanat ve sesler.
- Kullanıcının kaleciyi yönetmesi; düğmelerin serbest sürükle-bırak yerleşimi; duran top taktik menüsü.
- Yedeğin dışa aktarılması (cihazda başka klasöre); şu an yedekler uygulamanın kendi klasöründe.

## Bilinen kusurlar ve doğrulanamayanlar

1. **İlk kullanıcı oynanış kaydı var.** OnePlus üzerinde yaklaşık 1:46 video, zaman damgalı karelerle
   incelendi. Kontrol hissi, zorluk ve tam maç değerlendirmesi henüz kullanıcıyla netleştirilmedi.
   Penaltı yerleşimi ve top/oyuncu okunurluğu öncelikli inceleme konuları (2026-11-23 notları).
2. **Gerçek cihazda kurulum ve ana menü doğrulandı.** OnePlus 15R üzerinde 0.4.0 ARM64 paketi ADB ile
   kuruldu; takip kontrolünde ana menü görüntülendi ve `RSS_BOOT_OK version=0.4.0` kaydı alındı.
   Performans (60 FPS hedefi), ısınma / pil, donanımsal çoklu dokunma, ekran uyumu ve ses ölçülmedi.
3. **Yapay zekâ maçlarında gol az:** denk kadrolarda 6 dakikalık maçta takım başına ~0,8 gol, ~5 şut;
   hedef ~1,2–1,6 gol, 7–10 şut. Ceza sahasına topla giriş takım başı ~2.
4. **Korner çok az** (takım başı ~0,2).
5. **Kariyer haftası telefonda ölçülmedi.** Masaüstünde bir hafta ~0,2 sn, kayıt dosyası 2,5 MB
   (20 sezon sonra ~4,7 MB). Telefonda hafta geçişi ve kayıt süresi bilinmiyor.
6. Kariyer ekranları 1200×540 mantıksal çözünürlükte denendi; dar ekranlarda (4:3, 16:9) tablo
   sütunlarının sığması denetlenmedi.
7. Hız dengesi testinde hızlı-tekniği zayıf oyuncu iyi savunmacıya karşı %1–5 başarıda; yeniden dengelenecek.
8. Baskı altında şut testinde savunmacı şut yolunu kapattığı için gol oranı %0; test düzeneği yeniden kurulmalı.
9. Kulüp kısaltmaları üretilmiş isimlerde çakışabilir (aynı ilk iki harf + aynı son ek).
10. `tools/setup_toolchain.sh` adımları tek tek doğrulandı ama betik boş bir makinede baştan sona koşulmadı.

## Sıradaki somut işler (öncelik sırasıyla)

1. **0.6.0 telefon kabulü:** joystick tepkisi / fren / dönüş hissi, iki düğmeli hareketlerin (dokun / tut /
   ↑ kaydır / ↓ iptal) parmakta güvenilirliği, kale ve çevrenin okunurluğu, FPS. Geri bildirime göre
   `balance.json` → `move` / `control` değerleri ve kaydırma eşiği (`TouchControls.SWIPE`) ayarlanacak.
2. Maç deneyimi 2. aşama adayları: hareket / top sürme / pas hızı hissinin telefonda ölçülüp ayarlanması;
   vuruş öncesi hazırlık (şut gücü doldururken) pozu; duran toplarda nişan çizgisi; serbest vuruş / penaltı
   kullanımı; gol sevinci ve kaleci kareleri; diğer tribünler ve hava efektleri; telefonda FPS ölçümü.
3. Aşama 3 kalanları: son bölge hücum davranışı, korner üretimi, stil dengesi, hız / teknik dengesi;
   hızlı simülasyon ile maç motoru gol düzeyinin eşitlenmesi.
4. Aşama 4 kalanları: kiralama, ayrıntılı pazarlık, karşılaştırma ve rekor ekranları, moralin etkisi,
   menajer seviyesinin karşılığı, telefonda hafta / kayıt süresi ölçümü.
5. Aşama 5: gerçek veri (kaynaklı ve etiketli), düzenleyici, kulüp kurma, menajer teklifleri, millî takım, paketler.
6. Aşama 6: nihai görseller, sesler, tekrar, törenler.

## Çalışma varsayımları (değiştirilebilir, senin kesin kararın değil)

- Motor: Godot 4.7.2, GDScript, GL Compatibility çizici.
- Maçlar 11'e 11; arayüz Türkçe; ana kamera yandan (sabit eğik bakış, θ≈44°, 15 px/m); 960×540 temel çözünürlük, ekran oranına göre genişler.
- Kontrol: varsayılan **İki düğme** (PAS, ŞUT; dokun / basılı tut / yukarı kaydır / aşağı kaydır = iptal). Üç düğme (ek ARA/KAY) ve Klasik 4 düğme ayarlardan seçilebilir. Sprint joystick ucunda (açma 0,93 / kapama 0,85).
- Paket kimliği `com.retrosoccerstar.game`; en düşük Android 7.0.
- Kariyer şimdilik **üretilmiş** bir İngiltere tipi piramitte (5 kademe: 20 + 4×24 kulüp, 3 çıkar 3 düşer)
  oynanır; gerçek İngiltere ligleri ve kadroları Aşama 5'te gelecek.
- Sezon 46 hafta; transfer dönemleri 1–7. ve 23–27. haftalar; kadro en çok 28, en az 14 oyuncu.

## 2026-11-22 — OnePlus 15R kurulum oturumu

- Mevcut `build/RetroSoccerStar.apk` (0.4.0) yeniden derlenmeden, `adb install -r` ile kuruldu: **Success**.
- Telefon modeli CPH2769; kurulu paket `com.retrosoccerstar.game`, versionCode 4, versionName 0.4.0, ARM64.
- Önce bilgisayar yetkilendirmesi, ardından Linux USB erişim izni engeli görüldü; son bağlantı `device` durumundaydı.
- Başlatma komutu `Status: ok` döndürdü ve uygulama süreci görüldü. Ancak ön planda telefonun arama
  ekranı vardı; oyun arka planda kaldı. Menü, `RSS_BOOT_OK` ve oynanış **henüz doğrulanmadı**.
- Açılış kayıtları: `docs/test_out/oneplus15r_boot_2026-11-22.log`; sonuç özeti:
  `docs/test_out/oneplus15r_install_2026-11-22.txt`.
- Kod/APK değişmedi, geçmiş başarılı testler tekrarlanmadı. Sıradaki adım: kullanıcı görüşmeden sonra
  oyunu açıp menüyü ve hızlı maçı deneyecek; gerekirse uygulamaya ait yeni açılış kayıtları incelenecek.

### Aynı gün takip kontrolü — açılış doğrulandı

- Bağlantı tekrar kuruldu; aktif kullanıcı 0 ve oyun bu profilde kurulu. `hidden=false`,
  `suspended=false`; standart MAIN/LAUNCHER etkinliği doğru çözümleniyor.
- Normal başlatma yolu üzerinden oyun ön plana getirildi. Ana menü görsel olarak doğrulandı
  (Kariyer, Hızlı Maç, Ayarlar, Nasıl Oynanır); günlükte `RSS_BOOT_OK version=0.4.0` var.
- Kanıtlar: `docs/test_out/oneplus15r_launch_2026-11-22.log` ve
  `docs/test_out/oneplus15r_menu_2026-11-22.png`. İlk oturumdaki menü belirsizliği çözüldü.
- Kullanıcı simgeyi uygulamalar menüsünde bulamadığını bildirdi. Android kurulum/başlatıcı kaydı sağlam;
  OnePlus Oyunlar uygulamasının simge gizleme ayarı olası neden, cihazdaki ayar henüz doğrulanmadı.
- Sıradaki adım: Oyunlar içindeki simge ayarını kontrol etmek ve kullanıcıyla hızlı maç/oynanış testi.

## 2026-11-23 — Kullanıcı oynanış videosu

- Kaynak: kullanıcının gönderdiği `WhatsApp Video 2026-11-23 at 4.07.45 PM.mp4` (~105,87 sn).
- Yöntem: yerel GStreamer ile 4 saniye aralıklarla kareler; 00:54–01:10 ve 01:39–01:43
  bölümleri ayrıca 1 saniye aralıklarla incelendi. Ses ve kesintisiz gerçek zamanlı video izleme yapılmadı.
- Hızlı maç seçimi, 0–19. maç dakikaları, dokunma işaretleri, penaltı/aut olayları, duraklatma ve
  menüye dönüş görüldü. Tam maç bitişi veya kariyer testi değil.
- 00:59 penaltı duyurusu; 01:01–01:03 oyuncular ceza sahası sınırı civarında dar, uzun bir çizgide
  toplanıyor. Bu duran top yerleşimi görsel olarak yapay; açık oyun yapay zekâsına genellenmemeli.
  01:04 aut görülüyor. Yerleşim/ayrışma kuralı kod ve tekrarlanabilir senaryo ile incelenecek.
- Görsel değerlendirme: top küçük; oyuncu sahipliği/yönü zor okunuyor; yarı saydam kontrol alanları
  saha oyuncularıyla örtüşüyor. Kamera yakınlığı ve top vurgusu için iyileştirme adayları.
- FPS, giriş gecikmesi, dokunma kaybı ve ses bu kare incelemesinden ölçülemez. Menüye dönüşü çökme
  olarak sınıflandırmadık: öncesinde duraklatma ekranı görülüyor.
- Örnek kareler: `docs/test_out/video_2026-11-23/059s.jpg`, `062s.jpg`, `064s.jpg`.
- Kaynak ve APK değişmedi; başarılı eski testler tekrar çalıştırılmadı. Sıradaki iş: penaltı dizilişini
  yeniden üretmek, ardından kamera/top okunurluğunu iyileştirmek ve kullanıcıyla kontrol hissini netleştirmek.

## 2026-11-28 — SSC22 referans videosu karşılaştırması

- Kullanıcı önceki sürümün mekaniklerini ve görsellerini hedefin çok altında buldu; bu geri bildirim
  açık kalite engelidir. Önceki teknik test sonuçları korunur ama ürün kabulü olarak yorumlanmaz.
- Yeni referans 102,82 sn; açılış ekranında SSC22, Crystal Palace (CPU) / Brentford (P) görülüyor.
- Tüm süre 4 sn aralıklarla; 4–5,4, 8–9,4, 38–39,4 sn dizileri 0,2 sn aralıklarla;
  78–80,8 sn dizisi 0,4 sn aralıklarla incelendi. Kesintisiz izleme/ses değerlendirmesi yapılmadı.
- Referansta da küçük oyuncular var: yalnızca kamera yakınlaştırmak ana çözüm değil. Koşu pozlarının
  yönü, gövde oranları ve gölgeler mevcut dikdörtgen kuklalardan daha okunur.
- Saha: kareli biçim deseni, yüzey tonları/gölgeler, tribün sıraları ve saha çevresi birlikte bir
  stadyum görünümü veriyor. RSS düz şeritleri ve ince, dik oyuncu gövdeleri aynı görsel bütünlüğü sağlamıyor.
- Sağda iki büyük düğme; RSS'de dört düğme. İki temel düğmeli, ileri komutları açıkça tanımlı seçenek
  geliştirme adayıdır; bütün ileri komutları kaldırma veya SSC eşlemelerini bildiğini varsayma.
- 38–39,4 sn örneğinde vuruş sonrası top oyuncudan ayrılırken kamera saha çizgileriyle birlikte
  yer değiştiriyor. Kamera hareketi oyuncu hareketinden ayrı değerlendirilmeli; giriş gecikmesi ölçülmedi.
- 78–80,8 sn serbest vuruşta hedef yönü noktalı çizgiyle gösteriliyor; duran top için anlaşılır
  yönlendirme önerisi. Bu kayıtta penaltı yok; SSC penaltısı hakkında sonuç çıkarılmadı.
- Kod incelemesi: `actors_view.gd` oyuncuları ilkel şekillerle çiziyor, yön/koşu bilgisi var fakat
  siluet değişimi sınırlı. `pitch_view.gd` düz şeritler çiziyor. `touch_controls.gd` dört düğme
  kullanıyor. Kamera kodunda zaten yumuşatma var; eksikliği "hiç yumuşatma yok" diye tanımlama.
- Sonraki uygulama hedefi: mevcut projeyi ve kariyeri koruyarak küçük bir maç denemesinde yönlü
  oyuncu animasyonu, saha görünümü ve temel pas/şut etkileşimini birlikte yenilemek. SSC kodu veya
  varlıkları kullanılmayacak. Referans kareler yalnızca inceleme kanıtı, oyuna eklenmedi.
- Kanıtlar: `docs/test_out/reference_2026-11-28/` (zamanlar, karşılaştırma ve seçili kareler).
- Bu oturum analizdir; oyun kodu/APK değişmedi, yeni oynanabilir sürüm veya kalite artışı doğrulanmadı.

## 2026-11-28 — 0.5.0: maç deneyimi yenileme, 1. aşama

Kullanıcı 0.4.0'ı oynanış ve görsel kalite açısından kabul etmedi; öncelik temel maç deneyimine çevrildi.
Kariyer sistemi, kayıt biçimi ve imzalama anahtarı korunarak yapılanlar:

**Teşhis (kod incelemesi + önceki video kareleri):** oyuncular 2,4 px'lik dikdörtgenlerden ~45 px boyunda
ince kuklalardı; saha izdüşümü (YS 0,78) ile oyuncu yükseklik ölçeği (ZS 0,92) tutarsızdı; yön yalnızca
baştaki 1–2 pikselden okunuyordu. Penaltıda 18 oyuncu kodla tek dikey çizgiye diziliyordu. Dört eşit düğme;
klasik kamerada ileri bakış yoktu; manuel değiştirme joystick yönünü dikkate almıyordu.

**Değişenler**
1. **Futbolcu çizimleri (yeni):** `game/src/match/figure_atlas.gd` eklem açılarıyla tanımlı bir 3B iskeleti
   saha ile aynı izdüşümde piksel piksel tarar (derinlik tamponu, sol-üst ışıkla iki ton, iç kontur, 1 px dış
   çerçeve). 19 canlandırma × 9 yön (sol yarı aynalanır) = 513 kare; renk katmanlara ayrık (çerçeve/krampon,
   ten, saç, forma, şort, tozluk), takım ve oyuncu rengi çalışma anında uygulanır. Atlas depoda PNG
   (`game/assets/sprites/figures.png`, üretim 1 sn). SSC varlığı / kodu kullanılmadı.
2. **Canlandırma ile top teması aynı olay:** vuruş canlandırması vuruş anında temas karesiyle başlar (komut
   gecikmez), sonra devam / toparlanma kareleri oynar; top sürmede simülasyondaki dokunuş anı
   (`SimPlayer.touch_at`, yalnızca görsel) ayağın topa uzandığı kareyi tetikler. Koşu fazı kat edilen
   mesafeden gelir; yürüyüş-koşu-sprint geçişinde faz süreklidir.
3. **Ortak görsel dil:** yeni izdüşüm (PPM 15, YS 0,70, ZS 0,714 — gerçek bir eğik bakış dönmesi). Çim:
   boyuna şerit + enine bant biçme deseni, doku, kale ağzı / penaltı noktası aşınması. Tek ışık yönü:
   futbolcu, top, kale çerçevesi / ağı, korner bayrağı, pano gölgeleri sağ-alta; üst tribünün yumuşak
   gölgesi sahaya düşer. Basamaklı üst tribün (seyirciler, koridorlar, çatı ve direkler), reklam panoları,
   kale arkası duvar, alt tarafta pano arkaları ve içinde takım renginde yedekler oturan kulübeler. Tribün
   12 ayrı çizim parçasıdır; ekran dışı parçalar motorca ayıklanır.
4. **Kamera:** topa sahip takımın hücum yönüne, kullanıcının top sürdüğü yöne ve top hızına göre ayrı
   yumuşatılan ileri bakış (top el değiştirince sıçramaz). Yakınlık ayarı (Geniş / Normal / Yakın).
   Görüş alanı 1200×540'ta ~80 m × 51 m (öncekinde oyuncular iki kat büyüktü). Yalnızca yakınlaştırma yapılmadı.
5. **Pas seçenekleri:** top kullanıcıdayken joystick yönündeki alıcı beyaz yanıp sönen halkayla gösterilir
   (pasla aynı `pick_receiver` kuralı); ekran dışındaki arkadaşlar kenarda numaralı okla, alıcı ise beyaz
   büyük okla gösterilir. Radar alttan üst ortaya, küçük ve saydam olarak taşındı.
6. **Sade kontrol düzeni (varsayılan):** 2 büyük ana düğme (PAS, ŞUT) + 2 küçük yardımcı (ARA, KOŞ).
   Yeni hareket yığılmadı: düğmeler Klasik düzenle aynı işi yapar; tek fark PAS-basılı'nın sade düzende
   konuma göre orta (son bölge kanat) ya da uzun pas olması. Klasik 4 düğme ayarlardan / duraklatmadan seçilir.
7. **Oyuncu değiştirme:** DEĞİŞ, joystick bir yöne itiliyken o yöndeki (topla ilgili) oyuncuya geçer; yönsüzken
   topa en uygun oyuncuya (topun gerisinde kalan daha az uygun). Karma kipte serbest topta başka oyuncu
   belirgin biçimde önce ulaşacaksa otomatik geçiş.
8. **Penaltı yerleşimi:** vurucu ve kaleci dışındakiler ceza sahası ve yayın dışında, ceza sahası çizgisi
   boyunca ve yay arkasında iki takım dönüşümlü, ≥2,2 m aralıklı; hücum eden takım iki savunmacısını geride,
   savunan takım bir-iki forvetini orta sahada bırakır.
9. Sürüm 0.5.0 / versionCode 5; kullanım kılavuzu, oyun içi yardım güncellendi.

**Doğrulananlar** (ayrıntı: TEST_OZETI.md §7): penaltı testi eski kodda KALDI (18 oyuncu 3 m'lik şeritte,
1–2 oyuncu yayın içinde), yeni kodda 6/6 durumda geçti; kontrol mantığı testi geçti; `smoke`, `user_pass`,
`subs` geçti; 64 maçlık denk seri tabanla tutarlı (zaman aşımı 0). Xvfb'de gerçek oyun görüntüleri ve
emülatörde (2400×1080, uçak modu) 0.4.0 üzerine güncelleme kurulumu, menü, hızlı maç, dokunmayla pas,
eski kariyer kaydının açılması doğrulandı. Kanıt görüntüleri: `docs/test_out/visual_0.5.0/`.

**Doğrulanmayanlar / kalan sorunlar**
- **Telefonda denenmedi:** OnePlus 15R'de FPS (tribün parçaları binlerce dikdörtgen çiziyor), okunurluk,
  dokunma hissi. Emülatör yazılımsal çizer; performans göstergesi değildir.
- Hareket / top sürme / pas / şut fiziği ve hızları bu aşamada değiştirilmedi; "his" iyileşmesi yalnızca
  görsel geri bildirim, alıcı göstergesi, kamera ve değiştirme mantığı üzerinden. Telefon geri bildirimiyle ayarlanacak.
- Vuruş öncesi hazırlık (geri salınım) karesi gösterilmiyor (komutu geciktirmemek için temas karesiyle başlıyor).
- Aynalama yüzünden sola bakan oyuncunun vuruş bacağı görsel olarak ters ayak olabilir.
- Rövaşata ve kaleci dalış kareleri kaba; enine dalışta kaleci ince dikey bir figür olarak görünür.
- Açık yeşil gibi çime yakın formalar dış çerçeve sayesinde seçiliyor ama soluk.
- Alıcı göstergesi yalnızca yerden pas kuralını gösterir (ara pası / havadan için yok).
- Sade düzende hâlâ iki küçük yardımcı düğme var (ARA, KOŞ); tamamen iki düğmeli kullanımda ara pası ve çalım yok.
- Duran toplarda nişan çizgisi, penaltı kullanma biçimi, yan / kale arkası tribünler, hava parçacıkları yok.
- Görsel denemeler otomatik pilotla; insan oynanışı yapılmadı.


## 2026-11-28 — 0.5.0 kullanıcı videosu ve hareket teşhisi

- Kullanıcı kendi telefonunda kurup oynadı; futbolcu grafikleri olumlu, oynanış ham ve joystick
  yönlendirmesi gecikmeli / buzda kayma hissinde. Bu, bütün görsellerin ya da performansın kabulü değildir.
- Yeni video 156,446 sn; 0–150 sn 6 sn aralıkla, 18–21 sn 0,2 sn aralıkla kareler incelendi.
  19,4–20,6 sn arasında joystick yukarı dönerken seçili 7 numara sağ-alt ilerleyişini sürdürüyor;
  yakın rakip/temas ve hareketli kamera nedeniyle bu kesit tek başına neden veya gecikme ölçümü değildir.
- Mevcut motorun gerçek `_steer` / `_update_player` yöntemleriyle ayrı, sabit koşullu teşhis yapıldı:
  65 özellik, tam kondisyon, topsuz sprint 7,57 m/sn, 60 Hz. Durma (≤0,1 m/sn): 0,317 sn / 1,111 m;
  ters yöne hareket başlangıcı: 0,317 sn; ters yönde hızın %90'ı: 0,850 sn. Bunlar cihaz gecikmesi değil.
- Top 1,5 m sağda ve durağanken seçili oyuncu sola komut alıyor: sürme yardımının 1/2/3 düzeylerinde
  ilk adım sağa çıktı. Sıfır yön komutunda bütün yardım düzeylerinde topa doğru adım oluştu.
  Bu tek adımlık kontrollü örnek; tam maçta topun hareketini / sahiplik değişimini taklit etmiyor.
- Tam sola hareket eden, sağa bakan figür 60 güncelleme sonra hâlâ sağa bakıyor (noktasal çarpım −1).
  Tam zıt vektörlerin normalize edilmiş doğrusal karışımı bu özel durumda yönü çevirmiyor.
- Kodda ayrıca pas sonrası aynı yöndeki girdiyi en fazla 1,8 sn bastıran yardım var; farklı yön veya
  bırakma kilidi açabiliyor. Bu oturumda bu yol için ayrı çalışma testi yapılmadı.
- Oyun kaynağı, denge ayarları ve APK değiştirilmedi. Teşhis betiği, çıktısı ve bildirim içermeyen
  ayrıntı kareleri `docs/test_out/response_0.5.0/` altında. Önceki kabul serileri tekrarlanmadı.
- Sıradaki adım: bu bulgular üzerinden kontrol önceliği ve hareket tepkisi düzeltmesi; aynı senaryolarda
  önce/sonra ölçümü, ilgili pas/sürme testleri ve yeni deneme APK'sında telefon kabulü.

Teşhis sonrası derleme denetimi: `tools/check.sh` → 35 betik, 0 hatalı.


## 2026-12-02 — 0.6.0: hareket tepkisi, iki düğmeli kontrol, kale ve çevre

**Okunanlar ve yöntem.** CLAUDE.md, AGENTS.md, ana gereksinim, DURUM, TEST_OZETI ve
`test_out/response_0.5.0/` (Codex teşhisi: `probe.gd`, `probe.txt`, `evidence.json`, 18–21 sn kare
tabakaları). Videolar bu oturumda yeniden oynatılmadı / kare çıkarılmadı; video gözlemi Codex'in
örneklenmiş karelerinden (6 sn aralık + 18–21 sn 0,2 sn) ibarettir. Kodda teşhis edilen nedenler:
(1) sürme yardımı yönü topa doğru `lerp` ile çekiyordu — top öndeyken ters komut bastırılıyordu;
(2) bırakınca: top sahibi kullanıcı topa yürütülüyordu + serbest topta "kovalayıcı" kullanıcı da yürütülüyordu;
(3) düşük ivme / fren / dönüş; (4) bakış yönü doğrusal karışım → tam 180°'de dönmüyordu; (5) pas sonrası
50° pencereli 1,8 sn kilit; (6) sürülen top 1,0 m erişimin dışındayken vuruş 0,8 sn tamponda bekliyor,
çoğu kez hiç çıkmıyordu.

**Yapılanlar.**
1. Hareket (`balance.json` → `move`): ivme 7+9·a → 15+12·a, dönüş 9+17·ç → 24+20·ç, fren çarpanı 1,75,
   ters yöne dönüşte ek kesme (`reverse_brake` 1,3), bakış açısal dönüş (`face_turn` 20 rad/sn). Azami hız
   ve genel oyun hızı DEĞİŞMEDİ. İki takıma aynı fizik.
2. Sürme (`control`): kullanıcı yardımı yalnızca top komut yönündeyken (±~60°) çizgiyi düzeltir; ters/yan
   komutu bastırmaz. Joystick bırakılınca kullanıcı oyuncusu durur; top uzanma mesafesindeyse (`stop_reach`
   1,3 m × kontrol) tabanla kesilir. Ters komutta top kesilir, sonra "geri çekme" dokunuşuyla oyuncunun
   varacağı hıza göre yeni yöne itilir (isabet bedeli; esnek bilek farkı korunur). Komut topun gidişinden
   ≥50° saparsa dokunuş beklemesi atlanır, top 1,1 m'ye kadar uzanarak çevrilir. Dokunuş itişleri kısaldı
   (koşu 0,9→0,6, sprint 2,3→1,4). Top bağımsız nesne olarak kaldı.
3. Vuruş: sürülen topa 1,35 m'ye kadar uzanarak vurulur; tampondaki vuruşta oyuncu topa yönelir.
4. Pas sonrası: kilit yalnızca parmak pas yönünde hiç oynamazken (±20°, büyüklük ±0,25) sürer; en küçük yeni
   hareket ya da bırakma kilidi hemen açar. Kullanıcı alıcısının otomatik karşılama noktası, topun ilk
   dokunuşta kontrol edilebilir hıza düştüğü ilk erişilebilir nokta. Serbest topa kendiliğinden yürüme kaldırıldı.
5. Kontrol: **İki düğme** varsayılan (PAS, ŞUT). Dokun / basılı tut-bırak = temel eylem; YUKARI kaydır =
   ikinci eylem (eşikte hemen çıkar: PAS↑ ara pası, ŞUT↑ konuma göre orta / aşırtma / uzun, savunmada BAS↑
   kayarak); AŞAĞI kaydır ya da parmağı düğmeden 2,2 yarıçap uzakta kaldırmak = iptal; yana kayma yok sayılır.
   Düğme yazıları bağlama göre değişir (PAS/ŞUT ↔ DEĞİŞ/BAS, alt satırda ikinci eylem), basılıyken güç ve
   önizleme ("ORTA", "İPTAL", "ŞUT 64%"), çıkan eylem kısa süre yazılır. İlk maçta kontrol kartı (≥3 sn,
   sonra dokununca kapanır; bir kez). Üç düğme ve Klasik düzen ayarlarda / duraklatma menüsünde.
   Sprint eşiği titremesin diye açma/kapama ayrı. Nasıl Oynanır ve duraklatma metni yeniden yazıldı.
6. Kale (`goal_art.gd`): kalın gölgeli çerçeve, arka destek çubukları, dünya koordinatında 0,36 m gözlü,
   sarkan / şişen ağ, içi gölgeli kutu, tek yönlü gölge. Ön parçalar oyuncu ve topla derinliğe göre sıralanır.
   Top ağa değince yalnızca görsel, sönümlü esneme (MatchSim "net" olayı; gol kararından sonra). Gol fazında
   top artık ağdan hafif seker, tavanın üstüne çıkmaz (karar sonrası, yalnızca kale içinde).
   **Sınır:** bu izdüşümde kale ağzı düzlemi kameraya tam yandan bakar; direkler ve üst direk ekranda aynı
   dikey çizgiye düşer. Hacim izdüşüm bozulmadan bu yollarla verildi.
7. Çevre: özgün marka yazılı (3×5 piksel yazı tipi) kutu panolar + gölge, beton yürüme yolları (iki yan ve kale
   arkası), panolara kadar çim, kulüp renkli tribün ön duvarı, üst yüzü görünen kale arkası duvarı, saydam
   çatılı / gölgeli kulübeler, biraz daha belirgin saha çizgileri. Seyirci sayısı artırılmadı.
8. Hata ayıklama: `--rss-auto=play` (kullanıcı takımı, otomatik pilotsuz), `--rss-scene=goal` (14 m'den şut).

**Doğrulananlar** (ayrıntı TEST_OZETI §10): yeni `response strict` testi eski kodda KALDI, yeni kodda GEÇTİ;
Codex sondası değiştirilmeden aynı koşullarda yeniden koşturuldu (dört bulgu giderildi); `gestures` testi
(22 durum) GEÇTİ; etkilenen user_pass, controls, speed_balance, shot_skill, far_corner, cross_lead, traits,
strength_independence, smoke GEÇTİ; 112 maçlık seri sağlıklı; derleme 37 betik 0 hata; Xvfb ve emülatör
görüntüleri; APK imzası aynı sertifika; emülatörde 0.5.0 üzerine güncelleme ve maç.

**Doğrulanmayanlar / kalan sorunlar.**
- Telefonda denenmedi: his, gerçek dokunma gecikmesi, iki parmakla eşzamanlı kullanım, FPS (yeni ağ ve panolar
  çizim komutu ekledi; ölçülmedi). Tüm sayılar simülasyon tepkisidir, cihaz gecikmesi değildir.
- Kaydırma eşiği (34 birim) ve ikinci eylemlerin keşfedilebilirliği parmakta denenmedi.
- Yardım 0'da 90° keskin dönüşte top kaybı olabiliyor (bilinçli: yardım yok = beceri).
- Daha hızlı ivme yapay zekâ maçlarını da hızlandırdı: gol 0,78 → 1,00, şut 4,8 → 6,3, pas sayısı 56 → 64
  (takım başı). Bu bir yan etkidir; gol hedefine yaklaştırıyor ama ayrıca dengelenmedi.
- Ağ esnemesi küçük; telefonda fark edilirliği bilinmiyor. Topun dış yan ağa çarpması canlandırılmıyor.
- Kale arkası ve yan tribünler yok; seyirci hâlâ piksel gürültüsüne yakın; hava efektleri yok.
- Sade düzende çalım (skill) yok; yalnızca Klasik'te.

## 2026-12-06 — 0.6.1: telefonda kurulum ve test

Telefon USB hata ayıklamasıyla bağlandı (OnePlus CPH2769, Android 17, Adreno 829, 2800×1272, ekran 60 Hz modunda).
0.6.0 0.5.0'ın üzerine kuruldu; telefonda üç sorun görüldü ve düzeltildi, 0.6.1 olarak yeniden kuruldu.

**Telefonda bulunan ve düzeltilen**
- Duraklatma paneli 540 px mantıksal yüksekliği aşıyordu: "Maçtan çık" ekran dışındaydı (0.6.0'da uzayan
  kontrol metni). Düğme "Devam et" yanına, Kamera ve Yakınlık tek satıra alındı. Telefonda panel sığıyor,
  "Maçtan çık" ana menüye dönüyor.
- Kamera kale çizgisinin yalnızca 7 m ötesine gidiyordu; uçta kale ve kaleci sol alttaki joystick'in altında
  kalıyordu. Pay 12 m (`MatchScreen.CAM_END_X`). Telefonda kaleci joystick'in sağında görünüyor.
- Kullanıcı topla hareketsiz durunca rakip blok 7 m'de sonsuza dek bekliyordu (telefonda 10+ oyun dakikası,
  başsız 106,9 sn). Taşıyıcı 3 sn neredeyse durursa (`ai.idle_press_t`, `ai.idle_press_speed`) baskı
  etkinleşiyor ve müdahale eşiği tehlike bölgesindeki gibi düşüyor. Kural iki takıma aynı; yapay zekâ serisi
  bayt bayt değişmedi (yapay zekâ taşıyıcıları hiç 3 sn durmuyor). En uzun tutma 11,9 sn; kalan süre ayakta
  müdahalelerin duran taşıyıcıya karşı başarısız olmasından (topu koruma) — ayarlanmadı.

**Telefonda ölçülen / görülen**
- Kare hızı SurfaceFlinger timestats ile: boşta 20 sn 1208 kare, ADB dokunuşlarıyla 16 sn 951 kare,
  56 sn'lik iki maç parçası 3365 / 3398 kare; kareler arası süre her örnekte 16 ms, atlanan kare 0.
  Ekran 60 Hz modundaydı; 120 Hz'de ölçülmedi.
- ADB `input` dokunuşları gerçek parmak değildir: kaydırma eşiği, iki parmak aynı anda ve his doğrulanmadı.
- Pano yazıları telefonda okunuyor ama çok küçük (harf yüksekliği ~12 piksel ≈ 0,7 mm).
- Kale arkasında boş beton şerit daha görünür (kale arkası tribün yok).
