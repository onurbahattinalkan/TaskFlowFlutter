using Microsoft.AspNetCore.Mvc;
using Microsoft.IdentityModel.JsonWebTokens;

namespace TaskFlowApi.Controllers;

// Tüm controller'ların ortak atası (Zeynep, 8. hafta).
// Önceden her controller'da aynı GetCurrentUserId() ve Forbidden() metotları
// ayrı ayrı yazılıydı ve hatalar { message = "..." } gibi farklı biçimlerde dönüyordu.
// Artık hepsi buradaki yardımcıları kullanır ve hata cevapları tek biçimdedir
// (biçim: Errors/ApiErrorSetup.cs).
[ApiController]
public abstract class ApiControllerBase : ControllerBase
{
    // Kullanıcı Id'si istemciden değil, doğrulanmış token'dan ("sub") okunur
    // (Program.cs'te MapInboundClaims = false olduğu için claim adı değişmeden gelir)
    protected string? GetCurrentUserId()
    {
        return User.FindFirst(JwtRegisteredClaimNames.Sub)?.Value;
    }

    // 401 + Türkçe mesaj (ör. "E-posta veya şifre hatalı.")
    protected ObjectResult UnauthorizedError(string message)
    {
        return Error(StatusCodes.Status401Unauthorized, message);
    }

    // 403 + Türkçe mesaj: kim olduğu biliniyor ama bu işleme izni yok
    protected ObjectResult ForbiddenError(string message)
    {
        return Error(StatusCodes.Status403Forbidden, message);
    }

    // 404 + Türkçe mesaj (ör. "Proje bulunamadı.")
    protected ObjectResult NotFoundError(string message)
    {
        return Error(StatusCodes.Status404NotFound, message);
    }

    // Problem(): ProblemDetailsFactory ile üretilir; CustomizeProblemDetails
    // "detail" alanındaki mesajı "message" alanına da yazar, başlığı Türkçeleştirir
    protected ObjectResult Error(int statusCode, string message)
    {
        return Problem(detail: message, statusCode: statusCode);
    }
}
