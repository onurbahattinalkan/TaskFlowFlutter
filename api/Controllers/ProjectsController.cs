using System.Linq.Expressions;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.JsonWebTokens;
using TaskFlowApi.Data;
using TaskFlowApi.Dtos.Projects;
using TaskFlowApi.Models;
using TaskFlowApi.Services;

namespace TaskFlowApi.Controllers;

// Adres: /api/projects
// [Authorize] yazmaya gerek yok: varsayılan politika tüm uç noktalarda giriş istiyor.
// Ekip yetkileri:
//   listeleme / görüntüleme / ekleme → ekibin üyesi olmak yeterli
//   düzenleme / silme               → ekibin lideri olmak gerekir
//   Sistem Admin'i her ekipte lider sayılır (TeamAuthorizationService).

[ApiController]
[Route("api/[controller]")]
public class ProjectsController : ControllerBase
{
    private readonly AppDbContext _context;

   // Ekip içi yetki soruları (üye mi, lider mi, Admin mi) bu servise sorulur
    private readonly ITeamAuthorizationService _teamAuth;

    public ProjectsController(AppDbContext context, ITeamAuthorizationService teamAuth)
    {
        _context = context;
        _teamAuth = teamAuth;
    }

    // Entity → DTO dönüşümü; EF Core bunu SQL'e çevirir
    // (ekip adı için JOIN, görev sayısı için COUNT)
    private static readonly Expression<Func<Project, ProjectDto>> ToDto = p => new ProjectDto
    {
        Id = p.Id,
        Name = p.Name,
        Description = p.Description,
        StartDate = p.StartDate,
        EndDate = p.EndDate,
        TeamId = p.TeamId,
        TeamName = p.Team.Name,
        TaskCount = p.Tasks.Count
    };


    // GET /api/projects  veya  /api/projects?teamId=3
    // Admin tüm projeleri, diğerleri sadece üyesi olduğu ekiplerin projelerini görür.
    [HttpGet]
    [ProducesResponseType(typeof(IEnumerable<ProjectDto>), StatusCodes.Status200OK)]
    public async Task<ActionResult<IEnumerable<ProjectDto>>> GetAll([FromQuery] int? teamId)
    {
        // Token'da kullanıcı Id'si yoksa (normalde olmaz) 401
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Sadece okuma: değişiklik takibine gerek yok
        var query = _context.Projects.AsNoTracking();

        // Admin değilse: projenin ekibinde bu kullanıcının üyeliği olmalı.
        // EF Core bunu WHERE EXISTS (...TeamMembers...) olarak tek sorguda çalıştırır.
        if (!await _teamAuth.IsAdminAsync(userId))
        {
            query = query.Where(p => p.Team.Members.Any(m => m.UserId == userId));
        }

        // Ekip filtresi verildiyse uygula
        // (üyesi olmadığı ekibin Id'si verilirse yukarıdaki filtre yüzünden boş liste döner)
        if (teamId.HasValue)
        {
            query = query.Where(p => p.TeamId == teamId.Value);
        }

        var projects = await query
            .OrderBy(p => p.Name)
            .Select(ToDto)
            .ToListAsync();

        return Ok(projects);
    }

    // GET /api/projects/5 — sadece projenin ekibindeki üyeler (ve Admin)
    [HttpGet("{id:int}")]
    [ProducesResponseType(typeof(ProjectDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<ProjectDto>> GetById(int id)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Önce proje var mı (404), sonra yetki var mı (403)
        var teamId = await GetProjectTeamIdAsync(id);
        if (teamId is null)
        {
            return NotFound(new { message = "Proje bulunamadı." });
        }

        // Projeyi sadece ekibin üyeleri görebilir
        if (!await _teamAuth.IsMemberAsync(userId, teamId.Value))
        {
            return Forbidden("Bu projenin ekibinde değilsiniz.");
        }

        return Ok(await FindDtoAsync(id));
    }

    // POST /api/projects — sadece üyesi olunan ekibe proje eklenebilir
    [HttpPost]
    [ProducesResponseType(typeof(ProjectDto), StatusCodes.Status201Created)]
    [ProducesResponseType(typeof(ValidationProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    public async Task<ActionResult<ProjectDto>> Create(ProjectCreateDto dto)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Olmayan ekibe proje eklenmesin (yoksa veritabanı hatası → 500 olurdu)
        if (!await _context.Teams.AnyAsync(t => t.Id == dto.TeamId))
        {
            ModelState.AddModelError(nameof(dto.TeamId), "Seçilen ekip bulunamadı.");
            return ValidationProblem(ModelState);
        }

        // Başkasının ekibine proje eklenemesin (Admin her ekipte üye sayılır)
        if (!await _teamAuth.IsMemberAsync(userId, dto.TeamId))
        {
            return Forbidden("Sadece üyesi olduğunuz ekibe proje ekleyebilirsiniz.");
        }

        // DTO'dan yeni entity; Id'yi veritabanı üretir
        var project = new Project
        {
            Name = dto.Name.Trim(),
            Description = NormalizeDescription(dto.Description),
            StartDate = dto.StartDate,
            EndDate = dto.EndDate,
            TeamId = dto.TeamId
        };

        _context.Projects.Add(project);
        await _context.SaveChangesAsync();

        // 201 Created + Location: /api/projects/{yeniId}
        var created = await FindDtoAsync(project.Id);
        return CreatedAtAction(nameof(GetById), new { id = project.Id }, created);
    }

    // PUT /api/projects/5 — sadece ekip lideri (veya Admin)
    [HttpPut("{id:int}")]
    [ProducesResponseType(typeof(ProjectDto), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(ValidationProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<ProjectDto>> Update(int id, ProjectUpdateDto dto)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Güncellenecek kayıt takip edilerek çekilir (AsNoTracking yok)
        var project = await _context.Projects.FindAsync(id);

        if (project is null)
        {
            return NotFound(new { message = "Proje bulunamadı." });
        }

        // Projenin ekibi zaten elimizde: ayrıca sorgulamaya gerek yok
        if (!await _teamAuth.IsLeaderAsync(userId, project.TeamId))
        {
            return Forbidden("Projeyi düzenlemek için ekip lideri olmalısınız.");
        }

        // Sadece izin verilen alanlar güncellenir; TeamId değişmez
        project.Name = dto.Name.Trim();
        project.Description = NormalizeDescription(dto.Description);
        project.StartDate = dto.StartDate;
        project.EndDate = dto.EndDate;

        // EF değişen alanları kendisi bulur ve UPDATE üretir
        await _context.SaveChangesAsync();

        return Ok(await FindDtoAsync(id));
    }

    // DELETE /api/projects/5 — sadece ekip lideri (veya Admin)
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(int id)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        var project = await _context.Projects.FindAsync(id);

        if (project is null)
        {
            return NotFound(new { message = "Proje bulunamadı." });
        }

        if (!await _teamAuth.IsLeaderAsync(userId, project.TeamId))
        {
            return Forbidden("Projeyi silmek için ekip lideri olmalısınız.");
        }

        // Cascade ayarı sayesinde görevler ve yorumları da silinir
        _context.Projects.Remove(project);
        await _context.SaveChangesAsync();

        return NoContent();
    }

    // Tek projeyi DTO olarak getirir; yoksa null
    private Task<ProjectDto?> FindDtoAsync(int id)
    {
        return _context.Projects
            .AsNoTracking()
            .Where(p => p.Id == id)
            .Select(ToDto)
            .FirstOrDefaultAsync();
    }

    // Boş veya sadece boşluk olan açıklamayı null olarak sakla
    private static string? NormalizeDescription(string? description)
    {
        return string.IsNullOrWhiteSpace(description) ? null : description.Trim();
    }


    
    // Projenin ekip Id'si; proje yoksa null.
    // (int?) dönüşümü: proje bulunamazsa 0 yerine null gelsin diye.
    private Task<int?> GetProjectTeamIdAsync(int projectId)
    {
        return _context.Projects
            .Where(p => p.Id == projectId)
            .Select(p => (int?)p.TeamId)
            .FirstOrDefaultAsync();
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