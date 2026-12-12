import 'auth_user.dart'; // AppRoles sabitleri için

// Yönetim ekranındaki her kullanıcı (API: AdminUserDto).
// AuthUser'dan farkı: giriş yapan kişi değil, Admin'in yönettiği kullanıcı; kilit bilgisi de var
class AdminUser {
  final String id;
  final String userName;
  final String email;
  final String fullName;
  final List<String> roles;
  final bool isLocked;
  final DateTime? lockoutEnd; // sadece kilitliyse dolu (API kilit bitmişse null döner)

  const AdminUser({
    required this.id,
    required this.userName,
    required this.email,
    required this.fullName,
    this.roles = const [],
    this.isLocked = false,
    this.lockoutEnd,
  });

  // Satırda rol rozeti ve rol değiştirme menüsü için
  bool get isAdmin => roles.contains(AppRoles.admin);

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    final lockoutEnd = json['lockoutEnd'] as String?;

    return AdminUser(
      id: json['id'] as String? ?? '',
      userName: json['userName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      roles: (json['roles'] as List<dynamic>? ?? [])
          .map((role) => role.toString())
          .toList(),
      isLocked: json['isLocked'] as bool? ?? false,
      // API UTC tarih döner (DateTimeOffset); ekranda yerel saatle gösterilsin
      lockoutEnd:
          lockoutEnd == null ? null : DateTime.tryParse(lockoutEnd)?.toLocal(),
    );
  }
}