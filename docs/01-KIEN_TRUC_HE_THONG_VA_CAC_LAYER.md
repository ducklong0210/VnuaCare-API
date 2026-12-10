# 01. Kiến trúc Hệ thống & Các Tầng (Layers)

Tài liệu này giải thích chi tiết cấu trúc kiến trúc phần mềm, nguyên lý phân tầng, cơ chế tách biệt tác vụ đọc/ghi (CQRS) và các thành phần cốt lõi của dự án **VnuaCare-API**.

---

## 1. Tổng quan Kiến trúc Hệ thống

Dự án áp dụng phong cách **Clean Architecture (Onion Architecture)** kết hợp với mô hình thiết kế **CQRS (Command Query Responsibility Segregation)** thông qua thư viện **MediatR**. Toàn bộ giải pháp bao gồm 5 dự án con (.csproj):

```
VnuaCare-API/
├── VnuaCare.API            --> Tầng Trình diễn (Presentation Layer / Web API)
├── VnuaCare.Business       --> Tầng Nghiệp vụ ứng dụng (Application Core & Domain Logic)
├── VnuaCare.Data           --> Tầng Truy xuất Dữ liệu (Persistence Layer / DbContexts)
├── VnuaCare.Infrastructure --> Tầng Hạ tầng Kỹ thuật (Technical Services: JWT, BCrypt)
└── VnuaCare.Shared         --> Tầng Dùng chung (Cross-Cutting Concerns, Utils, Models)
```

### Sơ đồ phụ thuộc giữa các tầng (Dependency Rule)

```mermaid
graph TD
    API[VnuaCare.API] -->|References| Business[VnuaCare.Business]
    API -->|References| Data[VnuaCare.Data]
    API -->|References| Infrastructure[VnuaCare.Infrastructure]
    API -->|References| Shared[VnuaCare.Shared]
    
    Business -->|References| Data
    Business -->|References| Shared
    
    Infrastructure -->|References| Business
    Infrastructure -->|References| Shared
    
    Data -->|References| Shared
```

> **Nguyên tắc vàng**: Tầng cốt lõi không phụ thuộc vào tầng bên ngoài. `Business` chỉ làm việc với các Abstraction và Data Entities, không phụ thuộc vào `API` hay `Infrastructure` cụ thể.

---

## 2. Chi tiết vai trò của 5 Dự án (Projects)

### 2.1. `VnuaCare.API` (Presentation Layer)
- **Nhiệm vụ**: Đón nhận các HTTP Request từ client (Web, Mobile, Postman), định tuyến (Routing), kiểm tra xác thực (JWT Middleware), phân nhóm tài liệu Swagger và trả về kết quả chuẩn hóa dạng JSON.
- **Thành phần chính**:
  - `Controllers/Business/`: Các Controller RESTful API:
    - `AuthorizationController.cs`: Đăng nhập, làm mới Access Token (`/api/v1/auth`).
    - `UserController.cs`: Đổi mật khẩu, kích hoạt tài khoản (`/api/v1/users`).
    - `StaffController.cs`: Quản lý hồ sơ cán bộ VNUA (`/api/v1/staffs`).
    - `DoctorController.cs`: Quản lý hồ sơ bác sĩ khám bệnh (`/api/v1/doctors`).
    - `CampaignController.cs`: Quản lý các đợt khám sức khỏe định kỳ (`/api/v1/campaigns`).
    - `HealthCheckupRecordController.cs`: Hồ sơ khám tổng hợp & khám lâm sàng nội khoa (`/api/v1/healthcheckuprecords`).
  - `Program.cs`: Cấu hình Dependency Injection (DI), CORS, Authentication Bearer, Database Connection, Swagger Generator, Serilog.

### 2.2. `VnuaCare.Business` (Application & Domain Core)
- **Nhiệm vụ**: Chứa toàn bộ các quy tắc nghiệp vụ (Business Rules), logic kiểm tra tính hợp lệ (Validation), luồng dữ liệu nghiệp vụ, tương tác với CSDL qua DbContext và lưu trữ bộ nhớ đệm Cache.
- **Tổ chức theo tính năng (Feature-based folders)**:
  - Mỗi phân hệ (ví dụ `Campaigns`, `HealthCheckupRecords`, `Staffs`, `Doctors`, `Users`, `Authorizations`) bao gồm:
    - `{Entity}Constant.cs`: Định nghĩa tiền tố khóa Cache (`CachePrefix`), cấu trúc khóa cache.
    - `{Entity}Model.cs`: Các DTO nhận vào (`Create...Model`, `Update...Model`), DTO trả về (`...Model`), DTO lọc phân trang (`...FilterModel`), DTO danh mục chọn (`...SelectModel`).
    - `{Entity}Commands/`: Chứa các Command làm biến đổi trạng thái dữ liệu (Create, Update, Delete).
    - `{Entity}Queries/`: Chứa các Query chỉ đọc dữ liệu (GetById, GetFilter, GetCombox).
  - `Services/`:
    - `ICacheService.cs`: Hợp đồng cho dịch vụ lưu đệm (`GetOrCreate`, `Remove`, `RemoveByPrefix`).
    - `CacheService/InMemoryCacheService.cs` & `CacheService/RedisCacheService.cs`: Triển khai cache thực tế.

### 2.3. `VnuaCare.Data` (Persistence Layer)
- **Nhiệm vụ**: Ánh xạ đối tượng CSDL quan hệ (Object-Relational Mapping - ORM) thông qua Entity Framework Core 9.
- **Thành phần chính**:
  - `Systems/Context/`: Chứa 9 lớp thực thể (Entities) tương ứng với các bảng trong SQL Server:
    - `VcUsers`: Tài khoản đăng nhập.
    - `VcStaffs`: Cán bộ Học viện.
    - `VcDoctors`: Bác sĩ bệnh viện.
    - `VcDepartments`: Khoa/Phòng ban.
    - `VcSpecialties`: Chuyên khoa y tế.
    - `VcCheckupCampaigns`: Đợt khám sức khỏe.
    - `VcHealthCheckupRecords`: Hồ sơ khám sức khỏe tổng hợp.
    - `VcInternalMedicineExams`: Khám lâm sàng nội khoa.
    - `VcCampaignRegistrations`: Đăng ký đợt khám.
  - `Systems/DataContext/`:
    - `VnuaCareDataContext.cs`: DbContext chuyên phục vụ **Ghi dữ liệu (Commands)**.
    - `VnuaCareReadDataContext.cs`: DbContext chuyên phục vụ **Đọc dữ liệu (Queries)**.

### 2.4. `VnuaCare.Infrastructure` (Technical Services)
- **Nhiệm vụ**: Triển khai các dịch vụ kỹ thuật bên ngoài phục vụ bảo mật và xác thực.
- **Thành phần chính**:
  - `JwtService.cs`: Tạo Access Token (JWT) có thời hạn, tạo Refresh Token, giải mã và trích xuất Claims từ Token.
  - `PasswordHasher.cs`: Băm mật khẩu (Hash) và kiểm tra mật khẩu bằng thuật toán mật mã **BCrypt** an toàn chống tấn công Rainbow table / Brute-force.

### 2.5. `VnuaCare.Shared` (Cross-Cutting Concerns)
- **Nhiệm vụ**: Thư viện dùng chung cho toàn bộ solution, độc lập không phụ thuộc logic nghiệp vụ.
- **Thành phần chính**:
  - `Helper/ApiControllerBase.cs`: Lớp base controller chuẩn hóa việc thực thi và trả về `ApiResponse<T>`.
  - `ContextAccessor/IContextAccessor.cs`: Dịch vụ lấy thông tin định danh của người dùng hiện tại đang gửi request (`UserId`, `Username`, `Role`, `Email`) từ `HttpContext.User`.
  - `Enums/Enums.cs`: Danh mục Vai trò (`Role`: `SUPER_ADMIN`, `HEALTH_ADMIN`, `STAFF`, `DOCTOR`), Trạng thái (`Status`), Hằng số Cache (`VnuaCareCacheConstant`).
  - `Utils/PaginationList.cs`: Model chuẩn hóa danh sách phân trang (`DataCount`, `TotalCount`, `PageNumber`, `PageSize`, `Data`).

---

## 3. Mô hình CQRS & MediatR Pattern

Hệ thống tuân thủ chặt chẽ nguyên lý **CQRS (Command Query Responsibility Segregation)**:
Tách biệt rõ ràng giữa thao tác làm **thay đổi dữ liệu (Command)** và thao tác **đọc dữ liệu (Query)**.

```mermaid
sequenceDiagram
    autonumber
    actor Client
    participant Controller as CampaignController
    participant MediatR as IMediator
    participant CmdHandler as CreateCampaignCommand.Handler
    participant DBWrite as VnuaCareDataContext (Write)
    participant Cache as ICacheService

    Client->>Controller: POST /api/v1/campaigns/add (Body: CreateCampaignModel)
    Controller->>MediatR: Send(new CreateCampaignCommand(model))
    MediatR->>CmdHandler: Handle(request, cancellationToken)
    CmdHandler->>CmdHandler: 1. Kiểm tra quyền (SUPER_ADMIN / HEALTH_ADMIN)
    CmdHandler->>DBWrite: 2. Kiểm tra trùng mã (.AnyAsync)
    CmdHandler->>DBWrite: 3. Thêm Entity & SaveChangesAsync()
    CmdHandler->>Cache: 4. Xóa Cache (Remove "campaigns-list-select")
    CmdHandler-->>MediatR: Trả về Unit.Value (Thành công)
    MediatR-->>Controller: Kết quả thực thi
    Controller-->>Client: HTTP 200 OK (ApiResponse: Success)
```

### Tại sao lại áp dụng MediatR?
1. **Giảm sự phụ thuộc (Decoupling)**: Controller không cần biết logic thêm/sửa/xóa nằm ở đâu hay cần inject những Service gì; Controller chỉ cần gửi một message: `_mediator.Send(command)`.
2. **Tuân thủ Single Responsibility Principle (SRP)**: Mỗi tác vụ (thêm cán bộ, xóa đợt khám, lọc danh sách) là một class Handler độc lập.
3. **Dễ viết Unit Test**: Mỗi Handler nhận đầu vào là Command/Query và có thể Mock các dependency dễ dàng.

---

## 4. Tách biệt Read/Write DbContext (Dual DbContext)

Trong hệ thống có hai DbContext kết nối tới cơ sở dữ liệu:

```csharp
// 1. Phục vụ Ghi (Insert, Update, Delete)
builder.Services.AddDbContext<VnuaCareDataContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));

// 2. Phục vụ Đọc (Select, Filter, Pagination)
builder.Services.AddDbContext<VnuaCareReadDataContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));
```

### Ưu điểm vượt trội của mô hình này:
- **Tối ưu hóa hiệu năng**: Trong các truy vấn đọc qua `VnuaCareReadDataContext`, tất cả truy vấn đều áp dụng `.AsNoTracking()`. EF Core không cần khởi tạo bộ theo dõi trạng thái đối tượng (Change Tracker), giảm thiểu đáng kể dung lượng bộ nhớ RAM và thời gian xử lý CPU.
- **Sẵn sàng mở rộng (Read-Replica Ready)**: Khi hệ thống phát triển quy mô lớn với hàng trăm nghìn hồ sơ khám bệnh, chuỗi kết nối của `VnuaCareReadDataContext` có thể cấu hình trỏ thẳng tới một máy chủ CSDL **Read-Replica** (chỉ đọc), trong khi `VnuaCareDataContext` trỏ tới máy chủ **Primary** (ghi). Toàn bộ mã nguồn nghiệp vụ không cần sửa đổi dù chỉ 1 dòng.

---

## 5. Chiến lược Bộ nhớ đệm (Caching Architecture)

Hệ thống áp dụng kỹ thuật **Cache-Aside Pattern** thông qua abstraction `ICacheService`.

### 5.1. Cơ chế đọc Cache (`GetOrCreate`)
Khi người dùng truy vấn (ví dụ xem chi tiết đợt khám `GetCampaignByIdIndex` hoặc danh sách combobox `GetComboxCampaignQuery`):
1. Hệ thống kiểm tra trong Cache với khóa (key) tương ứng (ví dụ: `campaigns-12` hoặc `campaigns-list-select-year-2026-status-all`).
2. **Nếu đã có (Cache Hit)**: Lập tức trả về dữ liệu từ bộ nhớ RAM trong vòng < 2ms, không truy vấn tới SQL Server.
3. **Nếu chưa có (Cache Miss)**: Thực thi hàm truy vấn CSDL, lấy kết quả lưu ngược vào Cache với thời gian sống (TTL), sau đó trả về cho client.

### 5.2. Cơ chế xóa Cache (Cache Invalidation)
Bất cứ khi nào một Command thực hiện tạo mới (`Create`), cập nhật (`Update`) hoặc xóa (`Delete`) dữ liệu:
- Handler sẽ lập tức gọi: `_cacheService.Remove(key)` hoặc xóa danh mục select để đảm bảo các yêu cầu đọc sau đó luôn nhận được dữ liệu mới nhất, hoàn toàn không bị tình trạng đọc dữ liệu cũ (stale data).

---

## 6. Cơ chế Phân quyền Role-Based (RBAC) & IContextAccessor

Hệ thống có 4 vai trò người dùng được định nghĩa trong `VnuaCare.Shared.Enums.Role`:
1. `SUPER_ADMIN`: Quản trị viên tối cao hệ thống.
2. `HEALTH_ADMIN`: Quản trị viên phòng y tế / cán bộ tổ chức đợt khám.
3. `DOCTOR`: Bác sĩ phụ trách kết luận hoặc khám chuyên khoa.
4. `STAFF`: Cán bộ, giảng viên, nhân viên tham gia khám sức khỏe.

### Cách thức hoạt động của `IContextAccessor`:
Mỗi khi Request gửi lên có kèm Header: `Authorization: Bearer <JWT>`, Middleware xác thực của ASP.NET Core sẽ giải mã Token thành `ClaimsPrincipal`.

`IContextAccessor` trích xuất các claims:
- `_contextAccessor.UserId`: ID người dùng hiện tại (int).
- `_contextAccessor.Role`: Tên vai trò (`SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR`, `STAFF`).
- `_contextAccessor.Email`: Địa chỉ email.

Trong các Handler, logic phân quyền được kiểm tra ngay tại **Bước 1**:
```csharp
var currentUserRole = _contextAccessor.Role;
if (currentUserRole != Role.SUPER_ADMIN.ToString() && currentUserRole != Role.HEALTH_ADMIN.ToString())
{
    throw new UnauthorizedAccessException("Bạn không có quyền thực hiện thao tác này.");
}
```
Nếu là vai trò `STAFF`, hệ thống tự động ràng buộc chỉ cho phép xem hồ sơ của chính cán bộ đó:
```csharp
if (currentUserRole == Role.STAFF.ToString())
{
    var staff = await _dataContext.VcStaffs.AsNoTracking()
        .FirstOrDefaultAsync(s => s.UserId == currentUserId, cancellationToken);
    query = query.Where(x => x.StaffId == staff.StaffId);
}
```
Cơ chế này bảo mật tuyệt đối dữ liệu y tế cá nhân, ngăn chặn tình trạng cán bộ này xem trộm hồ sơ bệnh án của cán bộ khác.
