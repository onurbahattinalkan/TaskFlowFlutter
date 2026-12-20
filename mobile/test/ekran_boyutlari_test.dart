import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:taskflow_mobile/models/admin_user.dart';
import 'package:taskflow_mobile/models/comment.dart';
import 'package:taskflow_mobile/models/project.dart';
import 'package:taskflow_mobile/models/task_item.dart';
import 'package:taskflow_mobile/models/team.dart';
import 'package:taskflow_mobile/models/user_profile.dart';
import 'package:taskflow_mobile/providers/auth_provider.dart';
import 'package:taskflow_mobile/screens/admin/admin_panel_screen.dart';
import 'package:taskflow_mobile/screens/admin/admin_users_screen.dart';
import 'package:taskflow_mobile/screens/home_screen.dart';
import 'package:taskflow_mobile/screens/login_screen.dart';
import 'package:taskflow_mobile/screens/profile_screen.dart';
import 'package:taskflow_mobile/screens/project_detail_screen.dart';
import 'package:taskflow_mobile/screens/project_form_screen.dart';
import 'package:taskflow_mobile/screens/project_list_screen.dart';
import 'package:taskflow_mobile/screens/register_screen.dart';
import 'package:taskflow_mobile/screens/task_detail_screen.dart';
import 'package:taskflow_mobile/screens/task_form_screen.dart';
import 'package:taskflow_mobile/screens/team_detail_screen.dart';
import 'package:taskflow_mobile/screens/teams_screen.dart';
import 'package:taskflow_mobile/services/api_service.dart';

// 8. hafta – duyarlı arayüz testleri (Onur).
// Her ekran farklı telefon/tablet boyutlarında açılır; taşma (sarı-siyah şerit)
// olursa Flutter hata fırlatır ve test başarısız olur.
// Emülatörde elle yapılan testlerin otomatik karşılığı.

// Denenen ekran boyutları (mantıksal piksel, dp)
const screenSizes = <String, Size>{
  'küçük telefon 360x640': Size(360, 640),
  'telefon 411x891': Size(411, 891),
  'yatay telefon 891x411': Size(891, 411),
  'tablet 800x1280': Size(800, 1280),
  'yatay tablet 1280x800': Size(1280, 800),
};

// Gerçek API yerine bellekteki örnek verilerle çalışan sahte servis
class FakeApiService extends ApiService {
  FakeApiService() : super(dio: Dio());

  // Proje formundaki ekip listesi (taşma testinde uzun ad verilir)
  List<Team> teams = const [
    Team(id: 1, name: 'TaskFlow Ekibi', memberCount: 2, myRole: 'Lider'),
    Team(id: 2, name: 'Tasarım Ekibi', memberCount: 3, myRole: 'Üye'),
  ];

  List<Project> projects = const [
    Project(id: 1, name: 'Proje A', teamId: 1, teamName: 'TaskFlow Ekibi'),
    Project(id: 2, name: 'Proje B', teamId: 1, teamName: 'TaskFlow Ekibi'),
  ];

  static const tasks = [
    TaskItem(id: 1, title: 'Giriş ekranı', projectId: 1),
    TaskItem(
      id: 2,
      title: 'Kanban panosu',
      projectId: 1,
      status: TaskStatus.inProgress,
      assignedUserId: 'u1',
      assignedUserName: 'Onur Alkan',
      commentCount: 2,
    ),
    TaskItem(
      id: 3,
      title: 'Veritabanı',
      projectId: 1,
      status: TaskStatus.done,
    ),
  ];

  @override
  Future<List<Project>> getProjects({int? teamId}) async => projects;

  @override
  Future<Project> getProject(int id) async => const Project(
        id: 1,
        name: 'Mobil Uygulama',
        description: 'Dönem projesi',
        teamId: 1,
        teamName: 'TaskFlow Ekibi',
        taskCount: 3,
      );

  @override
  Future<List<TaskItem>> getProjectTasks(int projectId) async => tasks;

  @override
  Future<TaskItem> getTask(int taskId) async => tasks[1];

  @override
  Future<List<Comment>> getTaskComments(int taskId) async => [
        Comment(
          id: 1,
          text: 'Sütunlar tablette yan yana olsun.',
          createdAt: DateTime(2026, 12, 18, 14, 30),
          taskItemId: 2,
          userId: 'u2',
          userFullName: 'Zeynep Akçay',
        ),
      ];

  @override
  Future<UserProfile> getProfile() async => const UserProfile(
        userId: 'u1',
        userName: 'onur',
        email: 'onur@taskflow.com',
        fullName: 'Onur Alkan',
        roles: ['User'],
        teamCount: 2,
        leaderTeamCount: 1,
        assignedTasks: [
          AssignedTask(
            id: 2,
            title: 'Kanban panosu',
            status: TaskStatus.inProgress,
            projectId: 1,
            projectName: 'Mobil Uygulama',
            teamName: 'TaskFlow Ekibi',
          ),
        ],
      );

  @override
  Future<List<Team>> getTeams() async => teams;

  @override
  Future<TeamDetail> getTeam(int id) async => const TeamDetail(
        id: 1,
        name: 'TaskFlow Ekibi',
        description: 'BLM4587 dönem projesi ekibi',
        memberCount: 2,
        myRole: 'Lider',
        projectCount: 1,
        members: [
          TeamMember(
            userId: 'u1',
            userName: 'onur',
            fullName: 'Onur Alkan',
            email: 'onur@taskflow.com',
            teamRole: 'Lider',
          ),
          TeamMember(
            userId: 'u2',
            userName: 'zeynep',
            fullName: 'Zeynep Akçay',
            email: 'zeynep@taskflow.com',
            teamRole: 'Üye',
          ),
        ],
      );

  @override
  Future<List<AdminUser>> getAdminUsers({String? search}) async => const [
        AdminUser(
          id: 'u1',
          userName: 'onur',
          email: 'onur@taskflow.com',
          fullName: 'Onur Alkan',
          roles: ['User'],
        ),
        AdminUser(
          id: 'u2',
          userName: 'zeynep',
          email: 'zeynep@taskflow.com',
          fullName: 'Zeynep Akçay',
          roles: ['Admin'],
          isLocked: true,
        ),
      ];
}

// Ekranı verilen boyutta açar ve veriler yüklenene kadar bekler.
// Bazı ekranlar oturum bilgisini AuthProvider'dan okuduğu için en üstte o var.
Future<void> pumpScreen(WidgetTester tester, Widget screen, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>(
      create: (_) => AuthProvider(api: FakeApiService()),
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

// Her testte yeni bir sahte servisle ekranı oluşturan fonksiyonlar
final screenBuilders = <String, Widget Function()>{
  'Giriş': () => const LoginScreen(),
  'Kayıt': () => const RegisterScreen(),
  'Ana sayfa': () => const HomeScreen(),
  'Projeler': () => ProjectListScreen(api: FakeApiService()),
  'Proje formu': () => ProjectFormScreen(api: FakeApiService()),
  'Proje Detayı (Kanban)': () => ProjectDetailScreen(
        projectId: 1,
        currentUserId: 'u1',
        api: FakeApiService(),
      ),
  'Görev formu': () => TaskFormScreen(
        projectId: 1,
        taskId: 2,
        initialTask: FakeApiService.tasks[1],
        api: FakeApiService(),
      ),
  'Görev Detayı': () => TaskDetailScreen(
        projectId: 1,
        taskId: 2,
        currentUserId: 'u1',
        api: FakeApiService(),
      ),
  'Profil': () => ProfileScreen(api: FakeApiService()),
  'Ekiplerim': () => TeamsScreen(api: FakeApiService()),
  'Ekip Detayı': () => TeamDetailScreen(teamId: 1, api: FakeApiService()),
  'Yönetim Paneli': () => const AdminPanelScreen(),
  'Kullanıcılar (Admin)': () => AdminUsersScreen(api: FakeApiService()),
};

void main() {
  // 1) Tüm ekranlar × tüm boyutlar: taşma yok
  for (final size in screenSizes.entries) {
    group(size.key, () {
      for (final screen in screenBuilders.entries) {
        testWidgets('${screen.key} taşmadan açılıyor', (tester) async {
          await pumpScreen(tester, screen.value(), size.value);
          expect(tester.takeException(), isNull);
        });
      }
    });
  }

  // 2) Düzen gerçekten değişiyor mu?
  group('Düzen değişimi', () {
    testWidgets('Projeler: telefonda alt alta, tablette yan yana',
        (tester) async {
      await pumpScreen(
        tester,
        ProjectListScreen(api: FakeApiService()),
        const Size(411, 891),
      );
      var a = tester.getTopLeft(find.text('Proje A'));
      var b = tester.getTopLeft(find.text('Proje B'));
      expect(b.dy, greaterThan(a.dy));
      expect(b.dx, a.dx);

      await pumpScreen(
        tester,
        ProjectListScreen(api: FakeApiService()),
        const Size(1280, 800),
      );
      a = tester.getTopLeft(find.text('Proje A'));
      b = tester.getTopLeft(find.text('Proje B'));
      expect(b.dy, a.dy);
      expect(b.dx, greaterThan(a.dx));
    });

    testWidgets('Proje Detayı: yatay telefonda tek satırlık özet başlık',
        (tester) async {
      // Dikey telefon: açıklamalı büyük başlık kartı
      await pumpScreen(
        tester,
        ProjectDetailScreen(projectId: 1, api: FakeApiService()),
        const Size(411, 891),
      );
      expect(find.text('Dönem projesi'), findsOneWidget);
      expect(find.text('1 / 3 görev tamamlandı'), findsOneWidget);

      // Yatay telefon: açıklama gizli, ilerleme yine görünüyor
      await pumpScreen(
        tester,
        ProjectDetailScreen(projectId: 1, api: FakeApiService()),
        const Size(891, 411),
      );
      expect(find.text('Dönem projesi'), findsNothing);
      expect(find.text('1 / 3 görev tamamlandı'), findsOneWidget);
      // Genişlik yeterli: sekme yok, 3 sütun yan yana
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('Proje Detayı: yatay tablette arama kutusu başlığın yanında',
        (tester) async {
      await pumpScreen(
        tester,
        ProjectDetailScreen(projectId: 1, api: FakeApiService()),
        const Size(1280, 800),
      );

      final search = tester.getRect(find.byType(TextField));
      final progress = tester.getRect(find.text('1 / 3 görev tamamlandı'));

      // Arama kutusu başlık kartının sağında ve üst kısımda
      expect(search.left, greaterThan(progress.right));
      expect(search.top, lessThan(progress.top));
    });

    testWidgets('Ekip Detayı: tablette üyeler sağ bölmede', (tester) async {
      await pumpScreen(
        tester,
        TeamDetailScreen(teamId: 1, api: FakeApiService()),
        const Size(1280, 800),
      );

      // Sol bölme 340 piksel; üye kartları onun sağında başlıyor
      expect(tester.getTopLeft(find.text('Zeynep Akçay')).dx,
          greaterThan(340));
    });

    testWidgets('Kayıt: tablette ad ve kullanıcı adı yan yana', (tester) async {
      await pumpScreen(tester, const RegisterScreen(), const Size(800, 1280));

      final name = tester.getRect(find.widgetWithText(TextFormField, 'Ad Soyad'));
      final user =
          tester.getRect(find.widgetWithText(TextFormField, 'Kullanıcı adı'));
      expect(user.top, name.top);
      expect(user.left, greaterThan(name.right));
    });

    testWidgets('Giriş: yatay telefonda büyük logo gizleniyor', (tester) async {
      await pumpScreen(tester, const LoginScreen(), const Size(411, 891));
      expect(find.byIcon(Icons.task_alt), findsOneWidget);

      await pumpScreen(tester, const LoginScreen(), const Size(891, 411));
      expect(find.byIcon(Icons.task_alt), findsNothing);
      // Form yine eksiksiz
      expect(find.widgetWithText(FilledButton, 'Giriş Yap'), findsOneWidget);
    });
  });

  // 3) Hata düzeltmesi: uzun ekip adı proje formunda taşıyordu
  testWidgets('Proje formu: uzun ekip adı küçük telefonda taşmıyor',
      (tester) async {
    final api = FakeApiService()
      ..teams = const [
        Team(
          id: 1,
          name: 'Bilgisayar Mühendisliği Mobil Uygulama Geliştirme Ekibi 2026',
          myRole: 'Lider',
        ),
      ];

    // Tek ekip olduğu için seçili gelir ve adı alanda görünür
    await pumpScreen(tester, ProjectFormScreen(api: api), const Size(360, 640));

    expect(tester.takeException(), isNull);
    expect(
      find.text('Bilgisayar Mühendisliği Mobil Uygulama Geliştirme Ekibi 2026'),
      findsWidgets,
    );
  });
}
