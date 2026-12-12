import '../screens/admin/admin_panel_screen.dart';

import 'package:go_router/go_router.dart';
import '../screens/teams_screen.dart';
import '../screens/admin/admin_users_screen.dart';

import '../models/project.dart';
import '../models/task_item.dart';
import '../providers/auth_provider.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../screens/project_detail_screen.dart';
import '../screens/project_form_screen.dart';
import '../screens/project_list_screen.dart';
import '../screens/register_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/task_detail_screen.dart';
import '../screens/task_form_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/team_detail_screen.dart';

// Ekran adresleri; yazım hatası olmasın diye sabit
class AppRoutes {
  AppRoutes._();

  // ---------- Projeler (Onur, 4. hafta) ----------
  static const projects = '/projects';
  static const projectNew = '/projects/new';
  static String projectEdit(int id) => '/projects/$id/edit';
  // Proje Detayı + Kanban (Onur, 5. hafta): /projects/5
  static String projectDetail(int id) => '/projects/$id';

  // ---------- Görev formu (Zeynep, 5. hafta) ----------
  // Yeni görev: /projects/5/tasks/new
  static String taskNew(int projectId) => '/projects/$projectId/tasks/new';
  // Görev düzenleme: /projects/5/tasks/7/edit
  static String taskEdit(int projectId, int taskId) =>
      '/projects/$projectId/tasks/$taskId/edit';

  // ---------- Görev Detayı + Profil (Onur, 6. hafta) ----------
  // Görev Detayı + Yorumlar: /projects/5/tasks/7
  static String taskDetail(int projectId, int taskId) =>
      '/projects/$projectId/tasks/$taskId';
  static const profile = '/profile';

  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const home = '/';
  static const teams = '/teams';
  // Ekip Detayı adresi: /teams/3
  static String teamDetail(int id) => '$teams/$id';

  
  // ---------- Yönetim Paneli (Zeynep, 7. hafta) – yalnızca Admin ----------
  static const admin = '/admin';
  static const adminUsers = '/admin/users';
}

// Oturum durumuna göre yönlendiren router.
// refreshListenable: AuthProvider değişince redirect yeniden çalışır
GoRouter createRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: auth,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final onAuthPage =
          location == AppRoutes.login || location == AppRoutes.register;
            // /admin veya /admin/... adresleri (ileride eklenecek alt sayfalar dahil).
      // '/admin/' ile kontrol: '/administrator' gibi bir adres yanlışlıkla eşleşmesin
      final onAdminPage = location == AppRoutes.admin ||
          location.startsWith('${AppRoutes.admin}/');

      switch (auth.status) {
        // Token henüz okunuyor: yükleniyor ekranında bekle
        case AuthStatus.unknown:
          return location == AppRoutes.splash ? null : AppRoutes.splash;

        // Giriş yapılmamış: sadece giriş ve kayıt ekranları açık
        case AuthStatus.unauthenticated:
          return onAuthPage ? null : AppRoutes.login;

        // Giriş yapılmış: giriş/kayıt/yükleniyor ekranında durmasın
        case AuthStatus.authenticated:
          if (onAuthPage || location == AppRoutes.splash) {
            return AppRoutes.home;
          }
          // Yetkisiz erişim: Admin olmayan yönetim sayfasına giremez → ana sayfa
          if (onAdminPage && !auth.isAdmin) {
            return AppRoutes.home;
          }
          return null; // null = olduğu yerde kal
      }
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
            // ---------- Projeler (Onur, 4. hafta) ----------
      GoRoute(
        path: AppRoutes.projects,
        builder: (context, state) => const ProjectListScreen(),
        routes: [
          // /projects/new
          GoRoute(
            path: 'new',
            builder: (context, state) => const ProjectFormScreen(),
          ),
          // /projects/5/edit (proje listeden extra ile gelir)
          GoRoute(
            path: ':id/edit',
            builder: (context, state) => ProjectFormScreen(
              projectId: int.parse(state.pathParameters['id']!),
              initialProject: state.extra as Project?,
            ),
          ),
          // /projects/5 → Proje Detayı + Kanban (Onur, 5. hafta)
          // 'new' yukarıda tanımlı olduğu için /projects/new buraya düşmez
          GoRoute(
            path: ':id',
            builder: (context, state) {
              // Sayı değilse 0 → API "Proje bulunamadı." döner, ekran gösterir
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
              return ProjectDetailScreen(
                projectId: id,
                // "Bana atananlar" filtresi için (Onur, 7. hafta)
                currentUserId: auth.user?.id ?? '',
              );
            },

            // Görev formu adresleri projenin altında (Zeynep, 5. hafta)
            routes: [
              // /projects/5/tasks/new → yeni görev
              GoRoute(
                path: 'tasks/new',
                builder: (context, state) => TaskFormScreen(
                  projectId:
                      int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
                ),
              ),
              // /projects/5/tasks/7/edit → düzenleme
              // (görev panodan extra ile gelir; gelmezse form API'den çeker)
              GoRoute(
                path: 'tasks/:taskId/edit',
                builder: (context, state) => TaskFormScreen(
                  projectId:
                      int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
                  taskId:
                      int.tryParse(state.pathParameters['taskId'] ?? '') ?? 0,
                  initialTask: state.extra as TaskItem?,
                  isAdmin: auth.isAdmin,
                ),
              ),
              // /projects/5/tasks/7 → Görev Detayı + Yorumlar (Onur, 6. hafta)
              // 'tasks/new' ve '.../edit' yukarıda olduğu için önce onlar eşleşir.
              // Panodan gelirse görev extra ile taşınır; Profil'den gelirse API'den çekilir.
              GoRoute(
                path: 'tasks/:taskId',
                builder: (context, state) => TaskDetailScreen(
                  projectId:
                      int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
                  taskId:
                      int.tryParse(state.pathParameters['taskId'] ?? '') ?? 0,
                  initialTask: state.extra as TaskItem?,
                  currentUserId: auth.user?.id ?? '',
                  isAdmin: auth.user?.isAdmin ?? false,
                ),
              ),
            ]

          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeScreen(),
      ),
      // Profil: kullanıcı bilgileri + bana atanan görevler (Onur, 6. hafta)
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
            GoRoute(
        path: AppRoutes.teams,
        builder: (context, state) => const TeamsScreen(),
        routes: [
        // Alt adres: /teams/3 → Ekip Detayı (geri tuşu listeye döner)
        GoRoute(
          path: ':id',
          builder: (context, state) {
            // Sayı değilse 0 → API "Ekip bulunamadı." döner, ekran gösterir
            final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
            return TeamDetailScreen(teamId: id);
          },
        ),
        ],
      ),
            // ---------- Yönetim Paneli (Zeynep, 7. hafta) ----------
      // Koruma yukarıdaki redirect'te; Admin değilse buraya hiç gelinmez
      GoRoute(
        path: AppRoutes.admin,
        builder: (context, state) => const AdminPanelScreen(),
        routes: [
          // /admin/users → Kullanıcı yönetimi
          // '/admin/' ile başladığı için aynı koruma bunu da kapsıyor
          GoRoute(
            path: 'users',
            builder: (context, state) => const AdminUsersScreen(),
          ),
        ],
      ),
    ],
  );
}