using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using TaskFlowApi.Data;
using TaskFlowApi.Dtos.Admin;
using TaskFlowApi.Models;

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
}