// mobil → API

using System.ComponentModel.DataAnnotations;

namespace TaskFlowApi.Dtos.Admin;

// PUT /api/admin/users/{id}/role gövdesi.
// Kullanıcının sistem rolü bununla değiştirilir (eski rolü kaldırılır).
public class SetRoleDto
{
    [Required(ErrorMessage = "Rol zorunludur.")]
    // Sadece tanımlı iki rolden biri kabul edilir
    [RegularExpression("^(Admin|User)$", ErrorMessage = "Rol 'Admin' veya 'User' olmalıdır.")]
    public string Role { get; set; } = string.Empty;
}