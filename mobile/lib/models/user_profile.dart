import 'auth_user.dart'; // AppRoles sabitleri
import 'json_dates.dart';
import 'task_item.dart';

// GET /api/profile cevabı: kullanıcı bilgileri + bana atanan görevler
class UserProfile {
  final String userId;
  final String userName;
  final String email;
  final String fullName;
  final List<String> roles;

  // Üyesi olduğu ekip sayısı ve bunların kaçında lider olduğu
  final int teamCount;
  final int leaderTeamCount;

  final List<AssignedTask> assignedTasks;

  const UserProfile({
    required this.userId,
    required this.userName,
    required this.email,
    required this.fullName,
    this.roles = const [],
    this.teamCount = 0,
    this.leaderTeamCount = 0,
    this.assignedTasks = const [],
  });

  // Rol adı API ile aynı sabitten (elle 'Admin' yazılmaz)
  bool get isAdmin => roles.contains(AppRoles.admin);

  // Verilen durumdaki görev sayısı (filtre çiplerinde gösterilir)
  int countOf(TaskStatus status) =>
      assignedTasks.where((t) => t.status == status).length;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      roles: (json['roles'] as List<dynamic>? ?? [])
          .map((role) => role.toString())
          .toList(),
      teamCount: json['teamCount'] as int? ?? 0,
      leaderTeamCount: json['leaderTeamCount'] as int? ?? 0,
      assignedTasks: (json['assignedTasks'] as List<dynamic>? ?? [])
          .map((item) => AssignedTask.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

// Profildeki "bana atanan görevler" listesinin bir satırı.
// Görevler farklı projelerden geldiği için proje ve ekip adı da var.
class AssignedTask {
  final int id;
  final String title;
  final TaskStatus status;
  final DateTime? dueDate;
  final int projectId;
  final String projectName;
  final String teamName;
  final int commentCount;

  const AssignedTask({
    required this.id,
    required this.title,
    this.status = TaskStatus.todo,
    this.dueDate,
    required this.projectId,
    required this.projectName,
    required this.teamName,
    this.commentCount = 0,
  });

  factory AssignedTask.fromJson(Map<String, dynamic> json) {
    return AssignedTask(
      id: json['id'] as int,
      title: json['title'] as String,
      status: TaskStatus.fromValue(json['status'] as int? ?? 0),
      dueDate: parseDate(json['dueDate']),
      projectId: json['projectId'] as int,
      projectName: json['projectName'] as String? ?? '',
      teamName: json['teamName'] as String? ?? '',
      commentCount: json['commentCount'] as int? ?? 0,
    );
  }
}
