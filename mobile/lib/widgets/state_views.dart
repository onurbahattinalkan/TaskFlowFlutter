import 'package:flutter/material.dart';

import 'error_banner.dart';

// Liste ekranlarının ortak durum görünümleri (Onur, 7. hafta):
// yükleniyor / hata / boş liste.
// Önceden her ekran bunları kendisi çiziyordu; artık hepsi aynı görünür
// ve metin değiştirmek tek yerden yapılır.

// 1) Yükleniyor: ortada dönen simge, istenirse altında kısa bir metin
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  // ör. "Görevler yükleniyor..."; null ise sadece simge
  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (text != null) ...[
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// 2) Hata: veri hiç yüklenemediyse tüm ekran yerine gösterilir.
// Hata kutusu + "Tekrar dene" butonu. Küçük ekranda taşmasın diye kaydırılabilir.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ErrorBanner(message: message),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// 3) Boş liste: simge + başlık + açıklama + istenirse bir buton
// (ör. "Filtreleri temizle"). Kendisi kaydırmaz; ekran onu bir ListView
// içine koyar ki boş listede de aşağı çekip yenileme çalışsın.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    this.title,
    this.message,
    this.action,
    this.iconSize = 56,
    this.padding = const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
  });

  final IconData icon;
  final String? title;
  final String? message;

  // Altta gösterilecek buton (null ise yok)
  final Widget? action;

  final double iconSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final titleText = title;
    final messageText = message;

    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize, color: colors.outline),
          if (titleText != null) ...[
            const SizedBox(height: 12),
            Text(
              titleText,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
          ],
          if (messageText != null) ...[
            const SizedBox(height: 8),
            Text(
              messageText,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}
