import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../config/app_router.dart';
import '../models/comment.dart';
import '../models/project.dart';
import '../models/task_item.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../utils/comment_validators.dart';
import '../utils/task_dates.dart';
import '../widgets/comment_tile.dart';
import '../widgets/error_banner.dart';
import '../widgets/status_chip.dart';
import '../widgets/task_status_style.dart';

// Görev Detayı + Yorumlar.
// Üstte görevin bilgileri, altta yorumlar ve yorum yazma alanı.
// Geniş ekranda (tablet) bilgiler solda, yorumlar sağda yan yana.
// Kanban kartına veya Profil'deki göreve dokununca açılır.
class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({
    super.key,
    required this.projectId,
    required this.taskId,
    required this.currentUserId,
    this.isAdmin = false,
    this.initialTask,
    this.api,
  });

  final int projectId;
  final int taskId;

  // Giriş yapan kullanıcı: kendi yorumlarını ayırt etmek ve silebilmek için
  final String currentUserId;

  // Admin her yorumu silebilir (API'deki kuralla aynı)
  final bool isAdmin;

  // Panodan gelen görev: API cevabı gelene kadar bilgiler hemen görünsün
  final TaskItem? initialTask;

  // Testte sahte servis verilebilsin diye dışarıdan alınabilir
  final ApiService? api;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  // Bu genişlikten itibaren bilgiler ve yorumlar yan yana
  static const _wideLayoutWidth = 720.0;

  static final _dateFormat = DateFormat('dd.MM.yyyy');
  static final _dateTimeFormat = DateFormat('dd.MM.yyyy HH:mm');

  late final ApiService _api;

  final _formKey = GlobalKey<FormState>();
  final _commentController = TextEditingController();

  // Yeni yorum eklenince listenin en altına kaymak için
  final _scrollController = ScrollController();

  TaskItem? _task;
  Project? _project;
  List<Comment> _comments = [];

  bool _isLoading = true;
  String? _loadError;

  bool _isSending = false;
  String? _sendError; // yorum gönderilirken API'den gelen hata

  // Silinmekte olan yorumlar (aynı yoruma iki kez basılmasın)
  final Set<int> _deletingIds = {};

  // İlk gönderme denemesinden sonra her değişiklikte tekrar doğrula
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiService();
    _task = widget.initialTask;
    _load();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Görev, proje (ad ve ekip için) ve yorumlar aynı anda (paralel) çekilir.
  // Görev panodan gelmiş olsa da güncel hali alınır (başkası değiştirmiş olabilir).
  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _api.getTask(widget.taskId),
        _api.getProject(widget.projectId),
        _api.getTaskComments(widget.taskId),
      ]);
      if (!mounted) return;
      setState(() {
        _task = results[0] as TaskItem;
        _project = results[1] as Project;
        _comments = results[2] as List<Comment>;
        _loadError = null;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      // 404 "Görev bulunamadı.", 403 "Bu görevin ekibinde değilsiniz." vb.
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _isLoading = false;
      });
    }
  }

  void _retry() {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    _load();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // Kendi yorumu veya Admin ise silebilir
  bool _canDelete(Comment comment) =>
      widget.isAdmin || comment.userId == widget.currentUserId;

  // ---------- Görev düzenleme ----------

  // Görev formunu açar (Zeynep'in formu). Form kaydedince veya silince mesaj döner.
  Future<void> _openEditForm() async {
    final task = _task;
    if (task == null) return;

    final message = await context.push<String>(
      AppRoutes.taskEdit(widget.projectId, task.id),
      extra: task,
    );
    if (message == null || !mounted) return;

    // Formdan dönünce görevi yeniden çek.
    // 404 gelirse görev formda silinmiştir: bu ekranda kalmanın anlamı yok,
    // mesajı da alıp bir önceki ekrana (pano / profil) dön.
    try {
      final updated = await _api.getTask(task.id);
      if (!mounted) return;
      setState(() => _task = updated);
      _showMessage(message);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 404) {
        context.pop(message);
      } else {
        _showMessage(e.message);
      }
    }
  }

  // ---------- Yorumlar ----------

  Future<void> _sendComment() async {
    // Gönder'e basıldıktan sonra alan değiştikçe doğrulansın
    setState(() => _autovalidateMode = AutovalidateMode.onUserInteraction);
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSending = true;
      _sendError = null;
    });

    try {
      final comment =
          await _api.addComment(widget.taskId, _commentController.text.trim());
      if (!mounted) return;

      // Listeyi baştan çekmeye gerek yok: API eklenen yorumu döndürüyor
      setState(() {
        _comments = [..._comments, comment];
        _isSending = false;
        // Boşalan alan "boş olamaz" hatası göstermesin
        _autovalidateMode = AutovalidateMode.disabled;
      });
      _commentController.clear();
      _scrollToBottom();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        // Alan hatası varsa ("Text") onu, yoksa genel mesajı göster
        _sendError = e.fieldErrors['Text']?.join('\n') ?? e.message;
      });
    }
  }

  // Yeni yorum ekrana çizildikten sonra listenin sonuna kay
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _deleteComment(Comment comment) async {
    // Silme geri alınamaz: önce onay
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Yorumu sil'),
        content: const Text('Bu yorum kalıcı olarak silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingIds.add(comment.id));

    try {
      await _api.deleteComment(comment.id);
      if (!mounted) return;
      setState(() {
        _comments = _comments.where((c) => c.id != comment.id).toList();
        _deletingIds.remove(comment.id);
      });
      _showMessage('Yorum silindi.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _deletingIds.remove(comment.id));
      _showMessage('Yorum silinemedi: ${e.message}');
    }
  }

  // ---------- Ekran ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Görev Detayı'),
        actions: [
          if (_task != null)
            IconButton(
              tooltip: 'Görevi düzenle',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _openEditForm,
            ),
        ],
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    final task = _task;

    // Panodan görev gelmediyse (ör. Profil'den açıldı) ilk yüklemeyi bekle
    if (task == null && _isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Görev hiç yüklenemediyse: hata + tekrar dene
    if (task == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ErrorBanner(message: _loadError ?? 'Görev yüklenemedi.'),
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

    return LayoutBuilder(
      builder: (context, constraints) {
        return constraints.maxWidth >= _wideLayoutWidth
            ? _buildWide(task)
            : _buildNarrow(task);
      },
    );
  }

  // Telefon: bilgiler ve yorumlar tek kaydırılabilir listede,
  // yorum yazma alanı altta sabit
  Widget _buildNarrow(TaskItem task) {
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (_loadError != null) ...[
                  ErrorBanner(message: _loadError!),
                  const SizedBox(height: 12),
                ],
                _buildTaskCard(task),
                const SizedBox(height: 20),
                _buildCommentsHeader(),
                const SizedBox(height: 4),
                ..._buildCommentList(),
              ],
            ),
          ),
        ),
        _buildComposer(),
      ],
    );
  }

  // Tablet: solda görev bilgileri, sağda yorumlar + yazma alanı
  Widget _buildWide(TaskItem task) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 2,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_loadError != null) ...[
                ErrorBanner(message: _loadError!),
                const SizedBox(height: 12),
              ],
              _buildTaskCard(task),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          flex: 3,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: _buildCommentsHeader(),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: _buildCommentList(),
                  ),
                ),
              ),
              _buildComposer(),
            ],
          ),
        ),
      ],
    );
  }

  // Görevin bilgileri: başlık, durum, açıklama ve ayrıntı satırları
  Widget _buildTaskCard(TaskItem task) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final project = _project;
    final description = task.description;
    final dueDate = task.dueDate;
    final createdAt = task.createdAt;
    final isOverdue = isTaskOverdue(dueDate, task.status);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(task.title, style: textTheme.titleLarge),
            const SizedBox(height: 8),
            // Durum rozeti: renkleri Kanban sütunlarıyla aynı
            Align(
              alignment: Alignment.centerLeft,
              child: StatusChip(
                label: task.status.label,
                backgroundColor: task.status.backgroundColor(colors),
                foregroundColor: task.status.foregroundColor(colors),
              ),
            ),
            const SizedBox(height: 12),
            if (description != null && description.isNotEmpty)
              Text(description, style: textTheme.bodyMedium)
            else
              Text(
                'Açıklama eklenmemiş.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            const Divider(height: 28),
            // Proje bilgisi API'den gelene kadar bu iki satır görünmez
            if (project != null) ...[
              _DetailRow(
                icon: Icons.folder_outlined,
                label: 'Proje',
                value: project.name,
              ),
              _DetailRow(
                icon: Icons.groups_outlined,
                label: 'Ekip',
                value: project.teamName,
              ),
            ],
            _DetailRow(
              icon: Icons.person_outline,
              label: 'Atanan',
              value: task.assignedUserName ?? 'Atanmamış',
            ),
            _DetailRow(
              icon: isOverdue ? Icons.warning_amber_rounded : Icons.event_outlined,
              label: 'Son tarih',
              value: dueDate == null
                  ? 'Yok'
                  : isOverdue
                      ? '${_dateFormat.format(dueDate)} (gecikti)'
                      : _dateFormat.format(dueDate),
              // Gecikmiş görevin tarihi kırmızı
              color: isOverdue ? colors.error : null,
            ),
            if (createdAt != null)
              _DetailRow(
                icon: Icons.schedule,
                label: 'Oluşturulma',
                value: _dateTimeFormat.format(createdAt.toLocal()),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentsHeader() {
    return Row(
      children: [
        const Icon(Icons.chat_bubble_outline, size: 20),
        const SizedBox(width: 8),
        Text(
          'Yorumlar (${_comments.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ],
    );
  }

  // Yorum satırları; yükleniyorsa dönen simge, hiç yoksa bilgi metni
  List<Widget> _buildCommentList() {
    if (_isLoading && _comments.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    if (_comments.isEmpty) {
      final colors = Theme.of(context).colorScheme;
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            children: [
              Icon(Icons.forum_outlined, size: 40, color: colors.outline),
              const SizedBox(height: 8),
              Text(
                'Henüz yorum yok.\nİlk yorumu sen yaz.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ];
    }

    return [
      for (final comment in _comments)
        CommentTile(
          key: ValueKey(comment.id),
          comment: comment,
          isMine: comment.userId == widget.currentUserId,
          canDelete: _canDelete(comment),
          isDeleting: _deletingIds.contains(comment.id),
          onDelete: () => _deleteComment(comment),
        ),
    ];
  }

  // Alttaki yorum yazma alanı (doğrulamalı form)
  Widget _buildComposer() {
    final colors = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Form(
        key: _formKey,
        autovalidateMode: _autovalidateMode,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_sendError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8, right: 4),
                child: ErrorBanner(message: _sendError!),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _commentController,
                    enabled: !_isSending,
                    minLines: 1,
                    maxLines: 4,
                    // Sınırı aşınca yazmayı durdurur ve "12/1000" sayacı gösterir
                    maxLength: CommentValidators.maxLength,
                    textCapitalization: TextCapitalization.sentences,
                    validator: CommentValidators.text,
                    decoration: const InputDecoration(
                      hintText: 'Yorum yaz...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Gönder',
                  onPressed: _isSending ? null : _sendComment,
                  icon: _isSending
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Bilgi kartındaki tek satır: simge + etiket + değer
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  final IconData icon;
  final String label;
  final String value;

  // Özel renk (ör. gecikmiş tarih için kırmızı); yoksa temanın rengi
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final mutedColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color ?? mutedColor),
          const SizedBox(width: 10),
          // Etiketler hizalı dursun diye sabit genişlik
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(color: mutedColor),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodyMedium?.copyWith(
                color: color,
                fontWeight: color != null ? FontWeight.w600 : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
