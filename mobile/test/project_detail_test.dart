import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/models/project.dart';
import 'package:taskflow_mobile/models/task_item.dart';
import 'package:taskflow_mobile/screens/project_detail_screen.dart';
import 'package:taskflow_mobile/services/api_exception.dart';
import 'package:taskflow_mobile/services/api_service.dart';

// Gerçek API yerine bellekteki verilerle çalışan sahte servis
class FakeApiService extends ApiService {
  FakeApiService(this.tasks) : super(dio: Dio());

  List<TaskItem> tasks;

  // true ise durum güncelleme hata verir (geri alma testini yapmak için)
  bool failStatusUpdate = false;

  // updateTaskStatus kaç kez ve hangi değerlerle çağrıldı
  final List<(int, TaskStatus)> statusCalls = [];

  @override
  Future<Project> getProject(int id) async => Project(
        id: id,
        name: 'Mobil Uygulama',
        description: 'Dönem projesi',
        teamId: 1,
        teamName: 'TaskFlow Ekibi',
        taskCount: tasks.length,
      );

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
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    home: ProjectDetailScreen(projectId: 1, api: api),
  ));
  // Future.wait bitsin, ekran yüklensin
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
}