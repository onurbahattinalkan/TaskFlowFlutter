import '../models/task_item.dart';

// Görev tarihleriyle ilgili ortak hesaplar (Görev Detayı ve Profil ekranı)

// Son tarihi geçmiş ve henüz tamamlanmamış mı?
// today: testte sabit bir gün verebilmek için; verilmezse bugünün tarihi.
bool isTaskOverdue(DateTime? dueDate, TaskStatus status, {DateTime? today}) {
  if (dueDate == null || status == TaskStatus.done) return false;

  // Saat farkı karışmasın diye bugünü gece yarısı olarak al
  final now = today ?? DateTime.now();
  final todayOnly = DateTime(now.year, now.month, now.day);
  return dueDate.isBefore(todayOnly);
}
