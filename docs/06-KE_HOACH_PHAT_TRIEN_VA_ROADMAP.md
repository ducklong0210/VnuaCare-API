# Kế Hoạch Tiếp Theo & Lộ Trình Phát Triển Hệ Thống VnuaCare-API

> **Tài liệu Kế hoạch Kỹ thuật (Technical Implementation Roadmap)**  
> **Dự án**: VnuaCare-API — Hệ thống Quản lý Khám Sức Khỏe Định Kỳ Học viện Nông nghiệp Việt Nam (VNUA)  
> **Nền tảng**: .NET 9 LTS, C# 13, Clean Architecture, CQRS, MediatR, Dual DbContext, Redis Distributed Cache.

---

## 📊 1. Tổng quan Tiến độ Hiện tại

Dựa trên lược đồ CSDL SQL Server 24 bảng (`VnuaCareDB.dbo`) và kiến trúc Clean Architecture đang vận hành:

| Hạng mục | Đã Hoàn Thành | Chưa Triển Khai | Tổng Quy Mô | Tỷ lệ Hoàn Thành |
|:---|:---:|:---:|:---:|:---:|
| **Bảng CSDL (Tables)** | **9 bảng** | **15 bảng** | **24 bảng** | **37.5%** |
| **Thực thể C# (Entities)** | 9 Entities | 15 Entities | 24 Entities | 37.5% |
| **Phân hệ Nghiệp vụ (Modules)** | 6 Phân hệ | 6 Phân hệ | 12 Phân hệ | 50.0% |
| **RESTful API Endpoints** | 26 Endpoints | Dự kiến ~35 Endpoints | ~61 Endpoints | 42.6% |
| **Kiến trúc Nền tảng Core** | 100% | 0% | Hoàn chỉnh | **100%** |

---

## 🗺️ 2. Lộ Trình 5 Giai Đoạn Phát Triển (Development Phases)

```mermaid
gantt
    title LỘ TRÌNH TRIỂN KHAI TOÀN DIỆN VNUACARE-API
    dateFormat  YYYY-MM-DD
    section Giai Đoạn 1
    Nền Tảng Core, Dual DbContext, Auth JWT, Redis Cache :done, p1, 2026-09-01, 2026-10-25
    9 Bảng CSDL Cốt Lõi, Chiến dịch, Hồ Sơ Khám          :done, p1_sub, 2026-09-15, 2026-10-26
    section Giai Đoạn 2 (Ưu Tiên P1)
    Khởi tạo 15 C# Entities còn lại                      :active, p2_ent, 2026-10-27, 2026-11-03
    Đăng ký DbSet trên VnuaCareDataContext (Write/Read)  :active, p2_db, 2026-10-28, 2026-11-04
    section Giai Đoạn 3 (Ưu Tiên P2)
    Module VitalSigns (Chiều cao, Cân nặng, BMI, Huyết áp): p3_vital, 2026-11-05, 2026-11-12
    Module SpecialistExams (Mắt, TMH, RHM, Da Liễu)      : p3_spec, 2026-11-08, 2026-11-16
    Module DiseaseCatalog & ICD-10 Diagnoses             : p3_icd, 2026-11-12, 2026-11-20
    section Giai Đoạn 4 (Ưu Tiên P3)
    Module LabTests (Chỉ định XN Máu, Nước tiểu, Cờ Flag): p4_lab, 2026-11-21, 2026-11-30
    Module DiagnosticReports (X-Quang, Siêu âm, ECG, File): p4_img, 2026-11-25, 2026-12-05
    section Giai Đoạn 5 (Ưu Tiên P4)
    Module Prescriptions (Kê đơn thuốc điện tử)          : p5_rx, 2026-12-06, 2026-12-15
    Module Xếp Loại Thể Lực & Xuất PDF Giấy Khám Sức Khỏe : p5_pdf, 2026-12-12, 2026-12-22
    section Giai Đoạn 6 (Ưu Tiên P5)
    Testing Tự Động (xUnit, Testcontainers) & CI/CD       : p6_test, 2026-12-23, 2026-12-31
```

---

### Giai đoạn 1: Nền tảng Kiến trúc & Phân hệ Cốt lõi (Đã Hoàn Thành - 100% ✅)
- **Kiến trúc phân tầng Clean Architecture**: 5 Projects (`API`, `Business`, `Data`, `Infrastructure`, `Shared`).
- **Dual DbContext**:
  - `VnuaCareDataContext`: Phục vụ Commands ghi dữ liệu có Change Tracker & ACID Transaction.
  - `VnuaCareReadDataContext`: Phục vụ Queries đọc dữ liệu với `AsNoTracking()` tối ưu 60% RAM.
- **Bảo mật & Định danh**: JWT Access Token (120 phút), Refresh Token Rotation (32 bytes, 7 ngày), băm mật khẩu BCrypt (Cost 12), phân quyền RBAC (`SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR`, `STAFF`).
- **Caching**: Redis Cache-Aside (`StackExchange.Redis`), Sliding Expiration 300s và Fallback Resiliency chống sập khi Redis ngắt kết nối.
- **Tối ưu CSDL**: Chuẩn mực `.AnyAsync(...)` thay thế `.CountAsync() > 0` và `.FirstOrDefaultAsync() != null` để đạt hiệu năng quét bảng cao nhất (EXISTS short-circuiting).
- **9 Bảng CSDL cốt lõi**: `vc_users`, `vc_staffs`, `vc_doctors`, `vc_departments`, `vc_specialties`, `vc_checkup_campaigns`, `vc_campaign_registrations`, `vc_health_checkup_records`, `vc_internal_medicine_exams`.

---

### Giai đoạn 2: Mở Rộng 15 Entities & Data Layer (Ưu Tiên Số 1 - Làm Ngay 🚀)
Nhiệm vụ trọng tâm là hoàn tất việc mô hình hóa CSDL 24 bảng vào C#:

1. **Tạo 15 Thực thể C# trong `VnuaCare.Data/Systems/Context/`**:
   - `VcVitalSigns.cs`: Quan hệ 1-1 với `vc_health_checkup_records` (lưu chiều cao, cân nặng, BMI, huyết áp, mạch, SpO2).
   - `VcSpecialistExams.cs`: Quan hệ 1-N với `vc_health_checkup_records` (lưu kết quả khám Mắt, Tai Mũi Họng, Răng Hàm Mặt, Da Liễu).
   - `VcDiseaseCatalog.cs`: Danh mục chuẩn quốc tế ICD-10 (`disease_id`, `icd10_code`, `disease_name_vi`, `disease_name_en`).
   - `VcHealthRecordDiagnoses.cs`: Bảng liên kết chẩn đoán (`record_id`, `disease_id`, `diagnosis_type`: PRIMARY/SECONDARY, `doctor_notes`).
   - `VcLabIndicatorCatalog.cs`: Danh mục chỉ số xét nghiệm (`indicator_code`, `indicator_name`, `unit`, `ref_min_male`, `ref_max_male`, `ref_min_female`, `ref_max_female`).
   - `VcMedicalServices.cs`: Danh mục dịch vụ y tế khám chữa bệnh (`service_code`, `service_name`, `price`, `target_gender`).
   - `VcStaffRegisteredServices.cs`: Gói dịch vụ cán bộ đăng ký thêm tự nguyện.
   - `VcLabTestOrders.cs`: Phiếu chỉ định xét nghiệm mẫu máu/nước tiểu (`record_id`, `order_code`, `status`, `ordered_doctor_id`).
   - `VcLabTestResults.cs`: Kết quả từng chỉ số xét nghiệm (`value_numeric`, `value_string`, `flag_status`: NORMAL/HIGH/LOW, `is_abnormal`).
   - `VcDiagnosticReports.cs`: Phiếu chẩn đoán hình ảnh (`modality_type`: XRAY/ULTRASOUND/ECG, `technique_description`, `findings_data`, `conclusion`).
   - `VcImagingAttachments.cs`: Tệp ảnh đính kèm (`file_url`, `file_type`, `file_size_bytes`).
   - `VcMedicationCatalog.cs`: Danh mục dược phẩm (`drug_code`, `drug_name`, `active_ingredient`, `dosage_form`, `unit`).
   - `VcPrescriptions.cs`: Đơn thuốc điện tử (`record_id`, `prescribing_doctor_id`, `doctor_advice`, `follow_up_date`).
   - `VcPrescriptionDetails.cs`: Chi tiết thuốc trong đơn (`medication_id`, `quantity`, `dosage_instruction`, `duration_days`).
   - `VcAuditLogs.cs`: Nhật ký kiểm toán thao tác nhạy cảm (`user_id`, `action_type`, `target_table`, `old_data`, `new_data`, `ip_address`).

2. **Cấu hình Fluent API / Data Annotations**:
   - Khóa chính Identity (`[Key]`, `[DatabaseGenerated(DatabaseGeneratedOption.Identity)]`).
   - Ràng buộc Unique (`HasIndex(x => x.Icd10Code).IsUnique()`).
   - Ánh xạ tên cột chuẩn snake_case (`[Column("record_id")]`).

3. **Đăng ký DbSet trên cả 2 DbContext**:
   - `VnuaCareDataContext` (Write): Đăng ký 15 `DbSet<T>`.
   - `VnuaCareReadDataContext` (Read): Đăng ký 15 `DbSet<T>`.

---

### Giai đoạn 3: Phân Hệ Khám Lâm Sàng, Thể Lực & Chuyên Khoa (Ưu Tiên P2 🩺)
- **Module `VitalSigns`**:
  - `SaveVitalSignsCommand`: Bác sĩ/điều dưỡng nhập chiều cao (cm), cân nặng (kg). Hệ thống tự động tính:
    $$\text{BMI} = \frac{\text{Cân nặng (kg)}}{(\text{Chiều cao (m)})^2}$$
    Tự động phân loại thể lực: Gầy (< 18.5), Bình thường (18.5 - 22.9), Thừa cân (23 - 24.9), Béo phì (≥ 25).
  - `GetVitalSignsByRecordIdQuery`: Lấy chỉ số sinh tồn hiển thị lên giao diện có cache Redis.
- **Module `SpecialistExams`**:
  - `SaveSpecialistExamCommand`: Lưu độc lập kết quả khám của 4 bàn chuyên khoa (Mắt thị lực không kính/có kính, Tai Mũi Họng, Răng Hàm Mặt, Da Liễu).
  - Phân quyền: Bác sĩ chuyên khoa nào chỉ được ghi dữ liệu chuyên khoa đó.
- **Module `DiseaseCatalog` (ICD-10)**:
  - `GetFilterDiseaseQuery` & `GetComboxDiseaseQuery`: Tìm kiếm nhanh mã bệnh ICD-10 theo từ khóa (Autocomplete).
  - Nạp toàn bộ danh mục ICD-10 vào Redis Cache để truy vấn dưới 1ms.
- **Module `HealthRecordDiagnoses`**:
  - Gắn bệnh chính (Primary) và các bệnh kèm theo (Secondary) vào hồ sơ khám.

---

### Giai đoạn 4: Phân Hệ Cận Lâm Sàng - Xét Nghiệm & Chẩn Đoán Hình Ảnh (Ưu Tiên P3 🔬)
- **Module `LabTests`**:
  - `CreateLabOrderCommand`: Bác sĩ chỉ định gói xét nghiệm máu, tổng phân tích nước tiểu.
  - `SaveLabResultsCommand`: Kỹ thuật viên nhập kết quả. Hệ thống **tự động so sánh** với khoảng tham chiếu:
    - Nếu giá trị < `ref_min` -> Gán cờ `LOW`, `is_abnormal = true`.
    - Nếu giá trị > `ref_max` -> Gán cờ `HIGH`, `is_abnormal = true`.
    - Nếu trong khoảng -> Gán cờ `NORMAL`, `is_abnormal = false`.
- **Module `DiagnosticReports`**:
  - Lưu kết quả Chụp X-Quang tim phổi thẳng, Siêu âm ổ bụng tổng quát, Điện tâm đồ (ECG).
  - `UploadImagingAttachmentCommand`: Xử lý upload ảnh DICOM / PNG / JPEG, lưu trữ an toàn và liên kết vào phiếu chẩn đoán.

---

### Giai đoạn 5: Đơn Thuốc, Xếp Loại Thể Lực & Báo Cáo PDF (Ưu Tiên P4 💊)
- **Module `Prescriptions`**:
  - `CreatePrescriptionCommand`: Bác sĩ chọn thuốc từ danh mục `VcMedicationCatalog`, điền liều lượng và lời dặn dò.
- **Module `Conclusion & Classification`**:
  - Bác sĩ trưởng ban tổng hợp kết quả của tất cả các chuyên khoa.
  - Xếp loại sức khỏe cán bộ từ **Loại I đến Loại V** theo Thông tư của Bộ Y Tế.
- **Module `PdfExport`**:
  - Xuất Giấy chứng nhận khám sức khỏe định kỳ khổ giấy A4 chuẩn y tế.
  - Tích hợp mã vạch SID Code (Code 128) và mã QR Code động để cán bộ quét điện thoại xem hồ sơ điện tử online.

---

### Giai đoạn 6: Kiểm Thử, Tối Ưu Hóa & Đóng Gói Vận Hành (Ưu Tiên P5 🛡️)
- **Unit Testing**: Viết xUnit + Moq + FluentAssertions bao phủ toàn bộ Command Handlers và Query Handlers.
- **Integration Testing**: Dùng Testcontainers khởi chạy SQL Server và Redis thực tế trong Docker để kiểm thử luồng API khép kín.
- **Containerization**: Viết `Dockerfile` tối ưu nhiều tầng (.NET 9 Chiseled Ubuntu/Alpine siêu nhẹ < 120MB) và `docker-compose.yml`.
- **CI/CD**: GitHub Actions tự động kiểm tra cú pháp, build, chạy test và deploy lên VPS/K8s.

---

## 📋 3. Bảng Phân Công Công Việc & Kế Hoạch 15 Bảng CSDL Cần Làm Ngay

| STT | Bảng SQL | Thực Thể C# Dự Kiến | Phân Hệ Mục Tiêu | Loại Tác Vụ | Mức Độ Ưu Tiên |
|:---:|:---|:---|:---|:---:|:---:|
| 1 | `vc_vital_signs` | `VcVitalSigns.cs` | VitalSigns | Khám thể lực & Dấu hiệu sinh tồn | 🔴 CRITICAL (P1) |
| 2 | `vc_specialist_exams` | `VcSpecialistExams.cs` | SpecialistExams | Khám chuyên khoa Mắt, TMH, RHM | 🔴 CRITICAL (P1) |
| 3 | `vc_disease_catalog` | `VcDiseaseCatalog.cs` | DiseaseCatalog | Danh mục bệnh ICD-10 chuẩn | 🟠 HIGH (P1) |
| 4 | `vc_health_record_diagnoses` | `VcHealthRecordDiagnoses.cs` | Diagnoses | Gắn mã chẩn đoán ICD-10 | 🟠 HIGH (P1) |
| 5 | `vc_lab_indicator_catalog` | `VcLabIndicatorCatalog.cs` | LabCatalog | Danh mục chỉ số & khoảng tham chiếu | 🟠 HIGH (P1) |
| 6 | `vc_medical_services` | `VcMedicalServices.cs` | MedicalServices | Danh mục dịch vụ y tế khám chữa | 🟡 MEDIUM (P2) |
| 7 | `vc_staff_registered_services`| `VcStaffRegisteredServices.cs`| ServiceRegistration | Cán bộ đăng ký dịch vụ tự nguyện | 🟡 MEDIUM (P2) |
| 8 | `vc_lab_test_orders` | `VcLabTestOrders.cs` | LabTests | Phiếu chỉ định xét nghiệm | 🟠 HIGH (P2) |
| 9 | `vc_lab_test_results` | `VcLabTestResults.cs` | LabTests | Kết quả xét nghiệm & cờ cảnh báo | 🟠 HIGH (P2) |
| 10 | `vc_diagnostic_reports` | `VcDiagnosticReports.cs` | DiagnosticReports | Phiếu kết quả X-Quang, Siêu âm, ECG | 🟠 HIGH (P2) |
| 11 | `vc_imaging_attachments` | `VcImagingAttachments.cs` | DiagnosticReports | Upload ảnh chụp y tế DICOM/PNG | 🟡 MEDIUM (P2) |
| 12 | `vc_medication_catalog` | `VcMedicationCatalog.cs` | Medications | Danh mục dược phẩm & thuốc | 🟡 MEDIUM (P3) |
| 13 | `vc_prescriptions` | `VcPrescriptions.cs` | Prescriptions | Đơn thuốc điện tử | 🟠 HIGH (P3) |
| 14 | `vc_prescription_details` | `VcPrescriptionDetails.cs` | Prescriptions | Chi tiết liều dùng từng loại thuốc | 🟠 HIGH (P3) |
| 15 | `vc_audit_logs` | `VcAuditLogs.cs` | AuditLogs | Nhật ký kiểm toán thao tác nhạy cảm | 🟡 MEDIUM (P3) |

---

## ⚡ 4. Danh Mục Công Việc Ưu Tiên Bắt Tay Làm Ngay (Next Action Checklist)

Để chuẩn bị cho phiên lập trình tiếp theo, các công việc đã được vạch ra chi tiết theo thứ tự:

- [ ] **Bước 1**: Tạo 15 file thực thể Entity C# trong thư mục `VnuaCare.Data/Systems/Context/`.
- [ ] **Bước 2**: Đăng ký đồng bộ 15 `DbSet<T>` vào `VnuaCareDataContext.cs` (Write) và `VnuaCareReadDataContext.cs` (Read).
- [ ] **Bước 3**: Chạy kiểm tra biên dịch `dotnet build VnuaCare-API.sln` đảm bảo 0 lỗi.
- [ ] **Bước 4**: Tạo phân hệ `VitalSigns` trong `VnuaCare.Business/Business/VitalSigns`:
  - `SaveVitalSignsCommand.cs`: Xử lý ghi nhận và tính BMI.
  - `GetVitalSignsByRecordIdQuery.cs`: Truy vấn chỉ số sinh tồn kèm Cache.
- [ ] **Bước 5**: Tạo `VitalSignsController.cs` trong `VnuaCare.API/Controllers/Business/` với Swagger GroupName `VitalSigns`.
