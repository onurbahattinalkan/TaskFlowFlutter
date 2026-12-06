using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.JsonWebTokens;
using TaskFlowApi.Data;
using TaskFlowApi.Dtos.Profile;
using TaskFlowApi.Models;

namespace TaskFlowApi.Controllers;

// Adres: /api/profile
// [Authorize] yazmaya gerek yok: varsayılan politika tüm uç noktalarda giriş istiyor.
// Hangi kullanıcının profili olduğu istemciden değil, token'dan ("sub") okunur:
// başkasının profilini istemek mümkün değil.
[ApiController]
[Route("api/[controller]")]
public class ProfileController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly UserManager<ApplicationUser> _userManager;

    public ProfileController(AppDbContext context, UserManager<ApplicationUser> userManager)
    {
        _context = context;
        _userManager = userManager;
    }

    // GET /api/profile — kullanıcı bilgileri + ekip sayıları + bana atanan görevler
    [HttpGet]
    [ProducesResponseType(typeof(ProfileDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<ProfileDto>> Get()
    {
        var userId = User.FindFirst(JwtRegisteredClaimNames.Sub)?.Value;
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // /api/auth/me token'dan okur; burada veritabanından okuyoruz,
        // böylece rol değişikliği gibi güncel bilgiler de görünür
        var user = await _userManager.FindByIdAsync(userId);
        if (user is null) return Unauthorized(new { message = "Kullanıcı bulunamadı." });

        // Ekip üyelikleri: toplam ve lider olunanlar (tek sorguda iki sayı)
        var memberships = await _context.TeamMembers
            .AsNoTracking()
            .Where(tm => tm.UserId == userId)
            .Select(tm => tm.TeamRole)
            .ToListAsync();

        // Atanan görevler; proje ve ekip adı için JOIN'i EF Core üretir.
        // Sıralama: bitmemişler önce → son tarihi olanlar önce, en yakın tarih üstte
        // → aynıysa en eski eklenen üstte
        var tasks = await _context.Tasks
            .AsNoTracking()
            .Where(t => t.AssignedUserId == userId)
            .OrderBy(t => t.Status == TaskItemStatus.Done)
            .ThenBy(t => t.DueDate == null)
            .ThenBy(t => t.DueDate)
            .ThenBy(t => t.CreatedAt)
            .Select(t => new AssignedTaskDto
            {
                Id = t.Id,
                Title = t.Title,
                Status = t.Status,
                DueDate = t.DueDate,
                ProjectId = t.ProjectId,
                ProjectName = t.Project.Name,
                TeamName = t.Project.Team.Name,
                CommentCount = t.Comments.Count
            })
            .ToListAsync();

        return Ok(new ProfileDto
        {
            UserId = user.Id,
            UserName = user.UserName ?? string.Empty,
            Email = user.Email ?? string.Empty,
            FullName = user.FullName,
            Roles = await _userManager.GetRolesAsync(user),
            TeamCount = memberships.Count,
            LeaderTeamCount = memberships.Count(role => role == TeamRoles.Leader),
            AssignedTasks = tasks
        });
    }
}
