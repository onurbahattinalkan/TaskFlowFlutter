import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/utils/task_validators.dart';

void main() {
  group('TaskValidators', () {
    test('başlık zorunlu ve en fazla 200 karakter', () {
      // Boş ve sadece boşluk → zorunlu mesajı
      expect(TaskValidators.title(null), 'Görev başlığı zorunludur.');
      expect(TaskValidators.title('   '), 'Görev başlığı zorunludur.');
      // 201 karakter → uzunluk mesajı, 200 karakter → geçerli
      expect(TaskValidators.title('a' * 201),
          'Görev başlığı en fazla 200 karakter olabilir.');
      expect(TaskValidators.title('a' * 200), isNull);
      expect(TaskValidators.title('Giriş ekranını tasarla'), isNull);
    });

    test('açıklama isteğe bağlı, en fazla 2000 karakter', () {
      expect(TaskValidators.description(null), isNull);
      expect(TaskValidators.description(''), isNull);
      expect(TaskValidators.description('a' * 2000), isNull);
      expect(TaskValidators.description('a' * 2001),
          'Açıklama en fazla 2000 karakter olabilir.');
    });

    test('yeni görevde son tarih bugünden önce olamaz', () {
      // Testte "bugün" sabit: 29.11.2026 öğleden sonra
      final today = DateTime(2026, 11, 29, 15, 30);

      expect(
        TaskValidators.dueDate(DateTime(2026, 11, 28), isNew: true, today: today),
        'Son tarih bugünden önce olamaz.',
      );
      // Bugün ve sonrası geçerli (saat farkı sorun olmamalı)
      expect(
        TaskValidators.dueDate(DateTime(2026, 11, 29), isNew: true, today: today),
        isNull,
      );
      expect(
        TaskValidators.dueDate(DateTime(2026, 12, 10), isNew: true, today: today),
        isNull,
      );
      // Tarih boşsa geçerli
      expect(TaskValidators.dueDate(null, isNew: true, today: today), isNull);
    });

    test('düzenlemede geçmiş son tarih kalabilir', () {
      final today = DateTime(2026, 11, 29);

      expect(
        TaskValidators.dueDate(DateTime(2026, 11, 1), isNew: false, today: today),
        isNull,
      );
    });
  });
}