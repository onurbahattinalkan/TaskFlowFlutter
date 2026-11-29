import 'package:flutter/material.dart';

import '../models/task_item.dart';

// Her görev durumunun ekrandaki simgesi ve renkleri.
// Kanban sütun başlıkları, kartlar ve menüler aynı görünümü buradan alır.
extension TaskStatusStyle on TaskStatus {
  IconData get icon {
    switch (this) {
      case TaskStatus.todo:
        return Icons.radio_button_unchecked;
      case TaskStatus.inProgress:
        return Icons.timelapse;
      case TaskStatus.done:
        return Icons.check_circle_outline;
    }
  }

  // Sütun başlığının zemin rengi (temadan gelir, koyu temada da uyumlu)
  Color backgroundColor(ColorScheme colors) {
    switch (this) {
      case TaskStatus.todo:
        return colors.surfaceContainerHighest;
      case TaskStatus.inProgress:
        return colors.tertiaryContainer;
      case TaskStatus.done:
        return colors.primaryContainer;
    }
  }

  // Zemin renginin üstündeki yazı/simge rengi
  Color foregroundColor(ColorScheme colors) {
    switch (this) {
      case TaskStatus.todo:
        return colors.onSurfaceVariant;
      case TaskStatus.inProgress:
        return colors.onTertiaryContainer;
      case TaskStatus.done:
        return colors.onPrimaryContainer;
    }
  }
}