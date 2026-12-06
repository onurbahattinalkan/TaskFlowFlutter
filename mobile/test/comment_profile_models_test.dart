import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/models/comment.dart';
import 'package:taskflow_mobile/models/task_item.dart';
import 'package:taskflow_mobile/models/user_profile.dart';
import 'package:taskflow_mobile/utils/comment_validators.dart';
import 'package:taskflow_mobile/utils/task_dates.dart';
import 'package:taskflow_mobile/widgets/user_avatar.dart';

void main() {
  test('Comment JSON\'dan okunuyor, UTC zaman yerel saate çevriliyor', () {
    final comment = Comment.fromJson({
      'id': 5,
      'text': 'Merhaba',
      'createdAt': '2026-12-06T10:30:00Z',
      'taskItemId': 7,
      'userId': 'u1',
      'userFullName': 'Onur Alkan',
    });

    expect(comment.id, 5);
    expect(comment.text, 'Merhaba');
    expect(comment.taskItemId, 7);
    expect(comment.userFullName, 'Onur Alkan');
    expect(comment.createdAt.isUtc, isFalse);
    expect(comment.createdAt.toUtc(), DateTime.utc(2026, 12, 6, 10, 30));
  });

  test('UserProfile görevleri ve sayıları okuyor', () {
    final profile = UserProfile.fromJson({
      'userId': 'u1',
      'userName': 'onur',
      'email': 'onur@test.com',
      'fullName': 'Onur Alkan',
      'roles': ['Admin'],
      'teamCount': 2,
      'leaderTeamCount': 1,
      'assignedTasks': [
        {
          'id': 1,
          'title': 'Giriş ekranı',
          'status': 2,
          'dueDate': '2026-12-10',
          'projectId': 3,
          'projectName': 'Mobil',
          'teamName': 'TaskFlow',
          'commentCount': 4,
        },
        {
          'id': 2,
          'title': 'Profil',
          'status': 0,
          'dueDate': null,
          'projectId': 3,
          'projectName': 'Mobil',
          'teamName': 'TaskFlow',
          'commentCount': 0,
        },
      ],
    });

    expect(profile.isAdmin, isTrue);
    expect(profile.teamCount, 2);
    expect(profile.leaderTeamCount, 1);
    expect(profile.assignedTasks, hasLength(2));
    expect(profile.assignedTasks.first.status, TaskStatus.done);
    expect(profile.assignedTasks.first.dueDate, DateTime(2026, 12, 10));
    expect(profile.assignedTasks.last.dueDate, isNull);
    expect(profile.countOf(TaskStatus.done), 1);
    expect(profile.countOf(TaskStatus.todo), 1);
    expect(profile.countOf(TaskStatus.inProgress), 0);
  });

  test('Yorum doğrulaması API mesajlarıyla aynı', () {
    expect(CommentValidators.text(null), 'Yorum metni boş olamaz.');
    expect(CommentValidators.text('   '), 'Yorum metni boş olamaz.');
    expect(CommentValidators.text('a' * 1001),
        'Yorum en fazla 1000 karakter olabilir.');
    expect(CommentValidators.text('a' * 1000), isNull);
    expect(CommentValidators.text('Güzel olmuş'), isNull);
  });

  test('Gecikme: sadece bitmemiş ve tarihi geçmiş görevler', () {
    final today = DateTime(2026, 12, 6, 15);

    expect(isTaskOverdue(DateTime(2026, 12, 5), TaskStatus.todo, today: today),
        isTrue);
    // Bugün son gün: henüz gecikmedi
    expect(isTaskOverdue(DateTime(2026, 12, 6), TaskStatus.todo, today: today),
        isFalse);
    // Tamamlanmış görev gecikmiş sayılmaz
    expect(isTaskOverdue(DateTime(2026, 12, 1), TaskStatus.done, today: today),
        isFalse);
    expect(isTaskOverdue(null, TaskStatus.todo, today: today), isFalse);
  });

  test('Avatar baş harfleri', () {
    expect(initialsOf('Onur Bahattin Alkan'), 'OA');
    expect(initialsOf('zeynep'), 'Z');
    expect(initialsOf('  '), '?');
  });
}
