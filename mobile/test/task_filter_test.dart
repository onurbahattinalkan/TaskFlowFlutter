import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/models/task_item.dart';
import 'package:taskflow_mobile/utils/task_filter.dart';

// TaskFilter birim testleri (Onur, 7. hafta)
const _tasks = [
  TaskItem(
    id: 1,
    title: 'Giriş ekranı',
    description: 'Form doğrulama',
    projectId: 1,
    assignedUserId: 'u1',
    assignedUserName: 'Onur',
  ),
  TaskItem(
    id: 2,
    title: 'Kanban panosu',
    projectId: 1,
    status: TaskStatus.inProgress,
    assignedUserId: 'u2',
    assignedUserName: 'Zeynep',
  ),
  TaskItem(
    id: 3,
    title: 'Veritabanı',
    projectId: 1,
    status: TaskStatus.done,
  ),
];

List<int> _ids(TaskFilter filter, {String? userId}) =>
    filter.apply(_tasks, currentUserId: userId).map((t) => t.id).toList();

void main() {
  group('normalizeForSearch', () {
    test('Türkçe büyük harfleri doğru küçültüyor', () {
      expect(normalizeForSearch('GİRİŞ'), 'giris');
      expect(normalizeForSearch('IŞIK'), 'isik');
    });

    test('Türkçe karakterleri sadeleştiriyor', () {
      expect(normalizeForSearch('Çağrı Öğütücü Şişe'), 'cagri ogutucu sise');
    });
  });

  test('Boş filtre her şeyi gösteriyor ve aktif sayılmıyor', () {
    const filter = TaskFilter();

    expect(filter.isActive, isFalse);
    expect(_ids(filter), [1, 2, 3]);
  });

  test('Sadece boşluk yazılmışsa filtre aktif değil', () {
    expect(const TaskFilter(query: '   ').isActive, isFalse);
  });

  test('Arama başlıkta, açıklamada ve atanan kişide yapılıyor', () {
    expect(_ids(const TaskFilter(query: 'kanban')), [2]);
    expect(_ids(const TaskFilter(query: 'doğrulama')), [1]);
    expect(_ids(const TaskFilter(query: 'zeynep')), [2]);
  });

  test('Arama büyük/küçük harf ve Türkçe karakter farkını yok sayıyor', () {
    expect(_ids(const TaskFilter(query: 'GİRİŞ')), [1]);
    expect(_ids(const TaskFilter(query: 'giris')), [1]);
    expect(_ids(const TaskFilter(query: 'VERITABANI')), [3]);
  });

  test('Duruma göre filtre', () {
    expect(_ids(const TaskFilter(status: TaskStatus.done)), [3]);
    expect(_ids(const TaskFilter(status: TaskStatus.todo)), [1]);
  });

  test('Bana atananlar sadece giriş yapan kullanıcının görevleri', () {
    const filter = TaskFilter(onlyMine: true);

    expect(_ids(filter, userId: 'u1'), [1]);
    expect(_ids(filter, userId: 'u2'), [2]);
    // Kullanıcı bilinmiyorsa hiçbir görev "bana atanmış" sayılmaz
    expect(_ids(filter), isEmpty);
  });

  test('Filtreler birlikte uygulanıyor', () {
    const filter = TaskFilter(
      query: 'ekran',
      status: TaskStatus.todo,
      onlyMine: true,
    );

    expect(_ids(filter, userId: 'u1'), [1]);
    expect(_ids(filter.withStatus(TaskStatus.done), userId: 'u1'), isEmpty);
  });

  test('with... metotları sadece ilgili alanı değiştiriyor', () {
    const filter = TaskFilter(
      query: 'a',
      status: TaskStatus.done,
      onlyMine: true,
    );

    final noStatus = filter.withStatus(null);
    expect(noStatus.status, isNull);
    expect(noStatus.query, 'a');
    expect(noStatus.onlyMine, isTrue);

    final newQuery = filter.withQuery('b');
    expect(newQuery.query, 'b');
    expect(newQuery.status, TaskStatus.done);

    expect(filter.withOnlyMine(false).onlyMine, isFalse);
  });
}
