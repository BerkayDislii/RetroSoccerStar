# Retro Soccer Star — Ana geliştirme promptu

Bu dosyanın tamamını Claude'a gönder. Metin, oyun sahibinin birinci tekil şahıs ağzından yazılmış bağımsız bir geliştirme talimatıdır. Hedef oyunun kendisi ve kurulabilir Android APK'sıdır; bu dosya APK değildir.

---

## 1. Görevin ve teslim hedefin

Benim için **Retro Soccer Star** isimli, tamamen çevrimdışı çalışan, dokunmatik kontrollü, yatay ekranlı bir Android futbol oyunu geliştir. İstediğim nihai teslim, telefonuma indirip kurabileceğim gerçek bir APK. Ayrıca kaynak projeyi ve tekrar derlemeyi mümkün kılan dosyaları teslim et; fakat benim oyunu oynayabilmek için kod yazmamı, oyun motoru öğrenmemi veya Android geliştirme ortamı kurmamı gerektirme.

Sen oyun tasarımı, programlama, görsel/ses üretimi veya uygun varlıkların entegrasyonu, test, dengeleme ve paketleme işlerini üstlen. Sadece fikir, tasarım belgesi, statik ekranlar, sahte çalışan düğmeler veya tarayıcı demosu sunarak işi tamamlanmış sayma.

Önce mevcut ortamında dosya oluşturma, komut çalıştırma, bağımlılık edinme, oyun motoru kullanma, Android derleme, APK imzalama ve çıktı dosyası sunma yeteneklerini kontrol et. Motoru, gerçekten kullanılabilir araçlara ve bu oyunun gereksinimlerine göre kendin seç. Kullanacağın sürümleri ve Android dışa aktarma adımlarını resmî belgelerden doğrula ve sabitle. Beni motor seçimiyle uğraştırma.

Ortamın APK derleyemiyorsa bunu başlangıçta açıkça söyle. Uygulanabilir en az müdahaleli yolu belirt; yapabildiğin proje çalışmalarını sürdür. Derlemediğin, kurmadığın veya denemediğin bir çıktıyı bunları yapmış gibi sunma. Kaynak kodun uzantısını APK yapma. Haricî hesaba yükleme, yayınlama, ücretli hizmet kullanma veya ödeme yapma yetkisini varsayma. Bu kişisel bir oyun; mağazada yayımlamak gerekmiyor.

## 2. Oyunun kimliği ve benim motivasyonum

Android'de ücretli Super Soccer Champs 2022'yi dokunmatik kontrollerle yaklaşık 500 saat oynadım. Sensible Soccer / SWOS ve Kick Off geleneğindeki hızlı, akıcı retro futbolu seviyorum. Özellikle **yandan kamera**, basit kontroller, akıcı paslaşma ve İngiltere'nin alt liglerinden küçük bir takımı alıp büyütmek benim için çok önemli.

Bir oturuşta saatlerce sezon oynayabiliyorum. Transferler, genç oyuncu keşfi, gelişim, yükselme, goller, kurtarışlar ve kupalar kulüple bağ kurmamı sağlıyor. Ara sıra millî takımla da oynuyorum. Oyuncu istatistiklerini, özellikle sezon sonu gol ve asistlerini incelemeyi seviyorum.

Yeni oyun tanıdık retro futbol hissini korusun; daha iyi maç motoru, daha akıllı rakipler, çok daha derin kariyer ve ölçülü görsel yenileme sunsun. Orijinal oyunun varlıklarını veya kodunu kopyalamadan kendi görsel ve işitsel kimliğini oluştur.

Temel ilkeler:

- Benim takımımın güçlenmesi rakiplerin beceriksizleşmesine yol açmamalı.
- Hız tek başına bütün diğer özellikleri ve taktikleri geçersiz kılmamalı.
- Kariyer ilerledikçe eğlenmek için sürekli yeni kariyer başlatmak zorunda kalmamalıyım.
- Güçlü rakibi yenmek değerli olmalı; daha zayıf kadroyla iyi oynayarak rekabet edebilmeliyim.
- Kontroller sade, komutlar anlamlı ve tepkiler tutarlı olmalı.
- Menüde görünen bir özellik sahada veya kariyerde gerçek etki yaratmalı.
- Tamamı tek oyunculu ve çevrimdışı olmalı. Reklam, enerji bekleme sistemi, gerçek para mağazası, hesap zorunluluğu ve çevrimiçi mod istemiyorum.

## 3. Kesinleşmeyen ayrıntılar ve çalışma varsayımları

Yukarıdaki ve aşağıdaki kullanıcı gereksinimleri zorunlu kapsamdır. Bu bölümdekiler geliştirmeyi başlatmak için önerilen, değiştirilebilir varsayımlardır; benim açıkça belirlediğim kararlar gibi sunma.

- Standart maçlar 11'e 11; arayüz öncelikle Türkçe.
- Ana kamera yandan, ekran yatay; ayarlar ve kontrol yerleşimleri özelleştirilebilir.
- Kesin telefon modelim ve Android sürümüm belirtilmedi. Makul bir orta sınıf Android cihazını temel al, gerçek cihaz doğrulaması yapılmadığında bunu belirt. Performans için kademeli görsel ayarlar sun.
- Kesin ülke/lig listem belirtilmedi. İlk bütünleşik kariyer odağı İngiltere'nin üst ve alt ligleri olsun. En düşük desteklenen kademeyi açıkça yaz; sınırsız alt lig desteği varmış gibi davranma. Türkiye ve diğer büyük Avrupa liglerini genişleme adayı olarak tut; bu öneriyi onaylanmış kesin liste sayma.
- Üçüncü kontrol tuşu olası çözüm; kesinleşmiş zorunluluk değil. Önce basit ve erişilebilir bir eşleme tasarla.
- Futbolcu karakter etiketlerinin isimleri örnek; kesin davranışlarını tasarımda tanımla.
- Menajer seviyesiyle paket kazanmak istediğim bir fikir. Paketin kariyer ekonomisine nasıl bağlanacağını aşağıdaki öneri üzerinden geliştir; bunu değiştirilebilir tut.
- Kapsamı küçültüp özellikleri silme. İlk prototipte geçici olarak bulunmayan özellikleri açıkça kalan işler listesinde taşı.

## 4. Görseller, kamera ve atmosfer

Mevcut SSC tarzını seven biri olarak daha ayrıntılı, tutarlı piksel grafikler ve akıcı animasyonlar istiyorum. Küçük futbolcuların yönü, hareketi, topa teması ve takım renkleri rahat okunmalı. Görsel ayrıntılar sahanın okunabilirliğini bozmamalı.

Koşu, sprint, dönüş, pas, şut, top kontrolü, kayarak müdahale, kafa, vole, akrobatik vuruş, çalım, kaleci hareketleri ve gol sevinci için anlamlı animasyonlar üret. Animasyon ve top teması aynı olaya bağlı olsun; animasyon oynarken top başka yerde tepki vermesin. Vuruş komutunu uzun animasyonlarla geciktirme.

İki seçilebilir kamera sun:

1. Klasik, istikrarlı yan kamera.
2. Gelişmiş dinamik yan kamera: hücum yönünü ve oyunun gelişeceği alanı okunur biçimde gösteren, yumuşak takip ve sınırlandırılmış yakınlaştırma kullanan sistem.

Dinamik kamera kontrol yönünü beklenmedik biçimde değiştirmesin. Sarsıntı ve otomatik yakınlaştırma ayarlanabilsin. İki kamera da aynı maç kurallarını ve kontrol hissini kullansın.

Tribünler, tezahüratlar, topa vuruş sesleri, farklı statlar, hava durumu, gol sevinçleri, tekrarlar ve kupa törenleri zorunlu nihai kapsamdır. Tekrar ve törenler atlanabilsin. Ses düzeyleri ayrı ayarlansın. Hava durumunun fizik etkisi eklenecekse ölçülü, açıklanabilir ve dengelenebilir olsun.

## 5. Kontroller ve top fiziği

### Dokunmatik düzen

Sanal joystick ile pas ve şut temelini koru. Ara pası/boş alan komutu için üçüncü tuşu değerlendir. Düğmelerin boyutu, konumu ve saydamlığı ayarlanabilsin. Basma, basılı tutma ve kaydırma eşlemelerini açıkça göster. Aynı hareket farklı bağlamlarda belirsiz biçimde iki komut üretmesin. Joystick, sprint ve vuruşlar eşzamanlı dokunmayı desteklesin.

Maç süresi ve oyun hızı yalnızca “normal/hızlı” şeklinde sınırlanmasın; anlaşılır seçenekler ve güvenli aralıklar sun. Oyun hızını değiştirmek fizik motorunu kararsızlaştırmasın, kontrolleri veya yorgunluk dengesini rastgele bozmasın.

### Top sürme ve hareket

Dribbling assist açıkken topun ayağa yapışması, kapalıyken sürekli kaybedilmesi sorununu çöz. Kademeli yardım seçenekleri sun. Kullanıcının kontrol yardımı ile futbolcunun top kontrolü becerisini ayrı işle.

Top bağımsız bir nesne olarak pas, yuvarlanma, sıçrama, havalanma, falso, çarpışma ve sekmelere tutarlı tepki versin. Görsel olarak 2D olsa da havadaki topun yüksekliğini ve yere düşmesini modelle. Top gölgesi ve gerektiğinde iniş işareti yükseklik okumayı kolaylaştırsın.

Hızlanma, yavaşlama, dönüş ve momentum hafifçe hissedilsin; orijinal akıcılık korunmalı. Sprint ve kondisyon önemli ama aşırı cezalandırıcı olmamalı. Topsuz hız, topla hız, çeviklik ve top kontrolü farklı katkılar yapmalı.

### Pas ve orta

Yerden pas, ara pası, boş alana pas, verkaç, orta ve havadan pas bulunmalı. Yardımlı hedefleme, kullanıcının gösterdiği yönü dikkate almalı; oyuncunun niyetini sürekli başka hedefe çevirmemeli.

Koşan oyuncuya pas/orta atarken yalnızca mevcut konumunu hedefleme. Topun uçuş veya ulaşım süresiyle alıcının makul koşusunu birlikte değerlendir. Forvetin gerisine düşen sistematik ortalar kabul edilemez. Öte yandan her orta otomatik asist olmamalı; savunmacı, baskı, pas becerisi, açı, güç ve koşu kararı etkili olsun.

### Şut, falso ve çalım

Güç ve yön ayarı, falsolu vuruş, aşırtma, vole, kafa, uzak şut ve uygun pozisyonlarda akrobatik vuruşlar olsun. Çalımlar animasyon ve gerçek hareket etkisiyle desteklensin. Seyrek akrobatik hareketleri her pozisyona zorla uygulama.

Falso ve alçak/ölü vuruş gibi seçeneklerin kontrol eşlemelerini öğret. Kullanıcının eski oyunda topa yön verememe sorununu tekrar etme. Vuruş hissini topun çıkışı, futbolcu teması, ses ve görsel tepkinin uyumuyla oluştur.

Şut becerisi 60 ve 80 olan iki oyuncu kontrollü çoklu denemelerde farklı başarı profilleri göstermeli. Fark yalnızca gizli rastgele gol olasılığı olmamalı; isabet, güç, denge, zayıf ayak ve baskı altında kalite gibi gözlenebilir etkileri olmalı.

### Savunma, kaleciler ve duran toplar

Otomatik, manuel ve karma oyuncu değiştirme seçenekleri sun. Seçili oyuncuyu belirgin göster; beklenmedik sık değişimlerden kaçın. Ayakta müdahale, kayarak müdahale, pas arası ve takım arkadaşıyla pres bulunmalı.

Savunmacı sadece hız yarışı yapmasın; açıyı kapatma, mesafe yönetimi, pas yolunu kesme, pozisyon ve zamanlama kullanabilsin. Müdahale başarısını fiziksel durum, beceri ve kurallarla ilişkilendir.

Kaleciler şut açısı, görüş, topun uçuş süresi, konum, tepki ve erişim alanına göre davranmalı. Yakın köşe, uzak köşe, karşı karşıya, aşırtma, orta ve seken toplar için tutarlı kararlar üretmeli. Kaleciyi her topu kurtaran veya rastgele gol yiyen bir sisteme dönüştürme.

Mesafeden bağımsız olarak kalecinin bulunmadığı köşeye sert şutun garanti gol olması açığını kapat. Uzak şutla güzel gol mümkün kalsın; 30–40 metreden sürekli kolay gol olmamalı.

Korner, frikik, penaltı ve taçlar için farklı kullanım seçenekleri/taktikler olsun. Falso yalnızca uygun topa vuruşlarda uygulansın; taçta farklı hedef ve koşu seçenekleri sun. Ofsayt, faul, avantaj, kart, oyuncu değişikliği, uzatma ve penaltı serisi gibi gereken maç kurallarını tutarlı uygula.

## 6. Yapay zekâ: projenin öncelikli kalite ölçütü

Eski oyunda rakipler yeterince top tutamıyor, oyun kuramıyor, hep kanattan orta arıyor, bazen topu çizgi dışına sürüyor. Ben sürekli hücum ederken onlar maç boyunca ancak bir iki kez gelebiliyor. Takım güçlendikçe bu sorunlar oyunun zevkini yok ediyor. Bu gözlemlerin kesin iç nedenlerini biliyormuş gibi davranma; yeni sistemde bu davranışları engelle.

Takım düzeyi plan ile bireysel oyuncu kararlarını birlikte kur. Gerekli davranışlar:

- Geriden oyun kurma, pas üçgenleri, destek koşuları, verkaç ve üçüncü oyuncu koşuları.
- Merkezden hücum, kanat oyunu, kontra, gerektiğinde uzun top ve geriye dönerek yeniden kurulum.
- Rakip baskısına göre tempo ve risk ayarlama.
- Savunma hattı, adam/bölge sorumlulukları, top kaybında geri dönüş ve geçiş savunması.
- Serbest toplarda tahmini erişim süresine göre sorumluluk paylaşımı; bütün takımın aynı topa koşmaması.
- Çizgi farkındalığı, ulaşılabilir hedefler ve sıkışınca mantıklı çıkış seçenekleri.
- Kendi takım arkadaşlarım için de anlamlı destek ve savunma davranışı.

Tüm kulüpler aynı şekilde oynamasın. Kadro ve teknik direktör yaklaşımı hücum biçimini, riski, presi ve geçişleri etkilesin. Rakip maçın skoru, kalan süre, kartlar ve yorgunluğa göre taktik uyarlayabilsin.

Zorluğu daha iyi karar, pozisyon, koordinasyon ve daha düşük makul hata sıklığı üzerinden artır. Görünmez hız/şut bonusları, kullanıcının komutunu önceden okuma, gizli sonuç dayatma veya kullanıcı güçlendi diye rakibin niteliğini düşürme kullanma.

Topa sahip olmayı veya şut sayısını zorla eşitleme. Güçlü takımın üstünlüğü ve savunarak oynayan bir takımın az topla tehlikeli olması doğal kalmalı. Aradığım şey yapay istatistik eşitliği değil, rakibin futbol oynayabilmesi.

Kadro kalitesi ciddi avantaj yaratsın; iyi kullanıcı oyunu ve doğru taktikle daha zayıf takımın zaman zaman kazanması mümkün olsun. Her maçı kazanmak da her güçlüye kaçınılmaz yenilmek de hedef değil.

## 7. Özellikler, roller ve taktikler

Overall tek başına maç sonucunu yöneten değer olmasın. Hız, ivmelenme, çeviklik, top kontrolü, pas, görüş, orta, bitiricilik, şut gücü, kafa, savunma, pozisyon, güç, dayanıklılık ve kalecilik gibi ilgili özellikler gerçek davranışları etkilesin. Overall, mevkiye uygun özelliklerin özetidir; bunlardan bağımsız sihirli bonus değildir.

Benim önerdiğim karakter etiketi örnekleri: gözcü, nişancı, zehirli, kalkan, oyun kurucu, hızlı, esnek bilek, joker. Bunların kesin anlamları henüz kararlaştırılmadı. Her biri için açık bir davranış tanımı öner; benzer etkileri gereksizce çoğaltma ve hepsini koşulsuz güç artışı yapma. “Oyun kurucu” destek konumlarıyla, “kalkan” alan kapatma davranışıyla, “joker” birden fazla role uyumuyla farklılaşabilir. Bunlar öneri örnekleridir.

Dizilişlere ek olarak pres yüksekliği, savunma çizgisi, genişlik, oyuncu rolleri ve maç içi talimatlar gerçek etki yaratsın. Örneğin yüksek pres top kazanmayı kolaylaştırabilir ama kondisyon tüketir ve arkada alan bırakır. Menüde seçilen talimat ile sahadaki sonuç arasında izlenebilir ilişki kur.

## 8. Kariyer ve futbol dünyası

Şu kariyer seçeneklerinin tamamı nihai kapsamda yer alsın:

- Mevcut kulübü yönetme ve alt liglerden yükselme.
- Sıfırdan kulüp kurma.
- Farklı kulüplerden menajerlik teklifleri alma ve kulüp değiştirme.
- Millî takım yönetme ve uygun millî turnuvalar.

Bunlar aynı kariyer altyapısını paylaşabilir; kullanıcı açısından farklı başlangıç ve oyun seçenekleri erişilebilir olsun. Sırf ayrı menü kartları göstererek modları tamamlanmış sayma.

Ligler, alt ligler, yükselme/düşme, yerel kupalar ve kıtasal turnuvalar işleyen bir takvimle bağlı olsun. Gerekli ligleri ve kapsam sınırını açıkça belirt. Diğer kulüpler de transfer, gelişim, yaşlanma ve kadro yenileme süreçlerinden geçsin. Dünya sadece benim kulübümden ibaret olmasın.

### Transfer ve keşif

Oyuncu arama/filtreleme, belirli oyuncuya doğrudan teklif, scout raporları, bonservis pazarlığı, maaş, sözleşme süresi, kiralama, serbest oyuncular, satış ve diğer kulüplerden teklifler olsun. Sürekli aynı isimleri gösteren kapalı bir market istemiyorum.

Scouting bilgi ve belirsizlik yönetimi sağlasın. Gördüğüm tahmini potansiyel ve gerçek gelişim arasında makul belirsizlik olabilir; rapor kalitesi ve keşif süresi bunu etkilesin. Transferlerin erişilebilirliği oyuncu isteği, kulüp itibarı, sözleşme, ücret ve bütçeyle ilişkili olsun.

### Gelişim, yaşlanma ve kulüp yönetimi

Altyapı, genç oyuncu üretimi, antrenman, form, moral, sakatlık, tesisler ve bütçe yönetimi bulunmalı. İleri yönetim ayrıntıları için isteğe bağlı yardımcı/otomatik yönetim sun; bu kolaylık simülasyonu kaldırmasın.

Üç–beş antrenmandan sonra ertesi maçta dünya yıldızı yaratma. Gelişim oyun zamanı içinde haftalar ve sezonlara yayılsın; yaş, oynama süresi, antrenman yükü, tesisler, yetenek ve sağlık gibi etkenlerle sınırlansın.

Potansiyel yaşlanmayı iptal etmesin. Potansiyeline ulaşan futbolcu da yaş alabilmeli, özellik kaybedebilmeli ve emekli olabilmeli. Bütün özelliklerin aynı anda aynı hızda düşmesi gerekmez; hız ve fizik gerilerken bazı teknik/zihinsel özellikler daha uzun korunabilir.

Form, geçici yorgunluk, moral ve kalıcı yetenek değişimini ayır. Antrenmanın getirisinde azalma ve aşırı yükün bedeli olsun. Yeni gençlerin dünyaya katılması, yıldızların yaşlanması, sözleşmeler ve kadro yenileme uzun vadeli kararları canlı tutsun.

Başarılı kulübü keyfî biçimde cezalandırma veya her sezon zorla zayıflatma. Uzun kariyer rekabetini rakiplerin gelişmesi, doğal kadro döngüsü ve tutarlı ekonomiyle koru.

## 9. İstatistikler ve arayüz

Menüler retro karakterini korurken okunaklı, dokunmaya uygun ve tutarlı olsun. Arama, sıralama, filtre, oyuncular arası karşılaştırma ve geçmişe erişim önemlidir.

Maç sonunda iki takımın kadrolarını ve oyuncu bazında 8,1 / 6,4 gibi **maç performans puanlarını** göster. Bu değer overall'dan ayrı olsun. Gol, asist, şut, pas, yaratılan fırsat, müdahale ve kurtarış gibi olaylara bağlı, mevkiye duyarlı değerlendirme yap. Savunmacı iyi oynadığında gol atmadığı için düşük puan almamalı; kısa süre oynayan futbolcu için puanın sınırlılığını belirt.

Kalıcı kayıtlarda şunlar bulunmalı:

- Sezon ve tüm kariyer gol, asist, maç, dakika ve uygun diğer istatistikler.
- Maç geçmişi, sezon sıralamaları, şampiyonluklar ve kupa geçmişi.
- Rekorlar, kulüp efsaneleri, oyuncunun farklı kulüplerdeki geçmişi.
- Transferler, bonservisler ve önceki sözleşme/kulüp bağlantıları.
- Diğer liglerin sonuçları ve uygun karşılaştırmalar.

Oynanan ve simüle edilen maçlar aynı olay/istatistik sözleşmesine uysun. Kimlikler isimden bağımsız kalıcı olsun; oyuncu adı değişince veya başka takıma transfer olunca geçmişi kaybolmasın. İptal edilen veya tekrar yüklenen maçları yanlışlıkla iki kez sayma.

## 10. Paket açma ve menajer seviyesi

Eski PES'teki siyah/altın/gümüş/bronz top heyecanını ve FIFA'daki oyuncu tanıtım hissini seviyorum. Bunlardan esinlenen, kendi animasyon ve görsel diline sahip bir paket açma sistemi olabilir. Menajer seviye atladığında paket kazanmak uygun bir başlangıç fikri.

Reklam, satın alma, gerçek para, enerji sistemi, internet bağlantısı veya çevrimiçi etkinlik gerektirmesin. Seviye ve ödüller yerel kariyerde çalışsın. Animasyon atlanabilsin; ödül görünmeden önce güvenli biçimde kaydedilsin, uygulamayı kapatıp açarak aynı ödül çoğaltılamasın.

**Önerilen varsayılan entegrasyon:** Paket bir scout keşfi veya sözleşme görüşmesi yapılabilen genç/serbest oyuncu fırsatı açsın. Renk ve sunum heyecanı olsun ama her paket doğrudan ücretsiz süperstar eklemesin. Kariyer dünyasındaki futbolcuyu ikinci kez kopyalama; başka kulübün sözleşmeli yıldızını bedelsiz klonlama. Transfer ve maaş kuralları geçerli kalsın.

Bu entegrasyon benim açıkça seçtiğim nihai mekanik değil, dengeyi koruyan çalışma önerisidir. Doğrudan oyuncu ödülü alternatifi sunulursa kopya kimlik, sözleşme, nadirlik ve ekonomi sorunlarını çöz. Nadirlik garantili dev potansiyel anlamına gelmesin. Ödül kuralları ve olasılıklar anlaşılır olsun. Paketler alt ligden yükselmenin ve normal scouting'in değerini silmesin.

## 11. Güncel veriler ve düzenleyici

Güncel kadrolar, takım/oyuncu düzenleme ve önemli lig/kupalar istiyorum. Başlangıç veri sürümü ve geçerlilik tarihi açıkça yazılsın. 2026 kadrosu diye eski veya uydurulmuş veriyi sunma; üretim anındaki güvenilir kaynaklardan doğrula. Gerçek oyuncu bilgisi, tahmini oyun puanı ve üretilmiş genç oyuncuyu ayırt et.

Tam doğrulanamayan içerikleri ve kapsam eksiklerini açıkça belirt. Geliştirme sırasında test verisi kullanabilirsin; bunu güncel nihai veritabanı gibi gösterme. Veri toplama ve oyunu oynama gereksinimlerini ayır: araştırma/derleme sırasında internet kullanılabilir, kurulu oyun ilk açılıştan itibaren internet istememeli.

Kadro ve turnuva verilerini koddan ayrı, sürümlü veri dosyalarında tut. Editör değişiklikleri doğrulansın. Yerel dosyadan veri paketi içe/dışa aktarımı mümkün olsun; veri güncellemesi mevcut kariyeri sessizce yeniden yazmasın. Yeni kariyere uygulanması ile mevcut kariyerin devamı açıkça ayrılmalı.

## 12. Teknik kalite ve kayıt güvenliği

Maç simülasyonu, yapay zekâ, taktikler, kariyer ekonomisi, veri katmanı, kayıt sistemi, arayüz ve görselleri anlaşılır modüllere ayır. Görsel kare hızıyla simülasyon zamanını ayrıştır. Rastgelelik gerektiğinde tekrarlanabilir test tohumu desteklesin; oyuncu önünde bunu teknik bir ayara dönüştürmek zorunda değilsin.

Hedef uygun cihazda akıcı 60 FPS olsun; ölçmediğin performansı garanti edilmiş gibi yazma. Maçtaki gecikme ve pil/ısınma yükünü gözet. Dünya simülasyonunu her kulüp için tam maç motoru çalıştırmak zorunda kalmadan verimli uygula; istatistik ve ekonomi tutarlılığını koru.

Otomatik kayıt, birden fazla kayıt yuvası, yerel yedekleme/geri yükleme, kayıt sürümü yükseltme ve bozulmaya karşı önceki sağlam kayıt desteği olsun. Sezon geçişi, transfer, paket ödülü, maç sonucu ve uygulamanın arka plana alınması/kapanması güvenle ele alınmalı. Kaydetme yarıda kalınca mevcut sağlam kaydı yok etme.

Yazı, ses, görsel ve gerekli veriler APK ile gelsin. İlk açılışta indirme, CDN, hesap, lisans sunucusu veya telemetriye bağlı işleyiş olmasın. Gereksiz Android izinleri ekleme. Uçak modunda ilk açılış ve kariyer oynanışı doğrulansın.

Güncellemelerde aynı uygulama kimliği ve uygun imzalama sürekliliğiyle kayıtlar korunabilsin. Gizli imza materyalini kaynak kod deposuna veya açık çıktılara koyma. İmza/kurulum durumunu dürüstçe belgele.

## 13. Geliştirme sırası ve çalışma biçimi

Bu geniş kapsamı tek seferde sahte tamamlanmış göstermek yerine, aynı proje üzerinde çalışan aşamalarla gerçekleştir. Bir aşamanın prototipini nihai oyun diye sunma. Her aşamada çalıştır, doğrula, sorunları düzelt ve sonraki aşamaya devam et. Rutin uygulama kararlarında sürekli onay isteme. Gerçek engelleri ve kapsamı etkileyen varsayımları kısa biçimde bildir.

1. **Ortam ve Android hattı:** Araçları doğrula, proje ve Android export hattını kur; mümkünse erken minimal APK üret ve başlat. Böylece APK engeli en sona kalmasın.
2. **Oynanabilir maç temeli:** Saha, futbolcular, top, yan kamera, dokunmatik kontroller, temel kurallar ve tamamlanabilen maç.
3. **Maçın kalitesi:** Koşu yoluna pas/orta, şut ve falso, kaleci, savunma, yapay zekâ, taktikler ve özellik dengesi. Kariyer ekranlarını büyütmeden önce maçın eğlenceli ve rekabetçi olmasını doğrula.
4. **Bütünleşik ilk kariyer:** İngiltere odaklı lig döngüsü, yükselme/düşme, transfer, gelişim, yaşlanma, sezon istatistikleri ve güvenilir kayıt.
5. **Tam kariyer ve içerik:** Kulüp kurma/değiştirme, millî takım, altyapı, tesis, ekonomi, diğer lig/kupalar, editör, güncel veri, kayıt geçmişi ve paketler.
6. **Sunum ve nihai teslim:** Animasyon, stat/tribün, ses, hava, tekrar/tören, bütünleşik kalite kontrolü ve Android paketleme. Basit ara varlıkları tamamlanmış nihai görseller diye bırakma.

Oturum sınırına ulaşırsan yapılanları, gerçek test sonuçlarını, açık kusurları ve sıradaki somut işi proje içinde kaydet. Kaynak dosyaları mevcut hâliyle koru; bir sonraki oturumda projeyi yeniden üretmeye çalışma.

## 14. Kabul senaryoları

Bu senaryolar sadece metinde yazılı kalmasın; mümkün olanları otomatik test, tekrarlanabilir simülasyon ve görsel/etkileşimli test ile doğrula. Sonuçların yanında test koşulları ve örnek sayısı bulunsun. Tek maç veya tek şut üzerinden denge sonucuna varma.

| Alan | Doğrulanacak davranış |
| --- | --- |
| Koşu yoluna orta | Farklı hız ve yönlerle koşan forvetlere atılan ortalar sistematik biçimde arkaya düşmez; savunma yine müdahale edebilir. |
| Şut becerisi | Diğer koşullar sabitken farklı şut özellikleri çoklu denemelerde anlamlı isabet/kalite farkı yaratır. |
| Hız dengesi | Hızlı ama teknik olarak zayıf oyuncu pozisyonunu doğru alan iyi savunmacıyı her seferinde otomatik geçemez. |
| Uzak köşe açığı | Farklı mesafe ve açılarda boş köşeye sert şut garanti gol değildir; kurtarış, isabetsizlik ve baskı etkileri tutarlıdır. |
| Rakip oyun kurma | Denk kadrolu maç serilerinde farklı hücum yolları, pas dizileri ve geri kurulum görülür; yapay eşitlik zorlanmaz. |
| Sınır farkındalığı | Baskı ve pozisyon koşulları kaydedilerek sebepsiz çizgi dışına top sürme davranışı araştırılır ve düzeltilir. |
| Takım gücü bağımsızlığı | Kullanıcı kadrosu değiştirildiğinde rakibin sabit beceri ve karar parametreleri gizlice düşmez. Sonuç farklılığı ile rakip niteliği ayrı incelenir. |
| Taktik etkisi | Pres, çizgi ve genişlik değiştiğinde pozisyonlar, riskler ve kondisyon tüketimi gözlenebilir biçimde değişir. |
| Antrenman | Birkaç seans ve tek maç geçişiyle genç futbolcu dünya yıldızına dönüşmez. |
| Yaşlanma | Potansiyeline ulaşmış futbolcu da kariyer ilerledikçe yaşlanır, uygun özellik kaybeder ve emekli olabilir. |
| Uzun kariyer | En az 20 sezonluk hızlandırılmış dünya simülasyonunda yaş dağılımı, yetenek dağılımı, transferler, bütçeler ve yeni oyuncu üretimi incelenir. Bu test tek başına oyun zevkinin kanıtı sayılmaz. |
| İstatistikler | Maç, sezon, kulüp ve oyuncu toplamları tutarlıdır; transfer, editör veya kayıt yükleme geçmişi koparmaz. |
| Paketler | Ödül tekrar üretilemez, oyuncu kimliği klonlanmaz, ekonomi sürekli süperstar dağıtımıyla bozulmaz. |
| Kayıt güvenliği | Maç sonu, sezon geçişi ve ödül sırasında kesinti; tekrar açılış, yedek ve sürüm geçişi test edilir. |
| Çevrimdışı Android | Kurulmuş APK uçak modunda ilk açılışı, kariyer oluşturmayı, maç oynamayı, kaydetmeyi ve yeniden yüklemeyi tamamlar. |
| Dokunmatik ve performans | Eşzamanlı dokunma, farklı ekran oranları, arka plana dönüş ve uzun maç oturumları incelenir. Gerçek cihaz yoksa bu sınır yazılır. |

Başarı eşikleri için ilk oynanabilir sürümde ölçüm tabanı oluştur. Gelişigüzel bir galibiyet oranını bütün kadrolara ve kullanıcılara zorla dayatma. Denge parametrelerini kod içine dağılmış sabitlerden ziyade ayarlanabilir verilerde tut.

## 15. Teslim biçimi

Teslimde şunları sağla:

1. Gerçekten oluşturulmuş, kurulabilir Android APK dosyası; sürüm, minimum Android gereksinimi, desteklenen mimariler ve imza türü bilgisi.
2. Kaynak projenin tamamı, varlıklar ve derleme yapılandırması; kullanılan motor/araç sürümleri ve yeniden üretim talimatları.
3. Türkçe kısa kullanım kılavuzu: kontroller, ilk kariyer, kayıt ve ayarlar.
4. Özellik durumu: tamamlandı, kısmi, eksik. Çalışmayan veya geçici parçaları saklama.
5. Test özeti: ne çalıştırıldı, hangi cihaz/emülatörde, ne ölçüldü, ne doğrulanamadı.
6. Veri sürümü ve kaynak kapsamı; doğrulanmış kadrolar ile tahmini/üretilmiş verilerin ayrımı.

Bu talimatı aldıktan sonra önce kısa bir ortam uygunluğu ve uygulama sırası bildir, ardından somut geliştirmeye başla. Aynı bilgileri yeniden soru listesiyle isteme. Tasarım belgesi yazmakla yetinme; yeteneklerinin elverdiği ölçüde oyunu üret, doğrula ve APK teslimine ilerle.

Benim için asıl başarı: küçük kulübümle büyürken futbolun keyfini koruyan, güçlü kadroya ulaştığımda da rakiplerin akıllıca mücadele ettiği, futbolcularıma ve kulübümün tarihine bağlanabildiğim, telefonumda internetsiz oynayabildiğim bir Retro Soccer Star.
