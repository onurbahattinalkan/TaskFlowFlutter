using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using TaskFlowApi.Data;
using TaskFlowApi.Dtos.Admin;
using TaskFlowApi.Models;

using Microsoft.IdentityModel.JsonWebTokens;

namespace TaskFlowApi.Controllers;

// Adres: /api/admin/...
// Sınıf seviyesindeki rol kontrolü: buradaki TÜM uç noktalar sadece Admin'e açık.
// Token yoksa 401, token var ama Admin değilse 403 (metoda hiç girilmez).
[ApiController]
[Route("api/admin")]
[Authorize(Roles = AppRoles.Admin)]
public class AdminController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly UserManager<ApplicationUser> _userManager;

    public AdminController(AppDbContext context, UserManager<ApplicationUser> userManager)
    {
        _context = context;
        _userManager = userManager;
    }

    // GET /api/admin/users?search=ali — tüm kullanıcılar (isteğe bağlı arama)
    [HttpGet("users")]
    [ProducesResponseType(typeof(IEnumerable<AdminUserDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    public async Task<ActionResult<IEnumerable<AdminUserDto>>> GetUsers([FromQuery] string? search)
    {
        // Sadece okuyacağımız için değişiklik takibini kapat
        var query = _context.Users.AsNoTracking();

        // Arama verildiyse ad, kullanıcı adı veya e-postada büyük/küçük harf duyarsız ara
        if (!string.IsNullOrWhiteSpace(search))
        {
            var term = search.Trim().ToLower();
            query = query.Where(u =>
                u.FullName.ToLower().Contains(term) ||
                (u.UserName != null && u.UserName.ToLower().Contains(term)) ||
                (u.Email != null && u.Email.ToLower().Contains(term)));
        }

        var users = await query
            .OrderBy(u => u.FullName)
            .ToListAsync();

        // Bu kullanıcıların rollerini TEK sorguda çek (her kullanıcı için ayrı sorgu = N+1)
        var userIds = users.Select(u => u.Id).ToList();
        var userRoles = await (
                from ur in _context.UserRoles
                join r in _context.Roles on ur.RoleId equals r.Id
                where userIds.Contains(ur.UserId)
                select new { ur.UserId, RoleName = r.Name! })
            .ToListAsync();

        // UserId → rol listesi sözlüğü
        var rolesByUser = userRoles
            .GroupBy(x => x.UserId)
            .ToDictionary(g => g.Key, g => g.Select(x => x.RoleName).ToList());

        var now = DateTimeOffset.UtcNow;

        var result = users.Select(u =>
        {
            // LockoutEnd gelecekteyse hesap şu an kilitli
            var isLocked = u.LockoutEnd.HasValue && u.LockoutEnd.Value > now;

            return new AdminUserDto
            {
                Id = u.Id,
                UserName = u.UserName ?? string.Empty,
                Email = u.Email ?? string.Empty,
                FullName = u.FullName,
                Roles = rolesByUser.TryGetValue(u.Id, out var roles) ? roles : new List<string>(),
                IsLocked = isLocked,
                // Kilit bitmişse eski tarihi göstermeye gerek yok
                LockoutEnd = isLocked ? u.LockoutEnd : null
            };
        }).ToList();

        return Ok(result);
    }



    // PUT /api/admin/users/{id}/role — kullanıcının sistem rolünü değiştir (Admin / User)
    [HttpPut("users/{id}/role")]
    [ProducesResponseType(typeof(AdminUserDto), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(ValidationProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<AdminUserDto>> SetRole(string id, SetRoleDto dto)
    {
        var user = await _userManager.FindByIdAsync(id);
        if (user is null)
        {
            return NotFound(new { message = "Kullanıcı bulunamadı." });
        }

        // Admin kendi rolünü değiştiremez (kendini User yapıp sistemi yöneticisiz bırakmasın)
        if (user.Id == GetCurrentUserId())
        {
            ModelState.AddModelError(nameof(dto.Role), "Kendi rolünüzü değiştiremezsiniz.");
            return ValidationProblem(ModelState);
        }

        var currentRoles = await _userManager.GetRolesAsync(user);

        // Zaten sadece bu roldeyse yapılacak bir şey yok
        if (currentRoles.Count == 1 && currentRoles[0] == dto.Role)
        {
            ModelState.AddModelError(nameof(dto.Role), "Kullanıcı zaten bu rolde.");
            return ValidationProblem(ModelState);
        }

        // Eski rolleri kaldırma + yeni rolü ekleme tek transaction:
        // biri başarısız olursa diğeri de geri alınır, kullanıcı rolsüz kalmaz
        await using var transaction = await _context.Database.BeginTransactionAsync();

        var removeResult = await _userManager.RemoveFromRolesAsync(user, currentRoles);
        if (!removeResult.Succeeded)
        {
            return IdentityErrors(removeResult);
        }

        var addResult = await _userManager.AddToRoleAsync(user, dto.Role);
        if (!addResult.Succeeded)
        {
            return IdentityErrors(addResult);
        }

        // İki işlem de başarılı: kalıcı hale getir
        // (Commit çağrılmazsa transaction using bitince otomatik geri alınır)
        await transaction.CommitAsync();

        return Ok(await ToDtoAsync(user));

        
    }


    // POST /api/admin/users/{id}/lock — hesabı süresiz kilitle (Admin açana kadar)
    [HttpPost("users/{id}/lock")]
    [ProducesResponseType(typeof(AdminUserDto), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(ValidationProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<AdminUserDto>> Lock(string id)
    {
        var user = await _userManager.FindByIdAsync(id);
        if (user is null)
        {
            return NotFound(new { message = "Kullanıcı bulunamadı." });
        }

        // Admin kendini kilitleyip sistemden atamasın
        if (user.Id == GetCurrentUserId())
        {
            ModelState.AddModelError("id", "Kendi hesabınızı kilitleyemezsiniz.");
            return ValidationProblem(ModelState);
        }

        // Kilit özelliği kapalı hesapta Identity kilit tarihini yazmaz; önce aç
        var enableResult = await _userManager.SetLockoutEnabledAsync(user, true);
        if (!enableResult.Succeeded)
        {
            return IdentityErrors(enableResult);
        }

        // 100 yıl sonrası = pratikte süresiz kilit (UTC, PostgreSQL timestamptz için)
        var lockResult = await _userManager.SetLockoutEndDateAsync(user, DateTimeOffset.UtcNow.AddYears(100));
        if (!lockResult.Succeeded)
        {
            return IdentityErrors(lockResult);
        }

        return Ok(await ToDtoAsync(user));
    }


    // POST /api/admin/users/{id}/unlock — kilidi aç (Admin kilidi veya 5 hatalı deneme kilidi)
    [HttpPost("users/{id}/unlock")]
    [ProducesResponseType(typeof(AdminUserDto), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(ValidationProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<AdminUserDto>> Unlock(string id)
    {
        var user = await _userManager.FindByIdAsync(id);
        if (user is null)
        {
            return NotFound(new { message = "Kullanıcı bulunamadı." });
        }

        // Zaten kilitli değilse yapılacak bir şey yok
        if (!await _userManager.IsLockedOutAsync(user))
        {
            ModelState.AddModelError("id", "Hesap zaten kilitli değil.");
            return ValidationProblem(ModelState);
        }

        // Kilit tarihini kaldır: hesap hemen giriş yapabilir hale gelir
        var unlockResult = await _userManager.SetLockoutEndDateAsync(user, null);
        if (!unlockResult.Succeeded)
        {
            return IdentityErrors(unlockResult);
        }

        // Hatalı deneme sayacını sıfırla (açılır açılmaz tek hatada yeniden kilitlenmesin)
        await _userManager.ResetAccessFailedCountAsync(user);

        return Ok(await ToDtoAsync(user));
    }




    // ---------- Yardımcılar ----------

    // Tek bir kullanıcıyı DTO'ya çevirir (rol değiştirme / kilitleme sonrası cevap için)
    private async Task<AdminUserDto> ToDtoAsync(ApplicationUser user)
    {
        // LockoutEnd gelecekteyse hesap şu an kilitli
        var isLocked = user.LockoutEnd.HasValue && user.LockoutEnd.Value > DateTimeOffset.UtcNow;

        return new AdminUserDto
        {
            Id = user.Id,
            UserName = user.UserName ?? string.Empty,
            Email = user.Email ?? string.Empty,
            FullName = user.FullName,
            Roles = await _userManager.GetRolesAsync(user),
            IsLocked = isLocked,
            LockoutEnd = isLocked ? user.LockoutEnd : null
        };
    }

    // İşlemi yapan Admin'in Id'si istemciden değil, doğrulanmış token'dan ("sub") okunur
    private string? GetCurrentUserId()
    {
        return User.FindFirst(JwtRegisteredClaimNames.Sub)?.Value;
    }

    // Identity hatalarını ModelState'e ekleyip standart 400 cevabı döner
    private ActionResult IdentityErrors(IdentityResult result)
    {
        foreach (var error in result.Errors)
        {
            ModelState.AddModelError(error.Code, error.Description);
        }

        return ValidationProblem(ModelState);
    }

}