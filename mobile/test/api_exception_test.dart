import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/services/api_exception.dart';

// Gerçek ağ olmadan, API'nin döndürebileceği cevapları taklit ediyoruz
DioException _errorWith(int statusCode, dynamic data) {
  final options = RequestOptions(path: '/api/projects');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: statusCode, data: data),
  );
}

void main() {
  test('400 doğrulama hatası alanlara ayrılır', () {
    final ex = ApiException.fromDio(_errorWith(400, {
      'errors': {
        'Name': ['Proje adı zorunludur.'],
        'TeamId': ['Geçerli bir ekip seçin.'],
      },
    }));

    expect(ex.statusCode, 400);
    expect(ex.fieldErrors['Name'], ['Proje adı zorunludur.']);
    expect(ex.message, contains('Geçerli bir ekip seçin.'));
  });

  test('API mesajı olduğu gibi kullanılır', () {
    final ex = ApiException.fromDio(_errorWith(404, {'message': 'Proje bulunamadı.'}));
    expect(ex.message, 'Proje bulunamadı.');
  });

  test('Gövde yoksa durum koduna göre mesaj üretilir', () {
    final ex = ApiException.fromDio(_errorWith(403, null));
    expect(ex.message, 'Bu işlem için yetkiniz yok.');
  });

  test('Cevap yoksa bağlantı hatası mesajı verilir', () {
    final ex = ApiException.fromDio(DioException(
      requestOptions: RequestOptions(path: '/api/projects'),
      type: DioExceptionType.connectionError,
    ));
    expect(ex.statusCode, isNull);
    expect(ex.message, startsWith('Sunucuya bağlanılamadı'));
  });

  // ---------- 8. hafta: API'nin standart hata biçimi (Zeynep) ----------

  test('Standart hata gövdesinde "message" alanı kullanılır', () {
    final ex = ApiException.fromDio(_errorWith(403, {
      'type': 'https://tools.ietf.org/html/rfc9110#section-15.5.4',
      'title': 'Yetkisiz işlem',
      'status': 403,
      'detail': 'Projeyi silmek için ekip lideri olmalısınız.',
      'message': 'Projeyi silmek için ekip lideri olmalısınız.',
      'traceId': '00-abc',
    }));

    expect(ex.statusCode, 403);
    expect(ex.isForbidden, isTrue);
    expect(ex.message, 'Projeyi silmek için ekip lideri olmalısınız.');
  });

  test('"message" yoksa "detail" kullanılır', () {
    final ex = ApiException.fromDio(_errorWith(404, {
      'title': 'Not Found',
      'detail': 'Görev bulunamadı.',
    }));
    expect(ex.message, 'Görev bulunamadı.');
  });

  test('Boş mesaj yerine durum koduna göre mesaj verilir', () {
    final ex = ApiException.fromDio(_errorWith(404, {'message': '   '}));
    expect(ex.message, 'İstenen kayıt bulunamadı.');
  });

  test('JSON olmayan 500 cevabında (HTML) anlaşılır mesaj verilir', () {
    final ex = ApiException.fromDio(
      _errorWith(500, '<html><body>Internal Server Error</body></html>'),
    );
    expect(ex.isServerError, isTrue);
    expect(ex.message, startsWith('Sunucuda bir hata oluştu'));
  });

  test('Metin olarak gelen JSON gövdesi çözülür', () {
    final ex = ApiException.fromDio(
      _errorWith(401, '{"message":"E-posta veya şifre hatalı."}'),
    );
    expect(ex.isUnauthorized, isTrue);
    expect(ex.message, 'E-posta veya şifre hatalı.');
  });

  test('Alan hatası büyük/küçük harf fark etmeden bulunur', () {
    final ex = ApiException.fromDio(_errorWith(400, {
      'errors': {
        'Text': ['Yorum metni zorunludur.'],
        // Tek metin olarak gelen hata da okunur
        'body': 'İstek gövdesi boş olamaz.',
      },
    }));

    expect(ex.fieldError('text'), 'Yorum metni zorunludur.');
    expect(ex.fieldError('Body'), 'İstek gövdesi boş olamaz.');
    expect(ex.fieldError('Name'), isNull);
  });

  test('Aynı doğrulama mesajı bir kez yazılır', () {
    final ex = ApiException.fromDio(_errorWith(400, {
      'errors': {
        'StartDate': ['Tarih biçimi hatalı.'],
        'EndDate': ['Tarih biçimi hatalı.'],
      },
    }));
    expect(ex.message, 'Tarih biçimi hatalı.');
    expect(ex.fieldErrors.length, 2);
  });

  test('Zaman aşımında ağ hatası mesajı verilir', () {
    final ex = ApiException.fromDio(DioException(
      requestOptions: RequestOptions(path: '/api/projects'),
      type: DioExceptionType.receiveTimeout,
    ));
    expect(ex.isNetworkError, isTrue);
    expect(ex.statusCode, isNull);
    expect(ex.message, startsWith('Sunucu zamanında yanıt vermedi'));
  });

  test('Bilinmeyen 5xx kodları için genel sunucu mesajı', () {
    expect(ApiException.statusMessage(503), startsWith('Sunucuda bir hata oluştu'));
    expect(ApiException.statusMessage(418), contains('HTTP 418'));
  });
}
