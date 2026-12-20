# TaskFlow Mobil — Ekip, Proje ve Görev Yönetimi Uygulaması

BLM4587 IOS İle Mobil Uygulama Geliştirme I (Flutter) dersi (2026–2027 Güz) dönem projesi.

TaskFlow Mobil, BLM4581 Ağ Tabanlı Teknolojiler dersinde geliştirdiğimiz TaskFlow proje yönetim platformunun mobil uygulamasıdır. Küçük ekiplerin bir ekip kurup projelerini ve görevlerini telefondan, Kanban mantığıyla (Yapılacak / Devam Ediyor / Tamamlandı) takip edebilmesini sağlar. Proje iki parçadan oluşur: JWT ile korunan bir ASP.NET Core Web API (`/api`) ve bu API'yi kullanan Flutter mobil uygulaması (`/mobile`). Mobil uygulama veritabanına doğrudan bağlanmaz; tüm verilere kendi API'miz üzerinden erişir.

## Grup

| Ad Soyad | Öğrenci No | GitHub | Liderlik |
|---|---|---|---|
| Zeynep AKÇAY | 23291339 | [@zeynepakcayy](https://github.com/zeynepakcayy) | 1–4. haftalar |
| Onur Bahattin ALKAN | 22290551 | [@onurbahattinalkan](https://github.com/onurbahattinalkan) | 5–9. haftalar |


Drive : [Drive Linki](https://drive.google.com/drive/folders/1J-nBVuNJjbbXoWNjXyxTSjJVFgmwA_sS)

## Özellikler

Roller: **Yönetici (Admin)** ve **Kullanıcı (User)** (ASP.NET Identity + JWT). Ekip içinde: **Lider** ve **Üye**.

- [ ] Kayıt olma, e-posta + şifre ile giriş (JWT), oturumun cihazda güvenli saklanması, çıkış
- [ ] Ekip oluşturma, ekibe üye ekleme, liderliği devretme
- [ ] Proje ekleme, listeleme, düzenleme, silme (tam CRUD)
- [ ] Görev oluşturma, kişiye atama, son tarih belirleme, silme (tam CRUD)
- [ ] Kanban panosu ve görev durumunu değiştirme
- [ ] Görevlere yorum ekleme ve yorumları görüntüleme
- [ ] Profil ekranı (bana atanan görevler)
- [ ] Görevlerde arama ve filtreleme
- [ ] Yönetim paneli – yalnızca Admin (kullanıcılar, rol atama, hesap kilitleme, ekip ve proje yönetimi)
- [ ] Mobilde ve API'de form doğrulama
- [ ] Telefon ve tablet ekranlarına uyumlu arayüz

> Tamamlanan özellikler geliştikçe işaretlenecektir.

## Teknolojiler

**Web API (`/api`)**
- ASP.NET Core **Web API** (.NET 10)
- Entity Framework Core + Npgsql, code-first migration
- **PostgreSQL**
- ASP.NET Core Identity + **JWT Bearer**
- Swagger (OpenAPI)
- DTO + DataAnnotations ile veri doğrulama

**Mobil (`/mobile`)**
- **Flutter** (Dart), hedef platform: Android
- `dio` (HTTP + JWT interceptor), `provider` (durum yönetimi), `go_router` (gezinme)
- `flutter_secure_storage` (token saklama), `jwt_decoder` (rol okuma), `intl` (tarih biçimleri)

## Veritabanı Tabloları

| Tablo | İçerik | İlişkiler |
|---|---|---|
| Users | Identity kullanıcıları (roller Identity rol tablolarında) | TeamMembers, Tasks, Comments |
| Teams | Ekip adı, açıklama, oluşturulma tarihi | TeamMembers (1-N), Projects (1-N) |
| TeamMembers | Kullanıcı–ekip bağlantısı, ekip içi rol (Lider/Üye) | Users, Teams |
| Projects | Proje adı, açıklama, tarihler; bir ekibe aittir | Teams, Tasks (1-N) |
| Tasks | Başlık, açıklama, durum, atanan kişi, son tarih | Projects, Users, Comments (1-N) |
| Comments | Görev yorumları: metin, yazan kullanıcı, tarih | Tasks, Users |

## Kurulum ve Çalıştırma

### Gereksinimler

- [.NET 10 SDK](https://dotnet.microsoft.com/download)
- [PostgreSQL](https://www.postgresql.org/download/)
- `dotnet-ef` aracı:

```bash
dotnet tool install --global dotnet-ef
```

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (TaskFlow Mobil: sürüm eklenecek)
- Android Studio ve Android emülatör

### 1. Depoyu klonlayın

```bash
git clone https://github.com/onurbahattinalkan/TaskFlowFlutter.git
cd TaskFlowFlutter
```

### 2. Veritabanını hazırlayın

PostgreSQL'de boş bir veritabanı oluşturun:

```sql
CREATE DATABASE taskflow_mobile;
```

### 3. Bağlantı dizesini user-secrets ile tanımlayın

Gizli bilgiler (veritabanı şifresi, bağlantı dizesi, JWT anahtarı) depoya konmaz; `user-secrets` kullanılır.

```bash
cd api
dotnet user-secrets init
dotnet user-secrets set "ConnectionStrings:DefaultConnection" "Host=localhost;Port=5432;Database=taskflow_mobile;Username=KULLANICI;Password=SIFRE"
```

> `KULLANICI` ve `SIFRE` değerlerini kendi PostgreSQL bilgilerinizle değiştirin. JWT ve yönetici hesabı için gereken diğer anahtarlar eklenecektir.

### 4. Migration'ları uygulayın

```bash
dotnet ef database update
```

Bu komut tüm tabloları oluşturur. (Yeni migration eklemek için: `dotnet ef migrations add MigrationAdi`)

### 5. API'yi çalıştırın

```bash
dotnet run
```

API varsayılan olarak `http://localhost:PORT` adresinde açılır. Swagger arayüzü: `http://localhost:PORT/swagger`

### 6. Mobil uygulamayı çalıştırın

Yeni bir terminalde:

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:PORT
```

> Android emülatörde bilgisayarın `localhost` adresi `10.0.2.2` olarak görünür. `PORT` yerine API'nin çalıştığı portu yazın.

### Varsayılan hesaplar ve örnek veri

Şifreler depoya konmaz; hepsi `user-secrets` ile tanımlanır. API her açılışta rolleri, Admin hesabını ve (istenirse) örnek veriyi oluşturur; var olan kayıtlara dokunmaz.

**Yönetici (Admin) hesabı:**

```bash
cd api
dotnet user-secrets set "AdminUser:Email" "admin@example.com"
dotnet user-secrets set "AdminUser:UserName" "admin"
dotnet user-secrets set "AdminUser:FullName" "Sistem Yöneticisi"
dotnet user-secrets set "AdminUser:Password" "SIFRE"
```

**Örnek veri (seed):** Development ortamında açıktır (`appsettings.Development.json` → `SeedData:Enabled = true`). Demo hesapların ortak şifresini tanımlamak yeterli:

```bash
dotnet user-secrets set "SeedData:DemoPassword" "SIFRE"
```

> Şifre kuralları: en az 6 karakter, en az bir rakam ve bir küçük harf.

API açıldığında 5 demo kullanıcı, 3 ekip, 5 proje, farklı durumlarda görevler (son tarihi geçmiş ve atanmamış olanlar dahil) ve yorumlar eklenir. Tüm demo hesapların şifresi `SeedData:DemoPassword` değeridir:

| E-posta | Ad Soyad | Ekipler |
|---|---|---|
| `elif.yilmaz@example.com` | Elif Yılmaz | Mobil Programlama Grubu (Lider), Robotik Kulübü (Üye) |
| `mert.kaya@example.com` | Mert Kaya | Robotik Kulübü (Lider), Mobil Programlama Grubu (Üye) |
| `ayse.demir@example.com` | Ayşe Demir | Kampüs Etkinlik Ekibi (Lider), Mobil Programlama Grubu (Üye) |
| `can.ozturk@example.com` | Can Öztürk | Robotik Kulübü (Üye) |
| `deniz.arslan@example.com` | Deniz Arslan | Robotik Kulübü (Üye), Kampüs Etkinlik Ekibi (Üye) |

Örnek veri yalnızca bir kez eklenir. Baştan oluşturmak için veritabanını sıfırlayın:

```bash
dotnet ef database drop
dotnet ef database update
dotnet run
```

## Web API ve Swagger

Proje (Project) ve Görev (TaskItem) varlıkları için tam CRUD uç noktaları bulunur. Tüm uç noktalar Swagger arayüzünden test edilebilir.

| Metot | Uç nokta | Açıklama |
|---|---|---|
| POST | `/api/auth/register` | Kayıt olur |
| POST | `/api/auth/login` | Giriş yapar, JWT döner |
| GET | `/api/projects` | Projeleri listeler |
| GET | `/api/projects/{id}` | Tek projeyi getirir |
| POST | `/api/projects` | Yeni proje ekler |
| PUT | `/api/projects/{id}` | Projeyi günceller |
| DELETE | `/api/projects/{id}` | Projeyi siler |
| GET | `/api/projects/{projectId}/tasks` | Projenin görevlerini listeler |
| POST | `/api/projects/{projectId}/tasks` | Projeye görev ekler |
| GET | `/api/tasks/{id}` | Tek görevi getirir |
| PUT | `/api/tasks/{id}` | Görevi günceller |
| DELETE | `/api/tasks/{id}` | Görevi siler |
| GET | `/api/tasks/{taskId}/comments` | Görevin yorumlarını listeler |
| POST | `/api/tasks/{taskId}/comments` | Göreve yorum ekler |
| DELETE | `/api/comments/{id}` | Yorumu siler (yazan kişi veya Admin) |
| GET | `/api/profile` | Giriş yapan kullanıcının bilgileri ve ona atanan görevler |
| GET | `/api/admin/users?search=` | Kullanıcıları listeler (yalnızca Admin) |
| PUT | `/api/admin/users/{id}/role` | Kullanıcının rolünü değiştirir (yalnızca Admin) |
| POST | `/api/admin/users/{id}/lock` | Hesabı kilitler (yalnızca Admin) |
| POST | `/api/admin/users/{id}/unlock` | Hesap kilidini açar (yalnızca Admin) |

Ekip uç noktaları geliştikçe eklenecektir.

### Hata yanıtı biçimi

Tüm hata cevapları aynı JSON biçimindedir ([RFC 7807 Problem Details](https://www.rfc-editor.org/rfc/rfc7807) + Türkçe `message` alanı). Mobil uygulama kullanıcıya `message` alanını gösterir; doğrulama hatalarında alan bazlı mesajlar `errors` içindedir.

```json
{
  "type": "https://tools.ietf.org/html/rfc9110#section-15.5.1",
  "title": "Geçersiz istek",
  "status": 400,
  "message": "Proje adı zorunludur.",
  "errors": { "Name": ["Proje adı zorunludur."] },
  "traceId": "00-..."
}
```

| Durum | Ne zaman |
|---|---|
| 400 | Doğrulama hatası veya okunamayan JSON (`errors` alanı dolu) |
| 401 | Token yok/geçersiz veya hatalı giriş bilgisi |
| 403 | Giriş yapılmış ama yetki yok (ör. ekip lideri değil, Admin değil) |
| 404 | Kayıt veya adres bulunamadı |
| 409 | Veritabanı kuralıyla çakışma |
| 500 | Beklenmeyen sunucu hatası (ayrıntı yalnızca sunucu loguna yazılır) |

`api/TaskFlowApi.http` dosyasında bu durumları deneyen örnek istekler vardır.

## Klasör Yapısı

```
TaskFlowFlutter/
├── api/            # ASP.NET Core Web API
│   ├── Controllers/    # API controller'ları
│   ├── Models/         # Entity sınıfları
│   ├── Dtos/           # İstek / yanıt modelleri
│   ├── Data/           # DbContext, migration'lar ve seed (örnek veri)
│   ├── Errors/         # Ortak hata yanıtı biçimi
│   └── Services/       # Yetki ve token servisleri
└── mobile/         # Flutter uygulaması
    └── lib/
        ├── models/     # Veri modelleri
        ├── services/   # API servisleri
        ├── screens/    # Ekranlar
        └── widgets/    # Ortak bileşenler
```

> Proje oluşturuldukça güncellenecek.

## Geliştirme Planı

9 haftalık plan (21 Ekim – 23 Aralık 2026):

| Hafta | Lider | Konu |
|---|---|---|
| 1 | Zeynep | Depo yapısı, API iskeleti (modeller, DbContext, migration, Swagger), Flutter iskeleti, emülatör |
| 2 | Zeynep | Identity + JWT, roller ve admin seed, proje CRUD API, mobil modeller ve API servisi |
| 3 | Zeynep | Mobil giriş/kayıt, token saklama, oturum yönlendirmesi; görev CRUD ve yorum API'leri |
| 4 | Zeynep | Ekip API'si ve ekranları, mobil proje listesi ve formları; 1. gösterim (18 Kasım) |
| 5 | Onur | Proje detayı ve Kanban panosu, görev formları, API'de ekip yetki kontrolleri |
| 6 | Onur | Görev detayı ve yorumlar, profil ekranı, Admin API |
| 7 | Onur | Mobil yönetim ekranları, rol bazlı menü, arama ve filtreleme |
| 8 | Onur | Duyarlı arayüz, hata yanıtlarının standartlaştırılması, örnek veri, hata düzeltmeleri |
| 9 | Onur | README son hali, gizli bilgi kontrolü, son testler; 2. gösterim (23 Aralık) |

## Lisans

Bu proje, ders kapsamında geliştirilmiş bir dönem projesidir.