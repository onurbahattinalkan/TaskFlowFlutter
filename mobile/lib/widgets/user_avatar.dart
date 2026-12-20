import 'package:flutter/material.dart';

// Adın baş harfleri: "Onur Bahattin Alkan" → "OA", "Zeynep" → "Z"
String initialsOf(String fullName) {
  final parts = fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return _upperTr(parts.first[0]);
  return _upperTr(parts.first[0]) + _upperTr(parts.last[0]);
}

// Hata düzeltmesi (8. hafta): Dart'ın toUpperCase'i Türkçeyi bilmez,
// "i" harfini "I" yapar ("irem" → "I"). Türkçede "i" → "İ" olmalı.
// ("ı" → "I" dönüşümü toUpperCase ile zaten doğru)
String _upperTr(String letter) => letter == 'i' ? 'İ' : letter.toUpperCase();

// Baş harfli yuvarlak avatar (yorumlarda ve profilde).
// Kendi yorumlarımız farklı renkte görünsün diye highlight seçeneği var.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.fullName,
    this.radius = 18,
    this.highlight = false,
  });

  final String fullName;
  final double radius;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return CircleAvatar(
      radius: radius,
      backgroundColor:
          highlight ? colors.primary : colors.secondaryContainer,
      foregroundColor:
          highlight ? colors.onPrimary : colors.onSecondaryContainer,
      child: Text(
        initialsOf(fullName),
        // Yazı avatarın boyutuyla orantılı büyüsün
        style: TextStyle(fontSize: radius * 0.8, fontWeight: FontWeight.w600),
      ),
    );
  }
}
