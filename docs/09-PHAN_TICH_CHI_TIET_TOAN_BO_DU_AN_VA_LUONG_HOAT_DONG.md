# PHÂN TÍCH CHI TIẾT TOÀN BỘ DỰ ÁN VNUACARE & LUỒNG HOẠT ĐỘNG (ĐẦY ĐỦ 100% CHỨC NĂNG)

Tài liệu này mô tả đầy đủ, không bỏ sót bất kỳ chức năng nào của toàn bộ hệ thống **VnuaCare** (Hệ thống Quản lý Sức khỏe Định kỳ Cán bộ, Giảng viên Học viện Nông nghiệp Việt Nam), bao gồm cả **Backend (`VnuaCare-API`)** và **Frontend (`VnuaCare-UI`)**.

---

## MỤC LỤC

1. [Tổng quan công nghệ & Kiến trúc hệ thống](#1-tổng-quan-công-nghệ--kiến-trúc-hệ-thống)
2. [Vòng đời 1 HTTP Request & Chuẩn phản hồi API](#2-vòng-đời-1-http-request--chuẩn-phản-hồi-api)
3. [Thiết kế Cơ sở dữ liệu (16 Entity SQL Server)](#3-thiết-kế-cơ-sở-dữ-liệu-16-entity-sql-server)
4. [Hệ thống Bảo mật: JWT, Phân quyền RBAC & Chống IDOR](#4-hệ-thống-bảo-mật-jwt-phân-quyền-rbac--chống-idor)
5. [Phân tích chi tiết TOÀN BỘ 13 Module Backend (77 Endpoint)](#5-phân-tích-chi-tiết-toàn-bộ-13-module-backend-77-endpoint)
   - 5.1. Module Xác thực người dùng (`AuthorizationController`)
   - 5.2. Module Tài khoản & Hồ sơ cá nhân (`UserController`)
   - 5.3. Module Quản lý Cán bộ & Khoa/Phòng (`StaffController`)
   - 5.4. Module Quản lý Bác sĩ & Chuyên khoa (`DoctorController`)
   - 5.5. Module Quản lý Đợt khám sức khỏe (`CampaignController`)
   - 5.6. Module Hồ sơ khám tổng hợp, Cảnh báo suy giảm & Xuất PDF (`HealthCheckupRecordController`)
   - 5.7. Module Thể lực & Chỉ số sinh tồn (`VitalSignsController`)
   - 5.8. Module Khám Lâm sàng Nội khoa (`InternalMedicineController`)
   - 5.9. Module Khám Chuyên khoa lẻ (`SpecialistExamController`)
   - 5.10. Module Chẩn đoán hình ảnh & Thăm dò chức năng (`DiagnosticReportController`)
   - 5.11. Module Xét nghiệm Cận lâm sàng (`LabTestController`)
   - 5.12. Module Nhật ký gửi Email (`EmailLogController`)
   - 5.13. Module Quản trị Hệ thống & Bộ nhớ đệm (`CacheController`)
6. [Tầng Hạ tầng (`VnuaCare.Infrastructure`) & Bộ nhớ đệm Cache](#6-tầng-hạ-tầng-vnuacareinfrastructure--bộ-nhớ-đệm-cache)
7. [Phân tích chi tiết TOÀN BỘ Giao diện Frontend (`VnuaCare-UI`) — 11 Màn hình](#7-phân-tích-chi-tiết-toàn-bộ-giao-diện-frontend-vnuacare-ui--11-màn-hình)
8. [Cấu hình môi trường & Quy trình vận hành thực tế](#8-cấu-hình-môi-trường--quy-trình-vận-hành-thực-tế)

---

## 1. Tổng quan công nghệ & Kiến trúc hệ thống

### 1.1. Ngăn xếp công nghệ (Tech Stack)

| Thành phần | Công nghệ sử dụng | Vai trò |
|---|---|---|
| **Backend Framework** | ASP.NET Core Web API (.NET 9) | Xây dựng hệ thống RESTful API hiệu năng cao |
| **Kiến trúc phần mềm** | Clean Architecture (5 Project) + CQRS (MediatR) | Tách bạch lớp API, Nghiệp vụ, Dữ liệu, Hạ tầng và Dùng chung |
| **Truy cập CSDL** | Entity Framework Core 9 + Dapper + SQL Server (`VnuaCareDB`) | Dual DbContext (tách Context Ghi & Context Đọc `AsNoTracking`) |
| **Bộ nhớ đệm (Cache)** | `InMemoryCacheService` (RAM Singleton) & `RedisCacheService` (StackExchange.Redis) | Cache-Aside giảm tải SQL Server, chuyển đổi qua `appsettings.json` |
| **Xác thực & Mật khẩu** | JWT Bearer Token + Refresh Token + BCrypt (`BCrypt.Net-Next`) | Xác thực không trạng thái và băm mật khẩu an toàn |
| **Gửi Email** | MailKit 5.0 (SMTP Gmail SSL/TLS) | Gửi OTP quên mật khẩu và Email cảnh báo suy giảm sức khỏe |
| **Xuất tệp PDF** | QuestPDF (`2023.12.6`, Community License) | Vẽ Phiếu khám sức khỏe chuẩn khổ A4 ngay trên máy chủ |
| **Ghi nhật ký (Logging)** | Serilog | Ghi vết quá trình xử lý nghiệp vụ và lỗi hệ thống |
| **Frontend Framework** | React + Vite (JavaScript ESM) | Giao diện đơn trang (SPA) cho Quản trị, Bác sĩ và Cổng Cán bộ |

### 1.2. Sơ đồ Kiến trúc 5 tầng (Clean Architecture)

```mermaid
flowchart TD
    UI["VnuaCare-UI (React + Vite)\nAdmin / Bác sĩ / Cổng Cán bộ"]
    HTTP["httpClient.js + api-router.js\nTự gắn JWT Bearer Token & xử lý 401/403"]
    API["1. VnuaCare.API (13 Controllers)\nProgram.cs, Swagger, CORS, JWT Middleware"]
    BASE["ApiControllerBase (VnuaCare.Shared)\nExecuteFuntion -> HTTP 200 / 400 / 403 + TraceId + Duration"]
    MED["MediatR Pipeline (CQRS)\nPhân tách Command (Ghi) và Query (Đọc)"]
    BIZ["2. VnuaCare.Business (12 Modules)\nKiểm tra Role (RBAC) + IDOR + Nghiệp vụ + Cache-Aside"]
    CACHE["ICacheService\nInMemoryCacheService / RedisCacheService"]
    INFRA["4. VnuaCare.Infrastructure\nQuestPdfService | EmailService | JwtService | PasswordHasher"]
    DATA["3. VnuaCare.Data (Dual DbContext)\nVnuaCareDataContext (Ghi) | VnuaCareReadDataContext (Đọc)"]
    DB[("SQL Server: VnuaCareDB\n16 Bảng thực thể")]

    UI --> HTTP --> API --> BASE --> MED --> BIZ
    BIZ --> CACHE
    BIZ --> INFRA
    BIZ --> DATA --> DB
```

### 1.3. Vai trò cụ thể của 5 Project Backend

1. **`VnuaCare.API`**: Tầng trình bày HTTP. Chứa 13 Controller, `Program.cs` (đăng ký Dependency Injection, JWT, CORS, Swagger, CacheProvider), `appsettings.json`. Controller **không chứa logic nghiệp vụ**, chỉ chuyển tiếp sang `IMediator.Send(...)` (riêng `CacheController` gọi trực tiếp `ICacheService`).
2. **`VnuaCare.Business`**: Trái tim nghiệp vụ. Tổ chức theo từng phân hệ (`Business/<Module>/`), mỗi phân hệ gồm:
   - `<Module>Constant.cs`: Khai báo `CachePrefix` và hàm dựng khóa Cache (`BuildCacheKey`).
   - `<Module>Model.cs`: Toàn bộ lớp truyền dữ liệu (DTO: FilterModel, SelectModel, CreateModel, UpdateModel, ViewModel).
   - `<Module>Commands/`: Các lệnh thay đổi dữ liệu (`Create`, `Update`, `Delete`, `Save`, `Send`, `Import`) — luôn dùng `VnuaCareDataContext` (Ghi) và xóa Cache sau khi lưu.
   - `<Module>Queries/`: Các truy vấn đọc dữ liệu (`GetById`, `GetFilter`, `GetCombox`, `GetByRecordId`, `ExportPdf`) — luôn dùng `VnuaCareReadDataContext` với `.AsNoTracking()` và cơ chế Cache-Aside.
   - `Services/`: Các giao diện trừu tượng (`ICacheService`, `IEmailService`, `IPdfService`, `IJwtService`, `IBcryptPasswordHasher`).
3. **`VnuaCare.Data`**: Ánh xạ 16 bảng SQL Server (`Systems/Context/Vc*.cs`) và 2 DbContext (`VnuaCareDataContext`, `VnuaCareReadDataContext`).
4. **`VnuaCare.Infrastructure`**: Triển khai cụ thể các giao diện hạ tầng phụ thuộc thư viện ngoài (`Pdf/QuestPdfService.cs`, `Pdf/HealthCheckupDocument.cs`, `Services/EmailService.cs`, `Services/JwtService.cs`, `Services/PasswordHasher.cs`).
5. **`VnuaCare.Shared`**: Thành phần dùng chung (`ApiControllerBase.cs`, `ApiResponse<T>`, `PaginationList<T>`, `IContextAccessor`, `HttpContextAccessorWrapper`, Enum `Role` / `Status`, `EmailSettings`, `ValidationUtils`).

---

## 2. Vòng đời 1 HTTP Request & Chuẩn phản hồi API

Mọi Request từ Frontend đến Backend đều đi qua đúng 8 bước sau:

1. **Frontend gọi API**: File trong `src/api/*.js` gọi `apiRequest()` (hoặc `apiGetOptional()` / `downloadHealthRecordPdfApi()`) tại `src/api/httpClient.js`, tự động đính kèm Header `Authorization: Bearer <accessToken>`.
2. **ASP.NET Core Middleware Pipeline** (`Program.cs`):
   - `UseHttpsRedirection()` (bỏ qua nếu bật `MobileLanEnabled` khi chạy LAN dev).
   - `UseStaticFiles()` -> `UseRouting()` -> `UseCors()` (`AllowAll_Dev` ở Dev, `WebAppPolicy` đọc từ `CorsSettings:AllowedOrigins` ở Production).
   - `UseAuthentication()`: Giải mã JWT, kiểm tra chữ ký `Secret`, `Issuer`, `Audience`, thời hạn `exp`, gán `ClaimsPrincipal` vào `HttpContext.User`.
   - `UseAuthorization()`: Kiểm tra thuộc tính `[Authorize]` / `[Authorize(Roles = ...)]` trên Controller/Action. Nếu thiếu hoặc sai token -> trả **HTTP `401 Unauthorized`**. Nếu sai Role khai báo trên Attribute -> trả **HTTP `403 Forbidden`**.
3. **Controller & `ApiControllerBase.ExecuteFuntion`**:
   - Khởi động đồng hồ `Stopwatch` đo thời gian xử lý (`duration` tính bằng ms).
   - Gọi `_mediator.Send(command/query)`.
4. **Handler trong `VnuaCare.Business`**:
   - Đọc `Role` và `UserId` đang đăng nhập qua `IContextAccessor` (trích xuất từ JWT Claims).
   - Kiểm tra phân quyền (RBAC) và chống truy cập chéo hồ sơ (IDOR).
   - Xác thực dữ liệu đầu vào (`ArgumentException` nếu sai).
   - Đọc/ghi dữ liệu qua Cache + DbContext + Infrastructure Service.
   - Ghi log bằng `Serilog`.
5. **Đóng gói phản hồi chuẩn (`ApiResponse<T>`)** tại `ApiControllerBase.cs`:
   - Thành công -> **HTTP `200 OK`**: `{ data, message: "Success", statusCode: 200, traceId, duration }`.
   - Ném `UnauthorizedAccessException` -> **HTTP `403 Forbidden`**: `{ data: null, message, statusCode: 403, traceId, duration }`.
   - Ném lỗi nghiệp vụ (`ArgumentException`, `InvalidOperationException`...) -> **HTTP `400 Bad Request`**: `{ data: null, message, statusCode: 400, traceId, duration }`.
   - Riêng endpoint xuất PDF (`export-pdf`) trả trực tiếp tệp nhị phân `Content-Type: application/pdf` kèm Header `Content-Disposition` (được mở qua `Access-Control-Expose-Headers`).
6. **Frontend nhận phản hồi (`httpClient.js`)**:
   - Nếu `401`: Gọi `clearAuthSessionOnUnauthorized()` xóa `localStorage`/`sessionStorage`, phát sự kiện `vnuacare:unauthorized` để `AuthProvider` tự đăng xuất về trang Login.
   - Nếu `403` hoặc `400`: Đọc chuỗi thông báo tiếng Việt từ `message` / `errors` / `title` hiển thị lên giao diện.

---

## 3. Thiết kế Cơ sở dữ liệu (16 Entity SQL Server)

### 3.1. Sơ đồ quan hệ thực thể (ERD)

```mermaid
erDiagram
    vc_users ||--o| vc_staffs : "1-1 hồ sơ cán bộ"
    vc_users ||--o| vc_doctors : "1-1 hồ sơ bác sĩ"
    vc_departments ||--o{ vc_staffs : "thuộc khoa/phòng"
    vc_specialties ||--o{ vc_doctors : "thuộc chuyên khoa"

    vc_checkup_campaigns ||--o{ vc_health_checkup_records : "tổ chức đợt khám"
    vc_staffs ||--o{ vc_health_checkup_records : "nhiều hồ sơ qua các năm"
    vc_doctors ||--o{ vc_health_checkup_records : "ký duyệt kết luận"

    vc_health_checkup_records ||--o| vc_vital_signs : "1-1 Thể lực & Sinh tồn"
    vc_health_checkup_records ||--o| vc_internal_medicine_exams : "1-1 Khám Nội khoa"
    vc_health_checkup_records ||--o{ vc_specialist_exams : "1-N Chuyên khoa lẻ"
    vc_health_checkup_records ||--o{ vc_diagnostic_reports : "1-N CĐHA & Thăm dò"
    vc_health_checkup_records ||--o{ vc_lab_test_orders : "1-N Phiếu xét nghiệm"
    vc_lab_test_orders ||--o{ vc_lab_test_results : "1-N Chỉ số kết quả"
    vc_lab_indicator_catalog ||--o{ vc_lab_test_results : "tham chiếu ngưỡng chuẩn"
```

### 3.2. Chi tiết toàn bộ 16 Entity trong `VnuaCare.Data/Systems/Context/`

| STT | Entity Class | Bảng SQL Server | Khóa chính | Nhiệm vụ & Trường trọng yếu |
|---|---|---|---|---|
| 1 | `VcUsers` | `vc_users` | `user_id` | Tài khoản đăng nhập: `username`, `password_hash` (BCrypt), `full_name`, `email`, `role`, `is_active`, `refresh_token`, `reset_password_otp`, `reset_password_otp_expiry`. |
| 2 | `VcDepartments` | `vc_departments` | `department_id` | Danh mục Khoa / Phòng ban của Học viện VNUA (`department_code`, `department_name`). |
| 3 | `VcStaffs` | `vc_staffs` | `staff_id` | Hồ sơ công tác cán bộ: `user_id`, `department_id`, `employee_code`, `gender`, `date_of_birth`, `academic_title`, `job_title`, `phone_number`, `address`, `avatar_url`. |
| 4 | `VcSpecialties` | `vc_specialties` | `specialty_id` | Danh mục Chuyên khoa bác sĩ (`specialty_name`, `specialty_description`). |
| 5 | `VcDoctors` | `vc_doctors` | `doctor_id` | Hồ sơ bác sĩ khám bệnh: `user_id`, `specialty_id`, `doctor_code`, `license_number`, `workplace`, `phone_number`. |
| 6 | `VcCheckupCampaigns` | `vc_checkup_campaigns` | `campaign_id` | Kế hoạch đợt khám định kỳ hàng năm: `campaign_name`, `campaign_code`, `year`, `start_date`, `end_date`, `hospital_partner`, `status`. |
| 7 | `VcHealthCheckupRecords` | `vc_health_checkup_records` | `record_id` | Hồ sơ khám tổng hợp của 1 cán bộ trong 1 đợt: `campaign_id`, `staff_id`, `sid_code`, `examination_date`, `actual_checkup_date`, `medical_history_personal`, `medical_history_family`, `health_classification` (`Loại I`–`V`), `general_conclusion`, `recommendations`, `concluded_by_doctor_id`, `concluded_at`, `status`, `report_pdf_url`. |
| 8 | `VcVitalSigns` | `vc_vital_signs` | `vital_sign_id` | Đo thể lực & sinh tồn (1-1 với hồ sơ): `height_cm`, `weight_kg`, `bmi`, `waist_cm`, `systolic_bp`, `diastolic_bp`, `heart_rate_bpm`, `respiratory_rate`, `spo2_percent`, `measured_by`. |
| 9 | `VcInternalMedicineExams` | `vc_internal_medicine_exams` | `internal_exam_id` | Khám Nội khoa tổng quát 6 hệ cơ quan: `circulatory_desc`, `respiratory_desc`, `digestive_desc`, `urinary_desc`, `musculoskeletal_desc`, `neurological_desc`, `conclusion`, `health_class`, `examining_doctor_id`. |
| 10 | `VcSpecialistExams` | `vc_specialist_exams` | `specialist_exam_id` | Khám Chuyên khoa lẻ (`specialty_type`: `EYE`, `ENT`, `DENTAL`, `DERMATOLOGY`, `SURGERY`, `OBSTETRICS`), thị lực 4 ô mắt, tai-mũi-họng, hàm trên/dưới/công thức răng, da/ngoại/sản, `conclusion`, `health_class`. |
| 11 | `VcDiagnosticReports` | `vc_diagnostic_reports` | `report_id` | Phiếu CĐHA & Thăm dò chức năng (`modality_type`: `ULTRASOUND`, `XRAY`, `ECG`, `ENDOSCOPY`, `CT`, `MRI`), `exam_title`, `technique_description`, `findings_data` (JSON phân vùng giải phẫu), `conclusion`, `image_urls`, `reading_doctor_id`, `approving_doctor_id`, `performed_at`. |
| 12 | `VcLabIndicatorCatalog` | `vc_lab_indicator_catalog` | `indicator_id` | Danh mục 34 chỉ số xét nghiệm chuẩn: `indicator_code`, `indicator_name`, `category_group` (`HEMATOLOGY`, `BIOCHEMISTRY`, `URINALYSIS`), `unit`, `ref_min`, `ref_max`, `ref_text_range`, `gender_specific`, `measuring_device`. |
| 13 | `VcLabTestOrders` | `vc_lab_test_orders` | `order_id` | Phiếu chỉ định lấy mẫu xét nghiệm: `record_id`, `service_id`, `sample_barcode`, `sample_type` (`MÁU`, `NƯỚC TIỂU`), `collected_at`, `received_at`, `status`. |
| 14 | `VcLabTestResults` | `vc_lab_test_results` | `result_id` | Kết quả từng chỉ số xét nghiệm: `order_id`, `indicator_id`, `result_value`, `numeric_value`, `flag` (`NORMAL`, `HIGH`, `LOW`, `ABNORMAL`), `note`, `created_at`. |
| 15 | `VcEmailLogs` | `vc_email_logs` | `email_log_id` | Nhật ký email hệ thống đã gửi: `recipient_email`, `recipient_name`, `subject`, `body`, `sent_status` (`Success`/`Failed`), `error_message`, `reference_type`, `reference_id`, `sent_at`. |
| 16 | `VcCampaignRegistrations` | `vc_campaign_registrations` | `registration_id` | Thực thể đăng ký đợt khám trực tuyến (đã ánh xạ Entity sẵn trong `VnuaCare.Data`, tạm thời chưa bật luồng nghiệp vụ đăng ký/dịch vụ bổ sung & kê đơn theo phạm vi hiện tại). |

---

## 4. Hệ thống Bảo mật: JWT, Phân quyền RBAC & Chống IDOR

### 4.1. Định nghĩa 4 vai trò (`Role` Enum)

| Vai trò | Tên tiếng Việt | Phạm vi truy cập giao diện (UI) | Phạm vi nghiệp vụ (Backend) |
|---|---|---|---|
| **`SUPER_ADMIN`** | Quản trị hệ thống | Toàn bộ 8 menu quản trị + Tab 3 Quản trị Bộ nhớ đệm | Toàn quyền CRUD mọi phân hệ, quản lý tài khoản người dùng, gửi Email, xóa Cache, xuất mọi PDF. |
| **`HEALTH_ADMIN`** | Quản trị y tế | 7 menu quản trị (ẩn `Quản lý người dùng`) + Tab 3 Quản trị Bộ nhớ đệm | Quản trị đợt khám, cán bộ, bác sĩ, hồ sơ khám, 5 chuyên khoa, gửi cảnh báo Email, nhật ký Email, xóa Cache, xuất mọi PDF. |
| **`DOCTOR`** | Bác sĩ | 3 menu: `Bảng điều khiển`, `Hồ sơ khám cán bộ`, `Cài đặt` (2 tab cá nhân) | Xem hồ sơ khám, nhập/sửa/xóa kết quả 5 tab khám chuyên môn, cập nhật kết luận tổng thể, xuất PDF hồ sơ. Bị chặn quản trị User/Campaign/EmailLog/Cache. |
| **`STAFF`** | Cán bộ / Giảng viên | Chuyển riêng vào **Cổng Cán bộ (`/staff-portal`)** (chế độ chỉ đọc + tự đổi mật khẩu) | Chỉ đọc hồ sơ khám, 5 phần kết quả và xuất PDF của **chính mình**; chỉ sửa được hồ sơ cá nhân (`/me`) & đổi mật khẩu. Bị chặn xem danh sách cán bộ toàn trường (`GetComboxStaffQuery`, `GetFilterStaffQuery`). |

### 4.2. Cơ chế chống truy cập chéo dữ liệu (IDOR Protection)

Mọi truy vấn đọc dữ liệu nhạy cảm theo ID (`GetHealthCheckupRecordByIdIndex`, `GetFilterHealthCheckupRecordQuery`, `GetVitalSignsByRecordIdQuery`, `GetInternalMedicineExamByRecordIdQuery`, `GetSpecialistExamsByRecordIdQuery`, `GetDiagnosticReportsByRecordIdQuery`, `GetLabTestsByRecordIdQuery`, `ExportHealthCheckupPdfQuery`, `GetStaffByIdIndex`, `UpdateStaffCommand`) đều kiểm tra khi vai trò là `STAFF`:
- Đối chiếu trực tiếp `record.Staff.UserId == _contextAccessor.UserId.Value`.
- Nếu `STAFF` sửa `recordId` trên URL/Postman sang hồ sơ của người khác -> ném `UnauthorizedAccessException` -> Backend trả **HTTP `403 Forbidden`** ngay lập tức.

---

## 5. Phân tích chi tiết TOÀN BỘ 13 Module Backend (77 Endpoint)

### 5.1. Module 1: Xác thực người dùng (`AuthorizationController` — `/api/v1/authorization`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `POST /login` | `UserLoginCommand` | Công khai | Tìm `VcUsers` theo `username`, xác minh mật khẩu BCrypt (`IBcryptPasswordHasher`), kiểm tra `IsActive`, sinh `AccessToken` (JWT 120 phút chứa `UserId`, `Username`, `Role`) + `RefreshToken`, lưu `RefreshToken` vào `vc_users`, trả kèm thông tin cơ bản. |
| `POST /refreshtoken` | `RefreshTokenCommand` | Công khai | Xác thực `RefreshToken` khớp trong CSDL và chưa hết hạn, cấp cặp `AccessToken` + `RefreshToken` mới. |
| `POST /logout` | `UserLogoutCommand` | Công khai | Thu hồi/xóa `RefreshToken` của phiên làm việc khỏi `vc_users`. |
| `POST /forgot-password` | `ForgotPasswordCommand` | Công khai | Tìm tài khoản theo `email`, sinh mã OTP 6 số có hạn dùng, lưu vào `vc_users`, gửi email OTP qua `IEmailService` (MailKit) và tự động ghi nhật ký vào `vc_email_logs` (`reference_type = "ForgotPassword"`). |
| `POST /reset-password` | `ResetPasswordWithTokenCommand` | Công khai | Kiểm tra email + mã OTP khớp và chưa hết hạn, băm mật khẩu mới bằng BCrypt, cập nhật `password_hash`, xóa OTP cũ. |
| `GET /check-token` | `CheckTokenQuery` | `[Authorize]` | Đọc `UserId` từ JWT hiện tại, truy vấn thông tin phiên đăng nhập còn hợp lệ hay không để Frontend giữ trạng thái khi F5. |

---

### 5.2. Module 2: Quản lý Tài khoản & Hồ sơ cá nhân (`UserController` — `/api/v1/users`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `GET /me` | `GetMyProfileQuery` | Mọi vai trò đã đăng nhập | Lấy thông tin tài khoản hiện tại kèm `staffProfile` (nếu là `STAFF` — nối Khoa/Phòng) hoặc `doctorProfile` (nếu là `DOCTOR` — nối Chuyên khoa). |
| `PUT /profile` | `UpdateMyProfileCommand` | Mọi vai trò đã đăng nhập | Cho phép tự cập nhật `FullName`, `Email` trên `vc_users`; nếu là `STAFF` cập nhật thêm `PhoneNumber`, `Address`, `AvatarUrl`, `Gender`, `DateOfBirth` trên `vc_staffs`. Xóa Cache liên quan. |
| `POST /change-password` | `ChangePassUserCommand` | Mọi vai trò đã đăng nhập | Xác minh `OldPassword` bằng BCrypt, kiểm tra `NewPassword == ConfirmPassword`, lưu `PasswordHash` mới. |
| `GET /select` | `GetComboxUserQuery` | Admin | Lấy danh sách tài khoản rút gọn phục vụ dropdown (lọc theo `role`, `isActive`), dùng Cache-Aside. |
| `GET /roles` | `GetComboxRoleQuery` | Đã đăng nhập | Trả về danh sách 4 vai trò chuẩn (`SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR`, `STAFF`). |
| `POST /filter` | `GetFilterUserQuery` | `SUPER_ADMIN` | Tìm kiếm theo từ khóa (`username`, `fullName`, `email`), lọc theo `role`/`isActive`, phân trang `PaginationList<UserModel>`. |
| `GET /{id}` | `GetUserByIdIndex` | `SUPER_ADMIN` | Xem chi tiết 1 tài khoản theo `userId` (Cache-Aside). |
| `POST /add` | `CreateUserCommand` | `SUPER_ADMIN` | Kiểm tra trùng `username`/`email`, băm mật khẩu BCrypt, tạo bản ghi `vc_users`, xóa Cache `users`. |
| `PUT /update` | `UpdateUserCommand` | `SUPER_ADMIN` | Cập nhật `fullName`, `email`, `role`, `isActive` (chống tự khóa tài khoản đang dùng), xóa Cache. |
| `DELETE /{id}` | `DeleteUserCommand` | `SUPER_ADMIN` | Kiểm tra ràng buộc liên kết (`vc_staffs`/`vc_doctors`) và xóa tài khoản, xóa Cache. |
| `POST /{id}/reset-password` | `ResetPasswordUserCommand` | `SUPER_ADMIN` | Quản trị viên đặt lại mật khẩu mới trực tiếp cho tài khoản bất kỳ mà không cần mật khẩu cũ. |

---

### 5.3. Module 3: Quản lý Cán bộ & Khoa/Phòng (`StaffController` — `/api/v1/staffs`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `POST /filter` | `GetFilterStaffQuery` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Lọc & phân trang danh sách cán bộ theo từ khóa (họ tên từ `vc_users`, mã CB, email, SĐT), theo `departmentId`, `gender`. |
| `GET /{id}` | `GetStaffByIdIndex` | Admin/Bác sĩ; `STAFF` chỉ xem của mình (IDOR) | Xem chi tiết hồ sơ công tác 1 cán bộ kèm thông tin `User` và `Department`. |
| `POST /add` | `CreateStaffCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Kiểm tra trùng mã CB/username/email, tạo đồng thời `VcUsers` (vai trò `STAFF`, lưu `FullName`) và `VcStaffs`, xóa Cache `staffs` & `users`. |
| `PUT /update` | `UpdateStaffCommand` | Admin; `STAFF` chỉ tự sửa thông tin cho phép | Cập nhật đồng bộ `FullName`/`Email` trên `vc_users` và thông tin công tác trên `vc_staffs`, xóa Cache. |
| `DELETE /{staffId}` | `DeleteStaffCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Kiểm tra ràng buộc hồ sơ khám trước khi xóa, xóa Cache `staffs`. |
| `GET /select` | `GetComboxStaffQuery` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` (**chặn `STAFF`**) | Danh mục chọn cán bộ rút gọn (lọc theo `departmentId`), lưu đệm Cache-Aside. |
| `GET /departments` | `GetComboxDepartmentQuery` | Đã đăng nhập | Danh mục Khoa / Phòng ban VNUA, lưu đệm Cache-Aside. |
| `POST /import-batch` | `ImportrStaffFormExcelCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Nhập hàng loạt danh sách cán bộ từ dữ liệu Excel Frontend đọc lên: tự kiểm tra trùng mã/email, ánh xạ phòng ban, tạo hàng loạt tài khoản + hồ sơ cán bộ, trả báo cáo số dòng thành công/lỗi, xóa Cache. |

---

### 5.4. Module 4: Quản lý Bác sĩ & Chuyên khoa (`DoctorController` — `/api/v1/doctors`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `POST /filter` | `GetFilterDoctorQuery` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Lọc & phân trang danh sách bác sĩ theo từ khóa (`fullName`, `doctorCode`, chứng chỉ hành nghề) và `specialtyId`. |
| `GET /select` | `GetComboxDocTorQuery` | Đã đăng nhập | Danh mục chọn bác sĩ rút gọn (lọc theo `specialtyId`), dùng Cache-Aside. |
| `GET /specialties` | `GetComboxSpecialtyQuery` | Đã đăng nhập | Danh mục Chuyên khoa (`vc_specialties`), dùng Cache-Aside. |
| `GET /{id}` | `GetDoctorByIdIndex` | Admin/Bác sĩ | Chi tiết 1 bác sĩ kèm `User` và `Specialty`. |
| `POST /add` | `CreateDoctorCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Tạo đồng thời tài khoản `VcUsers` (vai trò `DOCTOR`, lưu `FullName`) và `VcDoctors`, kiểm tra trùng mã BS, xóa Cache `doctors`. |
| `PUT /update` | `UpdateDoctorCommand` | Admin; `DOCTOR` chỉ sửa hồ sơ của chính mình | Cập nhật đồng bộ `vc_users` và `vc_doctors`, xóa Cache. |
| `DELETE /{doctorId}` | `DeleteDoctorCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Xóa hồ sơ bác sĩ khi không vi phạm khóa ngoại, xóa Cache `doctors`. |

---

### 5.5. Module 5: Quản lý Đợt khám sức khỏe (`CampaignController` — `/api/v1/campaigns`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `GET /{id}` | `GetCampaignByIdIndex` | Đã đăng nhập | Xem chi tiết 1 đợt khám theo `campaignId` (Cache-Aside). |
| `GET /select` | `GetComboxCampaignQuery` | Đã đăng nhập | Danh sách các đợt khám (hỗ trợ lọc theo `year`, `status`), dùng cho dropdown lọc và bảng quản lý đợt khám (Cache-Aside). |
| `POST /add` | `CreateCampaignCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Kiểm tra trùng `campaignCode`, ngày kết thúc >= ngày bắt đầu, tạo đợt khám mới, xóa Cache `campaigns`. |
| `PUT /update` | `UpdateCampaignCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Cập nhật thông tin, bệnh viện đối tác, trạng thái (`PLANNING`, `ONGOING`, `COMPLETED`, `CANCELLED`), xóa Cache. |
| `DELETE /{id}` | `DeleteCampaignCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Chặn xóa nếu đợt khám đã có hồ sơ khám sức khỏe liên kết; nếu chưa có thì xóa và làm mới Cache. |

---

### 5.6. Module 6: Hồ sơ khám tổng hợp, Cảnh báo suy giảm & Xuất PDF (`HealthCheckupRecordController` — `/api/v1/healthcheckuprecords`)

Đây là **Module trung tâm** điều phối toàn bộ quy trình khám sức khỏe (12 Endpoint):

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `GET /doctors`, `GET /staffs`, `GET /departments`, `GET /campaigns` | 4 Query Combobox tương ứng | Đã đăng nhập (`staffs` chặn `STAFF`) | Cung cấp bộ danh mục chọn nhanh cho thanh bộ lọc và biểu mẫu lập hồ sơ. |
| `POST /filter` | `GetFilterHealthCheckupRecordQuery` | Mọi vai trò (`STAFF` tự ép lọc chỉ hồ sơ của mình) | Lọc & phân trang hồ sơ theo `textSearch`, `campaignId`, `departmentId`, `staffId`, `status`, `healthClassification`. |
| `GET /{id}` | `GetHealthCheckupRecordByIdIndex` | Mọi vai trò (`STAFF` có kiểm tra IDOR) | Chi tiết thông tin chung, tiền sử, phân loại, kết luận và lời dặn của 1 hồ sơ (Cache-Aside). |
| `POST /add` | `CreateHealthCheckupRecordCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Kiểm tra tồn tại Đợt khám / Cán bộ / Bác sĩ, chống trùng mã vạch `SidCode`, chống trùng 1 cán bộ tạo 2 hồ sơ trong cùng 1 đợt, lưu hồ sơ và xóa Cache `healthcheckuprecord`. |
| `PUT /update` | `UpdateHealthCheckupRecordCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Cập nhật tiền sử bản thân/gia đình, kết luận chung, lời dặn, phân loại tổng thể (`Loại I`–`V`), bác sĩ kết luận, trạng thái (`PENDING`/`IN_PROGRESS`/`COMPLETED`/`CANCELLED`), xóa Cache. |
| `DELETE /{id}` | `DeleteHealthCheckupRecordCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Xóa hồ sơ khám sức khỏe và xóa Cache tương ứng. |
| `GET /declined-health` | `GetDeclinedHealthRecordsQuery` | `SUPER_ADMIN`, `HEALTH_ADMIN` | **So sánh sức khỏe qua các năm**: Gom toàn bộ hồ sơ `COMPLETED` theo từng cán bộ, sắp xếp theo `Campaign.Year`, quy đổi xếp loại (`Loại I = 1` ... `Loại V = 5`). Nếu hạng năm đang xét tệ hơn năm liền trước (số lớn hơn, VD: Loại II -> Loại III) thì trả về kèm lịch sử đã gửi email cảnh báo hay chưa (đối chiếu `vc_email_logs`). |
| `POST /send-health-alert` | `SendHealthDeclineAlertCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN` | **Gửi Email cảnh báo suy giảm sức khỏe**: Hỗ trợ gửi lẻ theo `RecordId` hoặc hàng loạt theo `CampaignId`. Chống gửi lặp nếu đã gửi thành công trước đó (trừ khi bật `ForceResend = true`). Dựng Email HTML chi tiết (xếp loại năm trước -> năm hiện tại, kết luận & lời dặn), gửi qua `IEmailService` (MailKit), ghi kết quả vào `vc_email_logs` (`reference_type = "HealthCheckupRecord"`, `reference_id = recordId`) và trả thống kê (`sentCount`, `skippedCount`, `failedCount`). |
| `GET /{id}/export-pdf` | `ExportHealthCheckupPdfQuery` | Mọi vai trò (`STAFF` có kiểm tra IDOR) | **Xuất Phiếu Khám Sức Khỏe PDF chuẩn A4**: Nạp đầy đủ 5 phần khám từ `VnuaCareReadDataContext`, bóc JSON `findings_data` của CĐHA và dịch sang tiếng Việt, gọi `IPdfService` (`QuestPdfService` + `HealthCheckupDocument`) vẽ 7 mục chuẩn A4, trả về nhị phân `application/pdf` với tên file không dấu `PhieuKham_VNUA_{Year}_{MaCB}_{Ten}.pdf`. |

#### Sơ đồ luồng Xuất Phiếu Khám PDF (`GET /api/v1/healthcheckuprecords/{id}/export-pdf`)

```mermaid
sequenceDiagram
    participant UI as RecordDetailModal / StaffPortalPage
    participant CTRL as HealthCheckupRecordController
    participant QRY as ExportHealthCheckupPdfQuery
    participant DB as VnuaCareReadDataContext
    participant PDF as QuestPdfService / HealthCheckupDocument

    UI->>CTRL: GET /api/v1/healthcheckuprecords/{id}/export-pdf (JWT)
    CTRL->>QRY: _mediator.Send(new ExportHealthCheckupPdfQuery(id))
    QRY->>DB: Nạp VcHealthCheckupRecords + kiểm tra IDOR nếu Role == STAFF
    QRY->>DB: Nạp song song/tuần tự 5 phân hệ: VitalSigns, InternalMedicine, SpecialistExams, DiagnosticReports, LabOrders+Results
    Note over QRY: Bóc JSON findings_data của CĐHA<br/>Ánh xạ 32 tên cơ quan giải phẫu sang tiếng Việt<br/>Tạo HealthCheckupPdfModel
    QRY->>PDF: GenerateHealthCheckupPdf(model)
    Note over PDF: QuestPDF vẽ 7 phần chuẩn A4<br/>Bảng Xét nghiệm tự lặp header khi sang trang<br/>Tô đỏ chỉ số Cao, tô cam chỉ số Thấp<br/>Khối chữ ký giữ nguyên (ShowEntire)
    PDF-->>CTRL: byte[] + FileName không dấu
    CTRL-->>UI: HTTP 200 (application/pdf + Content-Disposition)
    UI->>UI: response.blob() -> tạo thẻ <a> tự động tải file PDF về máy
```

---

### 5.7. Module 7: Thể lực & Chỉ số sinh tồn (`VitalSignsController` — `/api/v1/vitalsigns`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `GET /{recordId}` | `GetVitalSignsByRecordIdQuery` | Mọi vai trò (`STAFF` check IDOR) | Lấy bản ghi chỉ số sinh tồn (1-1) của hồ sơ, dùng Cache-Aside (`vitalsigns-{recordId}`). |
| `POST /add` | `CreateVitalSignsCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Lưu chiều cao, cân nặng, tự tính BMI nếu cần, vòng bụng, huyết áp tâm thu/tâm trương, mạch, nhịp thở, SpO2; tự chuyển hồ sơ `PENDING` -> `IN_PROGRESS`; xóa Cache. |
| `PUT /update` | `UpdateVitalSignsCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Cập nhật lại các chỉ số sinh tồn (Upsert an toàn nếu cần), xóa Cache `vitalsigns-{recordId}`. |
| `DELETE /{id}` | `DeleteVitalSignsCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Xóa bản ghi sinh tồn theo `vitalSignId` và xóa Cache. |

---

### 5.8. Module 8: Khám Lâm sàng Nội khoa (`InternalMedicineController` — `/api/v1/internalmedicines`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `GET /{recordId}` | `GetInternalMedicineExamByRecordIdQuery` | Mọi vai trò (`STAFF` check IDOR) | Đọc kết quả khám 6 hệ cơ quan Nội khoa theo `recordId` (Cache-Aside `internalmedicine-{recordId}`). |
| `POST /add` | `CreateInternalMedicineExamCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Lưu kết quả 6 hệ cơ quan (Tuần hoàn, Hô hấp, Tiêu hóa, Thận-Tiết niệu, Cơ-Xương-Khớp, Thần kinh), kết luận, phân loại, bác sĩ khám (`ExaminingDoctorId` cho phép null); hỗ trợ Upsert; xóa Cache. |
| `PUT /update` | `UpdateInternalMedicineExamCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Cập nhật kết quả khám Nội khoa và xóa Cache. |
| `DELETE /{id}` | `DeleteInternalMedicineExamCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Xóa kết quả khám Nội khoa theo `internalExamId` và xóa Cache. |

---

### 5.9. Module 9: Khám Chuyên khoa lẻ (`SpecialistExamController` — `/api/v1/specialistexams`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `GET /{recordId}?specialtyType=...` | `GetSpecialistExamsByRecordIdQuery` | Mọi vai trò (`STAFF` check IDOR) | Lấy toàn bộ các chuyên khoa đã khám của hồ sơ (có thể lọc riêng 1 khoa như `EYE`, `ENT`, `DENTAL`, `DERMATOLOGY`, `SURGERY`, `OBSTETRICS`), dùng Cache-Aside. |
| `POST /add` | `CreateSpecialistExamCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Tạo mới (hoặc Upsert nếu cùng `RecordId` + `SpecialtyType`), lưu đúng bộ trường đặc thù từng chuyên khoa (VD: 4 chỉ số thị lực Mắt; Tai trái/phải/Mũi/Họng; Hàm trên/dưới/Công thức răng), xóa Cache. |
| `PUT /update` | `UpdateSpecialistExamCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Cập nhật chi tiết kết quả chuyên khoa lẻ và xóa Cache. |
| `DELETE /{id}` | `DeleteSpecialistExamCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Xóa kết quả chuyên khoa lẻ theo `specialistExamId` và xóa Cache. |

---

### 5.10. Module 10: Chẩn đoán hình ảnh & Thăm dò chức năng (`DiagnosticReportController` — `/api/v1/diagnosticreports`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `GET /{recordId}?modalityType=...` | `GetDiagnosticReportsByRecordIdQuery` | Mọi vai trò (`STAFF` check IDOR) | Lấy danh sách phiếu CĐHA của hồ sơ (lọc tùy chọn theo `ULTRASOUND`, `XRAY`, `ECG`, `ENDOSCOPY`, `CT`, `MRI`), Cache-Aside. |
| `GET /detail/{id}` | `GetDiagnosticReportByIdIndex` | Mọi vai trò (`STAFF` check IDOR) | Xem chi tiết 1 phiếu CĐHA theo `reportId`. |
| `POST /filter` | `GetFilterDiagnosticReportQuery` | Admin / Bác sĩ | Lọc và phân trang toàn bộ phiếu CĐHA trên hệ thống theo hồ sơ, kỹ thuật, bác sĩ đọc. |
| `POST /add` | `CreateDiagnosticReportCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Thêm phiếu CĐHA mới với chuỗi JSON `findingsData` chứa các phân vùng giải phẫu và gạch đầu dòng mô tả, `conclusion`, `imageUrls`, bác sĩ đọc/duyệt; xóa Cache. |
| `PUT /update` | `UpdateDiagnosticReportCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Cập nhật nội dung phiếu CĐHA và xóa Cache. |
| `DELETE /{id}` | `DeleteDiagnosticReportCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Xóa phiếu CĐHA theo `reportId` và xóa Cache. |

---

### 5.11. Module 11: Xét nghiệm Cận lâm sàng (`LabTestController` — `/api/v1/labtests`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `GET /indicators?categoryGroup=...` | `GetLabIndicatorsQuery` | Đã đăng nhập | Lấy danh mục 34 chỉ số xét nghiệm chuẩn (`HEMATOLOGY`, `BIOCHEMISTRY`, `URINALYSIS`) kèm đơn vị đo và ngưỡng `ref_min`/`ref_max`/`ref_text_range`. Cache-Aside theo khóa `lab-indicators-{group}`. |
| `GET /{recordId}` | `GetLabTestsByRecordIdQuery` | Mọi vai trò (`STAFF` check IDOR) | Lấy toàn bộ phiếu chỉ định xét nghiệm (`vc_lab_test_orders`) kèm danh sách kết quả chỉ số con (`vc_lab_test_results` nối `vc_lab_indicator_catalog`), sắp xếp theo nhóm xét nghiệm. Cache-Aside theo khóa `lab-tests-{recordId}`. |
| `POST /orders/add` | `CreateLabTestOrderCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Tạo phiếu chỉ định mẫu bệnh phẩm (`MÁU`, `NƯỚC TIỂU`, `KHÁC`), mã vạch mặc định kế thừa `SidCode` của hồ sơ, tự chuyển hồ sơ `PENDING` -> `IN_PROGRESS`, xóa Cache và trả về `orderId`. |
| `POST /results/save` | `SaveLabTestResultsCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | **Lưu đồng bộ hàng loạt kết quả xét nghiệm**: (1) Nếu `ReplaceAll = true`, tự động xóa các chỉ số cũ không còn trong danh sách gửi lên; (2) Tự parse chuỗi `ResultValue` (hỗ trợ cả `,` và `.`) sang số `NumericValue`; (3) Tự so sánh `NumericValue` với `ref_min`/`ref_max` để gắn cờ `LOW` / `HIGH` / `NORMAL` và ghi chú `"Tăng"`/`"Giảm"`; (4) Upsert từng dòng vào `vc_lab_test_results`; (5) Cập nhật trạng thái phiếu `COMPLETED` (hoặc `PENDING` nếu xóa hết dòng); (6) Xóa Cache `lab-tests-{recordId}`. |
| `DELETE /orders/{orderId}` | `DeleteLabTestOrderCommand` | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Xóa toàn bộ dòng chỉ số con trong `vc_lab_test_results` trước, sau đó xóa phiếu cha `vc_lab_test_orders` và xóa Cache `lab-tests-{recordId}`. |

#### Sơ đồ luồng Xét nghiệm Cận lâm sàng

```mermaid
sequenceDiagram
    participant UI as LabTestsTab.jsx
    participant CTRL as LabTestController
    participant CMD as SaveLabTestResultsCommand
    participant DB as SQL Server
    participant CACHE as ICacheService

    UI->>CTRL: GET /api/v1/labtests/indicators
    CTRL->>CACHE: GetOrCreate("lab-indicators-list-select")
    CTRL-->>UI: 34 chỉ số chuẩn kèm ngưỡng ref_min / ref_max

    UI->>CTRL: POST /api/v1/labtests/orders/add (MÁU / NƯỚC TIỂU)
    CTRL->>DB: Insert vc_lab_test_orders -> trả orderId

    UI->>CTRL: POST /api/v1/labtests/results/save (OrderId, ReplaceAll=true, Results[])
    CTRL->>CMD: Kiểm tra quyền DOCTOR / ADMIN
    CMD->>DB: Nạp ngưỡng chuẩn (vc_lab_indicator_catalog) & kết quả cũ
    Note over CMD: Parse số thập phân -> CalculateFlag(val, refMin, refMax)<br/>Xóa dòng bị gỡ nếu ReplaceAll = true<br/>Upsert vào vc_lab_test_results
    CMD->>DB: SaveChangesAsync + cập nhật status = COMPLETED
    CMD->>CACHE: Remove("lab-tests-{recordId}")
    CTRL-->>UI: 200 OK -> Tải lại bảng hiển thị cờ Đỏ / Cam / Xanh
```

---

### 5.12. Module 12: Nhật ký gửi Email (`EmailLogController` — `/api/v1/emaillogs`)

| HTTP & Route | CQRS Handler | Quyền | Luồng xử lý chi tiết |
|---|---|---|---|
| `POST /filter` | `GetFilterEmailLogQuery` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Lọc & phân trang lịch sử gửi email theo từ khóa (`recipientEmail`, `recipientName`, `subject`), trạng thái (`Success`/`Failed`), loại tham chiếu (`referenceType`: `HealthCheckupRecord`, `ForgotPassword`, `System`), và khoảng thời gian `fromDate`–`toDate`. |
| `GET /{id}` | `GetEmailLogByIdQuery` | `SUPER_ADMIN`, `HEALTH_ADMIN` | Xem chi tiết toàn bộ nội dung HTML của email đã gửi và thông báo lỗi SMTP (nếu gửi thất bại). |

---

### 5.13. Module 13: Quản trị Hệ thống & Bộ nhớ đệm (`CacheController` — `/api/v1/cache`)

Khóa chặt ở cấp Controller bằng `[Authorize(Roles = "SUPER_ADMIN,HEALTH_ADMIN")]`:

| HTTP & Route | Dịch vụ xử lý | Luồng xử lý chi tiết |
|---|---|---|
| `GET /status` | `ICacheService.GetStatusAsync()` | Trả về `CacheStatusModel`: `enabled`, `provider` (`InMemory` hoặc `Redis`), `isConnected`, `latencyMs` (độ trễ thực tế / Ping Redis), `totalKeys`, `timeLiveSeconds` (TTL 300s), `sampleKeys` và `message`. |
| `POST /clean-all` | `ICacheService.ClearAllAsync()` | Xóa sạch toàn bộ khóa bộ nhớ đệm thuộc phạm vi `VnuaCare` (chỉ xóa khóa bắt đầu bằng `VnuaCare_` trên Redis, không làm ảnh hưởng dự án khác) và trả về `removedCount`. |
| `POST /clean-by-prefix?prefix=...` | `ICacheService.ClearByPrefixAsync(prefix)` | Xóa tất cả khóa khớp tiền tố phân hệ (VD: `lab-tests`, `healthcheckuprecord`, `staffs`, `campaigns`...) để làm mới cục bộ. |

---

## 6. Tầng Hạ tầng (`VnuaCare.Infrastructure`) & Bộ nhớ đệm Cache

### 6.1. Các dịch vụ hạ tầng chính

| File | Interface | Chức năng cụ thể |
|---|---|---|
| `Services/EmailService.cs` | `IEmailService` | Gửi email HTML qua SMTP Gmail (STARTTLS cổng 587) bằng **MailKit 5.0** (`client.SendAsync(new MailKit.SendRequest(message))`). |
| `Services/JwtService.cs` | `IJwtService` | Tạo JWT Access Token ký bằng thuật toán `HmacSha256` kèm Claims (`UserId`, `Username`, `Role`) và tạo chuỗi ngẫu nhiên an toàn cho Refresh Token. |
| `Services/PasswordHasher.cs` | `IBcryptPasswordHasher` | Băm mật khẩu (`HashPassword`) và đối chiếu mật khẩu (`VerifyPassword`) bằng thư viện BCrypt có salt ngẫu nhiên. |
| `Pdf/QuestPdfService.cs` & `Pdf/HealthCheckupDocument.cs` | `IPdfService` | Vẽ Phiếu kết quả khám sức khỏe A4 bằng **QuestPDF** gồm 7 phần (Thông tin hành chính, Sinh tồn, Nội khoa, Chuyên khoa lẻ, CĐHA, Bảng Xét nghiệm tự lặp tiêu đề qua trang, Kết luận + Khối chữ ký `ShowEntire`). |

### 6.2. Cơ chế hoạt động Bộ nhớ đệm Cache (`InMemory` vs `Redis`)

```mermaid
flowchart LR
    Q["Query Đọc dữ liệu\n(VD: GetLabTestsByRecordIdQuery)"] --> EN{"AppSettings:EnableCache\n== true?"}
    EN -- "false" --> SQL["Truy vấn trực tiếp SQL Server\n(ReadDbContext + AsNoTracking)"]
    EN -- "true" --> PROV{"AppSettings:CacheProvider"}
    PROV -- "InMemory" --> MEM["InMemoryCacheService\n(Singleton RAM nội bộ)"]
    PROV -- "Redis" --> RED["RedisCacheService\n(StackExchange.Redis, prefix VnuaCare_)"]
    MEM --> HIT{"Có dữ liệu\ntrong Cache?"}
    RED --> HIT
    HIT -- "Cache HIT" --> RET["Trả ngay kết quả (1-5ms)"]
    HIT -- "Cache MISS hoặc Redis lỗi" --> SQL --> SAVE["Lưu lại vào Cache (TTL 300s)"] --> RET
```

- **Chống sập API khi Redis tắt**: `RedisCacheService` cấu hình `ConnectTimeout = 1500ms`, `AbortOnConnectFail = false` và bọc `try/catch` ở mọi thao tác đọc/ghi — nếu Redis ngừng chạy, hệ thống tự động fallback (dự phòng) sang đọc trực tiếp SQL Server mà không làm treo hay sập API.
- **Tự động hủy đệm (Cache Invalidation)**: Mỗi khi có Command Ghi (`Create`/`Update`/`Delete`/`Save`), Handler tự gọi `_cacheService.Remove(...)` cho khóa tương ứng.

---

## 7. Phân tích chi tiết TOÀN BỘ Giao diện Frontend (`VnuaCare-UI`) — 11 Màn hình

### 7.1. Kiến trúc Frontend (4 lớp rõ ràng)

1. **Lớp Cấu hình & Đường dẫn (`src/utils/`)**: `api-router.js` tập trung toàn bộ đường dẫn API theo nhóm; `index.js` chứa `ROLES`, `MENU_ITEMS`, `STAT_CARDS`, nhãn trạng thái & phân loại Bộ Y tế; `helpers.js` chứa hàm tính/đánh giá BMI, Huyết áp, định dạng ngày tháng.
2. **Lớp Giao tiếp HTTP (`src/api/`)**: `httpClient.js` quản lý `API_BASE_URL`, gắn JWT Token, tự đăng xuất khi `401`, chuẩn hóa thông báo lỗi tiếng Việt; cùng 12 file API theo từng phân hệ (`authApi`, `userApi`, `staffApi`, `doctorApi`, `recordApi`, `vitalSignsApi`, `internalMedicineApi`, `specialistExamApi`, `diagnosticReportApi`, `labTestApi`, `emailApi`, `cacheApi`).
3. **Lớp Dịch vụ & Domain Model (`src/services/`, `src/models/`)**: Gom gọi nhiều API (như `StaffPortalService.getRecordFullDetail` chạy song song 6 API bằng `Promise.allSettled`) và lớp mô hình xử lý dữ liệu (`DiagnosticReport.js`, `SpecialistExam.js`, `LabTest.js`).
4. **Lớp Ngữ cảnh, Bố cục & Trang (`src/core/`, `src/app/`, `src/pages/`, `src/components/`)**:
   - `AuthProvider.jsx`: Quản lý trạng thái người dùng đang đăng nhập, lắng nghe sự kiện `vnuacare:unauthorized`.
   - `NavigationProvider.jsx` + `AppRouter.jsx`: Điều hướng tập trung, tự tách luồng `Khách` (Home/Login) -> `STAFF` (`StaffPortalPage`) -> `Admin/Doctor` (`MainLayout` + kiểm tra quyền từng menu qua `canAccessTab`).

### 7.2. Chi tiết toàn bộ 11 màn hình & chức năng tương tác

| STT | Màn hình (Page) | Vai trò truy cập | Các chức năng chính & API kết nối |
|---|---|---|---|
| 1 | **Trang chủ (`HomePage.jsx`)** | Công khai / Mọi vai trò | Giới thiệu hệ thống quản lý sức khỏe định kỳ Trạm Y tế VNUA, nút đi tới Đăng nhập hoặc vào lại không gian làm việc. |
| 2 | **Đăng nhập & Quên mật khẩu (`LoginPage.jsx`)** | Chưa đăng nhập | Form đăng nhập (`POST /authorization/login`), tùy chọn ghi nhớ phiên (`localStorage`/`sessionStorage`), luồng Quên mật khẩu 2 bước: gửi OTP qua Email (`POST /forgot-password`) -> nhập OTP & mật khẩu mới (`POST /reset-password`). |
| 3 | **Bảng điều khiển (`DashboardPage.jsx`)** | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | 4 thẻ KPI tổng quan (Cán bộ, Bác sĩ, Hồ sơ khám, Đợt khám), biểu đồ phân bố xếp loại sức khỏe (`DashboardStatsCharts.jsx`), bảng hồ sơ khám gần đây (`DashboardRecentRecords.jsx`). |
| 4 | **Hồ sơ khám cán bộ (`HealthRecordsPage.jsx`)** | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Bộ lọc đa tiêu chí (Từ khóa, Đợt khám, Khoa/Phòng, Trạng thái, Phân loại), bảng phân trang, biểu mẫu tạo/sửa kết luận tổng thể (`HealthRecordFormModal.jsx`), và **Modal Khám chi tiết 5 Tab (`RecordDetailModal.jsx`)**: <br>- Tab 1: Thể lực & Sinh tồn (tự tính BMI & cảnh báo Huyết áp)<br>- Tab 2: Khám Nội khoa 6 hệ cơ quan<br>- Tab 3: Khám Chuyên khoa lẻ (sidebar 6 chuyên khoa)<br>- Tab 4: CĐHA & Thăm dò (sidebar danh sách phiếu, tự do thêm phân vùng giải phẫu & gạch đầu dòng)<br>- Tab 5: Xét nghiệm Máu/Nước tiểu (bảng gom nhóm Huyết học/Sinh hóa/Nước tiểu, tô màu chỉ số Cao/Thấp, lọc chỉ hiện bất thường, tạo phiếu mới, nạp nhanh bộ chỉ số từ danh mục 34 chỉ số, lưu đồng bộ tự gắn cờ)<br>- Nút **`Xuất phiếu PDF`** ngay góc trên modal tải file PDF chuẩn A4 từ Backend. |
| 5 | **Quản lý Đợt khám (`CampaignManagerPage.jsx`)** | `SUPER_ADMIN`, `HEALTH_ADMIN` | Xem danh sách đợt khám theo năm, thêm mới, chỉnh sửa thông tin/bệnh viện đối tác/trạng thái, xóa đợt khám chưa phát sinh hồ sơ. |
| 6 | **Quản lý Nhân viên / Cán bộ (`StaffManagerPage.jsx`)** | `SUPER_ADMIN`, `HEALTH_ADMIN` | Tìm kiếm & lọc theo Khoa/Phòng, xem chi tiết, thêm mới, chỉnh sửa, xóa cán bộ, và **Import hàng loạt từ tệp Excel** (`POST /staffs/import-batch`). |
| 7 | **Quản lý Bác sĩ (`DoctorManagerPage.jsx`)** | `SUPER_ADMIN`, `HEALTH_ADMIN` | Tìm kiếm & lọc theo Chuyên khoa, xem chi tiết, thêm mới (tự tạo tài khoản `DOCTOR`), cập nhật và xóa bác sĩ. |
| 8 | **Nhật ký gửi Email & Cảnh báo sức khỏe (`EmailManagerPage.jsx`)** | `SUPER_ADMIN`, `HEALTH_ADMIN` | Tra cứu bảng lịch sử Email (`EmailTable.jsx`), lọc theo trạng thái/loại tham chiếu/ngày (`EmailFilter.jsx`), xem nội dung HTML & lỗi gửi (`EmailDetailModal.jsx`), mở hộp thoại **Cảnh báo suy giảm sức khỏe (`HealthAlertModal.jsx`)** để xem danh sách cán bộ tụt hạng sức khỏe so với năm trước và bấm gửi Email cảnh báo lẻ hoặc hàng loạt. |
| 9 | **Quản lý Người dùng (`UserManagerPage.jsx`)** | `SUPER_ADMIN` | Quản trị toàn bộ tài khoản hệ thống: lọc theo vai trò/trạng thái, thêm/sửa/khóa/xóa tài khoản và **Cấp lại mật khẩu trực tiếp** (`POST /users/{id}/reset-password`). |
| 10 | **Cài đặt (`SettingsAdmin.jsx` / `Settings.jsx`)** | `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` | Gồm 3 Tab:<br>- Tab 1: **Hồ sơ cá nhân** (xem định danh vai trò, cập nhật Họ tên & Email cá nhân)<br>- Tab 2: **Đổi mật khẩu** (`POST /users/change-password`)<br>- Tab 3: **Hệ thống & Bộ nhớ đệm** *(chỉ hiển thị với `SUPER_ADMIN` và `HEALTH_ADMIN`)*: xem trạng thái Cache (`InMemory`/`Redis`, Online/Offline, số khóa, độ trễ/TTL), nút làm mới trạng thái và **1 nút duy nhất `Xóa bộ nhớ đệm`**. |
| 11 | **Cổng Cán bộ (`StaffPortalPage.jsx`)** | `STAFF` | Giao diện tra cứu bệnh án cá nhân chỉ đọc thiết kế riêng: dải thông tin định danh cán bộ, cột trái liệt kê các đợt khám qua từng năm (có tìm kiếm), cột phải (`StaffRecordDetail.jsx`) trình bày Kết luận tổng quát + **5 Tab chỉ đọc** (Thể lực & Sinh tồn, Khám Nội khoa, Chuyên khoa lẻ, CĐHA & Thăm dò, Xét nghiệm với cờ Cao/Thấp), link `Xem bản scan gốc` (nếu có), nút **`Xuất phiếu PDF`** chuẩn A4 ở góc trên, và khu vực riêng `StaffAccountSection.jsx` để tự đổi mật khẩu. |

---

## 8. Cấu hình môi trường & Quy trình vận hành thực tế

### 8.1. Các khối cấu hình chính trong `VnuaCare.API/appsettings.json`

- `ConnectionStrings:DefaultConnection`: Chuỗi kết nối SQL Server (`VnuaCareDB`).
- `ConnectionStrings:Redis` & `RedisSettings`: Chuỗi kết nối máy chủ Redis (`localhost:6379`), tiền tố không gian tên `InstanceName = "VnuaCare_"`, thời gian sống `TimeLiveSeconds = 300`.
- `AppSettings`:
  - `"EnableCache": "true"` — Bật/tắt bộ nhớ đệm toàn hệ thống.
  - `"CacheProvider": "InMemory"` — Đổi thành `"Redis"` khi máy/server đã bật dịch vụ Redis trên cổng `6379` để tự động chuyển sang Cache phân tán mà không cần sửa code.
- `JwtSettings`: `Secret`, `Issuer`, `Audience`, `AccessTokenExpirationMinutes` (`120`).
- `EmailSettings`: `SmtpServer` (`smtp.gmail.com`), `SmtpPort` (`587`), `SmtpUser`, `SmtpPass` (App Password), `SenderName`, `SenderEmail`, `EnableSsl`.
- `CorsSettings:AllowedOrigins`: Danh sách tên miền Frontend được phép gọi API ở môi trường Production (VD: `https://vnuacare.online`).

> **Lưu ý bảo mật triển khai**: Không commit mật khẩu thật (`sa` SQL Server, `SmtpPass`, `JwtSettings:Secret`) trong `appsettings.json` lên kho Git công khai; khi đưa lên server nên cấu hình qua biến môi trường (Environment Variables) hoặc User Secrets.
