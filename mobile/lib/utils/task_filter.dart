import '../models/task_item.dart';

// Görev listelerinde arama + filtreleme ayarları (Onur, 7. hafta).
// Proje Detayı (Kanban) ve Profil ekranı aynı sınıfı kullanır.
// Değiştirilemez (immutable): her değişiklikte yeni bir nesne üretilir,
// ekran setState ile yenisini alır.
class TaskFilter {
  const TaskFilter({this.query = '', this.status, this.onlyMine = false});

  // Arama kutusuna yazılan metin
  final String query;

  // Seçili durum; null = tüm durumlar
  final TaskStatus? status;

  // Sadece giriş yapan kullanıcıya atanan görevler
  final bool onlyMine;

  // Hiçbir filtre yoksa (her şey görünüyorsa) false
  bool get isActive => query.trim().isNotEmpty || status != null || onlyMine;

  // Tek alanı değiştirilmiş kopyalar.
  // (copyWith yerine ayrı metotlar: status'u null'a çekebilmek için)
  TaskFilter withQuery(String value) =>
      TaskFilter(query: value, status: status, onlyMine: onlyMine);

  TaskFilter withStatus(TaskStatus? value) =>
      TaskFilter(query: query, status: value, onlyMine: onlyMine);

  TaskFilter withOnlyMine(bool value) =>
      TaskFilter(query: query, status: status, onlyMine: value);

  // Görev seçili durumda mı? (durum seçilmemişse her görev uyar)
  bool matchesStatus(TaskStatus taskStatus) =>
      status == null || status == taskStatus;

  // Aranan metin verilen alanlardan birinde geçiyor mu?
  // Arama boşsa her görev uyar. null alanlar atlanır.
  bool matchesText(Iterable<String?> fields) {
    final needle = normalizeForSearch(query.trim());
    if (needle.isEmpty) return true;

    return fields.any(
      (field) => field != null && normalizeForSearch(field).contains(needle),
    );
  }

  // Kanban görevi için tüm kurallar: durum + "bana atananlar" + arama.
  // Arama başlıkta, açıklamada ve atanan kişinin adında yapılır.
  bool matches(TaskItem task, {String? currentUserId}) {
    if (!matchesStatus(task.status)) return false;

    if (onlyMine) {
      // Kullanıcı bilinmiyorsa "bana atanan" görev de yoktur
      if (currentUserId == null || currentUserId.isEmpty) return false;
      if (task.assignedUserId != currentUserId) return false;
    }

    return matchesText([task.title, task.description, task.assignedUserName]);
  }

  // Listeden filtreye uyanları döndürür (sıra korunur)
  List<TaskItem> apply(List<TaskItem> tasks, {String? currentUserId}) =>
      tasks.where((t) => matches(t, currentUserId: currentUserId)).toList();
}

// Aramada büyük/küçük harf ve Türkçe karakter farkını yok sayar:
// "GİRİŞ", "giriş" ve "giris" aynı metne dönüşür.
// Not: Dart'ın toLowerCase'i Türkçe "İ" ve "I" harflerini doğru çevirmez,
// bu yüzden önce onlar elle değiştirilir.
String normalizeForSearch(String text) {
  const turkishToAscii = {
    'ç': 'c',
    'ğ': 'g',
    'ı': 'i',
    'ö': 'o',
    'ş': 's',
    'ü': 'u',
  };

  final lower = text.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    buffer.write(turkishToAscii[char] ?? char);
  }
  return buffer.toString();
}
