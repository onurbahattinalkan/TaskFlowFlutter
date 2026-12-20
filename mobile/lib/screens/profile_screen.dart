import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../config/app_router.dart';
import '../config/breakpoints.dart';
import '../models/auth_user.dart';
import '../models/task_item.dart';
import '../models/user_profile.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../utils/task_dates.dart';
import '../utils/task_filter.dart';
import '../widgets/error_banner.dart';
import '../widgets/state_views.dart';
import '../widgets/status_chip.dart';
import '../widgets/task_filter_bar.dart';
import '../widgets/task_status_style.dart';
import '../widgets/user_avatar.dart';

// Profil: kullanıcı bilgileri, ekip sayıları ve bana atanan görevler.
// Görevlerde arama ve duruma göre filtre var (Onur, 7. hafta);
// göreve dokununca Görev Detayı açılır.
// Geniş ekranda bilgiler solda, görevler sağda.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.api});

  // Testte sahte servis verilebilsin diye dışarıdan alınabilir
  final ApiService? api;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ApiService _api;

  UserProfile? _profile;
  bool _isLoading = true;
  String? _errorMessage;

  // Arama + durum filtresi; başta filtre yok (tüm görevler)
  TaskFilter _filter = const TaskFilter();

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiService();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await _api.getProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _errorMessage = null;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    }
  }

  void _retry() {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    _load();
  }

  // Görev Detayı'nı açar; dönünce liste yenilenir
  // (görev orada düzenlenmiş, silinmiş veya yorum eklenmiş olabilir)
  Future<void> _openTask(AssignedTask task) async {
    final message = await context.push<String>(
      AppRoutes.taskDetail(task.projectId, task.id),
    );
    if (!mounted) return;
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profilim')),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    // 1) Yükleniyor
    if (_isLoading && _profile == null) {
      return const LoadingView(message: 'Profil yükleniyor...');
    }

    final profile = _profile;

    // 2) Hata: profil hiç yüklenemedi
    if (profile == null) {
      return ErrorView(
        message: _errorMessage ?? 'Profil yüklenemedi.',
        onRetry: _retry,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= Breakpoints.twoPane;

        // Telefon: tek liste (bilgi kartı + görevler)
        if (!isWide) {
          return RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _buildHeaderCard(profile),
                const SizedBox(height: 20),
                ..._buildTaskSection(profile),
              ],
            ),
          );
        }

        // Tablet: solda sabit genişlikte bilgi kartı, sağda görevler
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 340,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [_buildHeaderCard(profile)],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: _buildTaskSection(profile),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Avatar, ad, kullanıcı adı, e-posta, roller ve sayılar
  Widget _buildHeaderCard(UserProfile profile) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final openTaskCount =
        profile.assignedTasks.length - profile.countOf(TaskStatus.done);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Yenilemede hata olursa eski bilgiler kalır, üstte uyarı çıkar
            if (_errorMessage != null) ...[
              ErrorBanner(message: _errorMessage!, onRetry: () => _load()),
              const SizedBox(height: 12),
            ],
            UserAvatar(fullName: profile.fullName, radius: 36, highlight: true),
            const SizedBox(height: 12),
            Text(
              profile.fullName,
              style: textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            Text(
              '@${profile.userName}',
              style: textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.mail_outline, size: 16, color: colors.onSurfaceVariant),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    profile.email,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Sistem rolleri Türkçe gösterilir
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final role in profile.roles)
                  // Rol adı API ile aynı sabitten (elle 'Admin' yazılmaz)
                  role == AppRoles.admin
                      ? StatusChip(
                          label: 'Yönetici',
                          backgroundColor: colors.tertiaryContainer,
                          foregroundColor: colors.onTertiaryContainer,
                        )
                      : StatusChip(
                          label: 'Kullanıcı',
                          backgroundColor: colors.secondaryContainer,
                          foregroundColor: colors.onSecondaryContainer,
                        ),
              ],
            ),
            const Divider(height: 32),
            Row(
              children: [
                _Stat(value: profile.teamCount, label: 'Ekip'),
                _Stat(value: profile.leaderTeamCount, label: 'Lider olduğum'),
                _Stat(value: openTaskCount, label: 'Açık görev'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Arama: görev adında, proje adında veya ekip adında geçiyorsa
  bool _matches(AssignedTask task) =>
      _filter.matchesStatus(task.status) &&
      _filter.matchesText([task.title, task.projectName, task.teamName]);

  // Başlık + arama/filtre + görev satırları
  List<Widget> _buildTaskSection(UserProfile profile) {
    final allTasks = profile.assignedTasks;
    final tasks = allTasks.where(_matches).toList();

    return [
      Text(
        'Bana atanan görevler',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      // Hiç görev yoksa arama/filtre gösterilmez
      if (allTasks.isNotEmpty)
        TaskFilterBar(
          filter: _filter,
          onChanged: (filter) => setState(() => _filter = filter),
          // Burada hepsi zaten bana atanmış
          showOnlyMine: false,
          hintText: 'Görev, proje veya ekip ara',
          // Çiplerde parantez içinde o durumdaki görev sayısı
          statusCounts: {
            for (final status in TaskStatus.values)
              status: profile.countOf(status),
          },
          totalCount: allTasks.length,
          resultCount: tasks.length,
          // Sayfa zaten kaydırıldığı için çipler alt satıra geçebilir
          scrollableChips: false,
        ),
      const SizedBox(height: 12),
      if (tasks.isEmpty)
        _buildEmpty(hasAnyTask: allTasks.isNotEmpty)
      else
        for (final task in tasks)
          _AssignedTaskTile(
            key: ValueKey(task.id),
            task: task,
            onTap: () => _openTask(task),
          ),
    ];
  }

  // Hiç görevi yoksa farklı, filtre sonucu boşsa farklı mesaj
  // ("Filtreleri temizle" butonu filtre çubuğunda)
  Widget _buildEmpty({required bool hasAnyTask}) {
    if (hasAnyTask) {
      return const EmptyView(
        icon: Icons.search_off,
        iconSize: 48,
        message: 'Filtreye uyan görevin yok.',
      );
    }

    return const EmptyView(
      icon: Icons.assignment_turned_in_outlined,
      iconSize: 48,
      message:
          'Sana atanmış görev yok.\nEkip liderin görev atadığında burada görünür.',
    );
  }
}

// Bilgi kartının altındaki sayı + etiket (ör. "3 / Ekip")
class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Expanded(
      child: Column(
        children: [
          Text('$value', style: textTheme.headlineSmall),
          Text(
            label,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// Bana atanan görevlerden biri: durum simgesi, başlık, proje · ekip, son tarih
class _AssignedTaskTile extends StatelessWidget {
  const _AssignedTaskTile({super.key, required this.task, required this.onTap});

  final AssignedTask task;
  final VoidCallback onTap;

  static final _dateFormat = DateFormat('dd.MM.yyyy');

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDone = task.status == TaskStatus.done;
    final isOverdue = isTaskOverdue(task.dueDate, task.status);
    final mutedStyle =
        textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: task.status.backgroundColor(colors),
          foregroundColor: task.status.foregroundColor(colors),
          child: Icon(task.status.icon, size: 20),
        ),
        title: Text(
          task.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          // Tamamlanan görevin üstü çizili
          style: TextStyle(
            decoration: isDone ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${task.projectName} · ${task.teamName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: mutedStyle,
            ),
            if (task.dueDate != null)
              Text(
                isOverdue
                    ? 'Son tarih: ${_dateFormat.format(task.dueDate!)} (gecikti)'
                    : 'Son tarih: ${_dateFormat.format(task.dueDate!)}',
                // Gecikmiş görevin tarihi kırmızı
                style: isOverdue
                    ? mutedStyle?.copyWith(
                        color: colors.error,
                        fontWeight: FontWeight.w600,
                      )
                    : mutedStyle,
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (task.commentCount > 0) ...[
              Icon(Icons.chat_bubble_outline,
                  size: 16, color: colors.onSurfaceVariant),
              const SizedBox(width: 4),
              Text('${task.commentCount}', style: mutedStyle),
            ],
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
