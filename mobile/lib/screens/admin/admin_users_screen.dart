import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/admin_user.dart';
import '../../models/auth_user.dart'; // 6b: AppRoles sabitleri
import '../../providers/auth_provider.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../widgets/status_chip.dart';

// 6b: Satır menüsündeki işlemler
enum _UserAction { makeAdmin, makeUser, lock, unlock }

// Kullanıcı yönetimi (yalnızca Admin): liste, arama, rol atama, kilitleme
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _api = ApiService();
  final _searchController = TextEditingController();

  // Ekranın durumu
  List<AdminUser> _users = [];
  bool _loading = true;
  String? _error;

  // 6b: İşlemi süren kullanıcıların Id'leri → o satırda menü yerine yükleniyor göstergesi
  final Set<String> _busyIds = {};

  @override
  void initState() {
    super.initState();
    // Ekran açılınca listeyi bir kez çek
    _loadUsers();
  }

  @override
  void dispose() {
    // Controller bellekte kalmasın
    _searchController.dispose();
    super.dispose();
  }

  // Listeyi API'den çeker (arama kutusundaki metinle).
  // showSpinner: aşağı çekip yenilemede RefreshIndicator kendi göstergesini
  // gösterdiği için ortadaki yükleniyor ekranına gerek yok
  Future<void> _loadUsers({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final users = await _api.getAdminUsers(search: _searchController.text);

      // İstek sürerken ekrandan çıkıldıysa setState çağırma
      if (!mounted) return;
      setState(() {
        _users = users;
        _error = null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  // Aramayı temizleyip tüm kullanıcıları yeniden getir
  void _clearSearch() {
    _searchController.clear();
    _loadUsers();
  }

  // ---------- 6b: İşlemler ----------

  // Onay → API çağrısı → satırı güncelle veya hata göster
  Future<void> _runAction(AdminUser user, _UserAction action) async {
    final name = user.fullName.isNotEmpty ? user.fullName : user.userName;

    // İşleme göre metinler: (pencere başlığı, soru, onay butonu, başarı mesajı)
    final (title, question, confirmLabel, successMessage) = switch (action) {
      _UserAction.makeAdmin => (
          'Admin yetkisi ver',
          '$name Admin yapılsın mı? Tüm kullanıcıları, ekipleri ve projeleri yönetebilecek.',
          'Admin yap',
          'Rol güncellendi. Değişiklik kullanıcının bir sonraki girişinde geçerli olur.',
        ),
      _UserAction.makeUser => (
          'Admin yetkisini kaldır',
          '$name normal kullanıcı (User) yapılsın mı?',
          'User yap',
          'Rol güncellendi. Değişiklik kullanıcının bir sonraki girişinde geçerli olur.',
        ),
      _UserAction.lock => (
          'Hesabı kilitle',
          '$name hesabı kilitlensin mi? Kilit açılana kadar giriş yapamayacak.',
          'Kilitle',
          'Hesap kilitlendi.',
        ),
      _UserAction.unlock => (
          'Kilidi aç',
          '$name hesabının kilidi açılsın mı?',
          'Kilidi aç',
          'Hesabın kilidi açıldı.',
        ),
    };

    final confirmed = await _confirm(title, question, confirmLabel);
    if (!confirmed || !mounted) return;

    // Satırı meşgul işaretle (çift tıklamayı engeller)
    setState(() => _busyIds.add(user.id));

    try {
      // İşleme göre doğru API çağrısı; hepsi kullanıcının güncel halini döner
      final request = switch (action) {
        _UserAction.makeAdmin => _api.setUserRole(user.id, AppRoles.admin),
        _UserAction.makeUser => _api.setUserRole(user.id, AppRoles.user),
        _UserAction.lock => _api.lockUser(user.id),
        _UserAction.unlock => _api.unlockUser(user.id),
      };
      final updated = await request;

      if (!mounted) return;
      setState(() {
        // Sadece değişen satırı yenisiyle değiştir; listeyi yeniden çekmeye gerek yok
        _users = [
          for (final u in _users) u.id == updated.id ? updated : u,
        ];
      });
      _showMessage(successMessage);
    } on ApiException catch (e) {
      // API'nin Türkçe mesajı, ör. "Kullanıcı zaten bu rolde."
      if (!mounted) return;
      _showMessage(e.message, isError: true);
    } finally {
      // Başarılı da olsa hatalı da olsa yükleniyor göstergesi kalksın
      if (mounted) setState(() => _busyIds.remove(user.id));
    }
  }

  // Evet/Hayır penceresi; dışına dokunup kapatılırsa "vazgeçti" sayılır
  Future<bool> _confirm(
      String title, String question, String confirmLabel) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  // Alttan kısa mesaj; hata ise kırmızı
  void _showMessage(String message, {bool isError = false}) {
    final colors = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar() // önceki mesaj varsa beklemesin
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: isError ? TextStyle(color: colors.onError) : null,
          ),
          backgroundColor: isError ? colors.error : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    // Giriş yapan Admin'in Id'si: "Sen" rozeti ve kendi satırında menü olmaması için
    final currentUserId = context.watch<AuthProvider>().user?.id;

    return Scaffold(
      appBar: AppBar(title: const Text('Kullanıcılar')),
      body: SafeArea(
        // Tablette liste ortada, en fazla 600 piksel genişlikte
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                // Arama kutusu: klavyedeki "ara" tuşuyla API'ye gider
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: 'Ad, kullanıcı adı veya e-posta ara',
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: 'Aramayı temizle',
                        icon: const Icon(Icons.clear),
                        onPressed: _clearSearch,
                      ),
                    ),
                    onSubmitted: (_) => _loadUsers(),
                  ),
                ),

                // Listenin kendisi kalan alanı doldurur
                Expanded(child: _buildBody(currentUserId)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Duruma göre: yükleniyor / hata / boş / liste
  Widget _buildBody(String? currentUserId) {
    // 1) İstek sürüyor
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    // 2) Hata: mesaj + tekrar dene
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline,
                  size: 48, color: Theme.of(context).colorScheme.error),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadUsers,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            ],
          ),
        ),
      );
    }

    // 3) Boş liste: aramaya göre farklı mesaj.
    // ListView içinde ki boşken de aşağı çekip yenilenebilsin
    if (_users.isEmpty) {
      final searching = _searchController.text.trim().isNotEmpty;
      return RefreshIndicator(
        onRefresh: () => _loadUsers(showSpinner: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Center(
              child: Text(searching
                  ? 'Aramaya uyan kullanıcı bulunamadı.'
                  : 'Henüz kullanıcı yok.'),
            ),
          ],
        ),
      );
    }

    // 4) Liste
    return RefreshIndicator(
      onRefresh: () => _loadUsers(showSpinner: false),
      child: ListView.separated(
        // Liste kısa olsa bile aşağı çekilebilsin
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        itemCount: _users.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final user = _users[index];
          return _UserTile(
            user: user,
            isMe: user.id == currentUserId,
            // 6b: satır meşgul mü + menüden seçilen işlem
            busy: _busyIds.contains(user.id),
            onAction: (action) => _runAction(user, action),
          );
        },
      ),
    );
  }
}

// Listedeki tek kullanıcı satırı
class _UserTile extends StatelessWidget {
  final AdminUser user;
  final bool isMe;
  final bool busy; // 6b
  final ValueChanged<_UserAction> onAction; // 6b

  const _UserTile({
    required this.user,
    required this.isMe,
    required this.busy,
    required this.onAction,
  });

  // Kilit metni: Admin kilidi 100 yıllık (süresiz),
  // 5 hatalı deneme kilidi birkaç dakikalık → bitiş saati gösterilir
  String _lockLabel() {
    final end = user.lockoutEnd;
    if (end == null || end.year > DateTime.now().year + 50) {
      return 'Kilitli';
    }
    return 'Kilitli (bitiş: ${DateFormat('dd.MM HH:mm').format(end)})';
  }

  // 6b: Sağdaki alan → kendi satırı: boş, işlem sürüyor: gösterge, değilse: menü
  Widget? _buildTrailing() {
    if (isMe) return null;

    if (busy) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }

    // Menüde kullanıcının şu anki durumuna göre doğru seçenekler çıkar
    return PopupMenuButton<_UserAction>(
      tooltip: 'İşlemler',
      onSelected: onAction,
      itemBuilder: (context) => [
        user.isAdmin
            ? const PopupMenuItem(
                value: _UserAction.makeUser,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.person_outline),
                  title: Text('User yap'),
                ),
              )
            : const PopupMenuItem(
                value: _UserAction.makeAdmin,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.admin_panel_settings_outlined),
                  title: Text('Admin yap'),
                ),
              ),
        user.isLocked
            ? const PopupMenuItem(
                value: _UserAction.unlock,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.lock_open),
                  title: Text('Kilidi aç'),
                ),
              )
            : const PopupMenuItem(
                value: _UserAction.lock,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.lock_outline),
                  title: Text('Kilitle'),
                ),
              ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    // Ad boşsa kullanıcı adını göster; avatar için baş harf
    final displayName = user.fullName.isNotEmpty ? user.fullName : user.userName;
    final initial =
        displayName.isNotEmpty ? displayName.substring(0, 1).toUpperCase() : '?';

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: CircleAvatar(child: Text(initial)),
        title: Text(displayName),
        trailing: _buildTrailing(), // 6b
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('@${user.userName} • ${user.email}'),
            const SizedBox(height: 6),
            // Rozetler dar ekranda alt satıra kaysın diye Wrap
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                // Rol rozeti
                user.isAdmin
                    ? StatusChip(
                        label: 'Admin',
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                      )
                    : StatusChip(
                        label: 'User',
                        backgroundColor: colors.surfaceContainerHighest,
                        foregroundColor: colors.onSurfaceVariant,
                      ),

                // Kilit rozeti (sadece kilitliyse)
                if (user.isLocked)
                  StatusChip(
                    label: _lockLabel(),
                    backgroundColor: colors.errorContainer,
                    foregroundColor: colors.onErrorContainer,
                  ),

                // Giriş yapan Admin'in kendi satırı
                if (isMe)
                  StatusChip(
                    label: 'Sen',
                    backgroundColor: colors.tertiaryContainer,
                    foregroundColor: colors.onTertiaryContainer,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}