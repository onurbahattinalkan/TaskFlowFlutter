using System.Linq.Expressions;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.JsonWebTokens;
using TaskFlowApi.Data;
using TaskFlowApi.Dtos.Tasks;
using TaskFlowApi.Models;
using TaskFlowApi.Services;

namespace TaskFlowApi.Controllers;

// Adresler:
//   /api/projects/{projectId}/tasks  → projenin görevlerini listele / projeye görev ekle
//   /api/tasks/{id}                  → tek görev: getir / güncelle / sil
//   /api/tasks/{id}/status           → sadece durumu değiştir (Kanban)
// [Authorize] yazmaya gerek yok: varsayılan politika tüm uç noktalarda giriş istiyor.
// Ekip yetkileri:
//   listeleme / görüntüleme / ekleme / düzenleme / durum → ekibin üyesi olmak yeterli
//   silme                                              → ekibin lideri olmak gerekir
//   atanan kişi (varsa) projenin ekibinin üyesi olmalı (değilse 400)
//   Sistem Admin'i her ekipte lider sayılır (TeamAuthorizationService).

[ApiController]
[Route("api")]
public class TasksController : ControllerBase
{
    private readonly AppDbContext _context;

    // Ekip içi yetki soruları (üye mi, lider mi, Admin mi) bu servise sorulur
    private readonly ITeamAuthorizationService _teamAuth;

    public TasksController(AppDbContext context, ITeamAuthorizationService teamAuth)
    {
        _context = context;
        _teamAuth = teamAuth;
    }

    // Entity → DTO dönüşümü; EF Core bunu SQL'e çevirir
    // (atanan kişinin adı için LEFT JOIN, yorum sayısı için COUNT)
    private static readonly Expression<Func<TaskItem, TaskDto>> ToDto = t => new TaskDto
    {
        Id = t.Id,
        Title = t.Title,
        Description = t.Description,
        Status = t.Status,
        DueDate = t.DueDate,
        CreatedAt = t.CreatedAt,
        ProjectId = t.ProjectId,
        AssignedUserId = t.AssignedUserId,
        // Görev atanmamış olabilir
        AssignedUserName = t.AssignedUser != null ? t.AssignedUser.FullName : null,
        CommentCount = t.Comments.Count
    };

    // GET /api/projects/5/tasks — sadece projenin ekibindeki üyeler (ve Admin)
    [HttpGet("projects/{projectId:int}/tasks")]
    [ProducesResponseType(typeof(IEnumerable<TaskDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<IEnumerable<TaskDto>>> GetByProject(int projectId)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Proje yoksa boş liste yerine 404: "görev yok" ile "proje yok" karışmasın
        var teamId = await GetProjectTeamIdAsync(projectId);
        if (teamId is null)
        {
            return NotFound(new { message = "Proje bulunamadı." });
        }

        // Görevleri sadece projenin ekibindekiler görebilir
        if (!await _teamAuth.IsMemberAsync(userId, teamId.Value))
        {
            return Forbidden("Bu projenin ekibinde değilsiniz.");
        }

        var tasks = await _context.Tasks
            .AsNoTracking()
            .Where(t => t.ProjectId == projectId)
            .OrderBy(t => t.CreatedAt)
            .Select(ToDto)
            .ToListAsync();

        return Ok(tasks);
    }

    // GET /api/tasks/7 — sadece görevin ekibindeki üyeler (ve Admin)
    [HttpGet("tasks/{id:int}")]
    [ProducesResponseType(typeof(TaskDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<TaskDto>> GetById(int id)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Görev → proje → ekip; görev yoksa null
        var teamId = await GetTaskTeamIdAsync(id);
        if (teamId is null)
        {
            return NotFound(new { message = "Görev bulunamadı." });
        }

        if (!await _teamAuth.IsMemberAsync(userId, teamId.Value))
        {
            return Forbidden("Bu görevin ekibinde değilsiniz.");
        }

        return Ok(await FindDtoAsync(id));
    }

    // POST /api/projects/5/tasks — projenin ekibindeki üyeler görev ekleyebilir
    [HttpPost("projects/{projectId:int}/tasks")]
    [ProducesResponseType(typeof(TaskDto), StatusCodes.Status201Created)]
    [ProducesResponseType(typeof(ValidationProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<TaskDto>> Create(int projectId, TaskCreateDto dto)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Olmayan projeye görev eklenmesin (yoksa veritabanı hatası → 500 olurdu)
        var teamId = await GetProjectTeamIdAsync(projectId);
        if (teamId is null)
        {
            return NotFound(new { message = "Proje bulunamadı." });
        }

        // Önce yetki: ekip dışındaki biri "atanan kişi ekipte mi" bilgisini öğrenemesin
        if (!await _teamAuth.IsMemberAsync(userId, teamId.Value))
        {
            return Forbidden("Sadece üyesi olduğunuz ekibin projelerine görev ekleyebilirsiniz.");
        }

        // Atanan kişi (varsa) bu ekibin üyesi olmalı → değilse alan hatası (400)
        var assignedUserId = NormalizeUserId(dto.AssignedUserId);
        if (!await IsTeamMemberAsync(assignedUserId, teamId.Value))
        {
            ModelState.AddModelError(nameof(dto.AssignedUserId), "Atanan kişi bu projenin ekibinde değil.");
            return ValidationProblem(ModelState);
        }

        // DTO'dan yeni entity; Id ve CreatedAt'i sistem üretir
        var task = new TaskItem
        {
            Title = dto.Title.Trim(),
            Description = NormalizeDescription(dto.Description),
            Status = dto.Status,
            DueDate = dto.DueDate,
            ProjectId = projectId,
            AssignedUserId = assignedUserId
        };

        _context.Tasks.Add(task);
        await _context.SaveChangesAsync();

        // 201 Created + Location: /api/tasks/{yeniId}
        var created = await FindDtoAsync(task.Id);
        return CreatedAtAction(nameof(GetById), new { id = task.Id }, created);
    }

    // PUT /api/tasks/7 — görevin ekibindeki üyeler düzenleyebilir (tüm alanlar güncellenir)
    [HttpPut("tasks/{id:int}")]
    [ProducesResponseType(typeof(TaskDto), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(ValidationProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<TaskDto>> Update(int id, TaskUpdateDto dto)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Görev, projesiyle birlikte (JOIN) ve takip edilerek çekilir:
        // ekip Id'si projede, güncelleme için de görevin takip edilmesi gerekiyor
        var task = await _context.Tasks
            .Include(t => t.Project)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (task is null)
        {
            return NotFound(new { message = "Görev bulunamadı." });
        }

        var teamId = task.Project.TeamId;

        if (!await _teamAuth.IsMemberAsync(userId, teamId))
        {
            return Forbidden("Sadece üyesi olduğunuz ekibin görevlerini düzenleyebilirsiniz.");
        }

        // Atanan kişi (varsa) bu ekibin üyesi olmalı → değilse alan hatası (400)
        var assignedUserId = NormalizeUserId(dto.AssignedUserId);
        if (!await IsTeamMemberAsync(assignedUserId, teamId))
        {
            ModelState.AddModelError(nameof(dto.AssignedUserId), "Atanan kişi bu projenin ekibinde değil.");
            return ValidationProblem(ModelState);
        }

        // Sadece izin verilen alanlar; ProjectId ve CreatedAt değişmez
        task.Title = dto.Title.Trim();
        task.Description = NormalizeDescription(dto.Description);
        // [Required] sayesinde buraya gelindiyse Status doludur
        task.Status = dto.Status!.Value;
        task.DueDate = dto.DueDate;
        task.AssignedUserId = assignedUserId;

        await _context.SaveChangesAsync();

        return Ok(await FindDtoAsync(id));
    }

    // PATCH /api/tasks/7/status — sadece durum (Kanban sürükle-bırak); ekip üyeleri
    [HttpPatch("tasks/{id:int}/status")]
    [ProducesResponseType(typeof(TaskDto), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(ValidationProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<TaskDto>> UpdateStatus(int id, TaskStatusUpdateDto dto)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        var task = await _context.Tasks
            .Include(t => t.Project)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (task is null)
        {
            return NotFound(new { message = "Görev bulunamadı." });
        }

        if (!await _teamAuth.IsMemberAsync(userId, task.Project.TeamId))
        {
            return Forbidden("Sadece üyesi olduğunuz ekibin görevlerini taşıyabilirsiniz.");
        }

        // Diğer alanlara dokunulmaz; EF sadece Status sütunu için UPDATE üretir
        task.Status = dto.Status!.Value;
        await _context.SaveChangesAsync();

        return Ok(await FindDtoAsync(id));
    }

    // DELETE /api/tasks/7 — sadece ekip lideri (veya Admin)
    [HttpDelete("tasks/{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(int id)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Ekip Id'si projede olduğu için görev projesiyle birlikte çekilir
        var task = await _context.Tasks
            .Include(t => t.Project)
            .FirstOrDefaultAsync(t => t.Id == id);

        if (task is null)
        {
            return NotFound(new { message = "Görev bulunamadı." });
        }

        // Silme geri alınamaz: sadece lider
        if (!await _teamAuth.IsLeaderAsync(userId, task.Project.TeamId))
        {
            return Forbidden("Görevi silmek için ekip lideri olmalısınız.");
        }

        // Cascade ayarı sayesinde görevin yorumları da silinir
        _context.Tasks.Remove(task);
        await _context.SaveChangesAsync();

        return NoContent();
    }

    // Tek görevi DTO olarak getirir; yoksa null
    private Task<TaskDto?> FindDtoAsync(int id)
    {
        return _context.Tasks
            .AsNoTracking()
            .Where(t => t.Id == id)
            .Select(ToDto)
            .FirstOrDefaultAsync();
    }

    

    // Boş veya sadece boşluk olan açıklamayı null olarak sakla
    private static string? NormalizeDescription(string? description)
    {
        return string.IsNullOrWhiteSpace(description) ? null : description.Trim();
    }

    // Mobil atamayı kaldırırken "" gönderebilir; bunu "atanmamış" (null) say
    private static string? NormalizeUserId(string? userId)
    {
        return string.IsNullOrWhiteSpace(userId) ? null : userId.Trim();
    }

    
    // Projenin ekip Id'si; proje yoksa null.
    // (/api/projects/{projectId}/tasks adreslerinde kullanılır)
    private Task<int?> GetProjectTeamIdAsync(int projectId)
    {
        return _context.Projects
            .Where(p => p.Id == projectId)
            .Select(p => (int?)p.TeamId)
            .FirstOrDefaultAsync();
    }

    // Görevin ekip Id'si (görev → proje → ekip); görev yoksa null.
    // EF Core Tasks ile Projects'i JOIN'leyip tek sorguda getirir.
    private Task<int?> GetTaskTeamIdAsync(int taskId)
    {
        return _context.Tasks
            .Where(t => t.Id == taskId)
            .Select(t => (int?)t.Project.TeamId)
            .FirstOrDefaultAsync();
    }

    // Atanan kişi kontrolü: atama yoksa (null) geçerli,
    // varsa kişi bu ekibin gerçek üyesi olmalı (Admin istisnası yok)
    private async Task<bool> IsTeamMemberAsync(string? userId, int teamId)
    {
        if (userId is null)
        {
            return true;
        }

        return await _context.TeamMembers
            .AnyAsync(tm => tm.TeamId == teamId && tm.UserId == userId);
    }

    // Kullanıcı Id'si istemciden değil, doğrulanmış token'dan ("sub") okunur
    private string? GetCurrentUserId()
    {
        return User.FindFirst(JwtRegisteredClaimNames.Sub)?.Value;
    }

    // 403 + Türkçe mesaj (mobildeki ApiException "message" alanını okuyor)
    private ObjectResult Forbidden(string message)
    {
        return StatusCode(StatusCodes.Status403Forbidden, new { message });
    }
}