using Microsoft.AspNetCore.Mvc.ModelBinding;

namespace TaskFlowApi.Errors;

// [ApiController] model doğrulaması başarısız olunca ASP.NET'in ürettiği hataları
// kullanıcıya gösterilebilir hale getirir (Zeynep, 8. hafta).
//
// Sorun: DTO'daki [Required(ErrorMessage = "...")] mesajlarımız zaten Türkçe,
// ama JSON okunamadığında ASP.NET kendi İngilizce/teknik mesajını yazıyor:
//   "$.startDate": ["The JSON value could not be converted to System.Nullable`1[System.DateOnly]..."]
//   "dto":         ["The dto field is required."]
// Bu sınıf bu tür hataları Türkçe ve sade mesajlara çevirir.
public static class ValidationErrorCleaner
{
    // JSON gövdesinin kendisiyle ilgili hatalar bu anahtarla döner
    public const string BodyKey = "body";

    public static ModelStateDictionary Clean(ModelStateDictionary modelState)
    {
        // Önce tüm hataları çevir
        var translated = new List<(string Key, string Message, bool BodyMissing)>();
        foreach (var (key, entry) in modelState)
        {
            if (entry is null) continue;

            foreach (var error in entry.Errors)
            {
                translated.Add(Translate(key, error));
            }
        }

        // "dto alanı zorunludur" asıl hatanın yan etkisidir (JSON okunamayınca parametre boş kalır).
        // Daha açıklayıcı bir hata varsa onu göstermek yeterli.
        var hasSpecificError = translated.Any(t => !t.BodyMissing);

        var cleaned = new ModelStateDictionary();
        foreach (var (key, message, bodyMissing) in translated)
        {
            if (bodyMissing && hasSpecificError) continue;

            // Aynı anahtara aynı mesaj iki kez eklenmesin
            var existing = cleaned[key];
            if (existing is not null && existing.Errors.Any(e => e.ErrorMessage == message))
            {
                continue;
            }

            cleaned.AddModelError(key, message);
        }

        return cleaned;
    }

    private static (string Key, string Message, bool BodyMissing) Translate(string key, ModelError error)
    {
        var message = error.ErrorMessage;

        // 1) "$.startDate" gibi anahtarlar: JSON'daki o alan okunamadı (yanlış tip/biçim)
        if (key.StartsWith('$'))
        {
            var field = key.TrimStart('$', '.');
            if (field.Length == 0)
            {
                return (BodyKey, "Gönderilen veri okunamadı. JSON biçimini kontrol edin.", false);
            }

            // Anahtar diğer hatalarla aynı olsun diye büyük harfle başlatılır: startDate → StartDate
            var propertyName = char.ToUpperInvariant(field[0]) + field[1..];
            return (propertyName, $"'{propertyName}' alanının değeri geçersiz veya biçimi hatalı.", false);
        }

        // 2) Gövde hiç gönderilmedi: "A non-empty request body is required."
        if (key.Length == 0 && message.Contains("request body", StringComparison.OrdinalIgnoreCase))
        {
            return (BodyKey, "İstek gövdesi boş olamaz.", false);
        }

        // 3) "The X field is required." — kendi Türkçe mesajı olmayan zorunlu alanlar
        if (message.StartsWith("The ", StringComparison.Ordinal) &&
            message.EndsWith(" field is required.", StringComparison.Ordinal))
        {
            // Küçük harfle başlayan anahtar = metot parametresi (ör. "dto"):
            // bu, gövdenin tamamen eksik/okunamaz olduğu anlamına gelir
            if (key.Length > 0 && char.IsLower(key[0]))
            {
                return (BodyKey, "İstek gövdesi boş veya hatalı.", true);
            }

            return (key, $"'{key}' alanı zorunludur.", false);
        }

        // 4) Mesaj yok ama hata nesnesi var (nadir): genel mesaj
        if (string.IsNullOrWhiteSpace(message))
        {
            return (key.Length == 0 ? BodyKey : key, "Geçersiz değer.", false);
        }

        // 5) Kendi DataAnnotations mesajlarımız zaten Türkçe: olduğu gibi kalır
        return (key, message, false);
    }
}
