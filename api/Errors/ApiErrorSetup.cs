using System.Diagnostics;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Infrastructure;

namespace TaskFlowApi.Errors;

// Tüm hata yanıtlarını tek biçime getiren ayarlar (Zeynep, 8. hafta).
//
// Standart biçim (RFC 7807 "Problem Details" + bizim "message" alanımız):
// {
//   "type":    "https://tools.ietf.org/html/rfc9110#section-15.5.5",
//   "title":   "Bulunamadı",                 ← hatanın kısa adı
//   "status":  404,
//   "message": "Proje bulunamadı.",          ← mobilin göstereceği cümle (her hatada var)
//   "errors":  { "Name": ["Proje adı zorunludur."] },   ← sadece 400 doğrulama hatalarında
//   "traceId": "00-..."                      ← sunucu logunda hatayı bulmak için
// }
//
// Kapsanan durumlar:
//   - Controller'ın döndürdüğü hatalar (NotFoundError, ValidationProblem ...)
//   - Otomatik DTO doğrulaması (400)
//   - Gövdesi boş durum kodları: token yok (401), Admin değil (403), olmayan adres (404)
//   - Yakalanmamış hatalar (500) → GlobalExceptionHandler
public static class ApiErrorSetup
{
    // Program.cs'te AddControllers()'tan SONRA çağrılmalı
    // (otomatik 400 cevabını üreten varsayılan ayarı ezebilmek için)
    public static IServiceCollection AddApiErrorHandling(this IServiceCollection services)
    {
        // 1) ProblemDetails servisi: her hata yanıtı oluşturulurken CustomizeProblemDetails çalışır
        services.AddProblemDetails(options =>
        {
            options.CustomizeProblemDetails = context =>
            {
                var problem = context.ProblemDetails;
                var statusCode = problem.Status ?? context.HttpContext.Response.StatusCode;

                problem.Status = statusCode;
                // ASP.NET'in İngilizce başlıkları ("Not Found" ...) yerine Türkçe
                problem.Title = ApiErrorMessages.Title(statusCode);

                // "message" yoksa (controller özel mesaj vermediyse) doldur
                if (!problem.Extensions.ContainsKey("message"))
                {
                    problem.Extensions["message"] = BuildMessage(problem, statusCode);
                }

                // Her yanıtta izleme numarası olsun
                problem.Extensions.TryAdd("traceId",
                    Activity.Current?.Id ?? context.HttpContext.TraceIdentifier);
            };
        });

        // 2) Yakalanmamış hatalar için işleyici (app.UseExceptionHandler() ile devreye girer)
        services.AddExceptionHandler<GlobalExceptionHandler>();

        // 3) Otomatik DTO doğrulaması başarısız olunca dönen 400 cevabı
        services.Configure<ApiBehaviorOptions>(options =>
        {
            options.InvalidModelStateResponseFactory = context =>
            {
                // İngilizce/teknik model bağlama hatalarını Türkçeleştir
                var cleaned = ValidationErrorCleaner.Clean(context.ModelState);

                // Fabrika üzerinden üretilir ki CustomizeProblemDetails burada da çalışsın
                var factory = context.HttpContext.RequestServices
                    .GetRequiredService<ProblemDetailsFactory>();
                var problem = factory.CreateValidationProblemDetails(
                    context.HttpContext, cleaned, StatusCodes.Status400BadRequest);

                return new BadRequestObjectResult(problem)
                {
                    ContentTypes = { "application/problem+json" }
                };
            };
        });

        return services;
    }

    // Kullanıcıya gösterilecek mesajı seçer:
    // doğrulama hatası varsa hata mesajları, yoksa "detail", o da yoksa varsayılan mesaj
    private static string BuildMessage(ProblemDetails problem, int statusCode)
    {
        if (problem is HttpValidationProblemDetails validation && validation.Errors.Count > 0)
        {
            return string.Join("\n", validation.Errors
                .SelectMany(e => e.Value)
                .Distinct());
        }

        if (!string.IsNullOrWhiteSpace(problem.Detail))
        {
            return problem.Detail;
        }

        return ApiErrorMessages.Message(statusCode);
    }
}
