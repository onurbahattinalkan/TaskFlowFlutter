import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/admin_user.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../widgets/status_chip.dart';

// Kullanıcı yönetimi (yalnızca Admin): liste + arama.
// Rol atama ve kilitleme işlemleri 6b'de eklenecek.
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

  @override
  Widget build(BuildContext context) {
    // Giriş yapan Admin'in Id'si: listede "Sen" rozeti için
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
          return _UserTile(user: user, isMe: user.id == currentUserId);
        },
      ),
    );
  }
}

// Listedeki tek kullanıcı satırı (6b'de sağına işlem menüsü eklenecek)
class _UserTile extends StatelessWidget {
  final AdminUser user;
  final bool isMe;

  const _UserTile({required this.user, required this.isMe});

  // Kilit metni: Admin kilidi 100 yıllık (süresiz),
  // 5 hatalı deneme kilidi birkaç dakikalık → bitiş saati gösterilir
  String _lockLabel() {
    final end = user.lockoutEnd;
    if (end == null || end.year > DateTime.now().year + 50) {
      return 'Kilitli';
    }
    return 'Kilitli (bitiş: ${DateFormat('dd.MM HH:mm').format(end)})';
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