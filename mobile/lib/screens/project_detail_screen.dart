import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../config/app_router.dart';
import '../models/project.dart';
import '../models/task_item.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../widgets/error_banner.dart';
import '../widgets/kanban_column.dart';
import '../widgets/task_status_style.dart';

// Proje Detayı: üstte proje bilgileri ve ilerleme,
// altta Kanban panosu (Yapılacak / Devam Ediyor / Tamamlandı).
// Geniş ekranda 3 sütun yan yana (sürükle-bırak),
// telefonda her sütun bir sekme (kart menüsünden taşıma).
class ProjectDetailScreen extends StatefulWidget {
  const ProjectDetailScreen({super.key, required this.projectId, this.api});

  final int projectId;

  // Testte sahte servis verilebilsin diye dışarıdan alınabilir
  final ApiService? api;

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen> {
  // Bu genişlikten itibaren sütunlar yan yana sığar (tablet, yatay telefon)
  static const _wideLayoutWidth = 720.0;

  static final _dateFormat = DateFormat('dd.MM.yyyy');

  late final ApiService _api;

  Project? _project;
  List<TaskItem> _tasks = [];
  bool _isLoading = true;
  String? _errorMessage;

  // Durumu API'ye gönderilmekte olan görevler (aynı karta iki kez basılmasın)
  final Set<int> _busyTaskIds = {};

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiService();
    _load();
  }

  // Proje ve görevleri aynı anda (paralel) çeker
  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _api.getProject(widget.projectId),
        _api.getProjectTasks(widget.projectId),
      ]);
      if (!mounted) return;
      setState(() {
        _project = results[0] as Project;
        _tasks = results[1] as List<TaskItem>;
        _errorMessage = null;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      // 404 "Proje bulunamadı." gibi mesajlar da buradan gösterilir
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

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // Listede aynı id'li görevin yerine yenisini koyar
  void _replaceTask(TaskItem task) {
    final index = _tasks.indexWhere((t) => t.id == task.id);
    if (index != -1) _tasks[index] = task;
  }

  // Görevi başka sütuna taşır.
  // İyimser güncelleme: kart hemen yeni sütuna geçer, API isteği arkada gider;
  // istek başarısız olursa kart eski sütununa geri döner.
  Future<void> _changeStatus(TaskItem task, TaskStatus newStatus) async {
    if (task.status == newStatus || _busyTaskIds.contains(task.id)) return;

    setState(() {
      _replaceTask(task.withStatus(newStatus));
      _busyTaskIds.add(task.id);
    });

    try {
      final updated = await _api.updateTaskStatus(task.id, newStatus);
      if (!mounted) return;
      // Sunucunun döndürdüğü güncel görevle değiştir
      setState(() {
        _replaceTask(updated);
        _busyTaskIds.remove(task.id);
      });
      _showMessage('"${task.title}" → ${newStatus.label}');
    } on ApiException catch (e) {
      if (!mounted) return;
      // Geri al: eski hâliyle (eski durumuyla) yerine koy
      setState(() {
        _replaceTask(task);
        _busyTaskIds.remove(task.id);
      });
      _showMessage('Durum değiştirilemedi: ${e.message}');
    }
  }

  // Görev formunu açar (task null → yeni görev, dolu → düzenleme).
  // Form kaydedince mesaj döndürür; o zaman pano yenilenir.
  Future<void> _openTaskForm({TaskItem? task}) async {
    final location = task == null
        ? AppRoutes.taskNew(widget.projectId)
        : AppRoutes.taskEdit(widget.projectId, task.id);

    // extra: görev nesnesi forma taşınır, tekrar API'ye gidilmez
    final message = await context.push<String>(location, extra: task);

    if (message == null || !mounted) return;
    _showMessage(message);
    _load();
  }


  // Karta dokununca Görev Detayı + Yorumlar açılır (Onur, 6. hafta).
  // Dönünce pano yenilenir: görev orada düzenlenmiş/silinmiş
  // veya yorum sayısı değişmiş olabilir. Silindiyse mesaj gelir.
  Future<void> _openTaskDetail(TaskItem task) async {
    final message = await context.push<String>(
      AppRoutes.taskDetail(widget.projectId, task.id),
      extra: task,
    );
    if (!mounted) return;
    if (message != null) _showMessage(message);
    _load();
  }

  List<TaskItem> _tasksOf(TaskStatus status) =>
      _tasks.where((t) => t.status == status).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_project?.name ?? 'Proje Detayı')),
      // Proje yüklenmeden (veya yüklenemediyse) görev eklenemez
      floatingActionButton: _project == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openTaskForm(),
              icon: const Icon(Icons.add),
              label: const Text('Yeni Görev'),
            ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final project = _project;

    // Proje yüklenemediyse: hata + tekrar dene
    if (project == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ErrorBanner(message: _errorMessage ?? 'Proje yüklenemedi.'),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tekrar dene'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Ekran genişliğine göre düzen seç
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= _wideLayoutWidth;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: _buildHeader(project),
            ),
            // Yenilemede hata olursa eski pano kalır, üstte uyarı çıkar
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: ErrorBanner(message: _errorMessage!),
              ),
            Expanded(
              child: isWide ? _buildWideBoard() : _buildTabbedBoard(),
            ),
          ],
        );
      },
    );
  }

  // Proje bilgileri + ilerleme çubuğu
  Widget _buildHeader(Project project) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final total = _tasks.length;
    final done = _tasksOf(TaskStatus.done).length;
    final dates = _dateRange(project);
    final description = project.description;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _HeaderInfo(icon: Icons.groups_outlined, text: project.teamName),
                if (dates != null)
                  _HeaderInfo(icon: Icons.date_range_outlined, text: dates),
              ],
            ),
            if (description != null && description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              total == 0
                  ? 'Bu projede henüz görev yok'
                  : '$done / $total görev tamamlandı',
              style: textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                // Görev yoksa 0 (sıfıra bölme olmasın)
                value: total == 0 ? 0 : done / total,
                minHeight: 8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Geniş ekran: 3 sütun yan yana, kartlar sürüklenebilir
  Widget _buildWideBoard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final status in TaskStatus.values) ...[
            if (status != TaskStatus.values.first) const SizedBox(width: 12),
            Expanded(
              child: KanbanColumn(
                status: status,
                tasks: _tasksOf(status),
                busyTaskIds: _busyTaskIds,
                onStatusChange: _changeStatus,
                onRefresh: _load,
                onTaskTap: _openTaskDetail,
                enableDrag: true,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Telefon: her durum bir sekme; sekme adında görev sayısı
  Widget _buildTabbedBoard() {
    return DefaultTabController(
      length: TaskStatus.values.length,
      child: Column(
        children: [
          TabBar(
            tabs: [
              for (final status in TaskStatus.values)
                Tab(
                  icon: Icon(status.icon, size: 20),
                  text: '${status.label} (${_tasksOf(status).length})',
                ),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final status in TaskStatus.values)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: KanbanColumn(
                      status: status,
                      tasks: _tasksOf(status),
                      busyTaskIds: _busyTaskIds,
                      onStatusChange: _changeStatus,
                      onRefresh: _load,
                      onTaskTap: _openTaskDetail,
                      showHeader: false,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Tarih bilgisini kısa metne çevirir; hiç tarih yoksa null
  String? _dateRange(Project project) {
    final start = project.startDate;
    final end = project.endDate;

    if (start != null && end != null) {
      return '${_dateFormat.format(start)} – ${_dateFormat.format(end)}';
    }
    if (start != null) return 'Başlangıç: ${_dateFormat.format(start)}';
    if (end != null) return 'Bitiş: ${_dateFormat.format(end)}';
    return null;
  }
}

// Başlık kartındaki simge + metin satırı
class _HeaderInfo extends StatelessWidget {
  const _HeaderInfo({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(color: color),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}