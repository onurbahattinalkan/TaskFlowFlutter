namespace TaskFlowApi.Dtos.Profile;

// GET /api/profile cevabı: Profil ekranının ihtiyacı olan her şey tek istekte
public class ProfileDto
{
    public string UserId { get; set; } = string.Empty;
    public string UserName { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;
    public string FullName { get; set; } = string.Empty;

    // Sistem rolleri (Admin / User)
    public IList<string> Roles { get; set; } = new List<string>();

    // Üyesi olduğu ekip sayısı ve bunların kaçında lider olduğu
    public int TeamCount { get; set; }
    public int LeaderTeamCount { get; set; }

    // Bu kullanıcıya atanmış görevler (bitmemişler önce, son tarihe göre)
    public List<AssignedTaskDto> AssignedTasks { get; set; } = new();
}
