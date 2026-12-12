import 'package:dio/dio.dart';
import '../models/admin_user.dart';

import '../models/json_dates.dart';
import '../models/project.dart';
import '../models/task_item.dart';
import 'api_client.dart';
import 'api_exception.dart';
import '../models/auth_user.dart';

import '../models/team.dart';

import '../models/comment.dart';
import '../models/user_profile.dart';

// Uygulamanın API ile konuştuğu tek yer.
// Ekranlar bu sınıfın metotlarını çağırır; adresler ve JSON dönüşümü burada.
class ApiService {
  final Dio _dio;

  // Varsayılan olarak ortak Dio nesnesi; testte farklı bir Dio verilebilir
  ApiService({Dio? dio}) : _dio = dio ?? ApiClient.dio;




  // ---------- Kimlik doğrulama ----------

  // POST /api/auth/login (giriş e-posta ile)
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    final response = await _send(() => _dio.post('/api/auth/login', data: {
          'email': email,
          'password': password,
        }));
    return AuthResponse.fromJson(response.data as Map<String, dynamic>);
  }

  // POST /api/auth/register (kayıt olan doğrudan giriş yapmış sayılır)
  Future<AuthResponse> register({
    required String fullName,
    required String userName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final response = await _send(() => _dio.post('/api/auth/register', data: {
          'fullName': fullName,
          'userName': userName,
          'email': email,
          'password': password,
          'confirmPassword': confirmPassword,
        }));
    return AuthResponse.fromJson(response.data as Map<String, dynamic>);
  }




  // ---------- Projeler ----------

  // GET /api/projects (isteğe bağlı ekip filtresi)
  Future<List<Project>> getProjects({int? teamId}) async {
    final response = await _send(() => _dio.get(
          '/api/projects',
          queryParameters: teamId == null ? null : {'teamId': teamId},
        ));

    final list = response.data as List<dynamic>;
    return list
        .map((item) => Project.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  // GET /api/projects/{id}
  Future<Project> getProject(int id) async {
    final response = await _send(() => _dio.get('/api/projects/$id'));
    return Project.fromJson(response.data as Map<String, dynamic>);
  }

  // POST /api/projects
  Future<Project> createProject({
    required String name,
    String? description,
    DateTime? startDate,
    DateTime? endDate,
    required int teamId,
  }) async {
    final response = await _send(() => _dio.post('/api/projects', data: {
          'name': name,
          'description': description,
          'startDate': formatDateOnly(startDate),
          'endDate': formatDateOnly(endDate),
          'teamId': teamId,
        }));
    return Project.fromJson(response.data as Map<String, dynamic>);
  }

  // PUT /api/projects/{id} (ekip değiştirilemez, teamId gönderilmez)
  Future<Project> updateProject(
    int id, {
    required String name,
    String? description,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final response = await _send(() => _dio.put('/api/projects/$id', data: {
          'name': name,
          'description': description,
          'startDate': formatDateOnly(startDate),
          'endDate': formatDateOnly(endDate),
        }));
    return Project.fromJson(response.data as Map<String, dynamic>);
  }

  // DELETE /api/projects/{id}
  Future<void> deleteProject(int id) async {
    await _send(() => _dio.delete('/api/projects/$id'));
  }


    // ---------- Görevler – Kanban (Onur, 5. hafta) ----------

  // GET /api/projects/{projectId}/tasks (projenin tüm görevleri)
  Future<List<TaskItem>> getProjectTasks(int projectId) async {
    final response =
        await _send(() => _dio.get('/api/projects/$projectId/tasks'));

    final list = response.data as List<dynamic>;
    return list
        .map((item) => TaskItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  // PATCH /api/tasks/{id}/status (sadece durum; Kanban'da kart taşınınca)
  Future<TaskItem> updateTaskStatus(int taskId, TaskStatus status) async {
    final response = await _send(() => _dio.patch(
          '/api/tasks/$taskId/status',
          data: {'status': status.value},
        ));
    return TaskItem.fromJson(response.data as Map<String, dynamic>);
  }

  
  // ---------- Görevler – Form (Zeynep, 5. hafta) ----------

  
  // GET /api/tasks/{id} (düzenleme formu görevi panodan almadan açılırsa)
  Future<TaskItem> getTask(int taskId) async {
    final response = await _send(() => _dio.get('/api/tasks/$taskId'));
    return TaskItem.fromJson(response.data as Map<String, dynamic>);
  }

  // POST /api/projects/{projectId}/tasks
  // Yeni görev; durum verilmezse "Yapılacak" sütununda açılır
  Future<TaskItem> createTask(
    int projectId, {
    required String title,
    String? description,
    DateTime? dueDate,
    String? assignedUserId,
    TaskStatus status = TaskStatus.todo,
  }) async {
    final response = await _send(() => _dio.post(
          '/api/projects/$projectId/tasks',
          data: {
            'title': title,
            'description': description,
            'dueDate': formatDateOnly(dueDate),
            'assignedUserId': assignedUserId,
            'status': status.value,
          },
        ));
    return TaskItem.fromJson(response.data as Map<String, dynamic>);
  }

  // PUT /api/tasks/{id}
  // Tüm alanlar yeniden gönderilir; assignedUserId null → atama kaldırılır
  Future<TaskItem> updateTask(
    int taskId, {
    required String title,
    String? description,
    DateTime? dueDate,
    String? assignedUserId,
    required TaskStatus status,
  }) async {
    final response = await _send(() => _dio.put(
          '/api/tasks/$taskId',
          data: {
            'title': title,
            'description': description,
            'dueDate': formatDateOnly(dueDate),
            'assignedUserId': assignedUserId,
            'status': status.value,
          },
        ));
    return TaskItem.fromJson(response.data as Map<String, dynamic>);
  }

  // DELETE /api/tasks/{id} (sadece ekip lideri; değilse API 403 döner)
  Future<void> deleteTask(int taskId) async {
    await _send(() => _dio.delete('/api/tasks/$taskId'));
  }

  // ---------- Yorumlar (Onur, 6. hafta) ----------

  // GET /api/tasks/{taskId}/comments (eskiden yeniye sıralı gelir)
  Future<List<Comment>> getTaskComments(int taskId) async {
    final response = await _send(() => _dio.get('/api/tasks/$taskId/comments'));

    final list = response.data as List<dynamic>;
    return list
        .map((item) => Comment.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  // POST /api/tasks/{taskId}/comments
  // Yazan kişi gönderilmez; API onu token'dan alır
  Future<Comment> addComment(int taskId, String text) async {
    final response = await _send(() => _dio.post(
          '/api/tasks/$taskId/comments',
          data: {'text': text},
        ));
    return Comment.fromJson(response.data as Map<String, dynamic>);
  }

  // DELETE /api/comments/{id} (sadece yazan kişi veya Admin; değilse API 403 döner)
  Future<void> deleteComment(int commentId) async {
    await _send(() => _dio.delete('/api/comments/$commentId'));
  }

  // ---------- Profil (Onur, 6. hafta) ----------

  // GET /api/profile (kullanıcı bilgileri + bana atanan görevler, tek istek)
  Future<UserProfile> getProfile() async {
    final response = await _send(() => _dio.get('/api/profile'));
    return UserProfile.fromJson(response.data as Map<String, dynamic>);
  }

  // ---------- Ekipler ----------

  // GET /api/teams (kullanıcının ekipleri; Admin için tüm ekipler)
  Future<List<Team>> getTeams() async {
    final response = await _send(() => _dio.get('/api/teams'));

    final list = response.data as List<dynamic>;
    return list
        .map((item) => Team.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  // GET /api/teams/{id} (ekip + üyeler)
  Future<TeamDetail> getTeam(int id) async {
    final response = await _send(() => _dio.get('/api/teams/$id'));
    return TeamDetail.fromJson(response.data as Map<String, dynamic>);
  }

  // POST /api/teams (kuran kişi otomatik Lider olur)
  Future<TeamDetail> createTeam({
    required String name,
    String? description,
  }) async {
    final response = await _send(() => _dio.post('/api/teams', data: {
          'name': name,
          'description': description,
        }));
    return TeamDetail.fromJson(response.data as Map<String, dynamic>);
  }

  // POST /api/teams/{id}/members (sadece Lider; kullanıcı adı veya e-posta ile)
  Future<TeamDetail> addTeamMember(int teamId, String userNameOrEmail) async {
    final response = await _send(() => _dio.post(
          '/api/teams/$teamId/members',
          data: {'userNameOrEmail': userNameOrEmail},
        ));
    return TeamDetail.fromJson(response.data as Map<String, dynamic>);
  }

  // POST /api/teams/{id}/transfer-leadership (sadece Lider)
  Future<TeamDetail> transferLeadership(int teamId, String newLeaderUserId) async {
    final response = await _send(() => _dio.post(
          '/api/teams/$teamId/transfer-leadership',
          data: {'newLeaderUserId': newLeaderUserId},
        ));
    return TeamDetail.fromJson(response.data as Map<String, dynamic>);
  }


  // ---------- Yönetim – yalnızca Admin (Zeynep, 7. hafta) ----------
  // Admin olmayan biri çağırırsa API 403 döner → ApiException

  // GET /api/admin/users?search=ali (arama boşsa tüm kullanıcılar)
  Future<List<AdminUser>> getAdminUsers({String? search}) async {
    final term = search?.trim();

    final response = await _send(() => _dio.get(
          '/api/admin/users',
          // Boş arama gönderilmesin; API "search yoksa hepsi" mantığıyla çalışıyor
          queryParameters:
              (term == null || term.isEmpty) ? null : {'search': term},
        ));

    final list = response.data as List<dynamic>;
    return list
        .map((item) => AdminUser.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  // PUT /api/admin/users/{id}/role → güncel kullanıcıyı döner
  // role: AppRoles.admin veya AppRoles.user
  Future<AdminUser> setUserRole(String userId, String role) async {
    final response = await _send(() => _dio.put(
          '/api/admin/users/$userId/role',
          data: {'role': role},
        ));
    return AdminUser.fromJson(response.data as Map<String, dynamic>);
  }

  // POST /api/admin/users/{id}/lock (süresiz kilit, Admin açana kadar)
  Future<AdminUser> lockUser(String userId) async {
    final response =
        await _send(() => _dio.post('/api/admin/users/$userId/lock'));
    return AdminUser.fromJson(response.data as Map<String, dynamic>);
  }

  // POST /api/admin/users/{id}/unlock (kilidi açar, hatalı deneme sayacını sıfırlar)
  Future<AdminUser> unlockUser(String userId) async {
    final response =
        await _send(() => _dio.post('/api/admin/users/$userId/unlock'));
    return AdminUser.fromJson(response.data as Map<String, dynamic>);
  }


  // ---------- Ortak ----------

  // Her isteği sarar: Dio hatasını Türkçe ApiException'a çevirir
  Future<Response<dynamic>> _send(
    Future<Response<dynamic>> Function() request,
  ) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}