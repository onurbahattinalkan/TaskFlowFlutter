import 'package:flutter/material.dart';

import '../config/app_theme.dart';

// Formun üstünde sunucu hatasını gösteren kutu
class ErrorBanner extends StatelessWidget {
  final String message;

  // Verilirse sağda "Tekrar dene" butonu çıkar
  // (ör. liste yenilenirken hata olduysa, eski liste dururken)
  final VoidCallback? onRetry;

  const ErrorBanner({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: colors.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: colors.onErrorContainer),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: colors.onErrorContainer,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Tekrar dene'),
            ),
        ],
      ),
    );
  }
}