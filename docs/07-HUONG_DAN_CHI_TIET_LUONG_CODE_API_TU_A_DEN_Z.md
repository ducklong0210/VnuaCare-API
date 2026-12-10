# 07. Hướng dẫn Chi tiết Cách thức Hoạt động của Code API từ A đến Z

Tài liệu này giải thích chi tiết, tuần tự từng bước vòng đời xử lý của một yêu cầu API (HTTP Request Lifecycle), ý nghĩa từng hàm, từng dòng lệnh và lý do tại sao kiến trúc hệ thống **VnuaCare-API** lại được thiết kế như vậy.

---

## 1. Sơ đồ Tổng quan Luồng Đi của Code (End-to-End Architecture Flow)

Mỗi khi người dùng bấm một nút trên giao diện Web hoặc ứng dụng di động gửi dữ liệu lên máy chủ, dòng dữ liệu sẽ di chuyển tuần tự qua 8 trạm kiểm soát:

```mermaid
flowchart TD
    A["1. Client (Trình duyệt Web / Mobile / Postman)<br/>Gửi HTTP Request kèm Token JWT"] --> B["2. Tầng Middleware (Program.cs)<br/>HttpsRedirection, UseAuthentication, UseAuthorization"]
    B --> C["3. Tầng Bộ điều hướng (Controller)<br/>HealthCheckupRecordController"]
    C --> D["4. Lớp Cơ sở Tập trung (Base Controller)<br/>ApiControllerBase.ExecuteFuntion (Bấm giờ, bắt ngoại lệ)"]
    D --> E["5. Bus Điều phối Nội bộ (MediatR)<br/>_mediator.Send(Command / Query)"]
    E --> F["6. Tầng Xử lý Nghiệp vụ (Command Handler)<br/>CreateHealthCheckupRecordCommand.Handler"]
    F --> G["7. Tầng Dữ liệu (EF Core & SQL Server)<br/>VnuaCareDataContext -> SaveChangesAsync"]
    F --> H["8. Tầng Bộ nhớ đệm (Cache Service)<br/>_cacheService.Remove(CacheKey)"]
    G --> I["9. Đóng gói Kết quả Chuẩn hóa<br/>ApiResponse&lt;T&gt; (data, traceId, duration, statusCode)"]
    H --> I
    I --> D
    D --> J["10. Client nhận HTTP Response JSON (HTTP 200 / HTTP 400)"]
```

---

## 2. Kịch bản Ví dụ Cụ Thể (Concrete Scenario)

Để giải thích dễ hiểu và trực quan nhất, chúng ta lấy một ví dụ thực tế đang chạy trong hệ thống: **Nghiệp vụ thêm mới Hồ sơ khám sức khỏe định kỳ cho cán bộ**.

- **Điểm cuối API (Endpoint)**: `POST https://localhost:44310/api/v1/healthcheckuprecords/add`
- **Tiêu đề xác thực (Header)**: `Authorization: Bearer eyJhbGciOiJIUzI1Ni...`
- **Dữ liệu gửi lên (Request Body JSON)**:
```json
{
  "campaignId": 1,
  "staffId": 5,
  "sidCode": "SID-2026-00123",
  "actualCheckupDate": "2026-11-18",
  "concludedByDoctorId": 2
}
```

Dưới đây là chi tiết từng bước mà mã nguồn xử lý từ đầu đến cuối theo đúng thứ tự thời gian.

---

## 3. Chi tiết Từng Bước Thực Thi Lần Lượt (Step-by-Step)

### Bước 1: Điểm bắt đầu tại Client (Gửi HTTP Request)

- **Mã nguồn liên quan**: Giao diện Web [recordApi.js](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-UI/src/features/profile-manager/api/recordApi.js) hoặc ứng dụng Postman.
- **Cách thức hoạt động**:
  Client lấy mã thông báo truy cập (Access Token) từ kho lưu trữ cục bộ (`localStorage`), gắn vào tiêu đề `Authorization: Bearer <token>`, đóng gói đối tượng JavaScript thành chuỗi JSON qua `JSON.stringify(bodyData)` và thực hiện lệnh `fetch()` gửi tới cổng kết nối HTTPS của backend (`https://localhost:44310`).

---

### Bước 2: Tầng Phần mềm Trung gian (Middleware Pipeline) trong `Program.cs`

Khi gói tin mạng HTTP đến máy chủ web Kestrel của .NET 9, nó phải đi qua đường ống trung gian (Middleware Pipeline) được thiết lập tại [Program.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.API/Program.cs).

```csharp
// Trích đoạn trong Program.cs:
app.UseHttpsRedirection(); // 1. Chuyển hướng bảo mật HTTP -> HTTPS
app.UseAuthentication();   // 2. Xác thực danh tính qua JWT
app.UseAuthorization();    // 3. Phân quyền truy cập
app.MapControllers();      // 4. Ánh xạ Route tới đúng Controller
```

#### Ý nghĩa từng hàm:
1. **`app.UseHttpsRedirection()`**:
   - *Hàm làm gì*: Tự động chuyển toàn bộ yêu cầu giao thức HTTP thông thường sang HTTPS mã hóa an toàn (cổng 44310).
   - *Tại sao dùng*: Bảo vệ dữ liệu nhạy cảm của hồ sơ y tế không bị nghe lén (sniffing) trên đường truyền mạng.
2. **`app.UseAuthentication()`**:
   - *Hàm làm gì*: Kiểm tra tiêu đề `Authorization`. Lấy chuỗi JWT Bearer Token ra giải mã bằng khóa bí mật (`JwtSettings:Secret`), kiểm tra hạn dùng (`exp`), nhà phát hành (`iss`). Nếu hợp lệ, chuyển đổi các trường dữ liệu định danh (Claims: ID người dùng, Tên đăng nhập, Vai trò/Role) thành đối tượng `ClaimsPrincipal` và lưu vào thuộc tính `HttpContext.User`.
   - *Tại sao dùng*: Để các tầng code phía sau (Controller, Handler) biết chính xác ai đang gửi yêu cầu và có vai trò gì mà không cần phải truy vấn lại mật khẩu hay giải mã token thủ công.
3. **`app.UseAuthorization()`**:
   - *Hàm làm gì*: So sánh vai trò của người dùng trong `HttpContext.User` với các yêu cầu quyền truy cập (thuộc tính `[Authorize(Roles = "...")]`). Nếu không thỏa mãn, middleware sẽ từ chối ngay với mã lỗi HTTP 403 Forbidden.
4. **`app.MapControllers()`**:
   - *Hàm làm gì*: Phân tích chuỗi URL `api/v1/healthcheckuprecords/add` và phương thức `POST` để tìm đúng Action trong Controller tương ứng.

---

### Bước 3: Tầng Bộ điều hướng (Controller) & Lớp Cơ sở `ApiControllerBase`

Yêu cầu được chuyển đến [HealthCheckupRecordController.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.API/Controllers/Business/HealthCheckupRecordController.cs):

```csharp
[HttpPost, Route("add")]
[ProducesResponseType(typeof(ResponseObject<Unit>), StatusCodes.Status200OK)]
public async Task<IActionResult> Create([FromBody] CreateHealthCheckupRecordModel model)
{
    return await ExecuteFuntion(async () =>
    {
        return await _mediator.Send(new CreateHealthCheckupRecordCommand(model));
    });
}
```

#### Ý nghĩa từng thành phần:
1. **`[FromBody] CreateHealthCheckupRecordModel model`**:
   - *Hàm làm gì*: ASP.NET Core tự động đọc chuỗi JSON từ thân request HTTP và chuyển đổi (deserialize) thành đối tượng C# `CreateHealthCheckupRecordModel`. Đồng thời chạy kiểm tra hợp lệ dữ liệu (Model Validation) theo các thuộc tính `[Required]`, `[MaxLength]` khai báo trên Model.
   - *Tại sao dùng*: Tự động hóa việc bóc tách dữ liệu, ngăn ngừa lỗi định dạng ngay từ cửa ngõ API.
2. **`ExecuteFuntion(async () => ...)`**:
   - *Hàm làm gì*: Đây là hàm dùng chung nằm trong lớp cơ sở [ApiControllerBase.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Shared/Helper/ApiControllerBase.cs) mà mọi Controller đều kế thừa.

Hãy nhìn vào cách `ExecuteFuntion` hoạt động:
```csharp
protected async Task<IActionResult> ExecuteFuntion<T>(Func<Task<T>> func)
{
    var stopwatch = Stopwatch.StartNew(); // 1. Khởi động đồng hồ bấm giờ (ms)
    try
    {
        var result = await func();        // 2. Chạy logic nghiệp vụ
        stopwatch.Stop();

        // 3. Trả về chuẩn HTTP 200 OK
        return Ok(new ApiResponse<T>(
            data: result,
            message: "Success",
            statusCode: 200,
            traceId: HttpContext.TraceIdentifier,
            duration: stopwatch.ElapsedMilliseconds
        ));
    }
    catch (Exception ex)
    {
        stopwatch.Stop();
        var errorMsg = ex.InnerException != null ? $"{ex.Message} --> {ex.InnerException.Message}" : ex.Message;

        // 4. Bắt toàn bộ lỗi, trả về HTTP 400 Bad Request
        return BadRequest(new ApiResponse<object>(
            data: null,
            message: errorMsg,
            statusCode: 400,
            traceId: HttpContext.TraceIdentifier,
            duration: stopwatch.ElapsedMilliseconds
        ));
    }
}
```

#### Tại sao lại dùng mô hình `ExecuteFuntion`?
- **Tránh lặp mã (DRY - Don't Repeat Yourself)**: Không cần phải viết khối `try-catch` trong hàng chục hàm controller khác nhau.
- **Bắt lỗi tập trung (Centralized Exception Handling)**: Bất kỳ lỗi nghiệp vụ nào được ném ra (`throw new ArgumentException(...)` hoặc `throw new UnauthorizedAccessException(...)`) ở tầng sâu bên dưới đều được tự động gom về đây và chuyển hóa thành cấu trúc JSON rõ ràng cho Client.
- **Giám sát hiệu năng tự động (`duration`)**: Tự động đo chính xác thời gian xử lý của API theo đơn vị mili-giây (`ElapsedMilliseconds`), giúp dễ dàng tìm ra câu truy vấn bị chậm.
- **Truy vết lỗi (`traceId`)**: Cung cấp mã `HttpContext.TraceIdentifier` duy nhất cho mỗi lượt gọi, hỗ trợ đối soát nhật ký log hệ thống khi xảy ra sự cố.

---

### Bước 4: Tầng Trung gian Điều phối `MediatR` (In-process Mediator)

Tại dòng lệnh:
```csharp
await _mediator.Send(new CreateHealthCheckupRecordCommand(model));
```

#### Ý nghĩa và cơ chế hoạt động:
- **`IMediator.Send(...)`**: Đây là thư viện hiện thực mẫu thiết kế Mediator Pattern (Mẫu trung gian).
- Khi Controller gọi `_mediator.Send(command)`, Controller **hoàn toàn không biết** ai sẽ là người xử lý lệnh đó. Controller chỉ đóng gói đối tượng `CreateHealthCheckupRecordCommand` và trao cho MediatR.
- MediatR sẽ quét bộ nhớ, tìm lớp Handler đã đăng ký giao diện `IRequestHandler<CreateHealthCheckupRecordCommand, Unit>` và tự động kích hoạt hàm `Handle` của Handler đó.

#### Tại sao dùng MediatR?
- **Nguyên lý trách nhiệm đơn lẻ (Single Responsibility Principle - SRP)**: Giúp Controller cực kỳ mỏng (Skinny Controller), chỉ làm đúng một việc là tiếp nhận HTTP request và phản hồi HTTP response. Toàn bộ logic nghiệp vụ, xác thực, lưu trữ dữ liệu được tách rời hoàn toàn sang tầng Business.
- **Dễ viết Unit Test**: Chúng ta có thể kiểm thử độc lập tầng logic nghiệp vụ (Handler) mà không cần phải giả lập môi trường Web Server phức tạp của Controller.

---

### Bước 5: Tầng Lệnh `Command` và Đối tượng Dữ liệu `DTO`

File: [CreateHealthCheckupRecordCommand.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Business/Business/HealthCheckupRecords/HealthCheckupRecordCommands/CreateHealthCheckupRecordCommand.cs)

```csharp
public class CreateHealthCheckupRecordCommand : IRequest<Unit>
{
    public CreateHealthCheckupRecordModel Model { get; set; }
    
    public CreateHealthCheckupRecordCommand(CreateHealthCheckupRecordModel model)
    {
        Model = model;
    }
}
```

#### Ý nghĩa:
1. **`IRequest<Unit>`**:
   - `IRequest<T>` là interface của MediatR quy định kiểu dữ liệu trả về của lệnh.
   - `Unit` là kiểu dữ liệu đặc biệt của MediatR đại diện cho giá trị rỗng (tương đương `void`). Trong lập trình bất đồng bộ (`async/await`), C# không cho phép `Task<void>`, do đó `Unit` được sử dụng để biểu thị rằng lệnh đã thực thi thành công và không cần trả về nội dung dữ liệu nào khác.
2. **`CreateHealthCheckupRecordModel` (DTO - Data Transfer Object)**:
   - Là một lớp độc lập chỉ chứa dữ liệu truyền tải giữa Client và Server.
   - *Tại sao không dùng trực tiếp Entity CSDL (`VcHealthCheckupRecords`)?*
     Để bảo mật và tách biệt kiến trúc. Entity CSDL đại diện cho bảng vật lý trong SQL Server (có các trường nội bộ, khóa ngoại, quan hệ navigation). DTO chỉ chứa đúng những trường mà người dùng được phép nhập từ form. Tránh được lỗ hổng tấn công gán dữ liệu hàng loạt (Over-posting / Mass Assignment Attack).

---

### Bước 6: Tầng Xử lý Nghiệp vụ Chuyên sâu (`Command Handler`)

Đây là "trái tim" xử lý logic của toàn bộ luồng nghiệp vụ. Nằm trong class con `Handler` của file [CreateHealthCheckupRecordCommand.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Business/Business/HealthCheckupRecords/HealthCheckupRecordCommands/CreateHealthCheckupRecordCommand.cs):

#### 6.1. Khởi tạo & Tiêm phụ thuộc (Dependency Injection - DI)
```csharp
public class Handler : IRequestHandler<CreateHealthCheckupRecordCommand, Unit>
{
    private readonly VnuaCareDataContext _dataContext;        // DbContext kết nối CSDL để ghi
    private readonly ICacheService _cacheService;            // Dịch vụ quản lý bộ nhớ đệm
    private readonly IContextAccessor _contextAccessor;      // Dịch vụ trích xuất quyền người dùng

    public Handler(VnuaCareDataContext dataContext, ICacheService cacheService, Func<IContextAccessor> contextAccessor)
    {
        _dataContext = dataContext;
        _cacheService = cacheService;
        _contextAccessor = contextAccessor();
    }
```
- *Hàm làm gì*: Khung chứa IoC (Inversion of Control Container) của .NET tự động truyền các dịch vụ cần thiết vào hàm tạo (constructor).
- *Tại sao dùng `Func<IContextAccessor>`*: Để trì hoãn việc khởi tạo đối tượng truy xuất ngữ cảnh (lazy evaluation), tránh lỗi xung đột vòng đời dịch vụ (Lifetime scope) giữa MediatR và HttpContext.

#### 6.2. Kiểm tra Phân quyền (Authorization Check)
```csharp
var currentUserRole = _contextAccessor.Role;

if (currentUserRole != Role.HEALTH_ADMIN.ToString() &&
    currentUserRole != Role.SUPER_ADMIN.ToString())
{
    throw new UnauthorizedAccessException("Bạn không có quyền thực hiện chức năng này.");
}
```
- *Hàm làm gì*: Lấy vai trò (`Role`) từ Claims của Token mà middleware đã giải mã ở Bước 2. Nếu người gọi không phải Quản trị y tế (`HEALTH_ADMIN`) hoặc Quản trị hệ thống (`SUPER_ADMIN`), ném ngoại lệ `UnauthorizedAccessException`.
- *Tại sao kiểm tra ở đây*: Đảm bảo quy tắc bảo mật được thực thi ngay trong lõi nghiệp vụ, độc lập với tầng Web. Dù kẻ xấu có vượt qua được tầng Controller thì Handler vẫn chặn đứng hành vi trái phép.

#### 6.3. Kiểm tra Tính hợp lệ của Dữ liệu (Validation Check)
```csharp
if (model.CampaignId <= 0)
    throw new ArgumentException("Vui lòng chọn đợt khám sức khỏe hợp lệ.");

if (model.StaffId <= 0)
    throw new ArgumentException("Vui lòng chọn cán bộ khám sức khỏe hợp lệ.");

if (string.IsNullOrWhiteSpace(model.SidCode))
    throw new ArgumentException("Mã vạch hồ sơ (SID) không được để trống.");
```
- *Hàm làm gì*: Thẩm định các trường bắt buộc của nghiệp vụ.
- *Tại sao dùng*: Phát hiện dữ liệu rác trước khi gửi câu truy vấn xuống CSDL, giảm tải tài nguyên cho máy chủ SQL.

#### 6.4. Kiểm tra Tồn tại & Khóa ngoại CSDL bằng `AnyAsync`
```csharp
var campaignExists = await _dataContext.VcCheckupCampaigns
    .AnyAsync(x => x.CampaignId == model.CampaignId, cancellationToken);
if (!campaignExists)
    throw new ArgumentException($"Đợt khám sức khỏe với ID '{model.CampaignId}' không tồn tại.");

var staffExists = await _dataContext.VcStaffs
    .AnyAsync(x => x.StaffId == model.StaffId, cancellationToken);
if (!staffExists)
    throw new ArgumentException($"Cán bộ với ID '{model.StaffId}' không tồn tại.");
```
- *Hàm làm gì*: Kiểm tra xem ID đợt khám và ID cán bộ có thực sự tồn tại trong các bảng cha hay không.
- *Tại sao dùng `AnyAsync` mà không dùng `FirstOrDefaultAsync` hay `Find`*:
  `AnyAsync` sinh ra câu lệnh SQL `IF EXISTS (SELECT 1 FROM ...)`. Cơ sở dữ liệu chỉ cần quét thấy đúng 1 dòng là dừng lại và trả về giá trị boolean (`true/false`), **không truyền bất kỳ dòng dữ liệu nào qua mạng**, không cấp phát bộ nhớ RAM để lưu thực thể. Đây là phương pháp kiểm tra tồn tại tối ưu tốc độ nhanh nhất trong Entity Framework Core.

#### 6.5. Kiểm tra Trùng lặp Khóa Duy nhất (Unique Business Key)
```csharp
var sidExists = await _dataContext.VcHealthCheckupRecords
    .AnyAsync(x => x.SidCode == model.SidCode, cancellationToken);
if (sidExists)
    throw new ArgumentException($"Mã vạch hồ sơ (SID) '{model.SidCode}' đã tồn tại.");
```
- *Hàm làm gì*: Đảm bảo mã tiếp nhận SID của cán bộ là duy nhất, không thể tạo hai hồ sơ khám trùng mã vạch.

#### 6.6. Khởi tạo Thực thể & Lưu vào CSDL
```csharp
var record = new VcHealthCheckupRecords
{
    CampaignId = model.CampaignId,
    StaffId = model.StaffId,
    SidCode = model.SidCode.Trim(),
    ActualCheckupDate = model.ActualCheckupDate,
    MedicalHistoryPersonal = model.MedicalHistoryPersonal,
    MedicalHistoryFamily = model.MedicalHistoryFamily,
    HealthClassification = null,
    GeneralConclusion = null,
    Recommendations = null,
    ConcludedByDoctorId = (model.ConcludedByDoctorId.HasValue && model.ConcludedByDoctorId.Value > 0) ? model.ConcludedByDoctorId.Value : null,
    Status = "PENDING",
    ReportPdfUrl = null
};

await _dataContext.VcHealthCheckupRecords.AddAsync(record, cancellationToken);
await _dataContext.SaveChangesAsync(cancellationToken);
```
- *Hàm làm gì*:
  1. `new VcHealthCheckupRecords`: Tạo mới một đối tượng Entity, sao chép dữ liệu từ DTO sang, gán mặc định trạng thái ban đầu là `PENDING` (Chờ khám).
  2. `_dataContext.VcHealthCheckupRecords.AddAsync(record)`: Đưa thực thể vào bộ theo dõi trạng thái (Change Tracker) của EF Core với trạng thái là `EntityState.Added`.
  3. `_dataContext.SaveChangesAsync()`: EF Core phân tích các thay đổi trong Change Tracker, tự động biên dịch thành câu lệnh SQL:
     ```sql
     INSERT INTO vc_health_checkup_records (campaign_id, staff_id, sid_code, actual_checkup_date, status, ...)
     VALUES (@p0, @p1, @p2, @p3, @p4, ...);
     SELECT SCOPE_IDENTITY();
     ```
     và thực thi câu lệnh này trong một transaction (giao dịch) an toàn của SQL Server. Giá trị ID tự tăng mới sinh sẽ được EF Core gán ngược lại vào `record.RecordId`.

#### 6.7. Xóa Bộ nhớ đệm (Cache Invalidation)
```csharp
_cacheService.Remove(HealthCheckupRecordConstant.BuildCacheKey());
```
- *Hàm làm gì*: Gọi dịch vụ cache (Redis hoặc In-Memory) xóa các khóa dữ liệu danh sách cũ.
- *Tại sao phải xóa*: Vì vừa có một hồ sơ khám mới được thêm vào hệ thống. Nếu không xóa cache, khi người dùng khác gọi API lấy danh sách hồ sơ khám, họ sẽ nhận lại dữ liệu cũ từ cache thay vì dữ liệu mới cập nhật.

#### 6.8. Trả về Kết quả Hoàn tất
```csharp
return Unit.Value;
```
- Thông báo cho MediatR biết tác vụ xử lý thành công.

---

### Bước 7: Tầng Quản lý Ngữ cảnh CSDL (`VnuaCareDataContext` vs `VnuaCareReadDataContext`)

Hệ thống VnuaCare áp dụng mô hình phân tách DbContext theo nguyên lý CQRS (Command Query Responsibility Segregation - Phân tách Trách nhiệm Đọc và Ghi):

1. **`VnuaCareDataContext` (Dành riêng cho Command - Ghi dữ liệu)**:
   - Kích hoạt cơ chế Change Tracker (Theo dõi thay đổi).
   - Quản lý các hàm `AddAsync`, `Update`, `Remove`, `SaveChangesAsync`.
2. **`VnuaCareReadDataContext` (Dành riêng cho Query - Đọc dữ liệu)**:
   - Toàn bộ các truy vấn danh sách, lọc, chi tiết đều gọi `.AsNoTracking()`.
   - *Tại sao tách riêng*: Khi đọc hàng nghìn bản ghi cán bộ hoặc hồ sơ khám để hiển thị lên bảng phân trang, `.AsNoTracking()` ra lệnh cho EF Core không tạo bản sao theo dõi trong RAM. Nhờ đó, tốc độ truy vấn nhanh hơn từ 200% - 300% và tiết kiệm tối đa dung lượng bộ nhớ máy chủ.

---

### Bước 8: Đóng gói và Trả về Phản hồi (HTTP Response JSON)

Khi hàm `Handle` hoàn thành và trả về `Unit.Value`:
1. Dòng điều khiển quay trở lại hàm `ExecuteFuntion` trong [ApiControllerBase.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Shared/Helper/ApiControllerBase.cs).
2. Đồng hồ `stopwatch.Stop()` dừng lại (ví dụ đo được `duration = 18` ms).
3. `ExecuteFuntion` bao bọc kết quả vào lớp chuẩn [ApiResponse.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Shared/Helper/Response/ApiResponse.cs):

```json
{
  "traceId": "0HN7UB92KC123:00000001",
  "data": {},
  "statusCode": 200,
  "message": "Success",
  "duration": 18
}
```

#### Trường hợp xảy ra lỗi:
Nếu ở Bước 6.4 cán bộ không tồn tại, dòng lệnh `throw new ArgumentException("Cán bộ với ID '5' không tồn tại.")` được kích hoạt:
1. Luồng thực thi bị ngắt ngay lập tức, không chạy tới lệnh `SaveChangesAsync()`, CSDL hoàn toàn không bị ảnh hưởng.
2. Khối `catch (Exception ex)` trong `ExecuteFuntion` bắt lấy ngoại lệ.
3. API tự động trả về phản hồi lỗi chuẩn mã HTTP 400 Bad Request:
```json
{
  "traceId": "0HN7UB92KC123:00000001",
  "data": null,
  "statusCode": 400,
  "message": "Cán bộ với ID '5' không tồn tại.",
  "duration": 6
}
```
Client nhận được thông báo lỗi tiếng Việt thân thiện, hiển thị ngay lên Toast thông báo mà không làm ứng dụng bị treo (crash).

---

## 4. Bảng Tổng Hợp: Các Thành Phần, Hàm Chính, Ý Nghĩa và Lý Do Sử Dụng

| Bước | Thành phần / Tệp tin | Hàm / Cú pháp chính | Ý nghĩa chức năng | Lý do tại sao phải dùng |
| :---: | :--- | :--- | :--- | :--- |
| **1** | [recordApi.js](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-UI/src/features/profile-manager/api/recordApi.js) | `fetch(url, { headers, body })` | Gửi HTTP POST JSON kèm Bearer Token từ Client. | Kết nối máy khách Web tới máy chủ Backend qua mạng. |
| **2** | [Program.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.API/Program.cs) | `app.UseAuthentication()` | Giải mã JWT Token, trích xuất Claims người dùng gán vào `HttpContext.User`. | Xác định danh tính người gửi request mà không cần tra CSDL mỗi lần gọi. |
| **3** | [HealthCheckupRecordController.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.API/Controllers/Business/HealthCheckupRecordController.cs) | `[HttpPost, Route("add")]` | Điểm tiếp nhận request từ Web chuyển vào Controller Action. | Định tuyến URL chuẩn RESTful API. |
| **4** | [ApiControllerBase.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Shared/Helper/ApiControllerBase.cs) | `ExecuteFuntion(func)` | Đo thời gian `Stopwatch`, bọc `try-catch` tập trung, sinh `traceId`. | Tránh lặp mã `try-catch`, thống nhất cấu trúc phản hồi `ApiResponse<T>`. |
| **5** | [HealthCheckupRecordController.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.API/Controllers/Business/HealthCheckupRecordController.cs) | `_mediator.Send(command)` | Đưa lệnh vào bus điều phối nội bộ MediatR. | Tách rời Controller khỏi nghiệp vụ (Decoupling, Thin Controller). |
| **6** | [CreateHealthCheckupRecordCommand.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Business/Business/HealthCheckupRecords/HealthCheckupRecordCommands/CreateHealthCheckupRecordCommand.cs) | `_contextAccessor.Role` | Đọc vai trò người dùng hiện tại từ Claims. | Phân quyền bảo mật nghiệp vụ (chỉ Quản trị viên y tế mới được tạo). |
| **7** | [CreateHealthCheckupRecordCommand.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Business/Business/HealthCheckupRecords/HealthCheckupRecordCommands/CreateHealthCheckupRecordCommand.cs) | `_dataContext.VcStaffs.AnyAsync(...)` | Kiểm tra tồn tại đợt khám, cán bộ, trùng lặp mã SID. | Tối ưu hóa hiệu năng, sinh câu lệnh `IF EXISTS` nhanh gấp nhiều lần `Find`. |
| **8** | [CreateHealthCheckupRecordCommand.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Business/Business/HealthCheckupRecords/HealthCheckupRecordCommands/CreateHealthCheckupRecordCommand.cs) | `_dataContext.SaveChangesAsync()` | Lưu thực thể vào SQL Server trong một transaction. | Đảm bảo tính toàn vẹn dữ liệu (ACID) của cơ sở dữ liệu quan hệ. |
| **9** | [CreateHealthCheckupRecordCommand.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Business/Business/HealthCheckupRecords/HealthCheckupRecordCommands/CreateHealthCheckupRecordCommand.cs) | `_cacheService.Remove(cacheKey)` | Xóa bỏ dữ liệu danh sách cũ đã lưu trong Redis/RAM Cache. | Đảm bảo dữ liệu truy vấn của người dùng luôn mới nhất (Cache Consistency). |
| **10**| [ApiResponse.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Shared/Helper/Response/ApiResponse.cs) | `return Ok(ApiResponse<T>)` | Trả về JSON hoàn chỉnh cho Client gồm dữ liệu, mã trạng thái và thời gian. | Chuẩn hóa giao tiếp giữa Backend và Frontend, hỗ trợ debug và đo hiệu năng. |
