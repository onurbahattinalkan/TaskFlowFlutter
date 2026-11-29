// Görev formu doğrulama kuralları.
// Başlık ve açıklama mesajları API'deki TaskInputDto ile birebir aynı.
class TaskValidators {
  // Bu sınıftan nesne oluşturulmasın; sadece statik metotlar
  TaskValidators._();

  // Başlık: zorunlu, en fazla 200 karakter
  static String? title(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Görev başlığı zorunludur.';
    if (text.length > 200) {
      return 'Görev başlığı en fazla 200 karakter olabilir.';
    }
    return null;
  }

  // Açıklama isteğe bağlı; sadece uzunluk kontrolü
  static String? description(String? value) {
    final text = value?.trim() ?? '';
    if (text.length > 2000) return 'Açıklama en fazla 2000 karakter olabilir.';
    return null;
  }

  // Son tarih isteğe bağlı.
  // Yeni görevde bugünden önce olamaz (bugün olabilir).
  // Düzenlemede kontrol yok: gecikmiş görevin tarihi olduğu gibi kalabilir.
  // today: testte sabit bir gün verebilmek için; verilmezse bugünün tarihi.
  static String? dueDate(
    DateTime? date, {
    required bool isNew,
    DateTime? today,
  }) {
    if (date == null || !isNew) return null;

    // Saat farkı karışmasın diye iki tarihi de gece yarısına çevir
    final now = today ?? DateTime.now();
    final todayOnly = DateTime(now.year, now.month, now.day);
    final dateOnly = DateTime(date.year, date.month, date.day);

    if (dateOnly.isBefore(todayOnly)) return 'Son tarih bugünden önce olamaz.';
    return null;
  }
}