# 04. Cơ Sở Dữ Liệu & Thiết Kế 16 Thực Thể (Entities)

Tài liệu này mô tả đầy đủ lược đồ cơ sở dữ liệu (`VnuaCareDB` — SQL Server), sơ đồ quan hệ thực thể (ERD) và đặc tả toàn bộ **16 Entity** hiện có trong tầng **`VnuaCare.Data/Systems/Context/`** (đã đồng bộ lên cả `VnuaCareDataContext` và `VnuaCareReadDataContext`).

---

## 1. Sơ Đồ Quan Hệ Thực Thể (ERD)

```mermaid
erDiagram
    vc_departments ||--o{ vc_staffs : "thuộc khoa/phòng"
    vc_specialties ||--o{ vc_doctors : "thuộc chuyên khoa"
    vc_users ||--o| vc_staffs : "liên kết 1-1"
    vc_users ||--o| vc_doctors : "liên kết 1-1"

    vc_checkup_campaigns ||--o{ vc_health_checkup_records : "tổ chức nhiều hồ sơ"
    vc_staffs ||--o{ vc_health_checkup_records : "nhiều đợt khám qua các năm"
    vc_doctors ||--o{ vc_health_checkup_records : "bác sĩ chủ trì kết luận"

    vc_health_checkup_records ||--o| vc_vital_signs : "1-1 Thể lực & Sinh tồn"
    vc_health_checkup_records ||--o| vc_internal_medicine_exams : "1-1 Khám Nội khoa"
    vc_health_checkup_records ||--o{ vc_specialist_exams : "1-N Chuyên khoa lẻ"
    vc_health_checkup_records ||--o{ vc_diagnostic_reports : "1-N Chẩn đoán hình ảnh"
    vc_health_checkup_records ||--o{ vc_lab_test_orders : "1-N Phiếu xét nghiệm"
    vc_lab_test_orders ||--o{ vc_lab_test_results : "1-N Chi tiết chỉ số"
    vc_lab_indicator_catalog ||--o{ vc_lab_test_results : "tham chiếu ngưỡng chuẩn"

    vc_checkup_campaigns ||--o{ vc_campaign_registrations : "đăng ký (mở rộng)"
    vc_staffs ||--o{ vc_campaign_registrations : "cán bộ đăng ký"
```

---

## 2. Đặc Tả Chi Tiết 16 Bảng & Entity

### Nhóm A — Tài Khoản & Nhân Sự (5 bảng)

#### 1. `vc_users` (`VcUsers.cs`)
Lưu thông tin đăng nhập, định danh họ tên thống nhất và bảo mật phiên làm việc cho cả 4 vai trò.
- `user_id` (PK, `int`, Identity)
- `username` (UK, `varchar`) — Tên đăng nhập duy nhất
- `password_hash` (`varchar`) — Mật khẩu băm BCrypt
- `full_name` (`nvarchar(255)`) — **Họ và tên hợp nhất** cho mọi vai trò (đã di chuyển từ `vc_staffs` và `vc_doctors` về đây để làm nguồn chân lý duy nhất)
- `email` (UK, `varchar`) — Địa chỉ email nhận OTP & cảnh báo sức khỏe
- `role` (`varchar`) — `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR`, `STAFF`
- `is_active` (`bit`) — Trạng thái kích hoạt / khóa tài khoản
- `refresh_token`, `refresh_token_expiry` — Kiểm soát làm mới phiên JWT
- `reset_password_otp`, `reset_password_otp_expiry` — Mã OTP 6 số khôi phục mật khẩu
- `last_login_at`, `created_at`, `updated_at`

#### 2. `vc_departments` (`VcDepartments.cs`)
Danh mục Khoa / Phòng ban / Viện trực thuộc VNUA.
- `department_id` (PK, `int`), `department_code` (UK), `department_name`, `description`.

#### 3. `vc_staffs` (`VcStaffs.cs`)
Hồ sơ công tác của Cán bộ / Giảng viên (liên kết 1-1 với `vc_users`).
- `staff_id` (PK, `int`), `user_id` (FK -> `vc_users`), `department_id` (FK -> `vc_departments`)
- `employee_code` (UK, `varchar(50)`), `gender` (`varchar(10)`), `date_of_birth` (`date`)
- `academic_title` (`nvarchar(50)` — Học vị), `job_title` (`nvarchar(100)` — Chức vụ)
- `phone_number` (`varchar(20)`), `address` (`nvarchar(255)`), `avatar_url` (`varchar(255)`).

#### 4. `vc_specialties` (`VcSpecialties.cs`)
Danh mục Chuyên khoa y tế của bác sĩ.
- `specialty_id` (PK, `int`), `specialty_code` (UK), `specialty_name`, `specialty_description`.

#### 5. `vc_doctors` (`VcDoctors.cs`)
Hồ sơ bác sĩ khám lâm sàng & kết luận (liên kết 1-1 với `vc_users`).
- `doctor_id` (PK, `int`), `user_id` (FK -> `vc_users`), `specialty_id` (FK -> `vc_specialties`)
- `doctor_code` (UK), `license_number` (chứng chỉ hành nghề), `workplace` / `hospital_name`, `phone_number`.

---

### Nhóm B — Đợt Khám & Hồ Sơ Tổng Hợp (3 bảng)

#### 6. `vc_checkup_campaigns` (`VcCheckupCampaigns.cs`)
Kế hoạch tổ chức các đợt khám sức khỏe định kỳ theo năm.
- `campaign_id` (PK, `int`), `campaign_name`, `campaign_code` (UK), `year` (`int`)
- `start_date`, `end_date`, `hospital_partner` (VD: BVĐK MEDLATEC), `status` (`PLANNING`, `ONGOING`, `COMPLETED`, `CANCELLED`).

#### 7. `vc_health_checkup_records` (`VcHealthCheckupRecords.cs`)
Hồ sơ khám tổng hợp trung tâm (mỗi cán bộ lập duy nhất 1 hồ sơ trong 1 đợt khám).
- `record_id` (PK, `int`), `campaign_id` (FK), `staff_id` (FK), `sid_code` (UK, `varchar(50)`)
- `examination_date` (`date`), `actual_checkup_date` (`date`)
- `medical_history_personal`, `medical_history_family` (`nvarchar(max)`)
- `health_classification` (`nvarchar(10)` — `Loại I` đến `Loại V`)
- `general_conclusion`, `recommendations` (`nvarchar(max)`)
- `concluded_by_doctor_id` (FK -> `vc_doctors`, nullable), `concluded_at` (`datetime2`)
- `status` (`varchar(20)` — `PENDING`, `IN_PROGRESS`, `COMPLETED`, `CANCELLED`)
- `report_pdf_url` (`varchar(500)` — link bản scan PDF gốc nếu có).

#### 8. `vc_campaign_registrations` (`VcCampaignRegistrations.cs`)
Lưu thông tin cán bộ tự đăng ký tham gia đợt khám (đã ánh xạ Entity sẵn, tạm chưa bật API theo phạm vi hiện tại).

---

### Nhóm C — 5 Phân Hệ Khám Chuyên Môn (7 bảng)

#### 9. `vc_vital_signs` (`VcVitalSigns.cs`) — Tab 1: Thể lực & Sinh tồn
- `vital_sign_id` (PK), `record_id` (FK 1-1)
- `height_cm`, `weight_kg`, `bmi`, `waist_cm` (`numeric`)
- `systolic_bp`, `diastolic_bp`, `heart_rate_bpm`, `respiratory_rate` (`int`), `spo2_percent` (`numeric(4,1)`)
- `measured_by` (FK -> `vc_doctors`, nullable), `created_at`.

#### 10. `vc_internal_medicine_exams` (`VcInternalMedicineExams.cs`) — Tab 2: Khám Nội khoa
- `internal_exam_id` (PK), `record_id` (FK 1-1)
- 6 hệ cơ quan: `circulatory_desc`, `respiratory_desc`, `digestive_desc`, `urinary_desc`, `musculoskeletal_desc`, `neurological_desc` (`nvarchar(max)`)
- `conclusion`, `health_class`, `examining_doctor_id` (FK -> `vc_doctors`, nullable), `created_at`.

#### 11. `vc_specialist_exams` (`VcSpecialistExams.cs`) — Tab 3: Khám Chuyên khoa lẻ
- `specialist_exam_id` (PK), `record_id` (FK), `specialty_type` (`EYE`, `ENT`, `DENTAL`, `DERMATOLOGY`, `SURGERY`, `OBSTETRICS`)
- Mắt: `vision_left_no_glass`, `vision_right_no_glass`, `vision_left_glass`, `vision_right_glass`
- Răng Hàm Mặt: `upper_jaw`, `lower_jaw`, `teeth_formula`
- Tai Mũi Họng: `ear_left_desc`, `ear_right_desc`, `nose_desc`, `throat_desc`
- Chuyên khoa khác: `skin_desc`, `surgical_desc`, `obstetric_desc`
- Chung: `conclusion`, `health_class`, `examining_doctor_id` (nullable), `created_at`.

#### 12. `vc_diagnostic_reports` (`VcDiagnosticReports.cs`) — Tab 4: Chẩn đoán Hình ảnh
- `report_id` (PK), `record_id` (FK), `modality_type` (`ULTRASOUND`, `XRAY`, `ECG`, `ENDOSCOPY`, `CT`, `MRI`)
- `exam_title`, `technique_description`, `findings_data` (`nvarchar(max)` lưu JSON các phân vùng giải phẫu), `conclusion`, `image_urls`
- `reading_doctor_id` (nullable), `approving_doctor_id` (nullable), `performed_at`.

#### 13. `vc_lab_indicator_catalog` (`VcLabIndicatorCatalog.cs`) — Tab 5: Danh mục 34 chỉ số Xét nghiệm
- `indicator_id` (PK), `indicator_code` (`WBC`, `RBC`, `HGB`, `GLU`, `AST`, `ALT`...), `indicator_name`, `category_group` (`HEMATOLOGY`, `BIOCHEMISTRY`, `URINALYSIS`)
- `unit`, `ref_min` (`numeric(10,4)`), `ref_max` (`numeric(10,4)`), `ref_text_range`, `gender_specific`, `measuring_device`.

#### 14. `vc_lab_test_orders` (`VcLabTestOrders.cs`) — Tab 5: Phiếu chỉ định Xét nghiệm
- `order_id` (PK), `record_id` (FK), `service_id` (nullable), `sample_barcode`, `sample_type` (`MÁU`, `NƯỚC TIỂU`), `collected_at`, `received_at`, `status` (`PENDING`, `PROCESSING`, `COMPLETED`).

#### 15. `vc_lab_test_results` (`VcLabTestResults.cs`) — Tab 5: Kết quả chi tiết từng chỉ số
- `result_id` (PK), `order_id` (FK -> `vc_lab_test_orders`), `indicator_id` (FK -> `vc_lab_indicator_catalog`)
- `result_value` (`nvarchar(100)`), `numeric_value` (`numeric(10,4)`), `flag` (`NORMAL`, `HIGH`, `LOW`, `ABNORMAL`), `note`, `created_at`.

---

### Nhóm D — Nhật Ký Hệ Thống (1 bảng)

#### 16. `vc_email_logs` (`VcEmailLogs.cs`)
- `email_log_id` (PK), `recipient_email`, `recipient_name`, `subject`, `body` (`nvarchar(max)`)
- `sent_status` (`Success`, `Failed`), `error_message`
- `reference_type` (`HealthCheckupRecord`, `ForgotPassword`, `System`), `reference_id` (`int`, nullable), `sent_at`.

---

## 3. Các Bảng Còn Lại Trong SQL Server (Chưa Triển Khai Theo Phạm Vi Hiện Tại)
Các bảng mở rộng sau đã được thiết kế sẵn trong CSDL nhưng tạm thời không nằm trong phạm vi triển khai hiện tại (để dành cho giai đoạn sau):
- Đăng ký dịch vụ bổ sung (`vc_medical_services`, `vc_staff_registered_services`).
- Kê đơn thuốc (`vc_medication_catalog`, `vc_prescriptions`, `vc_prescription_details`).
- Danh mục bệnh ICD-10 (`vc_disease_catalog`, `vc_health_record_diagnoses`), đính kèm ảnh CĐHA (`vc_imaging_attachments`) và nhật ký kiểm toán thao tác (`vc_audit_logs`).
