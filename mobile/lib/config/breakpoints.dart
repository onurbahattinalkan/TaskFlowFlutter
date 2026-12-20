import 'package:flutter/widgets.dart';

// Duyarlı arayüz için ekran boyutu sınırları (Onur, 8. hafta).
// Değerler Material 3'ün pencere boyutu sınıflarından alındı:
//   compact  : genişlik < 600    → telefon (dikey)
//   medium   : 600 – 839         → küçük tablet, yatay telefon
//   expanded : genişlik ≥ 840    → tablet (yatay), büyük ekran
// Sınırlar tek yerde durur; böylece her ekran aynı genişlikte düzen değiştirir.
enum ScreenSize { compact, medium, expanded }

class Breakpoints {
  // Bu sınıftan nesne oluşturulmasın; sadece sabitler ve yardımcılar
  Breakpoints._();

  static const double medium = 600;
  static const double expanded = 840;

  // İki bölmeli düzen: Kanban'da 3 sütun yan yana,
  // Görev Detayı / Profil / Ekip Detayı'nda solda bilgi, sağda liste.
  // 720'nin altında Kanban sütunları ~220 pikselden dar kalıp okunmuyor.
  static const double twoPane = 720;

  // Yüksekliği bundan az olan alan "kısa" sayılır (ör. yatay telefon).
  // Büyük başlık kartları yerine tek satırlık özet gösterilir.
  static const double shortHeight = 500;

  // Genişliğe göre ekran sınıfı
  static ScreenSize sizeOf(double width) {
    if (width >= expanded) return ScreenSize.expanded;
    if (width >= medium) return ScreenSize.medium;
    return ScreenSize.compact;
  }

  // Izgarada kaç sütun olacağı: her öğe en az minItemWidth genişliğinde kalır.
  // Örnek (minItemWidth 320, spacing 8): 400 → 1, 700 → 2, 1000 → 3 sütun
  static int columnsFor(
    double width, {
    double minItemWidth = 320,
    double spacing = 8,
    int maxColumns = 3,
  }) {
    // n sütun için gereken genişlik: n * öğe + (n - 1) * boşluk
    final columns = ((width + spacing) / (minItemWidth + spacing)).floor();
    if (columns < 1) return 1;
    if (columns > maxColumns) return maxColumns;
    return columns;
  }
}

// Kısa kullanım: context.screenSize, context.isShortScreen
// (MediaQuery tüm ekranın boyutunu verir; bir widget'ın kendi alanı için
//  LayoutBuilder kullanılır)
extension ResponsiveContext on BuildContext {
  ScreenSize get screenSize =>
      Breakpoints.sizeOf(MediaQuery.sizeOf(this).width);

  bool get isCompact => screenSize == ScreenSize.compact;

  bool get isShortScreen =>
      MediaQuery.sizeOf(this).height < Breakpoints.shortHeight;
}
