// Yorum formu doğrulama kuralları.
// Mesajlar API'deki CommentCreateDto ile birebir aynı.
class CommentValidators {
  // Bu sınıftan nesne oluşturulmasın; sadece statik metotlar
  CommentValidators._();

  // API'deki [StringLength(1000)] ile aynı sınır (sayaç da bunu kullanır)
  static const maxLength = 1000;

  // Metin: zorunlu (sadece boşluk da boş sayılır), en fazla 1000 karakter
  static String? text(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Yorum metni boş olamaz.';
    if (text.length > maxLength) {
      return 'Yorum en fazla $maxLength karakter olabilir.';
    }
    return null;
  }
}
