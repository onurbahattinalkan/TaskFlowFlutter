namespace TaskFlowApi.Errors;

// Hata yanıtlarında kullanılan Türkçe başlık ve varsayılan mesajlar (Zeynep, 8. hafta).
// Controller özel bir mesaj vermediyse (ör. token hiç gönderilmediğinde 401)
// mobilde gösterilecek metin buradan gelir. Metin değiştirmek tek yerden yapılır.
public static class ApiErrorMessages
{
    // "title" alanı: hatanın kısa adı (ASP.NET'in İngilizce başlıkları yerine)
    public static string Title(int statusCode) => statusCode switch
    {
        StatusCodes.Status400BadRequest => "Geçersiz istek",
        StatusCodes.Status401Unauthorized => "Giriş gerekli",
        StatusCodes.Status403Forbidden => "Yetkisiz işlem",
        StatusCodes.Status404NotFound => "Bulunamadı",
        StatusCodes.Status405MethodNotAllowed => "Desteklenmeyen istek",
        StatusCodes.Status409Conflict => "Çakışma",
        StatusCodes.Status415UnsupportedMediaType => "Desteklenmeyen içerik türü",
        _ when statusCode >= 500 => "Sunucu hatası",
        _ => "Hata"
    };

    // "message" alanı: kullanıcıya gösterilecek cümle (controller mesaj vermediyse)
    public static string Message(int statusCode) => statusCode switch
    {
        StatusCodes.Status400BadRequest => "Gönderilen bilgiler geçersiz.",
        StatusCodes.Status401Unauthorized => "Bu işlem için giriş yapmalısınız. Oturumunuzun süresi dolmuş olabilir.",
        StatusCodes.Status403Forbidden => "Bu işlem için yetkiniz yok.",
        StatusCodes.Status404NotFound => "İstenen adres veya kayıt bulunamadı.",
        StatusCodes.Status405MethodNotAllowed => "Bu adres bu istek türünü (GET/POST/PUT/DELETE) desteklemiyor.",
        StatusCodes.Status409Conflict => "İşlem mevcut bir kayıtla çakışıyor.",
        StatusCodes.Status415UnsupportedMediaType => "İstek JSON biçiminde gönderilmelidir.",
        _ when statusCode >= 500 => "Sunucuda beklenmeyen bir hata oluştu. Lütfen daha sonra tekrar deneyin.",
        _ => "İstek işlenemedi."
    };
}
