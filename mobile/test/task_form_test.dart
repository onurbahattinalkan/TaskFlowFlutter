import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:taskflow_mobile/models/project.dart';
import 'package:taskflow_mobile/models/task_item.dart';
import 'package:taskflow_mobile/models/team.dart';
import 'package:taskflow_mobile/screens/task_form_screen.dart';
import 'package:taskflow_mobile/services/api_service.dart';

// API'ye gitmeyen sahte servis: çağrıları ve gönderilen değerleri kaydeder
class FakeTaskApi extends ApiService {
  FakeTaskApi({this.myRole = TeamRoles.leader});

  // Giriş yapan kullanıcının ekipteki rolü (silme butonu buna göre)
  final String myRole;

  // Proje 1, ekip 1'e ait
  @override
  Future<Project> getProject(int id) async =>
      Project(id: id, name: 'Deneme Projesi', teamId: 1, teamName: 'Deneme Ekibi');

  // Ekibin iki üyesi: atanan kişi listesi bunlardan oluşur
  @override
  Future<TeamDetail> getTeam(int id) async => TeamDetail(
        id: id,
        name: 'Deneme Ekibi',
        myRole: myRole,
        members: const [
          TeamMember(
            userId: 'u1',
            userName: 'zeynep',
            fullName: 'Zeynep Akçay',
            email: 'zeynep@ornek.com',
            teamRole: TeamRoles.leader,
          ),
          TeamMember(
            userId: 'u2',
            userName: 'onur',
            fullName: 'Onur Alkan',
            email: 'onur@ornek.com',
            teamRole: TeamRoles.member,
          ),
        ],
      );

  int createCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;
  String? lastAssignedUserId;

  @override
  Future<TaskItem> createTask(
    int projectId, {
    required String title,
    String? description,
    DateTime? dueDate,
    String? assignedUserId,
    TaskStatus status = TaskStatus.todo,
  }) async {
    createCalls++;
    lastAssignedUserId = assignedUserId;
    return TaskItem(id: 1, title: title, projectId: projectId);
  }

  @override
  Future<TaskItem> updateTask(
    int taskId, {
    required String title,
    String? description,
    DateTime? dueDate,
    String? assignedUserId,
    required TaskStatus status,
  }) async {
    updateCalls++;
    return TaskItem(id: taskId, title: title, projectId: 1);
  }

  @override
  Future<void> deleteTask(int taskId) async {
    deleteCalls++;
  }
}

// Kaydet butonu ekranın altında kalabilir; önce görünür yap, sonra dokun
Future<void> tapSave(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Kaydet');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Boş başlıkla kaydedilmez, zorunlu mesajı çıkar', (tester) async {
    final api = FakeTaskApi();
    await tester.pumpWidget(
      MaterialApp(home: TaskFormScreen(projectId: 1, api: api)),
    );
    // Ekip üyeleri yüklensin
    await tester.pumpAndSettle();

    expect(find.text('Yeni Görev'), findsOneWidget);
    await tapSave(tester);

    expect(find.text('Görev başlığı zorunludur.'), findsOneWidget);
    expect(api.createCalls, 0);
  });

  testWidgets('Yeni görev ekip üyesine atanarak kaydedilir ve ekran kapanır',
      (tester) async {
    final api = FakeTaskApi();
    String? result;

    // Formu gerçek uygulamadaki gibi push ile aç, dönen mesajı yakala
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async =>
                  result = await context.push<String>('/new'),
              child: const Text('Formu aç'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/new',
        builder: (context, state) => TaskFormScreen(projectId: 1, api: api),
      ),
    ]);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Formu aç'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Görev başlığı'), 'Giriş ekranı');

    // Atanan kişi listesini aç ve Onur'u seç
    await tester.tap(find.text('Atanmamış'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Onur Alkan').last);
    await tester.pumpAndSettle();

    await tapSave(tester);

    expect(api.createCalls, 1);
    expect(api.lastAssignedUserId, 'u2');
    expect(result, 'Görev eklendi.');
    expect(find.text('Formu aç'), findsOneWidget); // panoya geri dönüldü
  });

  testWidgets('Atanan kişi artık ekipte değilse kaydedilmez', (tester) async {
    final api = FakeTaskApi();
    const task = TaskItem(
      id: 5,
      title: 'Eski görev',
      projectId: 1,
      assignedUserId: 'eski',
      assignedUserName: 'Ayrılan Üye',
    );

    await tester.pumpWidget(MaterialApp(
      home: TaskFormScreen(
        projectId: 1,
        taskId: 5,
        initialTask: task,
        api: api,
      ),
    ));
    await tester.pumpAndSettle();

    // Mevcut değerler forma dolmuş olmalı
    expect(find.text('Görevi Düzenle'), findsOneWidget);
    expect(find.text('Eski görev'), findsOneWidget);
    expect(find.text('Ayrılan Üye (ekipte değil)'), findsOneWidget);

    await tapSave(tester);

    expect(find.text('Bu kişi artık ekipte değil, başka birini seçin.'),
        findsOneWidget);
    expect(api.updateCalls, 0);
  });

  // Düzenleme formunu push ile açar, kapanınca dönen mesajı onResult'a verir
  Future<void> openEditForm(
    WidgetTester tester,
    FakeTaskApi api,
    void Function(String?) onResult,
  ) async {
    const task = TaskItem(id: 5, title: 'Silinecek görev', projectId: 1);

    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async =>
                  onResult(await context.push<String>('/edit')),
              child: const Text('Formu aç'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/edit',
        builder: (context, state) => TaskFormScreen(
          projectId: 1,
          taskId: 5,
          initialTask: task,
          api: api,
        ),
      ),
    ]);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Formu aç'));
    await tester.pumpAndSettle();
  }

  testWidgets('Lider onaylayınca görev silinir ve ekran kapanır',
      (tester) async {
    final api = FakeTaskApi(myRole: TeamRoles.leader);
    String? result;
    await openEditForm(tester, api, (value) => result = value);

    await tester.tap(find.byTooltip('Görevi sil'));
    await tester.pumpAndSettle();

    // Önce onay penceresi; "Vazgeç" silmez
    expect(find.text('Görevi sil'), findsWidgets);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(api.deleteCalls, 0);

    // Tekrar aç, bu sefer "Sil"
    await tester.tap(find.byTooltip('Görevi sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();

    expect(api.deleteCalls, 1);
    expect(result, 'Görev silindi.');
    expect(find.text('Formu aç'), findsOneWidget); // panoya geri dönüldü
  });

  testWidgets('Lider olmayan üye silme butonunu görmez', (tester) async {
    final api = FakeTaskApi(myRole: TeamRoles.member);
    await openEditForm(tester, api, (_) {});

    expect(find.text('Görevi Düzenle'), findsOneWidget);
    expect(find.byTooltip('Görevi sil'), findsNothing);
  });
}