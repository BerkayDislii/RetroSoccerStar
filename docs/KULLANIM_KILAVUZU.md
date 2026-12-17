# Retro Soccer Star — Kısa kullanım kılavuzu (sürüm 0.6.1)

Bu sürüm bir **geliştirme sürümüdür**: Hızlı Maç ve Kariyerin ilk dilimi oynanabilir. Bütün kulüpler
ve futbolcular üretilmiştir; gerçek kadro verisi henüz yoktur.

## Kurulum

`build/RetroSoccerStar.apk` dosyasını telefona kopyalayıp aç. Android 7.0 ve üzeri gerekir.
İnternet, hesap ya da izin istemez. Oyun yatay ekranda çalışır.

## Menü

- **Hızlı Maç:** Takımını, rakibi, zorluğu, maç süresini ve havayı seç; "Maça başla".
  "İzle (YZ - YZ)" iki yapay zekâ takımını izletir. Takımlar üretilmiş örnek takımlardır.
- **Ayarlar:** kontrol düzeni (İki düğme / Üç düğme / Klasik), kamera ve kamera yakınlığı, maç süresi, oyun hızı, zorluk, yardımlar, oyuncu değiştirme, düğme boyutu /
  saydamlığı / konumu, ses düzeyleri (ana, tribün, efekt, arayüz), görsel kalite, FPS göstergesi.
- **Nasıl Oynanır:** kontrol özeti (oyun içinde de duraklatma menüsünde görünür).
- **Kariyer:** üç kayıt yuvası; aşağıdaki "İlk kariyer" bölümüne bak.

## Kontroller

**Sol taraf — sanal joystick.** Ekranın sol yarısında dokunduğun yerde belirir. Sonuna kadar
itersen futbolcu sprint atar (sarı halka yanar). Joystick'i bırakınca oyuncu durur; topa kendiliğinden
yürümez. Top ayağındayken bırakırsan ya da ters yöne çekersen oyuncu topu tabanıyla keser.

**Kontrol düzeni (0.6.0; Ayarlar ya da duraklatma menüsü):**
- **İki düğme (varsayılan):** yalnızca **PAS** ve **ŞUT**. Her düğmede:
  - **dokun / basılı tut-bırak** → temel eylem (bırakınca çıkar; basılı tutma süresi gücü belirler),
  - **yukarı kaydır** → ikinci eylem (eşik geçilince hemen çıkar, bırakmayı beklemez),
  - **aşağı kaydır** ya da parmağı düğmeden uzakta kaldırmak → **iptal** (hiçbir şey çıkmaz),
  - yana kayan parmak eylemi değiştirmez.
  Düğmenin altındaki küçük yazı ikinci eylemi gösterir; basılıyken düğmenin üstünde güç ve seçilen
  eylem ("ŞUT 64%", "ORTA", "İPTAL") yazar. İlk maçta kısa bir kontrol kartı çıkar.
- **Üç düğme:** iki düğmeye ek **ARA** (dokun: ara pası, basılı: orta / uzun) — savunmada **KAY**.
- **Klasik:** eski dört düğme (PAS, ŞUT, ARA, KOŞ); çalım yalnızca burada (KOŞ'a kısa dokun).

**Okunurluk yardımları:** topun ayağındayken joystick yönünde pası alacak arkadaş beyaz yanıp sönen
halkayla gösterilir. Ekran dışındaki arkadaşların ekran kenarında numaralı okla gösterilir.

### Hücumda (iki ve üç düğme)

| Düğme | Dokun | Basılı tut-bırak | Yukarı kaydır | Aşağı kaydır |
| --- | --- | --- | --- | --- |
| **PAS** | Yerden pas (joystick yönündeki arkadaşa) | Daha sert yerden pas | **Ara pası** (koşu yoluna) | İptal |
| **ŞUT** | Şut | Şut, süre = güç; joystick köşeyi seçer | Konuma göre **ORTA** (son bölgede kanattan), **AŞIRT** (kale önünde) ya da **UZUN** top — düğmede yazar | İptal |

- **Falso:** vuruşun hemen ardından joystick'i yana çek; top o yöne kıvrılır.
- **Tek vuruş:** top sana gelirken PAS ya da ŞUT'a basarsan durdurmadan vurursun (vole / kafa).
- **Pas sonrası:** joystick'i pas yönünde hiç oynatmazsan alıcı topa gelir. Joystick'i oynattığın
  (ya da bırakıp yeniden ittiğin) anda alıcının kontrolü sende.

### Savunmada (iki ve üç düğme)

| Düğme | Dokun / bas | Basılı tut | Yukarı kaydır |
| --- | --- | --- | --- |
| **DEĞİŞ** (PAS) | Topa en uygun oyuncuya geç; joystick bir yöne itiliyken o yöndeki oyuncuya | Baskı (takım arkadaşın da prese çıkar) | — |
| **BAS** (ŞUT) | Ayakta müdahale | — | **Kayarak müdahale** |

- Ayakta müdahale, top rakibin ayağından açıldığında daha başarılıdır. Arkadan girersen faul olur.
- Kayarak müdahale etkili ama risklidir: ıskalarsan yerde kalırsın; adama çarparsan kart görebilirsin.

### Klasik düzen

PAS (dokun: yerden, tut: havadan) • ŞUT (tut-bırak: güç; yukarı: aşırtma, aşağı: alçak) • ARA (dokun:
ara pası, tut: orta) • KOŞ (tut: sprint, kısa dokun: çalım). Savunmada DEĞİŞ / BAS / KAY / KOŞ.

### Duran toplar

Top kullanılmaya hazır olduğunda joystick ile nişan al; **PAS** (kısa), PAS yukarı (ara / uzun),
**ŞUT** ya da ŞUT yukarı (kornerde ve uzak serbest vuruşta orta) ile kullan. Taçta PAS kullanılır.
12 saniye beklersen yapay zekâ kullanır.

### Taktik ve oyuncu değişikliği

Maçı duraklat (sağ üst) → **Taktik ve oyuncu değişikliği**.

- **Diziliş** ve yedi taktik ayarı (pres yüksekliği, savunma çizgisi, genişlik, direkt oyun, tempo,
  risk) anında geçerli olur. Yüksek pres top kazandırır ama kondisyon tüketir; yüksek çizgi rakibi
  kalenden uzak tutar ama arkaya atılan toplara açıktır.
- **Değişiklik:** önce çıkacak oyuncuya (yanında kondisyon yüzdesi yazar), sonra yedeğe dokun.
  Değişiklik ilk duran topta ya da devre arasında yapılır. Beş hakkın vardır.

### Ekrandaki göstergeler

- Sarı halka ve ok: kontrol ettiğin oyuncu. Altındaki çubuk: kondisyon.
- Beyaz halka: pasın hedefindeki arkadaşın.
- Topun gölgesi ve yükselince çıkan iniş halkası: havadaki topun nereye düşeceği.
- Altta mini radar; üstte skor ve oyun saati. Sağ üstte duraklatma.

## Ayarlar hakkında

- **Kamera:** *Klasik yan* sabit yakınlıkta topu izler. *Dinamik yan* hücum yönüne doğru önünü
  gösterir ve sınırlı ölçüde yakınlaşıp uzaklaşır; sarsıntı ve otomatik yakınlaştırma ayrı ayarlanır.
  İki kamera da aynı kontrol yönlerini kullanır.
- **Maç süresi:** 3–20 dakika (toplam). Oyun saati 90 dakikaya ölçeklenir; kondisyon tüketimi maç
  süresinden bağımsız olarak aynı toplamı verir.
- **Oyun hızı:** 0,70×–1,30×. Fizik adımı sabittir; hız yalnızca saniyede işlenen adım sayısını değiştirir.
- **Zorluk:** rakibin karar sıklığını, karar isabetini, tepki süresini ve markaj sıkılığını değiştirir.
  Rakibe gizli hız/şut bonusu vermez.
- **Top sürme yardımı:** topun ayağa yakınlığı ve yön değiştirmedeki toleransı ayarlar. Kapalıyken
  dokunuşlar daha uzun ve hataya açıktır; yüksekken top yakın kalır ama yine de ayrı bir nesnedir ve
  müdahaleyle alınabilir.
- **Pas / nişan yardımı:** şutta kale çerçevesine yuvarlama payını ve pas alırken otomatik karşılamayı belirler.
- **Oyuncu değiştirme:** Otomatik / Karma / Manuel.

## İlk kariyer

1. **Kariyer → boş bir yuva → Yeni kariyer.** Kademe seç (1 en üst, 5 en alt) ve listeden bir kulübe
   dokun. Küçük bir kulüple başlamak için 5. kademeyi seç. Dünya her yeni kariyerde yeniden üretilir.
2. **Kulüp merkezi** sıradaki maçı gösterir. **Maçı oyna** ile sahaya çıkarsın; **Simüle et** ile hafta
   hızlıca geçer. Her iki durumda da ligdeki diğer bütün maçlar oynanır ve oyun kaydedilir.
3. **Kadro ve taktik:** diziliş ve oyun stilini seç. ● ilk 11, ○ yedek. Bir oyuncuya dokunup
   **İlk 11'e sabitle** dersen (★) o oyuncu her maç başlar; sabitlemediğin yerleri en uygun ve en fit
   oyuncular doldurur. Sakat oyuncu oynatılmaz. Maç sırasında taktik ve değişiklik için duraklat.
4. **Transfer ve keşif:** mevki, yaş ve sıralamaya göre ara. Oyuncuya dokun; kulübün istediği bedel ve
   oyuncunun maaş talebi görünür. Üç teklif düzeyinden birini seç. Kulüpten transfer yalnızca transfer
   döneminde (1–7. ve 23–27. haftalar) yapılır; serbest oyuncular her zaman alınabilir. Potansiyel bir
   **aralık** olarak görünür; **Keşfe gönder** dersen aralık her hafta daralır. Kendi oyuncunu satmak
   için **Satış listesine koy**; gelen teklifler transfer ekranının üstünde çıkar.
5. **Antrenman ve tesisler:** yoğunluk (hafif / normal / ağır) ve odak seç. Ağır antrenman gelişimi
   biraz hızlandırır ama kondisyonu düşürür ve sakatlığı artırır. Antrenman tesisi gelişimi, altyapı
   gelen gençleri, stat geliri, gözlemci ağı keşfi iyileştirir.
6. **Puan durumu / İstatistikler / Geçmiş:** bütün kademelerin tabloları, gol-asist-puan sıralamaları,
   sezon geçmişi, transferler ve kulüp efsaneleri. Oyuncu ayrıntısında sezon sezon ve kulüp kulüp
   istatistikler ile kariyer toplamı vardır.
7. **Kupa:** 116 kulübün katıldığı tek maçlı eleme turnuvası (tur haftaları 4, 10, 16, 22, 28, 34, 40).
   Tur haftasında kulüp merkezinde önce kupa maçı çıkar; oynayabilir ya da simüle edebilirsin. Berabere
   biterse uzatma ve penaltılar oynanır (penaltı serisi şimdilik hesapla sonuçlanır).
8. **Sözleşmeler:** oyuncu ekranında **Sözleşme uzat** ile 2 yıl uzatırsın (oyuncu maaş talep eder).
   Antrenman ve tesisler ekranındaki **Sözleşme yardımcısı** açıkken bitenler kendiliğinden uzar;
   kapatırsan yenilemediğin oyuncu sezon sonunda ayrılır.
9. **Cezalar:** kırmızı kart ya da 5. sarı kart bir maç cezadır; cezalı oyuncu kadroya alınmaz.
10. Sezon 46 haftadır. İlk üç yükselir, son üç düşer (5. kademeden düşme yoktur). Sezon sonunda oyuncular
   yaş alır, bazıları emekli olur, altyapıdan gençler gelir.

Bu sürümde olmayanlar: kıtasal kupalar, kiralama, ayrıntılı pazarlık, kulüp kurma, menajerlik
teklifleri, millî takım, paketler, gerçek kulüp ve oyuncu verisi.

## Kayıt

- Oyun her haftadan (maçtan) ve her transfer / tesis işleminden sonra **kendiliğinden kaydeder**.
- Üç kayıt yuvası vardır. Her yuvada son kayıtla birlikte bir önceki sağlam kayıt da tutulur; son
  kayıt bozulursa oyun öncekine döner ve bunu yuva ekranında belirtir.
- Yuva ekranında **Yedek → Şimdi yedek al** ile istediğin anın yedeğini alabilir, sonra **Bu yedeğe dön**
  ile geri yükleyebilirsin. Yedekler uygulamanın kendi klasöründedir; uygulamayı kaldırırsan silinir.
- Maçın ortasında oyundan çıkarsan o maç oynanmamış sayılır (iki kez sayılmaz); kariyer maç öncesindeki
  kayıttan devam eder.
- Ayarlar ayrıca kaydedilir.
