import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/models/project.dart';
import 'package:taskflow_mobile/models/task_item.dart';
import 'package:taskflow_mobile/screens/project_detail_screen.dart';
import 'package:taskflow_mobile/services/api_exception.dart';
import 'package:taskflow_mobile/services/api_service.dart';
import 'package:taskflow_mobile/widgets/task_filter_bar.dart';

// Gerçek API yerine bellekteki verilerle çalışan sahte servis
class FakeApiService extends ApiService {
  FakeApiService(this.tasks) : super(dio: Dio());

  List<TaskItem> tasks;

  // true ise durum güncelleme hata verir (geri alma testini yapmak için)
  bool failStatusUpdate = false;

  // true ise proje yüklenemez (hata ekranı testi için)
  bool failLoad = false;

  // Verilirse proje, bu tamamlanana kadar "yükleniyor" kalır
  Completer<void>? loadGate;

  // updateTaskStatus kaç kez ve hangi değerlerle çağrıldı
  final List<(int, TaskStatus)> statusCalls = [];

  @override
  Future<Project> getProject(int id) async {
    await loadGate?.future;
    if (failLoad) {
      throw const ApiException('Sunucuya bağlanılamadı.');
    }
    return Project(
      id: id,
      name: 'Mobil Uygulama',
      description: 'Dönem projesi',
      teamId: 1,
      teamName: 'TaskFlow Ekibi',
      taskCount: tasks.length,
    );
  }

  @override
  Future<List<TaskItem>> getProjectTasks(int projectId) async =>
      List.of(tasks);

  @override
  Future<TaskItem> updateTaskStatus(int taskId, TaskStatus status) async {
    statusCalls.add((taskId, status));
    if (failStatusUpdate) {
      throw const ApiException('Sunucu hatası.', statusCode: 500);
    }
    final task = tasks.firstWhere((t) => t.id == taskId);
    return task.withStatus(status);
  }
}

List<TaskItem> sampleTasks() => const [
      TaskItem(id: 1, title: 'Giriş ekranı', projectId: 1),
      TaskItem(
        id: 2,
        title: 'Kanban panosu',
        projectId: 1,
        status: TaskStatus.inProgress,
        assignedUserId: 'u1',
        assignedUserName: 'Onur',
        commentCount: 3,
      ),
      TaskItem(
        id: 3,
        title: 'Veritabanı',
        projectId: 1,
        status: TaskStatus.done,
      ),
    ];

// Ekranı verilen boyutta açar (telefon veya tablet)
Future<void> pumpDetail(
  WidgetTester tester,
  FakeApiService api, {
  Size size = const Size(400, 800),
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    // Giriş yapan kullanıcı u1 (görev 2 ona atanmış)
    home: ProjectDetailScreen(projectId: 1, currentUserId: 'u1', api: api),
  ));
  // Future.wait bitsin, ekran yüklensin
  if (settle) await tester.pumpAndSettle();
}

// Yana kayan çip satırında çipi görünür yapıp dokunur.
// Sadece filtre çubuğunda arar (sütun başlığında da "Tamamlandı" yazabilir).
Future<void> tapChip(WidgetTester tester, String label) async {
  final chip = find.descendant(
    of: find.byType(TaskFilterBar),
    matching: find.text(label),
  );
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  test('TaskItem yorum sayısını okuyor, withStatus diğer alanları koruyor', () {
    final task = TaskItem.fromJson({
      'id': 7,
      'title': 'Test',
      'status': 0,
      'projectId': 1,
      'commentCount': 4,
    });
    final moved = task.withStatus(TaskStatus.done);

    expect(task.commentCount, 4);
    expect(moved.status, TaskStatus.done);
    expect(moved.id, 7);
    expect(moved.title, 'Test');
    expect(moved.commentCount, 4);
  });

  testWidgets('Telefonda görevler sekmelere dağılıyor, ilerleme doğru',
      (tester) async {
    await pumpDetail(tester, FakeApiService(sampleTasks()));

    expect(find.text('Mobil Uygulama'), findsOneWidget);
    expect(find.text('1 / 3 görev tamamlandı'), findsOneWidget);
    expect(find.text('Yapılacak (1)'), findsOneWidget);
    expect(find.text('Devam Ediyor (1)'), findsOneWidget);
    expect(find.text('Tamamlandı (1)'), findsOneWidget);

    // İlk sekme açık: sadece Yapılacak'taki görev görünür
    expect(find.text('Giriş ekranı'), findsOneWidget);
    expect(find.text('Kanban panosu'), findsNothing);
  });

  testWidgets('Kart menüsünden durum değişiyor ve API çağrılıyor',
      (tester) async {
    final api = FakeApiService(sampleTasks());
    await pumpDetail(tester, api);

    // "Giriş ekranı" kartının menüsünü aç, Devam Ediyor'u seç
    await tester.tap(find.byTooltip('Durumu değiştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devam Ediyor sütununa taşı'));
    await tester.pumpAndSettle();

    expect(api.statusCalls, [(1, TaskStatus.inProgress)]);
    expect(find.text('Yapılacak (0)'), findsOneWidget);
    expect(find.text('Devam Ediyor (2)'), findsOneWidget);
    expect(find.text('"Giriş ekranı" → Devam Ediyor'), findsOneWidget);
  });

  testWidgets('API hata verirse kart eski sütununa geri dönüyor',
      (tester) async {
    final api = FakeApiService(sampleTasks())..failStatusUpdate = true;
    await pumpDetail(tester, api);

    await tester.tap(find.byTooltip('Durumu değiştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamamlandı sütununa taşı'));
    await tester.pumpAndSettle();

    expect(find.text('Yapılacak (1)'), findsOneWidget);
    expect(find.text('Tamamlandı (1)'), findsOneWidget);
    expect(find.text('Durum değiştirilemedi: Sunucu hatası.'), findsOneWidget);
  });

  testWidgets('Tablette 3 sütun yan yana, kart sürüklenip taşınıyor',
      (tester) async {
    final api = FakeApiService(sampleTasks());
    await pumpDetail(tester, api, size: const Size(1200, 900));

    // Sekme yok, tüm kartlar aynı anda görünür
    expect(find.byType(TabBar), findsNothing);
    expect(find.text('Giriş ekranı'), findsOneWidget);
    expect(find.text('Kanban panosu'), findsOneWidget);
    expect(find.text('Veritabanı'), findsOneWidget);

    // "Giriş ekranı" kartını basılı tut, Tamamlandı sütununa sürükle
    final from = tester.getCenter(find.text('Giriş ekranı'));
    final to = tester.getCenter(find.text('Veritabanı'));
    final gesture = await tester.startGesture(from);
    // Uzun basma süresi (~0,5 sn) dolsun
    await tester.pump(const Duration(seconds: 1));
    await gesture.moveTo(to);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(api.statusCalls, [(1, TaskStatus.done)]);
    expect(find.text('2 / 3 görev tamamlandı'), findsOneWidget);
  });

  // ---- 7. hafta: arama / filtreleme / yükleniyor / boş / hata ----

  testWidgets('Yüklenirken "Görevler yükleniyor" görünüyor', (tester) async {
    final api = FakeApiService(sampleTasks())..loadGate = Completer<void>();
    await pumpDetail(tester, api, settle: false);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Görevler yükleniyor...'), findsOneWidget);

    api.loadGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Mobil Uygulama'), findsOneWidget);
  });

  testWidgets('Arama yazınca sekmelerdeki görevler süzülüyor', (tester) async {
    await pumpDetail(tester, FakeApiService(sampleTasks()));

    await tester.enterText(find.byType(TextField), 'kanban');
    await tester.pumpAndSettle();

    expect(find.text('Yapılacak (0)'), findsOneWidget);
    expect(find.text('Devam Ediyor (1)'), findsOneWidget);
    expect(find.text('Tamamlandı (0)'), findsOneWidget);
    expect(find.text('1 / 3 görev gösteriliyor'), findsOneWidget);
    // İlerleme filtreden etkilenmez
    expect(find.text('1 / 3 görev tamamlandı'), findsOneWidget);
  });

  testWidgets('Arama Türkçe büyük harfle de çalışıyor', (tester) async {
    await pumpDetail(tester, FakeApiService(sampleTasks()));

    await tester.enterText(find.byType(TextField), 'GİRİŞ');
    await tester.pumpAndSettle();

    expect(find.text('Yapılacak (1)'), findsOneWidget);
    expect(find.text('Devam Ediyor (0)'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsOneWidget);
  });

  testWidgets('"Bana atananlar" sadece bana atanan görevi bırakıyor',
      (tester) async {
    await pumpDetail(tester, FakeApiService(sampleTasks()));

    await tapChip(tester, 'Bana atananlar');

    expect(find.text('Yapılacak (0)'), findsOneWidget);
    expect(find.text('Devam Ediyor (1)'), findsOneWidget);
    expect(find.text('Tamamlandı (0)'), findsOneWidget);
    // Boş sütunda filtre mesajı
    expect(find.text('Filtreye uyan görev yok'), findsOneWidget);
  });

  testWidgets('Durum çipi seçilince sekmeler yerine tek sütun',
      (tester) async {
    await pumpDetail(tester, FakeApiService(sampleTasks()));

    await tapChip(tester, 'Tamamlandı');

    expect(find.byType(TabBar), findsNothing);
    expect(find.text('Veritabanı'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsNothing);
    expect(find.text('Kanban panosu'), findsNothing);

    // Aynı çipe tekrar basınca filtre kalkar, sekmeler geri gelir
    await tapChip(tester, 'Tamamlandı');
    expect(find.byType(TabBar), findsOneWidget);
  });

  testWidgets('Eşleşme yoksa boş durum, "Filtreleri temizle" geri getiriyor',
      (tester) async {
    await pumpDetail(tester, FakeApiService(sampleTasks()));

    await tester.enterText(find.byType(TextField), 'olmayan görev');
    await tester.pumpAndSettle();

    expect(find.text('Filtreye uyan görev yok'), findsOneWidget);
    expect(find.text('0 / 3 görev gösteriliyor'), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);

    await tester.tap(find.text('Filtreleri temizle'));
    await tester.pumpAndSettle();

    expect(find.text('Yapılacak (1)'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsOneWidget);
    // Arama kutusu da temizlendi
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('Projede hiç görev yoksa boş durum, filtre gizli',
      (tester) async {
    await pumpDetail(tester, FakeApiService([]));

    expect(find.text('Bu projede henüz görev yok'), findsOneWidget);
    expect(
      find.text('Sağ alttaki "Yeni Görev" butonuyla ilk görevi ekleyebilirsin.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TabBar), findsNothing);
  });

  testWidgets('Proje yüklenemezse hata ve tekrar dene', (tester) async {
    final api = FakeApiService(sampleTasks())..failLoad = true;
    await pumpDetail(tester, api);

    expect(find.text('Sunucuya bağlanılamadı.'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);

    // Sunucu düzeldi, tekrar dene
    api.failLoad = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('Mobil Uygulama'), findsOneWidget);
    expect(find.text('Yapılacak (1)'), findsOneWidget);
  });
}
