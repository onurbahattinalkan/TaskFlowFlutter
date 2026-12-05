// API → mobil

namespace TaskFlowApi.Dtos.Admin;

// GET /api/admin/users cevabındaki her bir kullanıcı.
// Entity yerine DTO: şifre hash'i gibi alanlar dışarı çıkmasın.
public class AdminUserDto
{
    public string Id { get; set; } = string.Empty;
    public string UserName { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;
    public string FullName { get; set; } = string.Empty;

    // Sistem rolleri (Admin / User)
    public IList<string> Roles { get; set; } = new List<string>();

    // Hesap şu an kilitli mi? (Admin kilidi veya 5 hatalı deneme)
    public bool IsLocked { get; set; }

    // Kilit ne zamana kadar sürüyor; kilitli değilse null
    public DateTimeOffset? LockoutEnd { get; set; }
}