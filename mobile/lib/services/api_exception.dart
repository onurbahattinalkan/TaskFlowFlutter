import 'dart:convert';

import 'package:dio/dio.dart';

// API'den gelen hataları kullanıcıya gösterilecek Türkçe mesaja çevirir.
//
// API'nin standart hata biçimi (Zeynep, 8. hafta – api/Errors/ApiErrorSetup.cs):
// {
//   "status": 404,
//   "title": "Bulunamadı",
//   "message": "Proje bulunamadı.",                    ← gösterilecek cümle
//   "errors": { "Name": ["Proje adı zorunludur."] }   ← sadece 400 doğrulama hatasında
// }
class ApiException implements Exception {
  // Ekranda gösterilecek genel mesaj
  final String message;

  // HTTP durum kodu (sunucuya ulaşılamadıysa null)
  final int? statusCode;

  // Alan bazlı doğrulama hataları: {"Name": ["Proje adı zorunludur."]}
  final Map<String, List<String>> fieldErrors;

  // Bağlantı yok / zaman aşımı gibi sunucuya ulaşılamayan durumlar
  final bool isNetworkError;

  const ApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
    this.isNetworkError = false,
  });

  // Ekranların sık sorduğu durumlar
  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isServerError => statusCode != null && statusCode! >= 500;

  // Tek bir alanın hata mesajı (yoksa null).
  // API anahtarları büyük harfle gönderir ("Text"); ekran 'text' diye sorsa da bulunur.
  String? fieldError(String field) {
    for (final entry in fieldErrors.entries) {
      if (entry.key.toLowerCase() == field.toLowerCase() &&
          entry.value.isNotEmpty) {
        return entry.value.join('\n');
      }
    }
    return null;
  }

  // Dio hatasından ApiException üretir
  factory ApiException.fromDio(DioException error) {
    final response = error.response;

    // 1) Sunucuya hiç ulaşılamadı (cevap yok): sebebe göre mesaj
    if (response == null) {
      return ApiException(
        networkMessage(error.type),
        isNetworkError: true,
      );
    }

    final statusCode = response.statusCode;
    final data = _decodeBody(response.data);

    // 2) 400 doğrulama hatası: alan hatalarını alt alta tek metin yap
    final errors = _readFieldErrors(data);
    if (errors.isNotEmpty) {
      return ApiException(
        // Aynı mesaj iki alanda varsa bir kez yazılsın
        errors.values.expand((list) => list).toSet().join('\n'),
        statusCode: statusCode,
        fieldErrors: errors,
      );
    }

    // 3) API'nin kendi mesajı ("message"); eski/yabancı cevaplar için "detail"
    final serverMessage = _readText(data, 'message') ?? _readText(data, 'detail');
    if (serverMessage != null) {
      return ApiException(serverMessage, statusCode: statusCode);
    }

    // 4) Gövdede okunabilir mesaj yoksa durum koduna göre genel mesaj
    return ApiException(statusMessage(statusCode), statusCode: statusCode);
  }

  // Cevap gelmediğinde Dio'nun hata türüne göre mesaj
  static String networkMessage(DioExceptionType type) {
    return switch (type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'Sunucu zamanında yanıt vermedi. API çalışıyor mu ve bağlantınız var mı kontrol edin.',
      DioExceptionType.badCertificate =>
        'Sunucunun güvenlik sertifikası doğrulanamadı.',
      DioExceptionType.cancel => 'İstek iptal edildi.',
      _ =>
        'Sunucuya bağlanılamadı. İnternet bağlantınızı ve API adresini kontrol edin.',
    };
  }

  // Gövdede mesaj olmadığında durum koduna göre mesaj
  static String statusMessage(int? statusCode) {
    if (statusCode != null && statusCode >= 500) {
      return 'Sunucuda bir hata oluştu. Lütfen daha sonra tekrar deneyin.';
    }

    return switch (statusCode) {
      400 => 'Gönderilen bilgiler geçersiz. Lütfen alanları kontrol edin.',
      401 => 'Oturumunuz sona erdi. Lütfen tekrar giriş yapın.',
      403 => 'Bu işlem için yetkiniz yok.',
      404 => 'İstenen kayıt bulunamadı.',
      409 => 'Bu işlem mevcut bir kayıtla çakışıyor.',
      429 => 'Çok fazla istek gönderildi. Biraz bekleyip tekrar deneyin.',
      _ => 'Beklenmeyen bir hata oluştu (HTTP $statusCode).',
    };
  }

  // Gövde bazen JSON yerine düz metin olarak gelebilir (ör. içerik türü eksikse).
  // "{" ile başlıyorsa çözmeyi dener; HTML hata sayfası gibi şeyler olduğu gibi kalır.
  static dynamic _decodeBody(dynamic data) {
    if (data is String && data.trimLeft().startsWith('{')) {
      try {
        return jsonDecode(data);
      } on FormatException {
        return data;
      }
    }
    return data;
  }

  // "errors" alanını okur; değer liste de olabilir tek metin de
  static Map<String, List<String>> _readFieldErrors(dynamic data) {
    final errors = <String, List<String>>{};
    if (data is! Map || data['errors'] is! Map) return errors;

    (data['errors'] as Map).forEach((key, value) {
      final messages = switch (value) {
        List list => list.map((e) => e.toString()).toList(),
        String text => [text],
        _ => <String>[],
      };
      // Boş mesajlar (" ") listeye girmesin
      final cleaned = messages.where((m) => m.trim().isNotEmpty).toList();
      if (cleaned.isNotEmpty) errors[key.toString()] = cleaned;
    });

    return errors;
  }

  // Gövdeden boş olmayan bir metin alanı okur (yoksa null)
  static String? _readText(dynamic data, String key) {
    if (data is! Map) return null;
    final value = data[key];
    if (value is String && value.trim().isNotEmpty) return value;
    return null;
  }

  @override
  String toString() => message;
}
