import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../config/app_router.dart';

// Yönetim Paneli (yalnızca Admin).
// Koruma router'daki redirect'te: Admin olmayan bu ekrana hiç ulaşamaz.
class AdminPanelScreen extends StatelessWidget {
  const AdminPanelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Yönetim Paneli')),
      body: SafeArea(
        // Ana sayfadaki gibi: tablette içerik ortada, en fazla 480 piksel
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Kullanıcı yönetimi: liste, rol atama, kilitleme (6. adımda açılacak)
                Card(
                  child: ListTile(
                    leading: Icon(Icons.manage_accounts, color: colors.primary),
                    title: const Text('Kullanıcılar'),
                    subtitle: const Text('Rol atama, hesap kilitleme'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.adminUsers),
                  ),
                ),

                // Tüm ekipler: API Admin'e tüm ekipleri döner, Admin her ekipte lider sayılır
                Card(
                  child: ListTile(
                    leading: Icon(Icons.groups, color: colors.primary),
                    title: const Text('Tüm Ekipler'),
                    subtitle: const Text('Ekipleri ve üyeleri yönet'),
                    trailing: const Icon(Icons.chevron_right),
                    // push: geri tuşu panele dönsün
                    onTap: () => context.push(AppRoutes.teams),
                  ),
                ),

                // Tüm projeler
                Card(
                  child: ListTile(
                    leading:
                        Icon(Icons.folder_outlined, color: colors.primary),
                    title: const Text('Tüm Projeler'),
                    subtitle: const Text('Projeleri düzenle veya sil'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.projects),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}