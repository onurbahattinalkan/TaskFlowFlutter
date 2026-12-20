import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/models/task_item.dart';
import 'package:taskflow_mobile/models/user_profile.dart';
import 'package:taskflow_mobile/widgets/task_card.dart';
import 'package:taskflow_mobile/widgets/user_avatar.dart';

// 8. hafta – hata düzeltmeleri ve kod düzenlemesi testleri (Onur)

// Kartı tek başına açar
Future<void> pumpCard(WidgetTester tester, TaskItem task) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: TaskCard(task: task, onStatusChange: (_) {}),
      ),
    ),
  );
}

void main() {
  group('Baş harfler (Türkçe büyük harf)', () {
    test('"i" ile başlayan ad "İ" olur, "I" olmaz', () {
      expect(initialsOf('irem yılmaz'), 'İY');
      expect(initialsOf('ilker'), 'İ');
    });

    test('"ı" → "I", diğer harfler eskisi gibi', () {
      expect(initialsOf('ışık'), 'I');
      expect(initialsOf('Onur Bahattin Alkan'), 'OA');
      expect(initialsOf('zeynep akçay'), 'ZA');
      expect(initialsOf('  '), '?');
    });
  });

  test('UserProfile.isAdmin rol sabitiyle çalışıyor', () {
    const admin = UserProfile(
      userId: 'a',
      userName: 'admin',
      email: 'admin@taskflow.com',
      fullName: 'Sistem Yöneticisi',
      roles: ['Admin'],
    );
    const user = UserProfile(
      userId: 'u',
      userName: 'onur',
      email: 'onur@taskflow.com',
      fullName: 'Onur Alkan',
      roles: ['User'],
    );

    expect(admin.isAdmin, isTrue);
    expect(user.isAdmin, isFalse);
  });

  group('Kanban kartı – gecikme (ortak isTaskOverdue ile)', () {
    testWidgets('Tarihi geçmiş, bitmemiş görevde uyarı simgesi',
        (tester) async {
      await pumpCard(
        tester,
        TaskItem(
          id: 1,
          title: 'Gecikmiş görev',
          projectId: 1,
          dueDate: DateTime.now().subtract(const Duration(days: 3)),
        ),
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    });

    testWidgets('Tamamlanan görev gecikmiş sayılmaz', (tester) async {
      await pumpCard(
        tester,
        TaskItem(
          id: 2,
          title: 'Biten görev',
          projectId: 1,
          status: TaskStatus.done,
          dueDate: DateTime.now().subtract(const Duration(days: 3)),
        ),
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
      expect(find.byIcon(Icons.event_outlined), findsOneWidget);
    });

    testWidgets('Bugün son günü olan görev gecikmiş değil', (tester) async {
      final now = DateTime.now();
      await pumpCard(
        tester,
        TaskItem(
          id: 3,
          title: 'Bugünkü görev',
          projectId: 1,
          dueDate: DateTime(now.year, now.month, now.day),
        ),
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    });
  });
}
