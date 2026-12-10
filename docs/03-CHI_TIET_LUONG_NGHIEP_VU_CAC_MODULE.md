# 03. Chi Tiết Luồng Nghiệp Vụ Toàn Bộ 13 Phân Hệ (Modules)

Tài liệu này phân tích đầy đủ cấu trúc thư mục, danh sách Command/Query, quy tắc xác thực dữ liệu, phân quyền (RBAC + IDOR) và chiến lược bộ nhớ đệm (Cache) của **toàn bộ 13 phân hệ** đang vận hành trong **VnuaCare-API**.

---

## 1. Phân hệ Xác thực & Định danh (`Authorizations` — 6 API)

Quản lý phiên làm việc, cấp phát/thu hồi JWT Token và khôi phục mật khẩu bằng mã OTP qua Email.

```text
VnuaCare.Business/Business/Authorizations/
├── AuthorizationCommands/
│   ├── UserLoginCommand.cs           -> Đăng nhập, kiểm tra BCrypt, cấp JWT + RefreshToken
│   ├── RefreshTokenCommand.cs        -> Cấp mới cặp Token khi AccessToken hết hạn
│   ├── UserLogoutCommand.cs          -> Thu hồi RefreshToken khi đăng xuất
│   ├── ForgotPasswordCommand.cs      -> Tạo OTP 6 số, gửi Email (MailKit) & ghi vc_email_logs
│   └── ResetPasswordWithTokenCommand.cs -> Xác nhận OTP & đặt mật khẩu mới (băm BCrypt)
└── AuthorizationQueries/
    └── CheckTokenQuery.cs            -> Xác thực JWT hiện tại & trả thông tin phiên
```

- **Luồng Đăng nhập (`UserLoginCommand`)**: Tìm `VcUsers` theo `Username`, kiểm tra `IsActive == true`, xác minh `PasswordHash` bằng `IBcryptPasswordHasher.VerifyPassword`, sinh `AccessToken` (120 phút chứa `UserId`, `Username`, `Role`) và `RefreshToken`, lưu lại vào `vc_users`.
- **Luồng Quên mật khẩu (`ForgotPasswordCommand` -> `ResetPasswordWithTokenCommand`)**: Sinh OTP 6 chữ số có hạn sử dụng, gửi mail HTML qua `IEmailService`, lưu vết vào `vc_email_logs` với `reference_type = "ForgotPassword"`; bước 2 kiểm tra OTP khớp và chưa hết hạn rồi cập nhật `PasswordHash`.

---

## 2. Phân hệ Tài khoản Người dùng (`Users` — 11 API)

Quản trị toàn bộ tài khoản đăng nhập hệ thống và hồ sơ cá nhân của người dùng đang đăng nhập.

```text
VnuaCare.Business/Business/Users/
├── UserCommands/
│   ├── CreateUserCommand.cs          -> Tạo tài khoản mới (SUPER_ADMIN)
│   ├── UpdateUserCommand.cs          -> Cập nhật họ tên, email, vai trò, trạng thái khóa (SUPER_ADMIN)
│   ├── DeleteUserCommand.cs          -> Xóa tài khoản khi không vướng ràng buộc (SUPER_ADMIN)
│   ├── ResetPasswordUserCommand.cs   -> Admin cấp lại mật khẩu trực tiếp cho user bất kỳ
│   ├── UpdateMyProfileCommand.cs     -> Mọi vai trò tự cập nhật thông tin cá nhân (/profile)
│   └── ChangePassUserCommand.cs      -> Mọi vai trò tự đổi mật khẩu (yêu cầu mật khẩu cũ)
└── UserQueries/
    ├── GetMyProfileQuery.cs          -> Lấy thông tin cá nhân (/me) kèm staffProfile / doctorProfile
    ├── GetFilterUserQuery.cs         -> Lọc & phân trang danh sách tài khoản (SUPER_ADMIN)
    ├── GetUserByIdIndex.cs           -> Chi tiết 1 tài khoản theo ID (Cache-Aside)
    ├── GetComboxUserQuery.cs         -> Danh mục chọn tài khoản (Cache-Aside)
    └── GetComboxRoleQuery.cs         -> Danh mục 4 vai trò hệ thống
```

- **Thống nhất `FullName`**: Họ tên của cả Quản trị viên, Bác sĩ và Cán bộ đều lưu tập trung duy nhất tại cột `vc_users.full_name` để tránh lệch tên giữa tài khoản và hồ sơ nhân sự.

---

## 3. Phân hệ Cán bộ Học viện (`Staffs` — 8 API)

Quản lý hồ sơ công tác của Cán bộ, Giảng viên, Nhân viên VNUA và danh mục Khoa/Phòng ban.

```text
VnuaCare.Business/Business/Staffs/
├── StaffCommands/
│   ├── CreateStaffCommand.cs         -> Tạo đồng thời VcUsers (Role.STAFF) và VcStaffs
│   ├── UpdateStaffCommand.cs         -> Cập nhật đồng bộ VcUsers + VcStaffs (IDOR check cho STAFF)
│   ├── DeleteStaffCommand.cs         -> Xóa hồ sơ cán bộ khi chưa có bệnh án liên kết
│   └── ImportrStaffFormExcelCommand.cs -> Import hàng loạt danh sách cán bộ từ dữ liệu Excel
└── StaffQueries/
    ├── GetFilterStaffQuery.cs        -> Lọc theo Khoa/Phòng, giới tính, từ khóa (chặn STAFF)
    ├── GetStaffByIdIndex.cs          -> Xem chi tiết 1 cán bộ (STAFF chỉ xem của mình - IDOR)
    ├── GetComboxStaffQuery.cs        -> Dropdown chọn cán bộ (Cache-Aside, CHẶN Role.STAFF)
    └── GetComboxDepartmentQuery.cs   -> Danh mục Khoa / Phòng ban VNUA (Cache-Aside)
```

- **Chống lộ dữ liệu cá nhân**: Cả `GetFilterStaffQuery` và `GetComboxStaffQuery` đều chặn `Role.STAFF`, đảm bảo cán bộ không thể xem danh sách mã CB/SĐT/email của đồng nghiệp.

---

## 4. Phân hệ Bác sĩ Khám bệnh (`Doctors` — 7 API)

Quản lý đội ngũ bác sĩ khám chuyên khoa (Trạm Y tế VNUA & Bệnh viện đối tác MEDLATEC) và danh mục Chuyên khoa.

```text
VnuaCare.Business/Business/Doctors/
├── DoctorCommands/
│   ├── CreateDoctorCommand.cs        -> Tạo đồng thời VcUsers (Role.DOCTOR) và VcDoctors
│   ├── UpdateDoctorCommand.cs        -> Cập nhật bác sĩ (DOCTOR chỉ sửa được hồ sơ chính mình)
│   └── DeleteDoctorCommand.cs        -> Xóa hồ sơ bác sĩ
└── DoctorQueries/
    ├── GetFilterDoctorQuery.cs       -> Lọc & phân trang bác sĩ theo chuyên khoa, từ khóa
    ├── GetDoctorByIdIndex.cs         -> Chi tiết bác sĩ theo ID (Cache-Aside)
    ├── GetComboxDocTorQuery.cs       -> Dropdown chọn bác sĩ (lọc theo specialtyId, Cache-Aside)
    └── GetComboxSpecialtyQuery.cs    -> Danh mục Chuyên khoa y tế (Cache-Aside)
```

---

## 5. Phân hệ Đợt khám Sức khỏe (`Campaigns` — 5 API)

Quản lý kế hoạch tổ chức các đợt khám sức khỏe định kỳ hàng năm.

```text
VnuaCare.Business/Business/Campaigns/
├── CampaignCommands/
│   ├── CreateCampaignCommand.cs      -> Tạo đợt khám mới (kiểm tra trùng mã, ngày kết thúc >= bắt đầu)
│   ├── UpdateCampaignCommand.cs      -> Cập nhật thông tin, bệnh viện đối tác, trạng thái
│   └── DeleteCampaignCommand.cs      -> Chặn xóa nếu đã có VcHealthCheckupRecords liên kết
└── CampaignQueries/
    ├── GetCampaignByIdIndex.cs       -> Xem chi tiết đợt khám theo ID (Cache-Aside)
    └── GetComboxCampaignQuery.cs     -> Danh sách đợt khám lọc theo year / status (Cache-Aside)
```

---

## 6. Phân hệ Hồ sơ Khám Sức khỏe Tổng hợp (`HealthCheckupRecords` — 12 API)

Trung tâm điều phối toàn bộ quy trình khám, theo dõi suy giảm sức khỏe qua các năm, gửi Email cảnh báo và Xuất Phiếu Khám PDF A4.

```text
VnuaCare.Business/Business/HealthCheckupRecords/
├── HealthCheckupRecordCommands/
│   ├── CreateHealthCheckupRecordCommand.cs -> Lập hồ sơ tiếp nhận (chống trùng SID & trùng cán bộ/đợt)
│   ├── UpdateHealthCheckupRecordCommand.cs -> Cập nhật kết luận tổng quát, xếp loại I-V, lời dặn
│   ├── DeleteHealthCheckupRecordCommand.cs -> Xóa hồ sơ khám (SUPER_ADMIN / HEALTH_ADMIN)
│   └── SendHealthDeclineAlertCommand.cs    -> Gửi Email cảnh báo suy giảm sức khỏe lẻ/hàng loạt + log
└── HealthCheckupRecordQueries/
    ├── GetFilterHealthCheckupRecordQuery.cs -> Lọc phân trang (STAFF tự ép chỉ thấy hồ sơ chính mình)
    ├── GetHealthCheckupRecordByIdIndex.cs   -> Chi tiết hồ sơ (IDOR check cho STAFF, Cache-Aside)
    ├── GetDeclinedHealthRecordsQuery.cs     -> So sánh xếp loại sức khỏe năm trước vs năm hiện tại
    └── ExportHealthCheckupPdfQuery.cs       -> Gom đủ 5 phân hệ & xuất PDF chuẩn A4 (QuestPDF + IDOR)
```

### Luồng phát hiện suy giảm sức khỏe & gửi Email cảnh báo (`GetDeclinedHealthRecordsQuery` + `SendHealthDeclineAlertCommand`)
1. Đọc toàn bộ hồ sơ có trạng thái `COMPLETED`, nhóm theo từng `StaffId`, sắp xếp theo năm đợt khám (`Campaign.Year`).
2. Quy đổi phân loại Bộ Y tế sang thang điểm (`Loại I = 1`, `Loại II = 2`, `Loại III = 3`, `Loại IV = 4`, `Loại V = 5`).
3. So sánh mỗi đợt khám với đợt khám gần nhất trước đó của cùng cán bộ: nếu điểm năm mới **lớn hơn** năm trước (sức khỏe tụt hạng) -> đưa vào danh sách cảnh báo, đồng thời tra bảng `vc_email_logs` để báo trạng thái đã gửi hay chưa.
4. Khi Admin bấm gửi, `SendHealthDeclineAlertCommand` kiểm tra chống gửi trùng (trừ khi bật `ForceResend = true`), dựng mẫu Email HTML chi tiết, gửi qua `IEmailService` (MailKit) và lưu kết quả (`Success`/`Failed`) vào `vc_email_logs`.

### Luồng xuất Phiếu Khám PDF A4 (`ExportHealthCheckupPdfQuery`)
1. Kiểm tra IDOR (tài khoản `STAFF` chỉ xuất được hồ sơ của chính mình, vi phạm trả HTTP `403`).
2. Nạp đầy đủ từ `VnuaCareReadDataContext` (`AsNoTracking`): Hành chính cán bộ + Sinh tồn + Nội khoa + Chuyên khoa lẻ + CĐHA + Phiếu & Kết quả Xét nghiệm.
3. Tự động bóc cấu trúc JSON `findings_data` của CĐHA và dịch 32 mã cơ quan giải phẫu (`liver`, `gallbladder`, `rhythm_parameters`...) sang tên tiếng Việt chuẩn y khoa.
4. Gọi `IPdfService.GenerateHealthCheckupPdf(model)` (cài đặt bằng `QuestPdfService` + `HealthCheckupDocument`) trả về mảng `byte[]` kèm tên tệp không dấu `PhieuKham_VNUA_{Year}_{EmployeeCode}_{FullName}.pdf`.

---

## 7. Phân hệ Thể lực & Chỉ số Sinh tồn (`VitalSigns` — 4 API)

- `GetVitalSignsByRecordIdQuery` (IDOR check + Cache-Aside), `CreateVitalSignsCommand` (tự tính BMI, tự chuyển hồ sơ `PENDING` -> `IN_PROGRESS`), `UpdateVitalSignsCommand`, `DeleteVitalSignsCommand`.
- Chỉ `SUPER_ADMIN`, `HEALTH_ADMIN`, `DOCTOR` có quyền ghi; `STAFF` chỉ đọc được của chính mình.

---

## 8. Phân hệ Khám Lâm sàng Nội khoa (`InternalMedicine` — 4 API)

- `GetInternalMedicineExamByRecordIdQuery` (IDOR check + Cache-Aside), `CreateInternalMedicineExamCommand` (hỗ trợ Upsert), `UpdateInternalMedicineExamCommand`, `DeleteInternalMedicineExamCommand`.
- Đánh giá đủ 6 hệ cơ quan: Tuần hoàn, Hô hấp, Tiêu hóa, Thận - Tiết niệu, Cơ - Xương - Khớp, Thần kinh, kèm Kết luận và Phân loại Nội khoa (`ExaminingDoctorId` cho phép null).

---

## 9. Phân hệ Khám Chuyên khoa lẻ (`SpecialistExams` — 4 API)

- `GetSpecialistExamsByRecordIdQuery` (lọc tùy chọn theo `specialtyType`, IDOR check + Cache-Aside), `CreateSpecialistExamCommand` (Upsert theo `RecordId` + `SpecialtyType`), `UpdateSpecialistExamCommand`, `DeleteSpecialistExamCommand`.
- Hỗ trợ 6 chuyên khoa: Mắt (`EYE`), Tai Mũi Họng (`ENT`), Răng Hàm Mặt (`DENTAL`), Da liễu (`DERMATOLOGY`), Ngoại khoa (`SURGERY`), Sản phụ khoa (`OBSTETRICS`).

---

## 10. Phân hệ Chẩn đoán Hình ảnh & Thăm dò Chức năng (`DiagnosticReports` — 6 API)

```text
VnuaCare.Business/Business/DiagnosticReports/
├── DiagnosticReportCommands/
│   ├── CreateDiagnosticReportCommand.cs -> Thêm phiếu CĐHA kèm JSON phân vùng findings_data
│   ├── UpdateDiagnosticReportCommand.cs -> Cập nhật phiếu CĐHA
│   └── DeleteDiagnosticReportCommand.cs -> Xóa phiếu CĐHA
└── DiagnosticReportQueries/
    ├── GetDiagnosticReportsByRecordIdQuery.cs -> Danh sách phiếu theo recordId (lọc modalityType, IDOR)
    ├── GetDiagnosticReportByIdIndex.cs        -> Xem chi tiết 1 phiếu theo reportId (IDOR)
    └── GetFilterDiagnosticReportQuery.cs      -> Lọc & phân trang toàn bộ phiếu CĐHA
```

- Hỗ trợ 6 nhóm kỹ thuật (`ULTRASOUND`, `XRAY`, `ECG`, `ENDOSCOPY`, `CT`, `MRI`). Dữ liệu mô tả giải phẫu lưu chuẩn JSON `{"technique": "...", "findings": { "liver": [...], ... }, "conclusion": "..."}` để cả Web UI và QuestPDF cùng đọc đồng nhất.

---

## 11. Phân hệ Xét nghiệm Cận lâm sàng (`LabTests` — 5 API)

```text
VnuaCare.Business/Business/LabTests/
├── LabTestCommands/
│   ├── CreateLabTestOrderCommand.cs  -> Tạo phiếu mẫu bệnh phẩm (MÁU, NƯỚC TIỂU...), trả về orderId
│   ├── SaveLabTestResultsCommand.cs  -> Lưu hàng loạt kết quả (Upsert + tự gắn cờ + đồng bộ xóa ReplaceAll)
│   └── DeleteLabTestOrderCommand.cs  -> Xóa chỉ số con trước rồi xóa phiếu cha + xóa Cache
└── LabTestQueries/
    ├── GetLabIndicatorsQuery.cs      -> Lấy danh mục 34 chỉ số chuẩn kèm ref_min/ref_max (Cache-Aside)
    └── GetLabTestsByRecordIdQuery.cs -> Lấy phiếu + chi tiết chỉ số theo recordId (IDOR + Cache-Aside)
```

### Luồng tự động gắn cờ bất thường trong `SaveLabTestResultsCommand`
1. Kiểm tra quyền `DOCTOR`, `HEALTH_ADMIN`, `SUPER_ADMIN`.
2. Nếu `model.ReplaceAll == true`, tự động xóa các bản ghi chỉ số cũ trong `vc_lab_test_results` đã bị người dùng gỡ khỏi bảng nhập.
3. Với mỗi chỉ số gửi lên: tự parse giá trị chuỗi `ResultValue` (hỗ trợ cả `,` và `.`) thành `NumericValue`; đối chiếu với `ref_min` và `ref_max` trong `vc_lab_indicator_catalog`:
   - `NumericValue < ref_min` -> cờ **`LOW`** (ghi chú mặc định: `"Giảm"`).
   - `NumericValue > ref_max` -> cờ **`HIGH`** (ghi chú mặc định: `"Tăng"`).
   - Ngược lại -> cờ **`NORMAL`**.
4. Thực hiện Upsert (có rồi thì Update, chưa có thì Insert), chuyển trạng thái phiếu sang `COMPLETED` (hoặc `PENDING` nếu đã xóa trống toàn bộ chỉ số) và xóa Cache `lab-tests-{recordId}`.

---

## 12. Phân hệ Nhật ký gửi Email (`EmailLogs` — 2 API)

- `GetFilterEmailLogQuery` (`POST /api/v1/emaillogs/filter`): Lọc theo từ khóa, trạng thái (`Success`/`Failed`), loại tham chiếu (`referenceType`: `HealthCheckupRecord`, `ForgotPassword`, `System`), khoảng ngày `fromDate`–`toDate`.
- `GetEmailLogByIdQuery` (`GET /api/v1/emaillogs/{id}`): Xem chi tiết toàn bộ nội dung HTML của email đã gửi và `errorMessage` nếu gửi SMTP gặp sự cố.
- Chỉ dành cho `SUPER_ADMIN` và `HEALTH_ADMIN`.

---

## 13. Phân hệ Quản trị Hệ thống & Bộ nhớ đệm (`CacheController` — 3 API)

- Bảo vệ bằng `[Authorize(Roles = "SUPER_ADMIN,HEALTH_ADMIN")]` ngay ở cấp Controller.
- `GET /api/v1/cache/status`: Báo cáo công nghệ đệm (`InMemory` hoặc `Redis`), trạng thái kết nối, độ trễ (ms), số khóa đang lưu, TTL mặc định (`300s`) và tối đa 20 khóa mẫu.
- `POST /api/v1/cache/clean-all`: Xóa sạch toàn bộ khóa bộ nhớ đệm thuộc phạm vi `VnuaCare` (nối với nút `Xóa bộ nhớ đệm` ở Tab 3 Cài đặt trên UI).
- `POST /api/v1/cache/clean-by-prefix?prefix=...`: Xóa cục bộ các khóa bắt đầu bằng tiền tố phân hệ (trên Redis tự ghép đúng tiền tố `VnuaCare_` và xóa trực tiếp bằng `KeyDeleteAsync`, không bị lỗi nhân đôi prefix).
