# 05. Quy Trình Xử Lý Request & Chuẩn Hóa API Response

Tài liệu này giải thích chi tiết chu trình vòng đời của một yêu cầu HTTP (HTTP Request Lifecycle), cơ chế bắt lỗi tập trung (HTTP `200`, `400`, `401`, `403`), phản hồi nhị phân `application/pdf` và cách Frontend `VnuaCare-UI` (`httpClient.js`) tiêu thụ API.

---

## 1. Sơ Đồ Vòng Đời Request (HTTP Request Lifecycle)

```mermaid
sequenceDiagram
    autonumber
    actor Client as VnuaCare-UI (httpClient.js)
    participant MW_CORS as CORS Middleware
    participant MW_Auth as JWT Auth & Authorization
    participant Controller as ApiControllerBase (ExecuteFuntion)
    participant MediatR as IMediator (CQRS)
    participant Handler as Command / Query Handler
    participant Cache as ICacheService (InMemory / Redis)
    participant DB as SQL Server (EF Core)

    Client->>MW_CORS: 1. Gửi HTTP Request + Header Authorization: Bearer <JWT>
    MW_CORS->>MW_Auth: 2. Kiểm tra chính sách CORS (AllowAll_Dev / WebAppPolicy)
    MW_Auth->>MW_Auth: 3. Xác thực JWT -> gán Claims (UserId, Role) vào HttpContext.User

    alt Token thiếu / hết hạn
        MW_Auth-->>Client: HTTP 401 Unauthorized -> UI tự đăng xuất về Login
    else Token hợp lệ
        MW_Auth->>Controller: 4. Định tuyến vào Controller Action
        Note over Controller: Stopwatch.StartNew() đo duration (ms)
        Controller->>MediatR: 5. _mediator.Send(Command / Query)
        MediatR->>Handler: 6. Kiểm tra Role (RBAC) & sở hữu hồ sơ (IDOR)
        Handler->>Cache: 7. Kiểm tra Cache (Query) hoặc Xóa Cache (Command)
        Handler->>DB: 8. Truy vấn ReadDbContext hoặc Ghi WriteDbContext
        DB-->>Handler: 9. Trả kết quả
        Handler-->>Controller: 10. Trả DTO / Unit / ExportedPdfFileResult
        Note over Controller: Stopwatch.Stop() -> duration (ms)

        alt Thành công (JSON)
            Controller-->>Client: HTTP 200 OK + ApiResponse<T>
        else Thành công (Xuất PDF)
            Controller-->>Client: HTTP 200 OK + application/pdf (Blob)
        else Không đủ quyền / Vi phạm IDOR (UnauthorizedAccessException)
            Controller-->>Client: HTTP 403 Forbidden + ApiResponse<object>
        else Lỗi nghiệp vụ / Validation (ArgumentException, Exception)
            Controller-->>Client: HTTP 400 Bad Request + ApiResponse<object>
        end
    end
```

---

## 2. Lớp Base Controller: `ApiControllerBase.cs`

Toàn bộ Controller trong hệ thống kế thừa [ApiControllerBase.cs](file:///c:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Shared/Helper/ApiControllerBase.cs) và gọi hàm bọc `ExecuteFuntion(...)`:

```csharp
protected async Task<IActionResult> ExecuteFuntion<T>(Func<Task<T>> func)
{
    var stopwatch = Stopwatch.StartNew();
    try
    {
        var result = await func();
        stopwatch.Stop();

        return Ok(new ApiResponse<T>(
            data: result,
            message: "Success",
            statusCode: 200,
            traceId: HttpContext.TraceIdentifier,
            duration: stopwatch.ElapsedMilliseconds
        ));
    }
    catch (UnauthorizedAccessException ex)
    {
        stopwatch.Stop();
        // Trả đúng HTTP 403 Forbidden khi vi phạm phân quyền hoặc chống truy cập chéo (IDOR)
        return StatusCode(StatusCodes.Status403Forbidden, new ApiResponse<object>(
            data: null,
            message: ex.Message,
            statusCode: 403,
            traceId: HttpContext.TraceIdentifier,
            duration: stopwatch.ElapsedMilliseconds
        ));
    }
    catch (Exception ex)
    {
        stopwatch.Stop();
        var errorMsg = ex.InnerException != null
            ? $"{ex.Message} --> {ex.InnerException.Message}"
            : ex.Message;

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

### Trường hợp đặc biệt: Endpoint trả tệp nhị phân PDF
Tại [HealthCheckupRecordController.cs](file:///c:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.API/Controllers/Business/HealthCheckupRecordController.cs#L129-L154), endpoint `GET /api/v1/healthcheckuprecords/{id}/export-pdf` không bọc JSON mà trả trực tiếp tệp PDF:
- Bật Header `Access-Control-Expose-Headers: Content-Disposition` để trình duyệt đọc được tên tệp gợi ý.
- Trả `File(exported.Content, "application/pdf", exported.FileName)`.
- Nếu vi phạm quyền -> trả JSON HTTP `403`; nếu lỗi nghiệp vụ -> trả JSON HTTP `400`.

---

## 3. Cấu Trúc Chuẩn Hóa Của API Response (`ApiResponse<T>`)

### 3.1. Thành công (HTTP `200 OK`)
```json
{
  "statusCode": 200,
  "message": "Success",
  "data": {
    "orderId": 1,
    "recordId": 1,
    "sampleType": "MÁU",
    "status": "COMPLETED",
    "results": []
  },
  "traceId": "0HN7GF9Q1K2A5:00000003",
  "duration": 14
}
```

### 3.2. Từ chối quyền truy cập (HTTP `403 Forbidden`)
```json
{
  "statusCode": 403,
  "message": "Bạn chỉ có quyền xem kết quả xét nghiệm trong hồ sơ của chính mình.",
  "data": null,
  "traceId": "0HN7GF9Q1K2A5:00000004",
  "duration": 3
}
```

### 3.3. Lỗi nghiệp vụ / Dữ liệu không hợp lệ (HTTP `400 Bad Request`)
```json
{
  "statusCode": 400,
  "message": "Mã vạch hồ sơ (SID) 'SID-2026-0012' đã tồn tại trên hệ thống.",
  "data": null,
  "traceId": "0HN7GF9Q1K2A5:00000005",
  "duration": 4
}
```

### 3.4. Danh sách phân trang (`PaginationList<T>`)
Các endpoint `POST .../filter` trả `data` chứa `dataCount`, `totalCount`, `pageNumber`, `pageSize` và mảng `data`.

---

## 4. Cách Frontend (`VnuaCare-UI`) Xử Lý Request Tập Trung

Trong [httpClient.js](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-UI/src/api/httpClient.js) và [recordApi.js](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-UI/src/api/recordApi.js):
- **`getAuthHeaders()`**: Tự lấy `accessToken` từ `localStorage` hoặc `sessionStorage` để gắn `Authorization: Bearer ...`.
- **`apiRequest(path, options)`**:
  - Gặp `401`: gọi `clearAuthSessionOnUnauthorized()` xóa token và phát sự kiện `window.dispatchEvent(new Event('vnuacare:unauthorized'))` -> `AuthProvider` tự đưa về trang Đăng nhập.
  - Gặp `403` hoặc `400`: gọi `parseApiError()` gom lỗi tiếng Việt từ `message` / `errors` / `title` để hiển thị trên UI.
- **`apiGetOptional(path, fallback)`**: Dùng cho các dropdown hoặc tab chưa có bản ghi để trả về giá trị mặc định (`[]` hoặc `null`) mà không làm văng lỗi toàn trang.
- **`downloadHealthRecordPdfApi(recordId)`**: Gửi `GET` kèm JWT Token (bắt cả `401` tự đăng xuất và `403`/`400`), đọc tên file từ Header `Content-Disposition`, tạo `Blob` + `URL.createObjectURL(blob)` để trình duyệt tải tệp `.pdf` về máy.
