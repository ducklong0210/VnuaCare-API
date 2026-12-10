# 08. Báo Cáo Tiến Độ Hoàn Thành Theo Từng Mục & Các Điểm Cần Lưu Ý

> **Thời điểm cập nhật**: 02/12/2026  
> **Phạm vi**: Toàn bộ **VnuaCare-API** (.NET 9), **VnuaCare-UI** (React + Vite) và cơ sở dữ liệu **VnuaCareDB** (SQL Server).  
> **Trạng thái biên dịch**:
> - `VnuaCare.API` (`dotnet build`): **0 lỗi** (Build succeeded).
> - `VnuaCare-UI` (`npm run build` — Vite): **0 lỗi** (Build succeeded).

---

## I. Tiến Độ Hoàn Thành Theo Từng Hạng Mục

### 1. Kiến trúc Nền tảng, Bảo mật & Hạ tầng

| STT | Hạng mục | Trạng thái | Ghi chú thực tế trong mã nguồn |
| :---: | :--- | :---: | :--- |
| 1 | Kiến trúc 5 tầng Clean Architecture + CQRS (MediatR) | **Hoàn thành** | Đủ 5 project (`API`, `Business`, `Data`, `Infrastructure`, `Shared`). |
| 2 | Dual DbContext (`VnuaCareDataContext` & `VnuaCareReadDataContext`) | **Hoàn thành** | Đồng bộ đủ 16 `DbSet<T>`, tách biệt Ghi và Đọc (`AsNoTracking`). |
| 3 | Xác thực JWT Access Token + Refresh Token + BCrypt | **Hoàn thành** | `JwtService.cs`, `PasswordHasher.cs`, `AuthorizationController.cs`. |
| 4 | Phân quyền 4 vai trò (RBAC) + Chống IDOR + HTTP `403` | **Hoàn thành** | 13/13 Controller đã cấu hình xác thực; `ApiControllerBase.cs` trả đúng HTTP `403 Forbidden` cho `UnauthorizedAccessException`; đã chặn `STAFF` gọi `GetComboxStaffQuery`. |
| 5 | Gửi Email SMTP (MailKit 5.0) & Nhật ký `vc_email_logs` | **Hoàn thành** | Đã cấu hình `EmailSettings`, hỗ trợ gửi OTP quên mật khẩu & cảnh báo sức khỏe giảm qua các năm, lưu log đầy đủ. |
| 6 | Bộ nhớ đệm Cache linh hoạt (`InMemory` / `Redis`) + `CacheController` | **Hoàn thành** | Đã bật `EnableCache = "true"`, mặc định `CacheProvider = "InMemory"` (chạy ngay không cần cài Redis) và hỗ trợ chuyển sang `"Redis"` 1 dòng cấu hình; đã sửa lỗi `async void` và lỗi nhân đôi prefix `VnuaCare_`. |
| 7 | Xuất Phiếu Khám Sức Khỏe PDF chuẩn A4 (`QuestPDF`) | **Hoàn thành** | Đặt tại `VnuaCare.Infrastructure/Pdf/` (`QuestPdfService`, `HealthCheckupDocument`), gom đủ 5 chuyên khoa, bóc JSON CĐHA dịch tiếng Việt, tô màu chỉ số xét nghiệm Cao/Thấp, gắn nút tải trên cả Admin Modal và Cổng Cán bộ. |
| 8 | Hợp nhất `full_name` về bảng `vc_users` | **Hoàn thành** | Đã chuẩn hóa cả SQL Server (UTF-8 tiếng Việt sạch) và toàn bộ mã nguồn API + UI. |
| 9 | Dữ liệu demo đa năm (2023–2026) | **Hoàn thành** | 15 cán bộ VNUA (bao gồm `user_id = 2`) với 60 hồ sơ `COMPLETED` phục vụ test so sánh tăng/giảm sức khỏe qua các năm, kèm 2 phiếu & 34 chỉ số xét nghiệm trên Record ID 1. |

---

### 2. Tiến Độ Toàn Bộ 13 Module API (77 Endpoints) & 11 Màn Hình UI

| STT | Phân hệ (Module) | Số API | Trạng thái Backend | Trạng thái Frontend (`VnuaCare-UI`) |
| :---: | :--- | :---: | :---: | :--- |
| 1 | **Authorizations** | 6 | Hoàn thành | Hoàn thành (`LoginPage.jsx` + Quên mật khẩu OTP) |
| 2 | **Users** | 11 | Hoàn thành | Hoàn thành (`UserManagerPage.jsx` + `Settings.jsx`) |
| 3 | **Staffs** | 8 | Hoàn thành | Hoàn thành (`StaffManagerPage.jsx` + Import Excel) |
| 4 | **Doctors** | 7 | Hoàn thành | Hoàn thành (`DoctorManagerPage.jsx`) |
| 5 | **Campaigns** | 5 | Hoàn thành | Hoàn thành (`CampaignManagerPage.jsx`) |
| 6 | **HealthCheckupRecords** | 12 | Hoàn thành | Hoàn thành (`HealthRecordsPage.jsx`, `HealthAlertModal.jsx`, Xuất PDF) |
| 7 | **VitalSigns** | 4 | Hoàn thành | Hoàn thành (Tab 1 `VitalSignsTab.jsx` + Cổng Cán bộ) |
| 8 | **InternalMedicine** | 4 | Hoàn thành | Hoàn thành (Tab 2 `InternalMedicineTab.jsx` + Cổng Cán bộ) |
| 9 | **SpecialistExams** | 4 | Hoàn thành | Hoàn thành (Tab 3 `SpecialistExamsTab.jsx` + Cổng Cán bộ) |
| 10 | **DiagnosticReports** | 6 | Hoàn thành | Hoàn thành (Tab 4 `DiagnosticReportsTab.jsx` + Cổng Cán bộ) |
| 11 | **LabTests** | 5 | Hoàn thành | Hoàn thành (Tab 5 `LabTestsTab.jsx` + Cổng Cán bộ) |
| 12 | **EmailLogs** | 2 | Hoàn thành | Hoàn thành (`EmailManagerPage.jsx` + `EmailDetailModal.jsx`) |
| 13 | **Cache** | 3 | Hoàn thành | Hoàn thành (Tab 3 `Settings.jsx` — 1 nút `Xóa bộ nhớ đệm`) |

---

## II. Các Mục Tạm Thời Không Nằm Trong Phạm Vi Hiện Tại & Lưu Ý Trước Khi Deploy

### 1. Hạng mục tạm gác theo định hướng đồ án
- Nhóm **Đăng ký đợt khám & Dịch vụ bổ sung** (`vc_campaign_registrations`, `vc_medical_services`, `vc_staff_registered_services`).
- Nhóm **Kê đơn thuốc** (`vc_medication_catalog`, `vc_prescriptions`, `vc_prescription_details`).
- Nhóm **ICD-10 & Audit Log hệ thống** (`vc_disease_catalog`, `vc_health_record_diagnoses`, `vc_audit_logs`).

### 2. Các điểm kỹ thuật nên lưu ý trước khi đưa lên Production / GitHub công khai

| Mức độ | Vị trí | Nội dung lưu ý | Hướng xử lý khuyến nghị |
| :---: | :--- | :--- | :--- |
| **Cao** | [appsettings.json](file:///c:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.API/appsettings.json) | Đang chứa trực tiếp mật khẩu `sa` SQL Server, `SmtpPass` Gmail và `JwtSettings:Secret`. | **Không commit mật khẩu thật lên Git công khai**; chuyển sang biến môi trường (Environment Variables) hoặc `.NET User Secrets` khi triển khai. |
| **Trung bình** | `ImportrStaffFormExcelCommand.cs` | Kiểm tra lại trường hợp import Excel hàng loạt cần sinh `Username` & `Password` mặc định cho các tài khoản mới tạo. | Rà soát & bổ sung sinh `Username` theo `EmployeeCode` + mật khẩu mặc định băm BCrypt trước khi dùng tính năng Import trên dữ liệu lớn. |
| **Thấp** | 12 Business Controllers | Cảnh báo biên dịch `CS0108` do khai báo lại `private readonly IMediator _mediator;` trùng tên biến của lớp cha `ApiControllerBase`. | Dọn dần khi refactor (không ảnh hưởng vận hành). |
| **Thấp** | `VnuaCare.Shared.csproj` / `VnuaCare.API.csproj` | Cảnh báo gói NuGet cũ (`NU1903` trên `AutoMapper 13.0.1` và `SignalR.StackExchangeRedis 8.0.2`). | Nâng cấp bản NuGet mới nhất khi đóng gói triển khai Production. |
