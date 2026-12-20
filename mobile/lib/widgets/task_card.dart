import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../models/task_item.dart';
import '../utils/task_dates.dart';
import 'task_status_style.dart';

// Kanban panosundaki tek görev kartı.
// Başlık, atanan kişi, son tarih ve yorum sayısını gösterir;
// sağ üstteki menüden görev başka bir sütuna taşınır.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onStatusChange,
    this.isBusy = false,
    this.onTap,
  });

  final TaskItem task;

  // Menüden yeni durum seçilince çağrılır; API isteğini ekran yapar
  final ValueChanged<TaskStatus> onStatusChange;

  // Bu kartın durumu şu an API'ye gönderiliyorsa menü yerine dönen simge
  final bool isBusy;

  // Karta dokununca (Görev Detayı ekranı açılır)
  final VoidCallback? onTap;

  static final _dateFormat = DateFormat('dd.MM.yyyy');

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDone = task.status == TaskStatus.done;
    // Son tarihi geçmiş ve bitmemiş mi? (8. hafta: Görev Detayı ve Profil ile
    // aynı ortak fonksiyon; önceden bu hesap burada ayrıca yazılmıştı)
    final isOverdue = isTaskOverdue(task.dueDate, task.status);
    final infoStyle =
        textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 0, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Başlık + durum menüsü
              Row(
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      // Tamamlanan görevin üstü çizili ve soluk
                      style: textTheme.titleSmall?.copyWith(
                        decoration: isDone ? TextDecoration.lineThrough : null,
                        color: isDone ? colors.onSurfaceVariant : null,
                      ),
                    ),
                  ),
                  isBusy
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : _buildStatusMenu(),
                ],
              ),

              // Alt bilgiler: sığmazsa alt satıra geçer (Wrap)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _InfoItem(
                      icon: Icons.person_outline,
                      text: task.assignedUserName ?? 'Atanmamış',
                      style: infoStyle,
                    ),
                    if (task.dueDate != null)
                      _InfoItem(
                        icon: isOverdue
                            ? Icons.warning_amber_rounded
                            : Icons.event_outlined,
                        text: _dateFormat.format(task.dueDate!),
                        // Gecikmiş görevin tarihi kırmızı
                        style: isOverdue
                            ? infoStyle?.copyWith(
                                color: colors.error,
                                fontWeight: FontWeight.w600,
                              )
                            : infoStyle,
                      ),
                    if (task.commentCount > 0)
                      _InfoItem(
                        icon: Icons.chat_bubble_outline,
                        text: '${task.commentCount}',
                        style: infoStyle,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Görevin bulunduğu durum dışındaki iki durumu listeler
  Widget _buildStatusMenu() {
    return PopupMenuButton<TaskStatus>(
      tooltip: 'Durumu değiştir',
      icon: const Icon(Icons.more_vert),
      onSelected: onStatusChange,
      itemBuilder: (context) => TaskStatus.values
          .where((status) => status != task.status)
          .map(
            (status) => PopupMenuItem(
              value: status,
              child: ListTile(
                leading: Icon(status.icon),
                title: Text('${status.label} sütununa taşı'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          )
          .toList(),
    );
  }
}

// Küçük simge + metin (ör. kişi simgesi + "Zeynep Akçay")
class _InfoItem extends StatelessWidget {
  const _InfoItem({required this.icon, required this.text, this.style});

  final IconData icon;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: style?.color),
        const SizedBox(width: 4),
        // Uzun isim sütuna sığmazsa "..." ile kısalsın
        Flexible(
          child: Text(text, style: style, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}