import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/models/task_item.dart';
import 'package:taskflow_mobile/models/user_profile.dart';
import 'package:taskflow_mobile/screens/profile_screen.dart';
import 'package:taskflow_mobile/services/api_exception.dart';
import 'package:taskflow_mobile/services/api_service.dart';

class FakeApiService extends ApiService {
  FakeApiService(this.profile) : super(dio: Dio());

  // null ise getProfile hata verir
  UserProfile? profile;

  @override
  Future<UserProfile> getProfile() async {
    final value = profile;
    if (value == null) {
      throw const ApiException('Sunucuya bağlanılamadı.');
    }
    return value;
  }
}

UserProfile sampleProfile({List<AssignedTask>? tasks}) => UserProfile(
      userId: 'u1',
      userName: 'onur',
      email: 'onur@test.com',
      fullName: 'Onur Alkan',
      roles: const ['User'],
      teamCount: 2,
      leaderTeamCount: 1,
      assignedTasks: tasks ??
          const [
            AssignedTask(
              id: 1,
              title: 'Yorum ekranı',
              status: TaskStatus.inProgress,
              projectId: 1,
              projectName: 'Mobil',
              teamName: 'TaskFlow',
              commentCount: 2,
            ),
            AssignedTask(
              id: 2,
              title: 'Profil ekranı',
              projectId: 1,
              projectName: 'Mobil',
              teamName: 'TaskFlow',
            ),
            AssignedTask(
              id: 3,
              title: 'Giriş ekranı',
              status: TaskStatus.done,
              projectId: 1,
              projectName: 'Mobil',
              teamName: 'TaskFlow',
            ),
          ],
    );

Future<void> pumpProfile(
  WidgetTester tester,
  FakeApiService api, {
  Size size = const Size(400, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(home: ProfileScreen(api: api)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Kullanıcı bilgileri ve sayılar görünüyor', (tester) async {
    await pumpProfile(tester, FakeApiService(sampleProfile()));

    expect(find.text('Onur Alkan'), findsOneWidget);
    expect(find.text('@onur'), findsOneWidget);
    expect(find.text('onur@test.com'), findsOneWidget);
    expect(find.text('Kullanıcı'), findsOneWidget);
    expect(find.text('OA'), findsOneWidget);
    // 3 görevin 1'i tamamlanmış → 2 açık görev
    expect(find.text('Açık görev'), findsOneWidget);
    expect(find.text('Tümü (3)'), findsOneWidget);
  });

  testWidgets('Filtre çipi seçilince sadece o durumdaki görevler kalıyor',
      (tester) async {
    await pumpProfile(tester, FakeApiService(sampleProfile()));

    expect(find.text('Yorum ekranı'), findsOneWidget);
    expect(find.text('Profil ekranı'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsOneWidget);

    await tester.tap(find.text('Tamamlandı (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Giriş ekranı'), findsOneWidget);
    expect(find.text('Yorum ekranı'), findsNothing);
    expect(find.text('Profil ekranı'), findsNothing);

    await tester.tap(find.text('Tümü (3)'));
    await tester.pumpAndSettle();
    expect(find.text('Yorum ekranı'), findsOneWidget);
  });

  testWidgets('Hiç görev yoksa bilgi mesajı', (tester) async {
    await pumpProfile(tester, FakeApiService(sampleProfile(tasks: const [])));

    expect(
      find.text(
          'Sana atanmış görev yok.\nEkip liderin görev atadığında burada görünür.'),
      findsOneWidget,
    );
  });

  testWidgets('Profil yüklenemezse hata ve tekrar dene', (tester) async {
    final api = FakeApiService(null);
    await pumpProfile(tester, api);

    expect(find.text('Sunucuya bağlanılamadı.'), findsOneWidget);

    // Sunucu düzeldi, tekrar dene
    api.profile = sampleProfile();
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('Onur Alkan'), findsOneWidget);
  });

  testWidgets('Tablette bilgiler solda görevler sağda', (tester) async {
    await pumpProfile(
      tester,
      FakeApiService(sampleProfile()),
      size: const Size(1100, 800),
    );

    expect(find.text('Onur Alkan'), findsOneWidget);
    expect(find.text('Yorum ekranı'), findsOneWidget);
  });

  // ---- 7. hafta: arama ----

  testWidgets('Arama görev adına göre süzüyor', (tester) async {
    await pumpProfile(tester, FakeApiService(sampleProfile()));

    await tester.enterText(find.byType(TextField), 'yorum');
    await tester.pumpAndSettle();

    expect(find.text('Yorum ekranı'), findsOneWidget);
    expect(find.text('Profil ekranı'), findsNothing);
    expect(find.text('Giriş ekranı'), findsNothing);
    expect(find.text('1 / 3 görev gösteriliyor'), findsOneWidget);
  });

  testWidgets('Arama + durum birlikte; eşleşme yoksa mesaj ve temizle',
      (tester) async {
    await pumpProfile(tester, FakeApiService(sampleProfile()));

    // "ekranı" üç görevde de geçiyor, Tamamlandı seçilince tek görev kalır
    await tester.enterText(find.byType(TextField), 'ekranı');
    await tester.tap(find.text('Tamamlandı (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Giriş ekranı'), findsOneWidget);
    expect(find.text('Yorum ekranı'), findsNothing);

    await tester.enterText(find.byType(TextField), 'olmayan');
    await tester.pumpAndSettle();
    expect(find.text('Filtreye uyan görevin yok.'), findsOneWidget);

    await tester.tap(find.text('Filtreleri temizle'));
    await tester.pumpAndSettle();
    expect(find.text('Yorum ekranı'), findsOneWidget);
    expect(find.text('Profil ekranı'), findsOneWidget);
    expect(find.text('Giriş ekranı'), findsOneWidget);
  });
}
