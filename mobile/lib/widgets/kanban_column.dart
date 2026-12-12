import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../models/task_item.dart';
import 'task_card.dart';
import 'task_status_style.dart';

// Kanban panosunda tek bir durum sütunu (ör. "Devam Ediyor").
// Geniş ekranda kartlar basılı tutulup başka sütuna sürüklenebilir;
// bu sütun da kendisine bırakılan kartı kabul eden hedeftir (DragTarget).
class KanbanColumn extends StatelessWidget {
  const KanbanColumn({
    super.key,
    required this.status,
    required this.tasks,
    required this.onStatusChange,
    required this.onRefresh,
    this.busyTaskIds = const {},
    this.showHeader = true,
    this.enableDrag = false,
    this.onTaskTap,
    this.emptyText,
  });

  // Bu sütunun temsil ettiği durum
  final TaskStatus status;

  // Sadece bu durumdaki görevler
  final List<TaskItem> tasks;

  // (görev, yeni durum): menüden seçilince veya kart bırakılınca
  final void Function(TaskItem task, TaskStatus newStatus) onStatusChange;

  // Aşağı çekip yenileme
  final Future<void> Function() onRefresh;

  // Karta dokununca (Görev Detayı açılır); null ise dokunma kapalı
  final void Function(TaskItem task)? onTaskTap;

  // Durumu API'ye gönderilmekte olan görevlerin id'leri
  final Set<int> busyTaskIds;

  // Telefonda başlık sekmede yazdığı için gizlenir
  final bool showHeader;

  // Sürükle-bırak sadece sütunlar yan yana görünürken açık
  final bool enableDrag;

  // Sütun boşken gösterilecek metin; null ise varsayılan metin
  // (ör. filtre açıkken "Filtreye uyan görev yok")
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return DragTarget<TaskItem>(
      // Kart zaten bu sütundaysa bırakmayı kabul etme
      onWillAcceptWithDetails: (details) => details.data.status != status,
      onAcceptWithDetails: (details) => onStatusChange(details.data, status),
      builder: (context, candidates, rejected) {
        // Üstünde kabul edilebilir bir kart sürükleniyorsa sütunu vurgula
        final isHovered = candidates.isNotEmpty;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: isHovered
                ? colors.primaryContainer.withValues(alpha: 0.4)
                : colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppTheme.radius),
            border: Border.all(
              color: isHovered ? colors.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              if (showHeader) _buildHeader(colors),
              Expanded(child: _buildList(context)),
            ],
          ),
        );
      },
    );
  }

  // Renkli başlık: simge + durum adı + görev sayısı
  Widget _buildHeader(ColorScheme colors) {
    final foreground = status.foregroundColor(colors);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: status.backgroundColor(colors),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppTheme.radius),
        ),
      ),
      child: Row(
        children: [
          Icon(status.icon, size: 18, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              status.label,
              style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            '${tasks.length}',
            style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      // LayoutBuilder: sürüklenen kartın genişliği sütunla aynı olsun diye
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ListView(
            // Sütun boş olsa da aşağı çekip yenilenebilsin
            physics: const AlwaysScrollableScrollPhysics(),
            // Alttaki boşluk: son kart "Yeni Görev" butonunun altında kalmasın
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
            children: tasks.isEmpty
                ? [_buildEmpty(context)]
                : tasks
                    .map((task) => _buildCard(task, constraints.maxWidth - 16))
                    .toList(),
          );
        },
      ),
    );
  }

  Widget _buildCard(TaskItem task, double cardWidth) {
    final card = TaskCard(
      task: task,
      isBusy: busyTaskIds.contains(task.id),
      onStatusChange: (newStatus) => onStatusChange(task, newStatus),
      onTap: onTaskTap == null ? null : () => onTaskTap!(task),
    );

    // Sürükleme kapalıysa veya kart güncelleniyorsa sadece kartı göster
    if (!enableDrag || busyTaskIds.contains(task.id)) return card;

    // Basılı tutunca sürüklenir (kısa dokunuş ve kaydırma bozulmaz)
    return LongPressDraggable<TaskItem>(
      data: task,
      // Parmağın altında giden kopya
      // (Material: sürüklenen kopya ekranın en üstünde çizildiği için
      //  yazı stillerini ve dokunma efektini buradan alır)
      feedback: Material(
        type: MaterialType.transparency,
        child: SizedBox(width: cardWidth, child: card),
      ),
      // Kart sürüklenirken eski yerinde soluk görünür
      childWhenDragging: Opacity(opacity: 0.3, child: card),
      child: card,
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(status.icon, size: 40, color: colors.outline),
          const SizedBox(height: 8),
          Text(
            emptyText ??
                (enableDrag
                    ? 'Görev yok\nKartı buraya sürükleyebilirsin'
                    : 'Bu sütunda görev yok'),
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}