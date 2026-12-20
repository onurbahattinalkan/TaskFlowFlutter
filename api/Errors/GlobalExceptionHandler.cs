using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace TaskFlowApi.Errors;

// Controller'da yakalanmamış bir hata (exception) olursa burası çalışır (Zeynep, 8. hafta).
// Önceden bu durumda istemciye ya boş bir 500 ya da (Development'ta) HTML hata sayfası
// gidiyordu; mobil bunu okuyamıyordu. Artık her zaman aynı JSON biçimi döner.
// Program.cs: AddExceptionHandler<GlobalExceptionHandler>() + app.UseExceptionHandler()
public class GlobalExceptionHandler : IExceptionHandler
{
    private readonly IProblemDetailsService _problemDetailsService;
    private readonly ILogger<GlobalExceptionHandler> _logger;
    private readonly IHostEnvironment _environment;

    public GlobalExceptionHandler(
        IProblemDetailsService problemDetailsService,
        ILogger<GlobalExceptionHandler> logger,
        IHostEnvironment environment)
    {
        _problemDetailsService = problemDetailsService;
        _logger = logger;
        _environment = environment;
    }

    public async ValueTask<bool> TryHandleAsync(
        HttpContext httpContext,
        Exception exception,
        CancellationToken cancellationToken)
    {
        // Hata türüne göre durum kodu ve kullanıcıya gösterilecek mesaj
        var (statusCode, message) = exception switch
        {
            // İstek okunamadı (ör. gövde çok büyük): istemci hatası
            BadHttpRequestException badRequest =>
                (badRequest.StatusCode, "İstek okunamadı. Gönderilen veriyi kontrol edin."),

            // Veritabanı kısıtına takıldı (benzersiz index, yabancı anahtar vb.)
            DbUpdateException =>
                (StatusCodes.Status409Conflict,
                 "Kayıt kaydedilemedi: veri başka bir kayıtla çakışıyor veya ilişkili kayıt bulunamadı."),

            // Diğer her şey: sunucu hatası (ayrıntı istemciye gösterilmez)
            _ => (StatusCodes.Status500InternalServerError, ApiErrorMessages.Message(500))
        };

        // Ayrıntı (stack trace) sadece sunucu loguna yazılır, istemciye gitmez
        if (statusCode >= 500)
        {
            _logger.LogError(exception, "Yakalanmamış hata: {Method} {Path}",
                httpContext.Request.Method, httpContext.Request.Path);
        }
        else
        {
            _logger.LogWarning(exception, "İstek hatası ({StatusCode}): {Method} {Path}",
                statusCode, httpContext.Request.Method, httpContext.Request.Path);
        }

        httpContext.Response.StatusCode = statusCode;

        var problem = new ProblemDetails
        {
            Status = statusCode,
            // Geliştirirken hatayı Swagger'da görebilmek için teknik mesaj sadece Development'ta
            Detail = _environment.IsDevelopment() ? exception.Message : null
        };
        problem.Extensions["message"] = message;

        // Yazma başarılıysa true: hata "ele alındı", başka bir işleyiciye geçilmez
        return await _problemDetailsService.TryWriteAsync(new ProblemDetailsContext
        {
            HttpContext = httpContext,
            ProblemDetails = problem,
            Exception = exception
        });
    }
}
