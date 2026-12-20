using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using TaskFlowApi.Models;

namespace TaskFlowApi.Data;

// Örnek veri (Zeynep, 8. hafta).
// Gösterimde ve testte boş ekranlar yerine gerçekçi veriyle çalışmak için:
// 5 demo kullanıcı, 3 ekip (Lider/Üye rolleriyle), 5 proje, farklı durumlarda görevler
// (bazılarının son tarihi geçmiş, bazıları atanmamış) ve yorumlar ekler.
//
// Ne zaman çalışır?
//   - SeedData:Enabled = true olmalı (appsettings.Development.json'da açık, appsettings.json'da kapalı)
//   - SeedData:DemoPassword user-secrets ile ayarlanmış olmalı (şifre depoya konmaz)
//   - Demo veri daha önce eklenmemiş olmalı (ilk demo kullanıcının ekip üyeliği yoksa)
// Var olan kayıtlara (kendi test verileriniz, admin hesabı) dokunmaz.
public static class DemoDataSeeder
{
    // Demo hesapların e-postası: kullanıcıadı@example.com (example.com gerçek kullanıcıya ait olmayan, ayrılmış bir alan adı)
    private const string EmailDomain = "example.com";

    public static async Task SeedAsync(IServiceProvider services, ILogger logger)
    {
        var configuration = services.GetRequiredService<IConfiguration>();

        // Açıkça istenmediyse hiçbir şey yapma
        if (!configuration.GetValue<bool>("SeedData:Enabled"))
        {
            return;
        }

        var password = configuration["SeedData:DemoPassword"];
        if (string.IsNullOrWhiteSpace(password))
        {
            logger.LogWarning("SeedData:DemoPassword ayarlı değil; örnek veri eklenmedi. user-secrets ile ayarlayın.");
            return;
        }

        var context = services.GetRequiredService<AppDbContext>();
        var userManager = services.GetRequiredService<UserManager<ApplicationUser>>();

        // Daha önce eklendiyse tekrar ekleme (uygulama her açılışta buraya gelir)
        var firstDemoEmail = $"elif.yilmaz@{EmailDomain}";
        if (await context.TeamMembers.AnyAsync(tm => tm.User.Email == firstDemoEmail))
        {
            logger.LogInformation("Örnek veri zaten var; tekrar eklenmedi.");
            return;
        }

        // ---------- 1) Demo kullanıcılar (hepsi "User" rolünde) ----------
        var elif = await EnsureUserAsync(userManager, "elif.yilmaz", "Elif Yılmaz", password, logger);
        var mert = await EnsureUserAsync(userManager, "mert.kaya", "Mert Kaya", password, logger);
        var ayse = await EnsureUserAsync(userManager, "ayse.demir", "Ayşe Demir", password, logger);
        var can = await EnsureUserAsync(userManager, "can.ozturk", "Can Öztürk", password, logger);
        var deniz = await EnsureUserAsync(userManager, "deniz.arslan", "Deniz Arslan", password, logger);

        // Biri oluşturulamadıysa (ör. şifre kurallara uymuyor) yarım veri ekleme
        if (elif is null || mert is null || ayse is null || can is null || deniz is null)
        {
            logger.LogError("Demo kullanıcılar oluşturulamadığı için örnek veri eklenmedi.");
            return;
        }

        // ---------- 2) Ekip: Mobil Programlama Grubu (Lider: Elif) ----------
        var mobileTeam = NewTeam("Mobil Programlama Grubu",
            "BLM4587 dönem projesi üzerinde çalışan öğrenci grubu.",
            createdDaysAgo: 40, leader: elif, mert, ayse);

        var video = NewProject(mobileTeam, "TaskFlow Tanıtım Videosu",
            "Haftalık ilerleme videosunun çekimi ve kurgusu.", startInDays: -10, endInDays: 5);

        var script = AddTask(video, "Video senaryosunu yaz", TaskItemStatus.Done,
            dueInDays: -6, assignee: elif, createdDaysAgo: 9,
            description: "Ekranların hangi sırayla gösterileceğini ve kimin anlatacağını belirle.");
        AddComment(script, mert, "Taslağı okudum, giriş kısmı biraz uzun olmuş.", daysAgo: 7);
        AddComment(script, elif, "Kısalttım, son hali Drive klasöründe.", daysAgo: 6);

        var recording = AddTask(video, "Emülatörde ekran kaydı al", TaskItemStatus.InProgress,
            dueInDays: 2, assignee: mert, createdDaysAgo: 8);
        AddComment(recording, ayse, "Tablet görünümünü de kaydedelim, farkı göstermek iyi olur.", daysAgo: 2);

        AddTask(video, "Videoyu kurgula ve Drive'a yükle", TaskItemStatus.Todo,
            dueInDays: 5, assignee: ayse, createdDaysAgo: 8);
        // Atanmamış ve son tarihsiz görev
        AddTask(video, "Kapak görseli hazırla", TaskItemStatus.Todo,
            dueInDays: null, assignee: null, createdDaysAgo: 3);

        var finalDemo = NewProject(mobileTeam, "Final Sunumu Hazırlığı",
            "2. sınıf içi gösterim için sunum ve demo senaryosu.", startInDays: 0, endInDays: 14);

        AddTask(finalDemo, "Demo hesaplarını hazırla", TaskItemStatus.InProgress,
            dueInDays: 3, assignee: elif, createdDaysAgo: 1);
        AddTask(finalDemo, "Sunum slaytlarını oluştur", TaskItemStatus.Todo,
            dueInDays: 10, assignee: ayse, createdDaysAgo: 1);
        // Son tarihi geçmiş görev (gecikmiş görünümü için)
        var questions = AddTask(finalDemo, "Olası soruları listele", TaskItemStatus.Todo,
            dueInDays: -1, assignee: mert, createdDaysAgo: 4);
        AddComment(questions, elif, "Bunu bugün bitirebilir miyiz?", daysAgo: 0);

        // ---------- 3) Ekip: Robotik Kulübü (Lider: Mert, Elif burada Üye) ----------
        var roboticsTeam = NewTeam("Robotik Kulübü",
            "Üniversite robotik kulübünün yarışma ekibi.",
            createdDaysAgo: 60, leader: mert, can, deniz, elif);

        var robot = NewProject(roboticsTeam, "Çizgi İzleyen Robot",
            "Yarışma için çizgi izleyen robotun tasarımı ve yazılımı.", startInDays: -30, endInDays: 20);

        AddTask(robot, "Motor sürücü kartını lehimle", TaskItemStatus.Done,
            dueInDays: -15, assignee: can, createdDaysAgo: 28);
        var sensors = AddTask(robot, "Sensör kalibrasyonu", TaskItemStatus.Done,
            dueInDays: -8, assignee: deniz, createdDaysAgo: 20);
        AddComment(sensors, can, "Siyah zeminde değerler kararsızdı, eşiği yükselttim.", daysAgo: 9);

        var pid = AddTask(robot, "PID katsayılarını ayarla", TaskItemStatus.InProgress,
            dueInDays: 4, assignee: mert, createdDaysAgo: 10,
            description: "Düz yolda ve virajlarda salınım olmadan en yüksek hızı bul.");
        AddComment(pid, deniz, "Viraj çıkışlarında hâlâ salınım var.", daysAgo: 3);
        AddComment(pid, mert, "Kd'yi biraz artırıp yeniden deneyeceğim.", daysAgo: 2);

        AddTask(robot, "Pil tutucuyu 3D yazıcıda bas", TaskItemStatus.Todo,
            dueInDays: -2, assignee: can, createdDaysAgo: 12);
        AddTask(robot, "Yarışma başvuru formunu doldur", TaskItemStatus.Todo,
            dueInDays: 12, assignee: elif, createdDaysAgo: 5);

        // Bitmiş proje: tüm görevleri "Tamamlandı"
        var stand = NewProject(roboticsTeam, "Kulüp Tanıtım Standı",
            "Kulüpler haftasındaki tanıtım standı.", startInDays: -25, endInDays: -18);

        AddTask(stand, "Afiş tasarla", TaskItemStatus.Done,
            dueInDays: -20, assignee: deniz, createdDaysAgo: 25);
        AddTask(stand, "Stant nöbet çizelgesini hazırla", TaskItemStatus.Done,
            dueInDays: -19, assignee: mert, createdDaysAgo: 24);

        // ---------- 4) Ekip: Kampüs Etkinlik Ekibi (Lider: Ayşe) ----------
        var eventTeam = NewTeam("Kampüs Etkinlik Ekibi",
            "Bahar şenliği organizasyonunu yürüten ekip.",
            createdDaysAgo: 20, leader: ayse, deniz);

        // Henüz başlamamış proje
        var festival = NewProject(eventTeam, "Bahar Şenliği Planı",
            "Konser, stantlar ve sponsorluk planlaması.", startInDays: 7, endInDays: 60);

        AddTask(festival, "Sponsor listesini çıkar", TaskItemStatus.InProgress,
            dueInDays: 14, assignee: ayse, createdDaysAgo: 6);
        AddTask(festival, "Sahne ekipmanı için teklif al", TaskItemStatus.Todo,
            dueInDays: 21, assignee: deniz, createdDaysAgo: 6);
        AddTask(festival, "Gönüllü başvuru formunu hazırla", TaskItemStatus.Todo,
            dueInDays: null, assignee: null, createdDaysAgo: 2);

        // ---------- 5) Kaydet ----------
        // Proje, görev ve yorumlar ekiplerin içine (navigation) eklendiği için
        // ekipleri eklemek yeterli; tek SaveChanges = tek transaction
        context.Teams.AddRange(mobileTeam, roboticsTeam, eventTeam);
        await context.SaveChangesAsync();

        logger.LogInformation(
            "Örnek veri eklendi: 5 kullanıcı, 3 ekip, 5 proje. Giriş: elif.yilmaz@{Domain} (şifre: SeedData:DemoPassword).",
            EmailDomain);
    }

    // ---------- Yardımcılar ----------

    // Kullanıcı varsa onu döndürür, yoksa oluşturup "User" rolü verir; hata olursa null
    private static async Task<ApplicationUser?> EnsureUserAsync(
        UserManager<ApplicationUser> userManager,
        string userName,
        string fullName,
        string password,
        ILogger logger)
    {
        var email = $"{userName}@{EmailDomain}";

        var user = await userManager.FindByEmailAsync(email);
        if (user is not null)
        {
            return user;
        }

        user = new ApplicationUser
        {
            UserName = userName,
            Email = email,
            FullName = fullName,
            EmailConfirmed = true
        };

        // Şifre kurallarına (en az 6 karakter, rakam ve küçük harf) uymazsa başarısız olur
        var result = await userManager.CreateAsync(user, password);
        if (!result.Succeeded)
        {
            var errors = string.Join(" ", result.Errors.Select(e => e.Description));
            logger.LogError("Demo kullanıcı oluşturulamadı ({Email}): {Errors}", email, errors);
            return null;
        }

        await userManager.AddToRoleAsync(user, AppRoles.User);
        return user;
    }

    // Ekip + üyelikleri; kurucu Lider, diğerleri Üye
    private static Team NewTeam(
        string name,
        string description,
        int createdDaysAgo,
        ApplicationUser leader,
        params ApplicationUser[] members)
    {
        var createdAt = DateTime.UtcNow.AddDays(-createdDaysAgo);

        var team = new Team
        {
            Name = name,
            Description = description,
            CreatedAt = createdAt
        };

        team.Members.Add(new TeamMember
        {
            UserId = leader.Id,
            TeamRole = TeamRoles.Leader,
            JoinedAt = createdAt
        });

        foreach (var member in members)
        {
            team.Members.Add(new TeamMember
            {
                UserId = member.Id,
                TeamRole = TeamRoles.Member,
                // Üyeler ekip kurulduktan bir gün sonra eklenmiş gibi
                JoinedAt = createdAt.AddDays(1)
            });
        }

        return team;
    }

    // Ekibe proje ekler; tarihler bugüne göre (ör. -10 = 10 gün önce)
    private static Project NewProject(
        Team team,
        string name,
        string description,
        int startInDays,
        int endInDays)
    {
        var project = new Project
        {
            Name = name,
            Description = description,
            StartDate = DaysFromToday(startInDays),
            EndDate = DaysFromToday(endInDays)
        };

        team.Projects.Add(project);
        return project;
    }

    // Projeye görev ekler; dueInDays null ise son tarih yok, assignee null ise atanmamış
    private static TaskItem AddTask(
        Project project,
        string title,
        TaskItemStatus status,
        int? dueInDays,
        ApplicationUser? assignee,
        int createdDaysAgo,
        string? description = null)
    {
        var task = new TaskItem
        {
            Title = title,
            Description = description,
            Status = status,
            DueDate = dueInDays.HasValue ? DaysFromToday(dueInDays.Value) : null,
            AssignedUserId = assignee?.Id,
            CreatedAt = DateTime.UtcNow.AddDays(-createdDaysAgo)
        };

        project.Tasks.Add(task);
        return task;
    }

    // Göreve yorum ekler (daysAgo: kaç gün önce yazılmış)
    private static void AddComment(TaskItem task, ApplicationUser user, string text, int daysAgo)
    {
        task.Comments.Add(new Comment
        {
            Text = text,
            UserId = user.Id,
            CreatedAt = DateTime.UtcNow.AddDays(-daysAgo)
        });
    }

    // Bugünün tarihine gün ekler (sadece tarih, saat yok)
    private static DateOnly DaysFromToday(int days)
    {
        return DateOnly.FromDateTime(DateTime.UtcNow).AddDays(days);
    }
}
