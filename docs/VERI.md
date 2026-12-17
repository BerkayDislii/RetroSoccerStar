# Veri sürümü ve kaynak kapsamı

**Veri sürümü:** `0-uretilmis` (2026-11-14)

## Bu sürümde ne var

| Veri | Tür | Açıklama |
| --- | --- | --- |
| Hızlı maç takımları (12 adet) | **Üretilmiş** | İsimler uydurmadır (ör. "Çınar United", "Marmara Athletic"). Gerçek kulüplerle ilgisi yoktur. |
| Kariyer dünyası: 5 kademe, 116 kulüp | **Üretilmiş** | Her yeni kariyerde tohumdan yeniden üretilir. Kulüp adları hece birleştirerek kurulur (ör. "Wolfbury City"); bazıları gerçek bir yer ya da kulüp adına rastlantıyla benzeyebilir, hiçbiri gerçek kulübü temsil etmez. Lig adları "1. Lig (üretilmiş)" biçimindedir. |
| Kariyer futbolcuları (~2600) | **Üretilmiş** | İsim, yaş, özellik, potansiyel, sözleşme üretilir. Oyuncu kaydında `origin` alanı: `uretilmis` (başlangıç) ya da `altyapi` (oyun içinde üretilen genç). |
| Denge parametreleri | Tasarım verisi | `game/data/balance.json` |

Kariyer kaydı kendi veri sürümünü taşır (`data_version`); ileride veri güncellense de mevcut kariyer
kendi dünyasıyla devam eder, sessizce yeniden yazılmaz.

## Bu sürümde ne yok

- **Gerçek kulüp, lig, kupa ve futbolcu verisi yok.** Güncel (2026) kadrolar toplanmadı ve
  doğrulanmadı. Oyunda gerçek kadro varmış gibi sunulan hiçbir içerik bulunmuyor.
- Sürümlü veri paketi biçimi, düzenleyici (editör) ve yerel dosyadan içe/dışa aktarma henüz yok.

## Plan (Aşama 5)

- Kadro ve turnuva verileri koddan ayrı, sürümlü JSON paketlerinde tutulacak (`game/data/world/…`).
- Her kayıt için alan düzeyinde köken etiketi: `gercek` (doğrulanmış bilgi), `tahmini` (oyun puanı
  gibi tahmin), `uretilmis` (üretilmiş genç oyuncu vb.).
- Veri toplama sırasında internet kullanılabilir; kurulu oyun hiçbir zaman internet istemez.
- Veri güncellemesi mevcut kariyeri sessizce değiştirmeyecek; "yeni kariyere uygula" ile
  "mevcut kariyere devam" ayrı seçenekler olacak.
