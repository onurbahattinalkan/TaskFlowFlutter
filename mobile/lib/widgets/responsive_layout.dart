import 'package:flutter/material.dart';

import '../config/breakpoints.dart';

// Duyarlı arayüzün ortak parçaları (Onur, 8. hafta).

// 1) İçeriği üstte ortalar ve en fazla maxWidth genişliğe sınırlar.
// Telefonda tüm genişliği kullanır; tablette satırlar çok uzamasın diye
// ortada durur. Önceden her ekranda Align + ConstrainedBox ayrı yazılıyordu.
class ResponsiveCenter extends StatelessWidget {
  const ResponsiveCenter({
    super.key,
    this.maxWidth = 600,
    required this.child,
  });

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

// 2) Kartları kullanılabilir genişliğe göre 1, 2 veya 3 sütuna dizer.
// Telefonda alt alta (eskisi gibi), tablette yan yana.
// Kendisi kaydırmaz: ekranlar onu ListView içine koyar; böylece
// aşağı çekip yenileme (RefreshIndicator) ve boş/hata durumları bozulmaz.
// Genişliği LayoutBuilder ile ölçer: ekranın değil, kendisine kalan alanın
// genişliğine bakar (ör. tablette sağ bölmede daha az sütun olur).
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    this.minItemWidth = 320,
    this.maxColumns = 3,
    this.spacing = 8,
    this.runSpacing = 0,
    required this.children,
  });

  // Bir kartın en dar hâli; sütun sayısı buna göre hesaplanır
  final double minItemWidth;
  final int maxColumns;

  // Yan yana kartlar arasındaki boşluk
  final double spacing;

  // Alt alta satırlar arasındaki boşluk
  // (Card'ın kendi kenar boşluğu varsa 0 bırakılır)
  final double runSpacing;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = Breakpoints.columnsFor(
          constraints.maxWidth,
          minItemWidth: minItemWidth,
          spacing: spacing,
          maxColumns: maxColumns,
        );

        // Öğeleri satırlara böl: her satırda en fazla "columns" kadar öğe
        final rows = <Widget>[];
        for (var start = 0; start < children.length; start += columns) {
          if (rows.isNotEmpty && runSpacing > 0) {
            rows.add(SizedBox(height: runSpacing));
          }
          rows.add(_buildRow(start, columns));
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }

  Widget _buildRow(int start, int columns) {
    // Tek sütunda Row'a gerek yok: kart tüm genişliği kaplar
    if (columns == 1) return children[start];

    final items = <Widget>[];
    for (var i = 0; i < columns; i++) {
      if (i > 0) items.add(SizedBox(width: spacing));
      final index = start + i;
      items.add(
        Expanded(
          // Son satır eksik kalırsa boş yer tutucu:
          // böylece kartlar her satırda aynı genişlikte olur
          child: index < children.length
              ? children[index]
              : const SizedBox.shrink(),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: items,
    );
  }
}
