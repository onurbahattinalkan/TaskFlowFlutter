import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/config/breakpoints.dart';
import 'package:taskflow_mobile/widgets/responsive_layout.dart';

// Sanal ekranı verilen boyuta ayarlar (test bitince eski hâline döner)
void setScreenSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

// 4 kartlık ızgarayı açar; kartlar sadece metin, yükseklik sabit
Future<void> pumpGrid(WidgetTester tester, Size size) async {
  setScreenSize(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            ResponsiveGrid(
              children: [
                for (var i = 1; i <= 4; i++)
                  SizedBox(height: 50, child: Text('Kart $i')),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  group('Breakpoints', () {
    test('genişliğe göre ekran sınıfı', () {
      expect(Breakpoints.sizeOf(360), ScreenSize.compact);
      expect(Breakpoints.sizeOf(599), ScreenSize.compact);
      expect(Breakpoints.sizeOf(600), ScreenSize.medium);
      expect(Breakpoints.sizeOf(839), ScreenSize.medium);
      expect(Breakpoints.sizeOf(840), ScreenSize.expanded);
      expect(Breakpoints.sizeOf(1280), ScreenSize.expanded);
    });

    test('ızgara sütun sayısı: kart en az minItemWidth genişliğinde kalır', () {
      // 320'lik kart + 8 boşluk: 2 sütun için 648, 3 sütun için 976 gerekir
      expect(Breakpoints.columnsFor(400), 1);
      expect(Breakpoints.columnsFor(647), 1);
      expect(Breakpoints.columnsFor(648), 2);
      expect(Breakpoints.columnsFor(976), 3);
      // Ne kadar geniş olursa olsun en fazla maxColumns
      expect(Breakpoints.columnsFor(3000), 3);
      expect(Breakpoints.columnsFor(3000, maxColumns: 2), 2);
      // Çok dar alanda bile en az 1 sütun
      expect(Breakpoints.columnsFor(100), 1);
    });
  });

  testWidgets('Telefonda kartlar alt alta', (tester) async {
    await pumpGrid(tester, const Size(400, 800));

    final first = tester.getTopLeft(find.text('Kart 1'));
    final second = tester.getTopLeft(find.text('Kart 2'));

    // Aynı sütun (x aynı), ikinci kart aşağıda
    expect(second.dx, first.dx);
    expect(second.dy, greaterThan(first.dy));
  });

  testWidgets('Tablette 3 kart yan yana, 4. kart alt satırda', (tester) async {
    await pumpGrid(tester, const Size(1000, 800));

    final first = tester.getTopLeft(find.text('Kart 1'));
    final second = tester.getTopLeft(find.text('Kart 2'));
    final third = tester.getTopLeft(find.text('Kart 3'));
    final fourth = tester.getTopLeft(find.text('Kart 4'));

    // İlk üç kart aynı satırda, soldan sağa
    expect(second.dy, first.dy);
    expect(third.dy, first.dy);
    expect(second.dx, greaterThan(first.dx));
    expect(third.dx, greaterThan(second.dx));

    // Dördüncü kart alt satırın başında
    expect(fourth.dx, first.dx);
    expect(fourth.dy, greaterThan(first.dy));
  });

  testWidgets('ResponsiveCenter tablette içeriği maxWidth ile sınırlıyor',
      (tester) async {
    setScreenSize(tester, const Size(1200, 800));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ResponsiveCenter(
            maxWidth: 600,
            child: SizedBox(
              key: Key('icerik'),
              width: double.infinity,
              height: 100,
            ),
          ),
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(const Key('icerik')));
    expect(rect.width, 600);
    // Ortada: soldan ve sağdan eşit boşluk
    expect(rect.left, 300);
  });
}
