import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../config/app_router.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/status_chip.dart';

// API bağlantı testinin olası durumları
enum ConnectionStatus { notTested, testing, success, failure }

// Açılış ekranı: geliştirme durumunu kartlar hâlinde gösterir
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Ekranın durumu: bağlantı testi nerede ve altında hangi mesaj yazacak
  ConnectionStatus _status = ConnectionStatus.notTested;
  String _detail = 'Henüz test edilmedi';

  // Çıkıştan önce onay sor; onaylanırsa router giriş ekranına yönlendirir
  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Çıkış'),
        content: const Text('Oturumunu kapatmak istediğine emin misin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Çıkış Yap'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await context.read<AuthProvider>().logout();
  }

  // Giriş gerektiren bir uç noktaya istek atar ve sonucu ekrana yansıtır
  Future<void> _testConnection() async {
    setState(() {
      _status = ConnectionStatus.testing;
      _detail = 'İstek gönderiliyor...';
    });

    try {
      // Giriş gerektiren uç nokta: token interceptor ile otomatik eklenir
      final response = await ApiClient.dio.get('/api/auth/me');
      final userName = (response.data as Map<String, dynamic>)['userName'];
      final time = DateFormat('HH:mm:ss').format(DateTime.now());

      // İstek sürerken ekrandan çıkıldıysa setState çağırma
      if (!mounted) return;
      setState(() {
        _status = ConnectionStatus.success;
        _detail =
            'HTTP ${response.statusCode}, "$userName" olarak doğrulandı • $time';
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _status = ConnectionStatus.failure;
        _detail = _errorMessage(e);
      });
    }
  }

  // Dio hata türünü kullanıcının anlayacağı bir mesaja çevirir
  String _errorMessage(DioException e) {
    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout =>
        'Zaman aşımı: API çalışıyor mu?',
      DioExceptionType.connectionError =>
        'Bağlanılamadı: adres veya port yanlış olabilir',
      DioExceptionType.badResponse =>
        'Sunucu hatası: HTTP ${e.response?.statusCode}',
      _ => 'Hata: ${e.message ?? e.type.name}',
    };
  }

  // Duruma göre rozetin metni ve renkleri
  StatusChip _statusChip(ColorScheme colors) {
    return switch (_status) {
      ConnectionStatus.notTested => StatusChip(
          label: 'Test edilmedi',
          backgroundColor: colors.surfaceContainerHighest,
          foregroundColor: colors.onSurfaceVariant,
        ),
      ConnectionStatus.testing => StatusChip(
          label: 'Test ediliyor',
          backgroundColor: colors.secondaryContainer,
          foregroundColor: colors.onSecondaryContainer,
        ),
      ConnectionStatus.success => StatusChip(
          label: 'Başarılı',
          backgroundColor: Colors.green.shade100,
          foregroundColor: Colors.green.shade900,
        ),
      ConnectionStatus.failure => StatusChip(
          label: 'Başarısız',
          backgroundColor: colors.errorContainer,
          foregroundColor: colors.onErrorContainer,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isTesting = _status == ConnectionStatus.testing;

    // Giriş yapan kullanıcı ve rolü; oturum değişirse ekran yeniden çizilir
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('TaskFlow Mobil'),
        actions: [
          IconButton(
            tooltip: 'Profilim',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.push(AppRoutes.profile),
          ),
          IconButton(
            tooltip: 'Çıkış yap',
            icon: const Icon(Icons.logout),
            onPressed: _confirmLogout,
          ),
        ],
      ),
      body: SafeArea(
        // Telefonda tam genişlik; tablette en fazla 960 piksel, ortada
        // (8. hafta: önceden 480'di, tablette kartlar dar bir şeritte kalıyordu)
        child: ResponsiveCenter(
          maxWidth: 960,
          child: Column(
            children: [
              // Kartlar: ekran küçükse kaydırılabilir
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      user == null
                          ? 'Hoş geldin'
                          : 'Hoş geldin, ${user.fullName}',
                      style: textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Geliştirme durumu',
                      style: textTheme.bodyMedium
                          ?.copyWith(color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 16),

                    // Telefonda alt alta, tablette iki sütun (Onur, 8. hafta)
                    ResponsiveGrid(
                      minItemWidth: 340,
                      maxColumns: 2,
                      children: [
                        // Rol bazlı menü (Zeynep, 7. hafta): kart yalnızca Admin'e eklenir.
                        // Liste içi "if": koşul false ise kart listeye hiç girmez
                        if (auth.isAdmin)
                          Card(
                            // Diğer kartlardan ayrılsın diye vurgulu renk
                            color: colors.primaryContainer,
                            child: ListTile(
                              leading: Icon(
                                Icons.admin_panel_settings,
                                color: colors.onPrimaryContainer,
                              ),
                              title: const Text('Yönetim Paneli'),
                              subtitle: const Text(
                                  'Kullanıcılar, roller, tüm ekip ve projeler'),
                              trailing: const Icon(Icons.chevron_right),
                              // push: geri tuşu ana sayfaya dönsün
                              onTap: () => context.push(AppRoutes.admin),
                            ),
                          ),

                        // Ekipler ekranına geçiş
                        Card(
                          child: ListTile(
                            leading: Icon(Icons.groups, color: colors.primary),
                            title: const Text('Ekiplerim'),
                            subtitle: const Text('Ekip kur, üyeleri yönet'),
                            trailing: const Icon(Icons.chevron_right),
                            // push: geri tuşuyla ana sayfaya dönülebilsin
                            onTap: () => context.push(AppRoutes.teams),
                          ),
                        ),

                        // Projeler ekranına geçiş (Onur, 4. hafta)
                        Card(
                          child: ListTile(
                            leading: Icon(Icons.folder_outlined,
                                color: colors.primary),
                            title: const Text('Projeler'),
                            subtitle: const Text('Listele, ekle, düzenle, sil'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push(AppRoutes.projects),
                          ),
                        ),

                        // Profil ekranına geçiş (Onur, 6. hafta)
                        Card(
                          child: ListTile(
                            leading: Icon(Icons.account_circle_outlined,
                                color: colors.primary),
                            title: const Text('Profilim'),
                            subtitle:
                                const Text('Bilgilerim ve bana atanan görevler'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push(AppRoutes.profile),
                          ),
                        ),

                        // --dart-define ile verilen API adresi
                        Card(
                          child: ListTile(
                            leading: Icon(Icons.link, color: colors.primary),
                            title: const Text('API adresi'),
                            subtitle: Text(AppConfig.apiBaseUrl),
                          ),
                        ),

                        // Son bağlantı testinin sonucu
                        Card(
                          child: ListTile(
                            leading: Icon(Icons.cable, color: colors.primary),
                            title: const Text('Bağlantı'),
                            subtitle: Text(_detail),
                            trailing: _statusChip(colors),
                          ),
                        ),

                        // Uygulamanın hangi aşamada olduğu
                        Card(
                          child: ListTile(
                            leading: Icon(Icons.phone_android,
                                color: colors.primary),
                            title: const Text('Sürüm'),
                            subtitle: const Text(
                                '8. hafta: telefon ve tablet uyumlu arayüz'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Buton her zaman altta sabit; test sürerken pasif.
              // Tablette 960 piksel uzunluğunda buton olmasın diye 480 ile sınırlı
              Padding(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: FilledButton.icon(
                    onPressed: isTesting ? null : _testConnection,
                    icon: isTesting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_tethering),
                    label: const Text('API bağlantısını test et'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}