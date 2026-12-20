import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../config/app_router.dart';
import '../../widgets/responsive_layout.dart';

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
        // Telefonda kartlar alt alta; tablette 2–3 kart yan yana (8. hafta)
        child: ResponsiveCenter(
          maxWidth: 960,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ResponsiveGrid(
                minItemWidth: 280,
                children: [
                  // Kullanıcı yönetimi: liste, rol atama, kilitleme
                  Card(
                    child: ListTile(
                      leading:
                          Icon(Icons.manage_accounts, color: colors.primary),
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
            ],
          ),
        ),
      ),
    );
  }
}