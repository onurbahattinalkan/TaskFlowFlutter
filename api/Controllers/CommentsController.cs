using System.Linq.Expressions;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.JsonWebTokens;
using TaskFlowApi.Data;
using TaskFlowApi.Dtos.Comments;
using TaskFlowApi.Models;
using TaskFlowApi.Services;

namespace TaskFlowApi.Controllers;

// Adresler:
//   /api/tasks/{taskId}/comments  → görevin yorumlarını listele / yorum ekle
//   /api/comments/{id}            → yorum sil (sadece yazan kişi veya Admin)
// [Authorize] yazmaya gerek yok: varsayılan politika tüm uç noktalarda giriş istiyor.
// Ekip yetkileri: yorumları okumak ve yazmak için görevin ekibinde olmak gerekir
// (görev → proje → ekip). Sistem Admin'i her ekipte üye sayılır.

[ApiController]
[Route("api")]
public class CommentsController : ControllerBase
{
    private readonly AppDbContext _context;

    // Ekip içi yetki soruları (üye mi, lider mi, Admin mi) bu servise sorulur
    private readonly ITeamAuthorizationService _teamAuth;

    public CommentsController(AppDbContext context, ITeamAuthorizationService teamAuth)
    {
        _context = context;
        _teamAuth = teamAuth;
    }

    // Entity → DTO dönüşümü; yazanın adı için JOIN'i EF Core üretir
    private static readonly Expression<Func<Comment, CommentDto>> ToDto = c => new CommentDto
    {
        Id = c.Id,
        Text = c.Text,
        CreatedAt = c.CreatedAt,
        TaskItemId = c.TaskItemId,
        UserId = c.UserId,
        UserFullName = c.User.FullName
    };

    // GET /api/tasks/7/comments — sadece görevin ekibindeki üyeler (ve Admin)
    [HttpGet("tasks/{taskId:int}/comments")]
    [ProducesResponseType(typeof(IEnumerable<CommentDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<IEnumerable<CommentDto>>> GetByTask(int taskId)
    {
        var userId = GetCurrentUserId();
        if (userId is null) return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });

        // Görev yoksa boş liste yerine 404: "yorum yok" ile "görev yok" karışmasın
        var teamId = await GetTaskTeamIdAsync(taskId);
        if (teamId is null)
        {
            return NotFound(new { message = "Görev bulunamadı." });
        }

        if (!await _teamAuth.IsMemberAsync(userId, teamId.Value))
        {
            return Forbidden("Bu görevin ekibinde değilsiniz.");
        }

        // Sohbet gibi okunsun diye eskiden yeniye
        var comments = await _context.Comments
            .AsNoTracking()
            .Where(c => c.TaskItemId == taskId)
            .OrderBy(c => c.CreatedAt)
            .Select(ToDto)
            .ToListAsync();

        return Ok(comments);
    }

    // POST /api/tasks/7/comments — görevin ekibindeki üyeler yorum yazabilir
    [HttpPost("tasks/{taskId:int}/comments")]
    [ProducesResponseType(typeof(CommentDto), StatusCodes.Status201Created)]
    [ProducesResponseType(typeof(ValidationProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<CommentDto>> Create(int taskId, CommentCreateDto dto)
    {
        // Yazan kişi istemciden değil, doğrulanmış token'dan alınır
        var userId = GetCurrentUserId();
        if (userId is null)
        {
            return Unauthorized(new { message = "Kullanıcı bilgisi okunamadı." });
        }

        var teamId = await GetTaskTeamIdAsync(taskId);
        if (teamId is null)
        {
            return NotFound(new { message = "Görev bulunamadı." });
        }

        if (!await _teamAuth.IsMemberAsync(userId, teamId.Value))
        {
            return Forbidden("Sadece üyesi olduğunuz ekibin görevlerine yorum yazabilirsiniz.");
        }

        var comment = new Comment
        {
            Text = dto.Text.Trim(),
            TaskItemId = taskId,
            UserId = userId
        };

        _context.Comments.Add(comment);
        await _context.SaveChangesAsync();

        // 201 Created; Location başlığı görevin yorum listesini gösterir
        // (tek yorumu getiren ayrı bir uç nokta yok)
        var created = await _context.Comments
            .AsNoTracking()
            .Where(c => c.Id == comment.Id)
            .Select(ToDto)
            .FirstAsync();

        return CreatedAtAction(nameof(GetByTask), new { taskId }, created);
    }

    // DELETE /api/comments/12
    [HttpDelete("comments/{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(int id)
    {
        var comment = await _context.Comments.FindAsync(id);

        if (comment is null)
        {
            return NotFound(new { message = "Yorum bulunamadı." });
        }

        // Kimliği biliniyor ama yetkisi yoksa 403 (401 değil)
        var isOwner = comment.UserId == GetCurrentUserId();
        var isAdmin = User.IsInRole(AppRoles.Admin);

        if (!isOwner && !isAdmin)
        {
            return StatusCode(StatusCodes.Status403Forbidden,
                new { message = "Sadece kendi yorumunuzu silebilirsiniz." });
        }

        _context.Comments.Remove(comment);
        await _context.SaveChangesAsync();

        return NoContent();
    }

    // Token'daki "sub" claim'i = kullanıcının Id'si
    // (Program.cs'te MapInboundClaims = false olduğu için adı değişmeden gelir)
    private string? GetCurrentUserId()
    {
        return User.FindFirst(JwtRegisteredClaimNames.Sub)?.Value;
    }

    
    // Görevin ekip Id'si (görev → proje → ekip); görev yoksa null
    private Task<int?> GetTaskTeamIdAsync(int taskId)
    {
        return _context.Tasks
            .Where(t => t.Id == taskId)
            .Select(t => (int?)t.Project.TeamId)
            .FirstOrDefaultAsync();
    }

    // 403 + Türkçe mesaj (mobildeki ApiException "message" alanını okuyor)
    private ObjectResult Forbidden(string message)
    {
        return StatusCode(StatusCodes.Status403Forbidden, new { message });
    }
}