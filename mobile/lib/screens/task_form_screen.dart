import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../config/breakpoints.dart';
import '../models/task_item.dart';
import '../models/team.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../utils/task_validators.dart';
import '../widgets/error_banner.dart';
import '../widgets/state_views.dart';
import '../widgets/task_status_style.dart';

// Görev ekleme ve düzenleme formu: tek ekran, iki mod.
// taskId null → projeye yeni görev, dolu → mevcut görevi düzenleme.
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({
    super.key,
    required this.projectId,
    this.taskId,
    this.initialTask,
    this.isAdmin = false,
    this.api,
  });

  // Görevin projesi (atanabilecek kişiler bu projenin ekibinden gelir)
  final int projectId;

  // Düzenlenecek görevin Id'si (yeni görevde null)
  final int? taskId;

  // Panodan gelen görev; gelmezse Id ile API'den çekilir
  final TaskItem? initialTask;

  // Sistem Admin'i her ekipte lider sayılır (silme butonu için)
  final bool isAdmin;

  // Testte sahte servis verilebilsin diye dışarıdan alınabilir
  final ApiService? api;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  // Ekranda gösterilen tarih biçimi (API'ye "yyyy-MM-dd" gider)
  static final _dateFormat = DateFormat('dd.MM.yyyy');

  final _formKey = GlobalKey<FormState>();

  // Son tarih alanını tek başına doğrulayabilmek için (tarih seçilince)
  final _dueFieldKey = GlobalKey<FormFieldState<String>>();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _dueController = TextEditingController();

  late final ApiService _api;

  DateTime? _dueDate;
  String? _assignedUserId; // null = atanmamış
  TaskStatus _status = TaskStatus.todo;

  // Atanabilecek kişiler: projenin ekibinin üyeleri
  List<TeamMember> _members = [];

  // Düzenlemede görevin şu anki atananının adı
  // (kişi sonradan ekipten çıkarıldıysa listede yok, adını buradan gösteririz)
  String? _initialAssigneeName;

  // Giriş yapan kullanıcı bu ekibin lideri mi? (silme sadece lidere açık)
  bool _isLeader = false;

  bool _isLoadingData = true; // görev / ekip üyeleri yükleniyor
  String? _loadError; // yükleme hatası (tekrar dene butonu çıkar)
  bool _isSaving = false;
  String? _errorMessage; // kaydetme sırasında API'den gelen hata

  // İlk denemeden sonra her değişiklikte tekrar doğrula
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  bool get _isEdit => widget.taskId != null;

  // Silme butonu: sadece düzenlemede ve lider/Admin için.
  // (API de lider olmayana 403 döner; buton gizlemek kullanıcıyı yormamak için)
  bool get _canDelete => _isEdit && (_isLeader || widget.isAdmin);

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiService();
    _loadData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _dueController.dispose();
    super.dispose();
  }

  // Düzenlemede görevi, her iki modda da ekip üyelerini yükler.
  // Zincir: proje → ekip → üyeler (görevde ekip bilgisi yok, projede var)
  Future<void> _loadData() async {
    try {
      // Panodan görev geldiyse onu kullan, gelmediyse API'den çek
      final task = _isEdit
          ? (widget.initialTask ?? await _api.getTask(widget.taskId!))
          : null;

      final project = await _api.getProject(widget.projectId);
      final team = await _api.getTeam(project.teamId);

      _members = team.members;
      _isLeader = team.isLeader;
      if (task != null) _fillForm(task);
      _loadError = null;
    } on ApiException catch (e) {
      _loadError = e.message;
    }

    if (!mounted) return;
    setState(() => _isLoadingData = false);
  }

  void _retryLoad() {
    setState(() {
      _isLoadingData = true;
      _loadError = null;
    });
    _loadData();
  }

  // Düzenlemede mevcut değerleri forma yazar
  void _fillForm(TaskItem task) {
    _titleController.text = task.title;
    _descriptionController.text = task.description ?? '';
    _dueDate = task.dueDate;
    _dueController.text = _formatDate(task.dueDate);
    _assignedUserId = task.assignedUserId;
    _initialAssigneeName = task.assignedUserName;
    _status = task.status;
  }

  String _formatDate(DateTime? date) =>
      date == null ? '' : _dateFormat.format(date);

  // Bu kişi şu an ekibin üyesi mi?
  bool _isMember(String userId) => _members.any((m) => m.userId == userId);

  // Takvimi açar, seçilen tarihi alana yazar
  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Son tarih',
      cancelText: 'Vazgeç',
      confirmText: 'Seç',
    );

    // Vazgeçildiyse veya ekran kapandıysa bir şey yapma
    if (picked == null || !mounted) return;
    _setDueDate(picked);
  }

  // Tarihi değiştirir (null = temizle) ve alanı hemen doğrular
  void _setDueDate(DateTime? date) {
    setState(() {
      _dueDate = date;
      _dueController.text = _formatDate(date);
    });
    _dueFieldKey.currentState?.validate();
  }

  Future<void> _submit() async {
    // Klavyeyi kapat
    FocusScope.of(context).unfocus();

    // Hata varsa istek hiç gönderilmez
    if (!_formKey.currentState!.validate()) {
      setState(() => _autovalidateMode = AutovalidateMode.onUserInteraction);
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final title = _titleController.text.trim();
    final descriptionText = _descriptionController.text.trim();
    // Boş açıklama null gider
    final description = descriptionText.isEmpty ? null : descriptionText;

    try {
      if (_isEdit) {
        await _api.updateTask(
          widget.taskId!,
          title: title,
          description: description,
          dueDate: _dueDate,
          assignedUserId: _assignedUserId,
          status: _status,
        );
      } else {
        await _api.createTask(
          widget.projectId,
          title: title,
          description: description,
          dueDate: _dueDate,
          assignedUserId: _assignedUserId,
          status: _status,
        );
      }

      if (!mounted) return;
      // Panoya mesaj döner; pano kendini yeniler ve SnackBar gösterir
      context.pop(_isEdit ? 'Görev güncellendi.' : 'Görev eklendi.');
    } on ApiException catch (e) {
      // API doğrulama hatası (400), yetki (403) veya bağlantı hatası
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isSaving = false;
      });
    }
  }

  // Silmeden önce onay sorar; yorumlar da silineceği için uyarır
  Future<void> _confirmDelete() async {
    final colors = Theme.of(context).colorScheme;
    final title = widget.initialTask?.title ?? _titleController.text.trim();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Görevi sil'),
        content: Text(
          '"$title" görevi ve yorumları kalıcı olarak silinecek. Emin misin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    // Vazgeçildiyse veya pencere dışına dokunulduysa (null) bir şey yapma
    if (confirmed != true || !mounted) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await _api.deleteTask(widget.taskId!);
      if (!mounted) return;
      // Panoya mesaj döner; pano kendini yeniler
      context.pop('Görev silindi.');
    } on ApiException catch (e) {
      // Ör. lider değilse 403: "Görevi silmek için ekip lideri olmalısınız."
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Görevi Düzenle' : 'Yeni Görev'),
        actions: [
          // Veriler yüklenince (lider olup olmadığı belli olunca) görünür
          if (_canDelete && !_isLoadingData && _loadError == null)
            IconButton(
              tooltip: 'Görevi sil',
              icon: const Icon(Icons.delete_outline),
              onPressed: _isSaving ? null : _confirmDelete,
            ),
        ],
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    // 8. hafta: diğer ekranlarla aynı yükleniyor / hata görünümleri
    if (_isLoadingData) {
      return const LoadingView();
    }

    if (_loadError != null) {
      return ErrorView(message: _loadError!, onRetry: _retryLoad);
    }

    // Tablette ve yatay telefonda form biraz daha geniş,
    // son tarih ve durum yan yana (Onur, 8. hafta)
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= Breakpoints.medium;

        return Center(
          // Klavye açılınca taşmasın diye kaydırılabilir
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWide ? 640 : 480),
              child: Form(
                key: _formKey,
                autovalidateMode: _autovalidateMode,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Sunucu hatası varsa formun üstünde
                    if (_errorMessage != null) ...[
                      ErrorBanner(message: _errorMessage!),
                      const SizedBox(height: 16),
                    ],

                    TextFormField(
                      controller: _titleController,
                      enabled: !_isSaving,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Görev başlığı',
                        prefixIcon: Icon(Icons.task_alt),
                      ),
                      validator: TaskValidators.title,
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _descriptionController,
                      enabled: !_isSaving,
                      minLines: 3,
                      maxLines: 6,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Açıklama (isteğe bağlı)',
                        alignLabelWithHint: true,
                      ),
                      validator: TaskValidators.description,
                    ),
                    const SizedBox(height: 16),

                    _buildAssigneeField(),
                    const SizedBox(height: 16),

                    if (isWide)
                      Row(
                        // Tarih alanında hata çıkınca alanlar üstten hizalı kalsın
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _buildDueDateField()),
                          const SizedBox(width: 16),
                          Expanded(child: _buildStatusField()),
                        ],
                      )
                    else ...[
                      _buildDueDateField(),
                      const SizedBox(height: 16),
                      _buildStatusField(),
                    ],
                    const SizedBox(height: 24),

                    // İstek sürerken pasif
                    FilledButton(
                      onPressed: _isSaving ? null : _submit,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Kaydet'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Atanan kişi: "Atanmamış" + ekip üyeleri
  Widget _buildAssigneeField() {
    final current = _assignedUserId;

    // Görevin şu anki atananı artık ekipte değilse listede yok.
    // Dropdown'ın değeri listede olmak zorunda, bu yüzden onu ayrıca ekliyoruz;
    // doğrulama da başka birini seçmeden kaydetmeye izin vermiyor.
    final formerMember = current != null && !_isMember(current);

    return DropdownButtonFormField<String?>(
      initialValue: current,
      isExpanded: true, // uzun isimler taşmasın
      decoration: const InputDecoration(
        labelText: 'Atanan kişi',
        prefixIcon: Icon(Icons.person_outline),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Atanmamış'),
        ),
        for (final member in _members)
          DropdownMenuItem<String?>(
            value: member.userId,
            child: Text(
              // Ad soyad boşsa kullanıcı adı
              member.fullName.isNotEmpty ? member.fullName : member.userName,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        if (formerMember)
          DropdownMenuItem<String?>(
            value: current,
            child: Text(
              '${_initialAssigneeName ?? 'Bilinmeyen kişi'} (ekipte değil)',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: _isSaving
          ? null
          : (value) => setState(() => _assignedUserId = value),
      validator: (value) {
        if (value != null && !_isMember(value)) {
          return 'Bu kişi artık ekipte değil, başka birini seçin.';
        }
        return null;
      },
    );
  }

  // Son tarih: klavye açılmaz, dokununca takvim açılır
  Widget _buildDueDateField() {
    return TextFormField(
      key: _dueFieldKey,
      controller: _dueController,
      readOnly: true,
      enabled: !_isSaving,
      onTap: _pickDueDate,
      decoration: InputDecoration(
        labelText: 'Son tarih',
        hintText: 'Seçilmedi',
        prefixIcon: const Icon(Icons.event_outlined),
        // Tarih seçiliyse temizleme butonu (son tarih isteğe bağlı)
        suffixIcon: _dueDate == null
            ? null
            : IconButton(
                tooltip: 'Tarihi temizle',
                icon: const Icon(Icons.clear),
                onPressed: () => _setDueDate(null),
              ),
      ),
      // Geçmiş tarih kuralı sadece yeni görevde
      validator: (_) => TaskValidators.dueDate(_dueDate, isNew: !_isEdit),
    );
  }

  // Durum: yeni görevde varsayılan "Yapılacak"
  Widget _buildStatusField() {
    return DropdownButtonFormField<TaskStatus>(
      initialValue: _status,
      // Yarım genişlikte (tablet) de taşmasın
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Durum',
        prefixIcon: Icon(Icons.view_kanban_outlined),
      ),
      items: [
        for (final status in TaskStatus.values)
          DropdownMenuItem(
            value: status,
            child: Row(
              children: [
                Icon(status.icon, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(status.label, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
      ],
      onChanged: _isSaving
          ? null
          : (value) {
              if (value != null) setState(() => _status = value);
            },
    );
  }
}