# Tài Liệu Kỹ Thuật Toàn Diện Hệ Thống VnuaCare

> **Hệ thống Quản lý và Khám sức khỏe định kỳ Cán bộ - Giảng viên Học viện Nông nghiệp Việt Nam (VNUA)**  
> **Backend**: .NET 9 (C# 13) theo kiến trúc **Clean Architecture (5 tầng)** + **CQRS (MediatR)** + **Dual DbContext** + **Cache-Aside (In-Memory / Redis)** + **QuestPDF** + **MailKit**.  
> **Frontend**: React + Vite (`VnuaCare-UI`) phục vụ 4 vai trò (`SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR`, `STAFF`).

---

> **GIAO DIỆN TRA CỨU TRỰC QUAN**: Bạn có thể mở trực tiếp [index.html](file:///c:/Users/Admin/Documents/GitHub/VnuaCare-API/Docs/index.html) hoặc [vnuacare-src-guide.html](file:///c:/Users/Admin/Documents/GitHub/VnuaCare-API/Docs/vnuacare-src-guide.html) trong trình duyệt để xem sơ đồ tương tác.

---

## Mục Lục Toàn Bộ Bộ Tài Liệu (01 -> 09)

| STT | Tài liệu | Nội dung trọng tâm |
| :---: | :--- | :--- |
| 1 | **[01. Kiến trúc Hệ thống & Các Tầng](01-KIEN_TRUC_HE_THONG_VA_CAC_LAYER.md)** | Phân tích 5 Project trong Solution (`API`, `Business`, `Data`, `Infrastructure`, `Shared`), mô hình CQRS, Dual DbContext Đọc/Ghi, Cache-Aside và phân quyền RBAC. |
| 2 | **[02. Giải thích Chuyên sâu EF Core, LINQ & AnyAsync](02-GIAI_THICH_CHUYEN_SAU_EF_CORE_LINQ_VA_ANYASYNC.md)** | Phân tích `.AnyAsync(...)` (so sánh SQL `EXISTS` vs `COUNT` vs `TOP 1`), `.AsNoTracking()`, `.Select()` Projection, `.Skip()/.Take()` và `CancellationToken`. |
| 3 | **[03. Chi tiết Luồng Nghiệp vụ 13 Phân hệ (Modules)](03-CHI_TIET_LUONG_NGHIEP_VU_CAC_MODULE.md)** | Trình bày chi tiết từng Command, Query, quy tắc nghiệp vụ và phân quyền của toàn bộ **13 phân hệ**: `Authorizations`, `Users`, `Staffs`, `Doctors`, `Campaigns`, `HealthCheckupRecords` (gồm Cảnh báo Email & Xuất PDF), `VitalSigns`, `InternalMedicine`, `SpecialistExams`, `DiagnosticReports`, `LabTests`, `EmailLogs`, `Cache`. |
| 4 | **[04. Cơ sở Dữ liệu & Thiết kế 16 Thực thể (Entities)](04-CSDL_VA_THIET_KE_ENTITIES.md)** | Sơ đồ ERD đầy đủ, đặc tả chi tiết toàn bộ **16 bảng/Entity** trong `VnuaCare.Data` (đã đồng bộ `full_name` trên `vc_users`, đủ 3 bảng Xét nghiệm và bảng `vc_email_logs`). |
| 5 | **[05. Vòng đời Request & Chuẩn hóa API Response](05-QUY_TRINH_XU_LY_REQUEST_VA_RESPONSE.md)** | Luồng đi đầy đủ của HTTP Request, `ApiControllerBase.ExecuteFuntion` (chuẩn hóa `200 OK`, `400 Bad Request`, `403 Forbidden`, `application/pdf` Blob), tích hợp `httpClient.js` tự động đăng xuất khi `401`. |
| 6 | **[06. Kế hoạch Phát triển & Roadmap](06-KE_HOACH_PHAT_TRIEN_VA_ROADMAP.md)** | Bản đồ các giai đoạn phát triển và hạng mục mở rộng tương lai (ICD-10, Kê đơn, Đăng ký dịch vụ bổ sung, Audit Log). |
| 7 | **[07. Hướng dẫn Luồng Code API từ A đến Z](07-HUONG_DAN_CHI_TIET_LUONG_CODE_API_TU_A_DEN_Z.md)** | Kịch bản mô phỏng từng bước luồng code chạy từ Controller -> MediatR -> Handler -> Cache -> EF Core -> SQL Server -> JSON Response. |
| 8 | **[08. Báo cáo Tiến độ Hoàn thành & Tồn đọng](08-TIEN_DO_HOAN_THANH_VA_LOI_CON_TON_DONG.md)** | Checklist trạng thái thực tế của toàn bộ 13 Controller (77 Endpoint), 16 Entity, Frontend 11 màn hình và các điểm còn cần lưu ý trước khi triển khai Production. |
| 9 | **[09. Phân tích Chi tiết Toàn bộ Dự án & Luồng Hoạt động](09-PHAN_TICH_CHI_TIET_TOAN_BO_DU_AN_VA_LUONG_HOAT_DONG.md)** | **Tài liệu tổng hợp đầy đủ nhất (100% chức năng API + UI)**: bảng tra cứu đủ 77 Endpoint, 16 bảng SQL, 4 vai trò RBAC/IDOR, sơ đồ tuần tự Xét nghiệm / Cache / QuestPDF và chi tiết đủ 11 màn hình `VnuaCare-UI`. |
| 10 | **[10. Giải thích Chi tiết Docker, Docker Compose, Nginx & Triển khai](10-GIAI_THICH_CHI_TIET_DOCKER_NGINX_VA_TRIEN_KHAI.md)** | Phân tích tường tận toàn bộ cấu hình Docker ở cả `VnuaCare-API` và `VnuaCare-UI` (5 Container, Multi-stage Build, Reverse Proxy Nginx, `init-db.sh`/`init.sql`, Cloudflare Tunnel, bộ lệnh vận hành và 5 điểm kỹ thuật cần lưu ý). |
| 11 | **[11. Kế hoạch Nén SQL Server, Build Docker & Deploy VPS Linux](11-KE_HOACH_NEN_SQL_BUILD_DOCKER_VA_DEPLOY_VPS_LINUX.md)** | Hướng dẫn từng bước sao lưu nén `.bak.tar.gz` từ SQL Server Windows (đủ 61 hồ sơ đa năm), cài Docker trên VPS Ubuntu, cấu hình `.env`, build & chạy Cloudflare Tunnel, Restore dữ liệu lên container SQL Server và 7 bài test Online. |

---

## Sơ Đồ Tổng Quan Công Nghệ Cốt Lõi

```mermaid
graph TD
    Client["VnuaCare-UI (React + Vite)\nAdmin / Bác sĩ / Cổng Cán bộ"] -->|HTTP JSON / PDF Blob + JWT| API["VnuaCare.API (13 Controllers)"]
    API -->|MediatR CQRS| Bus["VnuaCare.Business (12 Modules + RBAC/IDOR)"]
    Bus -->|Commands - Write| WriteDB[("VnuaCareDataContext - SQL Server")]
    Bus -->|Queries - Read AsNoTracking| ReadDB[("VnuaCareReadDataContext - SQL Server")]
    Bus -->|Cache-Aside| Cache[("InMemoryCache / RedisCache")]
    Bus -->|Email / PDF / Security| Infra["VnuaCare.Infrastructure\nQuestPDF, MailKit, JWT, BCrypt"]
    API -.->|ApiControllerBase & Enums| Shared["VnuaCare.Shared"]
    Bus -.->|IContextAccessor & Utils| Shared
```
