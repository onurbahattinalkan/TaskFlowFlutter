using TaskFlowApi.Models;

namespace TaskFlowApi.Dtos.Profile;

// Profil ekranındaki "bana atanan görevler" listesinin bir satırı.
// TaskDto'dan farkı: görev farklı projelerden geldiği için
// proje ve ekip adı da var (ekranda "hangi projenin görevi" yazsın).
public class AssignedTaskDto
{
    public int Id { get; set; }
    public string Title { get; set; } = string.Empty;

    // JSON'da sayı: 0 Yapılacak, 1 Devam Ediyor, 2 Tamamlandı
    public TaskItemStatus Status { get; set; }

    public DateOnly? DueDate { get; set; }

    // Göreve dokununca Görev Detayı açılır; adres /projects/{projectId}/tasks/{id}
    public int ProjectId { get; set; }
    public string ProjectName { get; set; } = string.Empty;
    public string TeamName { get; set; } = string.Empty;

    public int CommentCount { get; set; }
}
