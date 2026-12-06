import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../models/comment.dart';
import 'user_avatar.dart';

// Görev Detayı ekranındaki tek yorum: avatar, yazan, zaman, metin.
// Kendi yorumumuz farklı renkte; silme butonu sadece yetki varsa görünür.
class CommentTile extends StatelessWidget {
  const CommentTile({
    super.key,
    required this.comment,
    this.isMine = false,
    this.canDelete = false,
    this.isDeleting = false,
    this.onDelete,
  });

  final Comment comment;

  // Yorumu giriş yapan kullanıcı mı yazdı? (renk ve "(sen)" etiketi için)
  final bool isMine;

  // Kendi yorumu veya Admin ise true (API de aynı kuralı uygular)
  final bool canDelete;

  // Silme isteği sürüyorsa buton yerine dönen simge
  final bool isDeleting;

  final VoidCallback? onDelete;

  static final _timeFormat = DateFormat('dd.MM.yyyy HH:mm');

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(fullName: comment.userFullName, highlight: isMine),
          const SizedBox(width: 10),
          // Yorum balonu
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isMine
                    ? colors.primaryContainer.withValues(alpha: 0.5)
                    : colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(AppTheme.radius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Yazan + zaman: dar ekranda zaman alt satıra geçer
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        isMine
                            ? '${comment.userFullName} (sen)'
                            : comment.userFullName,
                        style: textTheme.labelLarge,
                      ),
                      Text(
                        _timeFormat.format(comment.createdAt),
                        style: textTheme.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(comment.text),
                ],
              ),
            ),
          ),
          if (canDelete)
            isDeleting
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: 'Yorumu sil',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onDelete,
                  ),
        ],
      ),
    );
  }
}
