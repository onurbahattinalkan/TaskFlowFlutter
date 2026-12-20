# 8. Hafta – Farklı Ekran Boyutlarında Test (Onur)

Uygulamanın telefon ve tablet ekranlarında düzgün göründüğünü iki yoldan kontrol ediyoruz:

1. **Otomatik test:** `test/ekran_boyutlari_test.dart` her ekranı 5 farklı boyutta açar. Taşma (sarı-siyah şerit) olursa test başarısız olur.
2. **Emülatör testi:** Aşağıdaki cihazlarda uygulama elle denenir, sonuç tabloya işlenir.

## Duyarlı düzen kuralları

| Sınır | Değer | Nerede kullanılıyor |
|---|---|---|
| `Breakpoints.medium` | 600 dp | Formlar iki sütun (kayıt, proje, görev) |
| `Breakpoints.twoPane` | 720 dp | Kanban 3 sütun; Görev Detayı, Profil, Ekip Detayı iki bölme |
| `Breakpoints.expanded` | 840 dp | Proje Detayı'nda başlık ve filtre yan yana |
| `Breakpoints.shortHeight` | 500 dp | Yatay telefonda özet başlık, girişte logo gizli |
| `ResponsiveGrid` | kart ≥ 280–360 dp | Listeler: telefonda 1, tablette 2–3 sütun |

## Otomatik test

```bash
cd mobile
flutter test test/ekran_boyutlari_test.dart
```

## Emülatör cihazları

Android Studio → **Device Manager** → **Create Virtual Device**:

| Cihaz | Ekran (dp) | Neden |
|---|---|---|
| Small Phone | 360 × 640 | En dar telefon |
| Pixel 8 | 411 × 914 | Ortalama telefon (dikey + yatay) |
| Medium Tablet | 800 × 1280 | Dikey tablet |
| Pixel Tablet | 1280 × 800 | Yatay tablet |

```bash
flutter emulators                         # tanımlı emülatörler
flutter emulators --launch <emulator_id>  # emülatörü başlat
flutter devices                           # çalışan cihazın id'si
flutter run -d <cihaz_id> --dart-define=API_BASE_URL=http://10.0.2.2:5216
```

Yatay/dikey geçiş: emülatörün yan araç çubuğundaki döndürme butonu (Ctrl + ← / →).

## Kontrol listesi

Her cihazda ✓ (sorunsuz) veya kısa not:

| Ekran | Small Phone | Pixel 8 dikey | Pixel 8 yatay | Medium Tablet | Pixel Tablet |
|---|---|---|---|---|---|
| Giriş / Kayıt | | | | | |
| Ana sayfa | | | | | |
| Projeler | | | | | |
| Proje Detayı (Kanban) | | | | | |
| Görev formu | | | | | |
| Görev Detayı + Yorumlar | | | | | |
| Profil | | | | | |
| Ekiplerim / Ekip Detayı | | | | | |
| Yönetim Paneli / Kullanıcılar | | | | | |

Beklenen görünüm:

- **Telefon (dikey):** kartlar alt alta, Kanban sekmeli, formlar tek sütun.
- **Telefon (yatay):** Kanban 3 sütun; Proje Detayı'nda tek satırlık özet başlık; girişte logo yok.
- **Tablet:** listeler 2–3 sütun; Görev Detayı, Profil, Ekip Detayı'nda solda bilgi, sağda liste; formlarda tarihler yan yana.
- **Yatay tablet:** Proje Detayı'nda proje kartı ile arama/filtre aynı satırda.
