-- ============================================================================
-- Seed_Full_Rich_VNUA_Staff_And_Records.sql
-- Mục đích:
--   1. Sửa cột vc_lab_test_orders.sample_type sang nvarchar(50) để lưu chuẩn UTF-8 (MÁU / NƯỚC TIỂU)
--   2. Xóa các hồ sơ khám sơ sài (chỉ giữ lại record_id = 1 vốn đã có đủ chi tiết 5 phần)
--   3. Thêm 35 cán bộ / giảng viên VNUA mới trải đều 18 Khoa/Phòng (tổng ~50 cán bộ thực tế)
--   4. Tạo ~100 hồ sơ khám sức khỏe đa năm (2023-2026) có ĐẦY ĐỦ 100% CHI TIẾT 5 TAB:
--      - Tab 1: Thể lực & Chỉ số sinh tồn (vc_vital_signs)
--      - Tab 2: Khám Nội khoa 6 hệ cơ quan (vc_internal_medicine_exams)
--      - Tab 3: 4 Chuyên khoa lẻ / hồ sơ (vc_specialist_exams: EYE, ENT, DENTAL, SURGERY/OBSTETRICS)
--      - Tab 4: 2 Phiếu CĐHA / hồ sơ (vc_diagnostic_reports: ULTRASOUND + ECG/XRAY dạng JSON chuẩn)
--      - Tab 5: 2 Phiếu xét nghiệm (MÁU + NƯỚC TIỂU) kèm đủ 34 chỉ số (vc_lab_test_orders & vc_lab_test_results)
-- Cách chạy (UTF-8 bắt buộc):
--   sqlcmd -S . -d VnuaCareDB -U sa -P "123456aA@$" -f 65001 -b -i "Docs\migrations\Seed_Full_Rich_VNUA_Staff_And_Records.sql"
-- ============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Bước 0: Nâng cấp kiểu dữ liệu sample_type sang nvarchar(50) để không bao giờ lỗi dấu tiếng Việt
IF EXISTS (
    SELECT 1 FROM sys.columns c
    INNER JOIN sys.types ty ON c.user_type_id = ty.user_type_id
    WHERE c.object_id = OBJECT_ID(N'dbo.vc_lab_test_orders')
      AND c.name = N'sample_type'
      AND ty.name = N'varchar'
)
BEGIN
    ALTER TABLE dbo.vc_lab_test_orders ALTER COLUMN sample_type NVARCHAR(50) NOT NULL;
END;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Đảm bảo phiếu mẫu nước tiểu gốc của record_id = 1 hiển thị chuẩn tiếng Việt
    UPDATE dbo.vc_lab_test_orders
    SET sample_type = N'NƯỚC TIỂU'
    WHERE order_id = 2;

    -- Sửa tên bị lặp của tài khoản thangnc (user_id = 5)
    UPDATE dbo.vc_users
    SET full_name = N'Nguyễn Công Thắng'
    WHERE username = 'thangnc';

    -- ========================================================================
    -- BƯỚC 1: XÓA CÁC HỒ SƠ KHÁM SƠ SÀI (CHỈ GIỮ LẠI record_id = 1 ĐÃ ĐẦY ĐỦ)
    -- ========================================================================
    DELETE pd
    FROM dbo.vc_prescription_details pd
    INNER JOIN dbo.vc_prescriptions p ON pd.prescription_id = p.prescription_id
    WHERE p.record_id <> 1;

    DELETE FROM dbo.vc_prescriptions WHERE record_id <> 1;
    DELETE FROM dbo.vc_health_record_diagnoses WHERE record_id <> 1;

    DELETE ia
    FROM dbo.vc_imaging_attachments ia
    INNER JOIN dbo.vc_diagnostic_reports dr ON ia.report_id = dr.report_id
    WHERE dr.record_id <> 1;

    DELETE lr
    FROM dbo.vc_lab_test_results lr
    INNER JOIN dbo.vc_lab_test_orders lo ON lr.order_id = lo.order_id
    WHERE lo.record_id <> 1;

    DELETE FROM dbo.vc_lab_test_orders WHERE record_id <> 1;
    DELETE FROM dbo.vc_diagnostic_reports WHERE record_id <> 1;
    DELETE FROM dbo.vc_specialist_exams WHERE record_id <> 1;
    DELETE FROM dbo.vc_internal_medicine_exams WHERE record_id <> 1;
    DELETE FROM dbo.vc_vital_signs WHERE record_id <> 1;

    -- Xóa log email cảnh báo cũ gắn vào các hồ sơ sơ sài sắp xóa để dữ liệu nhật ký khớp hoàn toàn
    DELETE FROM dbo.vc_email_logs
    WHERE reference_type = 'HealthCheckupRecord'
      AND reference_id IS NOT NULL
      AND reference_id <> 1;

    DELETE FROM dbo.vc_health_checkup_records WHERE record_id <> 1;

    -- Đảm bảo chiến dịch 2026 đang ở trạng thái ONGOING để có cả hồ sơ đã hoàn thành và đang khám
    UPDATE dbo.vc_checkup_campaigns
    SET status = 'ONGOING'
    WHERE campaign_id = 2;

    -- ========================================================================
    -- BƯỚC 2: BỔ SUNG 35 CÁN BỘ / GIẢNG VIÊN VNUA MỚI (TỔNG 50 CÁN BỘ THỰC TẾ)
    -- ========================================================================
    DECLARE @DefaultPwdHash VARCHAR(255) = '$2b$11$BxHORMngiqfcEHruwidEYu.gNgFwMyle67AcCUEOwZqV/1Oov8sEO';

    DECLARE @NewStaffs TABLE (
        Username       VARCHAR(100),
        FullName       NVARCHAR(255),
        Email          VARCHAR(255),
        EmployeeCode   VARCHAR(50),
        Gender         VARCHAR(10),
        DateOfBirth    DATE,
        DepartmentId   INT,
        AcademicTitle  NVARCHAR(50),
        JobTitle       NVARCHAR(100),
        PhoneNumber    VARCHAR(20),
        Address        NVARCHAR(255)
    );

    INSERT INTO @NewStaffs (Username, FullName, Email, EmployeeCode, Gender, DateOfBirth, DepartmentId, AcademicTitle, JobTitle, PhoneNumber, Address)
    VALUES
        ('minhnv',   N'Nguyễn Văn Minh',      'minhnv@vnua.edu.vn',   '004.001.01001', 'NAM', '1982-04-12', 1,  N'TS.',     N'Giảng viên chính',  '0912001001', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('lanpt',    N'Phạm Thị Lan',         'lanpt@vnua.edu.vn',    '004.001.01002', 'NU',  '1987-09-21', 1,  N'ThS.',    N'Giảng viên',        '0912001002', N'Đa Tốn, Gia Lâm, Hà Nội'),
        ('hoangdt',  N'Đỗ Trung Hoàng',       'hoangdt@vnua.edu.vn',  '004.002.01003', 'NAM', '1979-11-05', 2,  N'PGS.TS.', N'Trưởng bộ môn',     '0912001003', N'Long Biên, Hà Nội'),
        ('thuynt',   N'Nguyễn Thị Thủy',      'thuynt@vnua.edu.vn',   '004.002.01004', 'NU',  '1985-03-18', 2,  N'TS.',     N'Giảng viên chính',  '0912001004', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('tuanpa',   N'Phan Anh Tuấn',        'tuanpa@vnua.edu.vn',   '004.003.01005', 'NAM', '1984-07-25', 3,  N'TS.',     N'Giảng viên',        '0912001005', N'Sài Đồng, Long Biên, Hà Nội'),
        ('ngoclt',   N'Lê Thị Bích Ngọc',     'ngoclt@vnua.edu.vn',   '004.003.01006', 'NU',  '1990-01-30', 3,  N'ThS.',    N'Giảng viên',        '0912001006', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('haitv',    N'Trần Văn Hải',         'haitv@vnua.edu.vn',    '004.004.01007', 'NAM', '1977-06-14', 4,  N'PGS.TS.', N'Phó Trưởng khoa',   '0912001007', N'Việt Hưng, Long Biên, Hà Nội'),
        ('linhdm',   N'Đặng Mỹ Linh',         'linhdm@vnua.edu.vn',   '004.004.01008', 'NU',  '1992-08-09', 4,  N'ThS.',    N'Giảng viên',        '0912001008', N'Cổ Bi, Gia Lâm, Hà Nội'),
        ('sonbh',    N'Bùi Hồng Sơn',         'sonbh@vnua.edu.vn',    '004.005.01009', 'NAM', '1981-12-03', 5,  N'TS.',     N'Giảng viên chính',  '0912001009', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('maivtt',   N'Vũ Thị Tuyết Mai',     'maivtt@vnua.edu.vn',   '004.005.01010', 'NU',  '1988-05-16', 5,  N'ThS.',    N'Giảng viên',        '0912001010', N'Thạch Bàn, Long Biên, Hà Nội'),
        ('namhv',    N'Hoàng Văn Nam',        'namhv@vnua.edu.vn',    '004.006.01011', 'NAM', '1976-02-22', 6,  N'TS.',     N'Trưởng bộ môn',     '0912001011', N'Gia Thụy, Long Biên, Hà Nội'),
        ('trangnth', N'Nguyễn Thị Huyền Trang','trangnth@vnua.edu.vn','004.006.01012', 'NU',  '1991-10-11', 6,  N'ThS.',    N'Giảng viên',        '0912001012', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('hunglq',   N'Lê Quang Hưng',        'hunglq@vnua.edu.vn',   '004.007.01013', 'NAM', '1980-08-27', 7,  N'TS.',     N'Giảng viên chính',  '0912001013', N'Ngọc Lâm, Long Biên, Hà Nội'),
        ('duongnv',  N'Nguyễn Văn Dương',     'duongnv@vnua.edu.vn',  '004.007.01014', 'NAM', '1989-04-06', 7,  N'ThS.',    N'Kỹ sư thực hành',   '0912001014', N'Dương Xá, Gia Lâm, Hà Nội'),
        ('huongpt',  N'Phạm Thu Hương',       'huongpt@vnua.edu.vn',  '004.008.01015', 'NU',  '1983-07-19', 8,  N'TS.',     N'Giảng viên chính',  '0912001015', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('kiendt',   N'Đinh Trung Kiên',      'kiendt@vnua.edu.vn',   '004.008.01016', 'NAM', '1986-11-28', 8,  N'ThS.',    N'Giảng viên',        '0912001016', N'Bồ Đề, Long Biên, Hà Nội'),
        ('binhtx',   N'Trịnh Xuân Bình',      'binhtx@vnua.edu.vn',   '004.009.01017', 'NAM', '1975-09-04', 9,  N'PGS.TS.', N'Giảng viên cao cấp','0912001017', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('oanhntk',  N'Nguyễn Thị Kim Oanh',  'oanhntk@vnua.edu.vn',  '004.009.01018', 'NU',  '1984-06-15', 9,  N'TS.',     N'Giảng viên',        '0912001018', N'Yên Viên, Gia Lâm, Hà Nội'),
        ('phongnd',  N'Ngô Đình Phong',       'phongnd@vnua.edu.vn',  '004.010.01019', 'NAM', '1982-01-17', 10, N'TS.',     N'Giảng viên chính',  '0912001019', N'Long Biên, Hà Nội'),
        ('hanglt',   N'Lương Thị Hằng',       'hanglt@vnua.edu.vn',   '004.010.01020', 'NU',  '1993-03-23', 10, N'ThS.',    N'Giảng viên',        '0912001020', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('ducvm',    N'Vũ Minh Đức',          'ducvm@vnua.edu.vn',    '004.011.01021', 'NAM', '1985-10-08', 11, N'TS.',     N'Giảng viên',        '0912001021', N'Đặng Xá, Gia Lâm, Hà Nội'),
        ('thaonp',   N'Nguyễn Phương Thảo',   'thaonp@vnua.edu.vn',   '004.011.01022', 'NU',  '1990-12-19', 11, N'ThS.',    N'Nghiên cứu viên',   '0912001022', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('tamlv',    N'Lý Văn Tâm',           'tamlv@vnua.edu.vn',    '004.012.01023', 'NAM', '1978-05-02', 12, N'TS.',     N'Giảng viên chính',  '0912001023', N'Phúc Lợi, Long Biên, Hà Nội'),
        ('yenht',    N'Hà Thị Hải Yến',       'yenht@vnua.edu.vn',    '004.012.01024', 'NU',  '1989-08-14', 12, N'ThS.',    N'Giảng viên',        '0912001024', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('thanhbt',  N'Bùi Tiến Thành',       'thanhbt@vnua.edu.vn',  '004.013.01025', 'NAM', '1981-04-29', 13, N'CN.',     N'Cán bộ y tế',       '0912001025', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('nhungdt',  N'Đào Thị Hồng Nhung',   'nhungdt@vnua.edu.vn',  '004.013.01026', 'NU',  '1991-02-11', 13, N'CN.',     N'Điều dưỡng',        '0912001026', N'Cổ Bi, Gia Lâm, Hà Nội'),
        ('quannm',   N'Nguyễn Minh Quân',     'quannm@vnua.edu.vn',   '004.014.01027', 'NAM', '1986-06-20', 14, N'ThS.',    N'Chuyên viên chính', '0912001027', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('hoantm',   N'Nguyễn Thị Minh Hòa',  'hoantm@vnua.edu.vn',   '004.014.01028', 'NU',  '1988-09-13', 14, N'CN.',     N'Chuyên viên',       '0912001028', N'Thạch Bàn, Long Biên, Hà Nội'),
        ('khanhpd',  N'Phạm Duy Khánh',       'khanhpd@vnua.edu.vn',  '004.015.01029', 'NAM', '1983-11-07', 15, N'ThS.',    N'Kế toán viên',      '0912001029', N'Gia Lâm, Hà Nội'),
        ('chint',    N'Nguyễn Thị Linh Chi',  'chint@vnua.edu.vn',    '004.015.01030', 'NU',  '1994-05-26', 15, N'CN.',     N'Chuyên viên',       '0912001030', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('locnv',    N'Nguyễn Văn Lộc',       'locnv@vnua.edu.vn',    '004.016.01031', 'NAM', '1980-03-09', 16, N'ThS.',    N'Chuyên viên đào tạo','0912001031', N'Long Biên, Hà Nội'),
        ('dungltm',  N'Lê Thị Mỹ Dung',       'dungltm@vnua.edu.vn',  '004.016.01032', 'NU',  '1987-07-01', 16, N'ThS.',    N'Chuyên viên',       '0912001032', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('toanpv',   N'Phùng Văn Toàn',       'toanpv@vnua.edu.vn',   '004.017.01033', 'NAM', '1979-12-15', 17, N'KS.',     N'Kỹ sư quản trị',    '0912001033', N'Đa Tốn, Gia Lâm, Hà Nội'),
        ('hienntt',  N'Nguyễn Thị Thu Hiền',  'hienntt@vnua.edu.vn',  '004.018.01034', 'NU',  '1985-10-24', 18, N'ThS.',    N'Chuyên viên VP',    '0912001034', N'Trâu Quỳ, Gia Lâm, Hà Nội'),
        ('tund',     N'Nguyễn Đình Tú',       'tund@vnua.edu.vn',     '004.001.01035', 'NAM', '1991-06-08', 1,  N'ThS.',    N'Giảng viên',        '0912001035', N'Trâu Quỳ, Gia Lâm, Hà Nội');

    -- Chèn các tài khoản chưa tồn tại vào vc_users
    INSERT INTO dbo.vc_users (username, full_name, email, password_hash, [role], is_active, created_at, updated_at)
    SELECT ns.Username, ns.FullName, ns.Email, @DefaultPwdHash, 'STAFF', 1, GETDATE(), GETDATE()
    FROM @NewStaffs ns
    WHERE NOT EXISTS (SELECT 1 FROM dbo.vc_users u WHERE u.username = ns.Username);

    -- Chèn các hồ sơ cán bộ tương ứng vào vc_staffs
    INSERT INTO dbo.vc_staffs (user_id, department_id, employee_code, gender, date_of_birth, academic_title, job_title, phone_number, address)
    SELECT u.user_id, ns.DepartmentId, ns.EmployeeCode, ns.Gender, ns.DateOfBirth, ns.AcademicTitle, ns.JobTitle, ns.PhoneNumber, ns.Address
    FROM @NewStaffs ns
    INNER JOIN dbo.vc_users u ON u.username = ns.Username
    WHERE NOT EXISTS (SELECT 1 FROM dbo.vc_staffs s WHERE s.user_id = u.user_id);

    -- ========================================================================
    -- BƯỚC 3: LẬP KẾ HOẠCH ~104 HỒ SƠ KHÁM ĐA NĂM (2023-2026) ĐẦY ĐỦ CHI TIẾT
    -- ========================================================================
    -- Campaign IDs: 1 = 2023, 3 = 2024, 4 = 2025, 2 = 2026
    DECLARE @RecordPlan TABLE (
        PlanId        INT IDENTITY(1,1),
        Username      VARCHAR(100),
        CampaignId    INT,
        CheckupDate   DATE,
        HealthClass   NVARCHAR(10),
        RecStatus     VARCHAR(20),
        DoctorId      INT
    );

    -- Nhóm A: 14 cán bộ khám đủ 4 năm (2023 -> 2024 -> 2025 -> 2026) có xu hướng GIẢM / ỔN ĐỊNH / TĂNG rõ ràng
    -- (1) longnd (user_id = 2) -> GIẢM rõ rệt để test Cổng Cán bộ & Cảnh báo Email
    INSERT INTO @RecordPlan (Username, CampaignId, CheckupDate, HealthClass, RecStatus, DoctorId) VALUES
        ('longnd',  1, '2023-11-22', N'Loại I',   'COMPLETED', 1),
        ('longnd',  3, '2024-11-12', N'Loại II',  'COMPLETED', 1),
        ('longnd',  4, '2025-11-08', N'Loại II',  'COMPLETED', 7),
        ('longnd',  2, '2026-10-18', N'Loại III', 'COMPLETED', 7),

        -- (2) hatv (giữ record_id = 1 năm 2023 Loại II, bổ sung 2024-2026 cải thiện lên Loại I)
        ('hatv',    3, '2024-11-11', N'Loại II',  'COMPLETED', 1),
        ('hatv',    4, '2025-11-06', N'Loại I',   'COMPLETED', 1),
        ('hatv',    2, '2026-10-16', N'Loại I',   'COMPLETED', 1),

        -- (3) dungpq -> GIẢM (Loại I -> II -> III -> III)
        ('dungpq',  1, '2023-11-23', N'Loại I',   'COMPLETED', 1),
        ('dungpq',  3, '2024-11-13', N'Loại II',  'COMPLETED', 2),
        ('dungpq',  4, '2025-11-09', N'Loại III', 'COMPLETED', 7),
        ('dungpq',  2, '2026-10-19', N'Loại IV',  'COMPLETED', 7),

        -- (4) thangnc -> GIẢM (Loại II -> II -> III -> IV)
        ('thangnc', 1, '2023-11-24', N'Loại II',  'COMPLETED', 2),
        ('thangnc', 3, '2024-11-14', N'Loại II',  'COMPLETED', 2),
        ('thangnc', 4, '2025-11-10', N'Loại III', 'COMPLETED', 1),
        ('thangnc', 2, '2026-10-20', N'Loại IV',  'COMPLETED', 1),

        -- (5) kuongnt -> ỔN ĐỊNH KHỎE (Loại I -> I -> I -> I)
        ('kuongnt', 1, '2023-11-25', N'Loại I',   'COMPLETED', 3),
        ('kuongnt', 3, '2024-11-15', N'Loại I',   'COMPLETED', 3),
        ('kuongnt', 4, '2025-11-11', N'Loại I',   'COMPLETED', 3),
        ('kuongnt', 2, '2026-10-21', N'Loại I',   'COMPLETED', 3),

        -- (6) hath -> CẢI THIỆN (Loại III -> II -> II -> I)
        ('hath',    1, '2023-11-25', N'Loại III', 'COMPLETED', 4),
        ('hath',    3, '2024-11-15', N'Loại II',  'COMPLETED', 4),
        ('hath',    4, '2025-11-12', N'Loại II',  'COMPLETED', 4),
        ('hath',    2, '2026-10-21', N'Loại I',   'COMPLETED', 4),

        -- (7) hieutt -> GIẢM năm 2026 (Loại I -> I -> II -> III)
        ('hieutt',  1, '2023-11-26', N'Loại I',   'COMPLETED', 5),
        ('hieutt',  3, '2024-11-16', N'Loại I',   'COMPLETED', 5),
        ('hieutt',  4, '2025-11-13', N'Loại II',  'COMPLETED', 5),
        ('hieutt',  2, '2026-10-22', N'Loại III', 'COMPLETED', 5),

        -- (8) nhamdt -> ỔN ĐỊNH (Loại II -> II -> II -> II)
        ('nhamdt',  1, '2023-11-26', N'Loại II',  'COMPLETED', 6),
        ('nhamdt',  3, '2024-11-16', N'Loại II',  'COMPLETED', 6),
        ('nhamdt',  4, '2025-11-13', N'Loại II',  'COMPLETED', 6),
        ('nhamdt',  2, '2026-10-22', N'Loại II',  'COMPLETED', 6),

        -- (9) cuongpv -> GIẢM (Loại II -> III -> III -> IV)
        ('cuongpv', 1, '2023-11-27', N'Loại II',  'COMPLETED', 1),
        ('cuongpv', 3, '2024-11-17', N'Loại III', 'COMPLETED', 1),
        ('cuongpv', 4, '2025-11-14', N'Loại III', 'COMPLETED', 8),
        ('cuongpv', 2, '2026-10-23', N'Loại IV',  'COMPLETED', 8),

        -- (10) bachnd -> CẢI THIỆN (Loại III -> III -> II -> II)
        ('bachnd',  1, '2023-11-27', N'Loại III', 'COMPLETED', 7),
        ('bachnd',  3, '2024-11-17', N'Loại III', 'COMPLETED', 7),
        ('bachnd',  4, '2025-11-14', N'Loại II',  'COMPLETED', 7),
        ('bachnd',  2, '2026-10-23', N'Loại II',  'COMPLETED', 7),

        -- (11) daobta -> GIẢM nhẹ 2026 (Loại I -> I -> I -> II)
        ('daobta',  1, '2023-11-28', N'Loại I',   'COMPLETED', 2),
        ('daobta',  3, '2024-11-18', N'Loại I',   'COMPLETED', 2),
        ('daobta',  4, '2025-11-15', N'Loại I',   'COMPLETED', 2),
        ('daobta',  2, '2026-10-24', N'Loại II',  'COMPLETED', 2),

        -- (12) minhnv (cán bộ mới) -> GIẢM (Loại I -> II -> III)
        ('minhnv',  3, '2024-11-18', N'Loại I',   'COMPLETED', 1),
        ('minhnv',  4, '2025-11-15', N'Loại II',  'COMPLETED', 1),
        ('minhnv',  2, '2026-10-24', N'Loại III', 'COMPLETED', 1),

        -- (13) hoangdt (cán bộ mới) -> GIẢM (Loại II -> III -> IV)
        ('hoangdt', 3, '2024-11-19', N'Loại II',  'COMPLETED', 2),
        ('hoangdt', 4, '2025-11-16', N'Loại III', 'COMPLETED', 2),
        ('hoangdt', 2, '2026-10-25', N'Loại IV',  'COMPLETED', 2),

        -- (14) haitv (cán bộ mới) -> GIẢM (Loại II -> II -> III)
        ('haitv',   3, '2024-11-19', N'Loại II',  'COMPLETED', 3),
        ('haitv',   4, '2025-11-16', N'Loại II',  'COMPLETED', 3),
        ('haitv',   2, '2026-10-25', N'Loại III', 'COMPLETED', 3);

    -- Nhóm B: 22 cán bộ khám 2 năm liên tiếp (2025 -> 2026) đa dạng xu hướng
    INSERT INTO @RecordPlan (Username, CampaignId, CheckupDate, HealthClass, RecStatus, DoctorId) VALUES
        ('quangtv',  4, '2025-11-17', N'Loại I',   'COMPLETED', 4), ('quangtv',  2, '2026-10-26', N'Loại II',  'COMPLETED', 4),
        ('huongbtt', 4, '2025-11-17', N'Loại II',  'COMPLETED', 4), ('huongbtt', 2, '2026-10-26', N'Loại I',   'COMPLETED', 4),
        ('thanhnh',  4, '2025-11-18', N'Loại II',  'COMPLETED', 5), ('thanhnh',  2, '2026-10-26', N'Loại III', 'COMPLETED', 5),
        ('thanhnh2', 4, '2025-11-18', N'Loại I',   'COMPLETED', 5), ('thanhnh2', 2, '2026-10-27', N'Loại I',   'COMPLETED', 5),
        ('lanpt',    4, '2025-11-19', N'Loại I',   'COMPLETED', 6), ('lanpt',    2, '2026-10-27', N'Loại I',   'COMPLETED', 6),
        ('thuynt',   4, '2025-11-19', N'Loại II',  'COMPLETED', 6), ('thuynt',   2, '2026-10-27', N'Loại III', 'COMPLETED', 6),
        ('tuanpa',   4, '2025-11-20', N'Loại II',  'COMPLETED', 7), ('tuanpa',   2, '2026-10-27', N'Loại II',  'COMPLETED', 7),
        ('ngoclt',   4, '2025-11-20', N'Loại I',   'COMPLETED', 7), ('ngoclt',   2, '2026-10-28', N'Loại I',   'COMPLETED', 7),
        ('linhdm',   4, '2025-11-20', N'Loại I',   'COMPLETED', 8), ('linhdm',   2, '2026-10-28', N'Loại II',  'COMPLETED', 8),
        ('sonbh',    4, '2025-11-21', N'Loại II',  'COMPLETED', 8), ('sonbh',    2, '2026-10-28', N'Loại III', 'COMPLETED', 8),
        ('maivtt',   4, '2025-11-21', N'Loại II',  'COMPLETED', 1), ('maivtt',   2, '2026-10-28', N'Loại II',  'COMPLETED', 1),
        ('namhv',    4, '2025-11-21', N'Loại III', 'COMPLETED', 1), ('namhv',    2, '2026-10-29', N'Loại IV',  'COMPLETED', 1),
        ('trangnth', 4, '2025-11-22', N'Loại I',   'COMPLETED', 2), ('trangnth', 2, '2026-10-29', N'Loại I',   'COMPLETED', 2),
        ('hunglq',   4, '2025-11-22', N'Loại II',  'COMPLETED', 2), ('hunglq',   2, '2026-10-29', N'Loại III', 'COMPLETED', 2),
        ('duongnv',  4, '2025-11-22', N'Loại I',   'COMPLETED', 3), ('duongnv',  2, '2026-10-29', N'Loại I',   'COMPLETED', 3),
        ('huongpt',  4, '2025-11-23', N'Loại II',  'COMPLETED', 3), ('huongpt',  2, '2026-10-30', N'Loại II',  'COMPLETED', 3),
        ('kiendt',   4, '2025-11-23', N'Loại II',  'COMPLETED', 4), ('kiendt',   2, '2026-10-30', N'Loại I',   'COMPLETED', 4),
        ('binhtx',   4, '2025-11-23', N'Loại III', 'COMPLETED', 4), ('binhtx',   2, '2026-10-30', N'Loại IV',  'COMPLETED', 4),
        ('oanhntk',  4, '2025-11-24', N'Loại II',  'COMPLETED', 5), ('oanhntk',  2, '2026-10-30', N'Loại II',  'COMPLETED', 5),
        ('phongnd',  4, '2025-11-24', N'Loại I',   'COMPLETED', 5), ('phongnd',  2, '2026-10-31', N'Loại II',  'COMPLETED', 5),
        ('hanglt',   4, '2025-11-24', N'Loại I',   'COMPLETED', 6), ('hanglt',   2, '2026-10-31', N'Loại I',   'COMPLETED', 6),
        ('ducvm',    4, '2025-11-25', N'Loại II',  'COMPLETED', 6), ('ducvm',    2, '2026-10-31', N'Loại III', 'COMPLETED', 6);

    -- Nhóm C: 14 cán bộ mới còn lại khám đợt 2026 (đảm bảo tất cả 50 cán bộ thực tế đều có hồ sơ chi tiết)
    INSERT INTO @RecordPlan (Username, CampaignId, CheckupDate, HealthClass, RecStatus, DoctorId) VALUES
        ('thaonp',  2, '2026-10-20', N'Loại I',   'COMPLETED',   1),
        ('tamlv',   2, '2026-10-21', N'Loại III', 'COMPLETED',   2),
        ('yenht',   2, '2026-10-22', N'Loại II',  'COMPLETED',   3),
        ('thanhbt', 2, '2026-10-23', N'Loại II',  'COMPLETED',   4),
        ('nhungdt', 2, '2026-10-24', N'Loại I',   'COMPLETED',   5),
        ('quannm',  2, '2026-10-25', N'Loại II',  'COMPLETED',   6),
        ('hoantm',  2, '2026-10-26', N'Loại I',   'COMPLETED',   7),
        ('khanhpd', 2, '2026-10-27', N'Loại III', 'COMPLETED',   8),
        ('chint',   2, '2026-10-28', N'Loại I',   'COMPLETED',   1),
        ('locnv',   2, '2026-10-29', N'Loại II',  'COMPLETED',   2),
        ('dungltm', 2, '2026-10-30', N'Loại II',  'COMPLETED',   3),
        ('toanpv',  2, '2026-10-30', N'Loại III', 'IN_PROGRESS', 4),
        ('hienntt', 2, '2026-10-31', N'Loại II',  'IN_PROGRESS', 5),
        ('tund',    2, '2026-10-31', N'Loại I',   'IN_PROGRESS', 6);

    -- ========================================================================
    -- BƯỚC 4: CHÈN TỪNG HỒ SƠ KÈM ĐẦY ĐỦ 5 PHÂN HỆ CHI TIẾT (VITAL -> LAB 34 CHỈ SỐ)
    -- ========================================================================
    DECLARE
        @PlanId INT,
        @Username VARCHAR(100),
        @StaffId INT,
        @Gender VARCHAR(10),
        @CampaignId INT,
        @CampYear INT,
        @CheckupDate DATE,
        @HealthClass NVARCHAR(10),
        @RecStatus VARCHAR(20),
        @DoctorId INT,
        @SidCode VARCHAR(50),
        @RecordId INT,
        @Severity INT, -- 1 = Loại I, 2 = Loại II, 3 = Loại III, 4 = Loại IV
        @Seed INT,
        @HeightCm DECIMAL(5,2),
        @WeightKg DECIMAL(5,2),
        @Bmi DECIMAL(4,2),
        @WaistCm DECIMAL(5,2),
        @SysBp INT,
        @DiaBp INT,
        @HeartRate INT,
        @RespRate INT,
        @Spo2 DECIMAL(4,1),
        @PersHist NVARCHAR(MAX),
        @FamHist NVARCHAR(MAX),
        @GenConc NVARCHAR(MAX),
        @Recomm NVARCHAR(MAX),
        @UsFindings NVARCHAR(MAX),
        @UsConclusion NVARCHAR(MAX),
        @SecModality VARCHAR(30),
        @SecTitle NVARCHAR(255),
        @SecTech NVARCHAR(MAX),
        @SecFindings NVARCHAR(MAX),
        @SecConclusion NVARCHAR(MAX),
        @BloodOrderId INT,
        @UrineOrderId INT;

    DECLARE curPlan CURSOR LOCAL FAST_FORWARD FOR
        SELECT p.PlanId, p.Username, s.staff_id, s.gender, p.CampaignId, c.[year], p.CheckupDate, p.HealthClass, p.RecStatus, p.DoctorId
        FROM @RecordPlan p
        INNER JOIN dbo.vc_users u ON u.username = p.Username
        INNER JOIN dbo.vc_staffs s ON s.user_id = u.user_id
        INNER JOIN dbo.vc_checkup_campaigns c ON c.campaign_id = p.CampaignId
        ORDER BY p.PlanId;

    OPEN curPlan;
    FETCH NEXT FROM curPlan INTO @PlanId, @Username, @StaffId, @Gender, @CampaignId, @CampYear, @CheckupDate, @HealthClass, @RecStatus, @DoctorId;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @Severity = CASE @HealthClass
            WHEN N'Loại I'   THEN 1
            WHEN N'Loại II'  THEN 2
            WHEN N'Loại III' THEN 3
            ELSE 4
        END;

        SET @Seed = (@PlanId * 7 + @StaffId * 3) % 10;
        SET @SidCode = CONCAT(FORMAT(@CheckupDate, 'ddMMyy'), '-', RIGHT('000000' + CAST((100000 + @PlanId * 137 + @StaffId * 19) AS VARCHAR(10)), 6));

        -- Nội dung tiền sử, kết luận & lời dặn nhất quán theo xếp loại
        SET @PersHist = CASE @Severity
            WHEN 1 THEN N'Khỏe mạnh, chưa phát hiện bệnh lý mạn tính.'
            WHEN 2 THEN N'Cận thị nhẹ / thỉnh thoảng mỏi vai gáy do làm việc máy tính.'
            WHEN 3 THEN N'Rối loạn mỡ máu nhẹ, từng ghi nhận gan nhiễm mỡ độ I.'
            ELSE        N'Tăng huyết áp độ I, rối loạn chuyển hóa lipid, gan nhiễm mỡ độ II.'
        END;

        SET @FamHist = CASE WHEN @Seed % 3 = 0 THEN N'Bố/mẹ có tiền sử tăng huyết áp.' ELSE N'Chưa ghi nhận bệnh lý di truyền đặc biệt.' END;

        SET @GenConc = CASE @Severity
            WHEN 1 THEN N'Sức khỏe tốt, các chỉ số lâm sàng, chẩn đoán hình ảnh và xét nghiệm đều trong giới hạn bình thường.'
            WHEN 2 THEN N'Sức khỏe khá, có bất thường nhẹ về khúc xạ hoặc mỡ máu cận ngưỡng, không ảnh hưởng công tác.'
            WHEN 3 THEN N'Thừa cân nhẹ, rối loạn chuyển hóa lipid máu (Cholesterol/Triglycerid tăng), gan nhiễm mỡ độ I, huyết áp cận cao.'
            ELSE        N'Tăng huyết áp giai đoạn I-II, gan nhiễm mỡ độ II, rối loạn lipid máu và men gan tăng nhẹ, cần theo dõi chuyên khoa.'
        END;

        SET @Recomm = CASE @Severity
            WHEN 1 THEN N'Tiếp tục duy trì chế độ ăn uống cân bằng, tập luyện thể dục 30 phút/ngày, khám định kỳ hàng năm.'
            WHEN 2 THEN N'Giảm tinh bột và đồ ngọt, nghỉ ngơi mắt hợp lý khi làm việc với máy tính, theo dõi chỉ số mỡ máu sau 6 tháng.'
            WHEN 3 THEN N'Hạn chế rượu bia, chất béo bão hòa, ăn nhạt (< 5g muối/ngày), tăng cường vận động và tái kiểm tra mỡ máu/đường huyết sau 3 tháng.'
            ELSE        N'Cần khám chuyên khoa Tim mạch - Nội tiết để đánh giá phác đồ kiểm soát huyết áp và mỡ máu, theo dõi huyết áp tại nhà hàng ngày.'
        END;

        -- 4.1. Chèn Hồ sơ tổng hợp (vc_health_checkup_records)
        INSERT INTO dbo.vc_health_checkup_records (
            campaign_id, staff_id, sid_code, examination_date, actual_checkup_date,
            medical_history_personal, medical_history_family,
            health_classification, general_conclusion, recommendations,
            concluded_by_doctor_id, concluded_at, status, report_pdf_url
        )
        VALUES (
            @CampaignId, @StaffId, @SidCode, @CheckupDate, @CheckupDate,
            @PersHist, @FamHist,
            @HealthClass, @GenConc, @Recomm,
            @DoctorId, DATEADD(HOUR, 15, CAST(@CheckupDate AS DATETIME2)), @RecStatus, NULL
        );
        SET @RecordId = SCOPE_IDENTITY();

        -- 4.2. Tab 1: Thể lực & Chỉ số sinh tồn (vc_vital_signs)
        SET @HeightCm = CASE WHEN @Gender = 'NU' THEN 154.0 + (@Seed * 1.2) ELSE 166.0 + (@Seed * 1.3) END;
        SET @Bmi = CASE @Severity
            WHEN 1 THEN 20.2 + (@Seed * 0.18)
            WHEN 2 THEN 22.6 + (@Seed * 0.19)
            WHEN 3 THEN 25.4 + (@Seed * 0.22)
            ELSE        28.3 + (@Seed * 0.24)
        END;
        SET @WeightKg = ROUND(@Bmi * (@HeightCm / 100.0) * (@HeightCm / 100.0), 1);
        SET @Bmi = ROUND(@WeightKg / ((@HeightCm / 100.0) * (@HeightCm / 100.0)), 2);
        SET @WaistCm = CASE @Severity
            WHEN 1 THEN CASE WHEN @Gender = 'NU' THEN 67.0 + @Seed ELSE 76.0 + @Seed END
            WHEN 2 THEN CASE WHEN @Gender = 'NU' THEN 74.0 + @Seed ELSE 83.0 + @Seed END
            WHEN 3 THEN CASE WHEN @Gender = 'NU' THEN 81.0 + @Seed ELSE 91.0 + @Seed END
            ELSE        CASE WHEN @Gender = 'NU' THEN 88.0 + @Seed ELSE 98.0 + @Seed END
        END;
        SET @SysBp = CASE @Severity WHEN 1 THEN 112 + @Seed WHEN 2 THEN 122 + @Seed WHEN 3 THEN 136 + @Seed ELSE 148 + @Seed END;
        SET @DiaBp = CASE @Severity WHEN 1 THEN 70 + (@Seed / 2) WHEN 2 THEN 78 + (@Seed / 2) WHEN 3 THEN 86 + (@Seed / 2) ELSE 94 + (@Seed / 2) END;
        SET @HeartRate = 68 + (@Seed * 2) + (@Severity * 2);
        SET @RespRate = 16 + (@Seed % 3);
        SET @Spo2 = CASE WHEN @Severity <= 2 THEN 98.5 + ((@Seed % 2) * 0.5) ELSE 97.5 + ((@Seed % 2) * 0.5) END;

        INSERT INTO dbo.vc_vital_signs (
            record_id, height_cm, weight_kg, bmi, waist_cm,
            systolic_bp, diastolic_bp, heart_rate_bpm, respiratory_rate, spo2_percent,
            measured_by, created_at
        )
        VALUES (
            @RecordId, @HeightCm, @WeightKg, @Bmi, @WaistCm,
            @SysBp, @DiaBp, @HeartRate, @RespRate, @Spo2,
            @DoctorId, DATEADD(HOUR, 8, CAST(@CheckupDate AS DATETIME2))
        );

        -- 4.3. Tab 2: Khám Nội khoa tổng quát 6 hệ cơ quan (vc_internal_medicine_exams)
        INSERT INTO dbo.vc_internal_medicine_exams (
            record_id, circulatory_desc, respiratory_desc, digestive_desc,
            urinary_desc, musculoskeletal_desc, neurological_desc,
            conclusion, health_class, examining_doctor_id, created_at
        )
        VALUES (
            @RecordId,
            CASE @Severity
                WHEN 1 THEN N'Nhịp tim đều, tiếng T1 T2 rõ, không có tiếng thổi bệnh lý, huyết áp bình thường.'
                WHEN 2 THEN N'Nhịp tim đều, T1 T2 rõ, huyết áp trong giới hạn bình thường cao.'
                WHEN 3 THEN N'Nhịp tim đều, huyết áp tăng nhẹ giới hạn độ I, cần theo dõi định kỳ.'
                ELSE        N'Huyết áp cao giai đoạn I-II, nhịp xoang nhanh nhẹ, cần điều trị kiểm soát.'
            END,
            N'Lồng ngực cân đối, phổi thông khí đều hai bên, rì rào phế nang rõ, không có tiếng rale.',
            CASE @Severity
                WHEN 1 THEN N'Bụng mềm, không chướng, gan lách không sờ thấy, không điểm đau khu trú.'
                WHEN 2 THEN N'Bụng mềm, ấn không đau, gan lách không to.'
                WHEN 3 THEN N'Bụng mềm nhiều mỡ dưới da, gan mấp mé bờ sườn, không đau.'
                ELSE        N'Bụng mềm, thừa cân béo bụng, theo dõi gan nhiễm mỡ độ II và rối loạn chuyển hóa.'
            END,
            N'Hai hố thắt lưng cân đối, chạm thận (-), bập bềnh thận (-), tiểu tiện bình thường.',
            CASE WHEN @Severity >= 3 THEN N'Đau mỏi nhẹ vùng cột sống cổ - thắt lưng khi ngồi lâu, vận động khớp bình thường.'
                 ELSE N'Cột sống thẳng, các khớp vận động trong giới hạn bình thường, không sưng nóng đỏ đau.' END,
            N'Tỉnh táo, tiếp xúc tốt, phản xạ gân xương đều hai bên, không có dấu hiệu thần kinh khu trú.',
            CASE @Severity
                WHEN 1 THEN N'Nội khoa bình thường.'
                WHEN 2 THEN N'Nội khoa ổn định, theo dõi thể trạng.'
                WHEN 3 THEN N'Thừa cân, tăng huyết áp giới hạn, theo dõi rối loạn chuyển hóa.'
                ELSE        N'Tăng huyết áp, hội chứng chuyển hóa, đề nghị khám chuyên khoa Tim mạch - Nội tiết.'
            END,
            @HealthClass,
            1,
            DATEADD(HOUR, 9, CAST(@CheckupDate AS DATETIME2))
        );

        -- 4.4. Tab 3: 4 Chuyên khoa lẻ (EYE, ENT, DENTAL, và SURGERY cho Nam / OBSTETRICS cho Nữ)
        -- (a) Mắt (EYE)
        INSERT INTO dbo.vc_specialist_exams (
            record_id, specialty_type,
            vision_left_no_glass, vision_right_no_glass, vision_left_glass, vision_right_glass,
            conclusion, health_class, examining_doctor_id, created_at
        )
        VALUES (
            @RecordId, 'EYE',
            CASE WHEN @Severity = 1 AND @Seed % 2 = 0 THEN '10/10' ELSE '7/10' END,
            CASE WHEN @Severity = 1 AND @Seed % 2 = 0 THEN '10/10' ELSE '8/10' END,
            CASE WHEN @Severity = 1 AND @Seed % 2 = 0 THEN NULL ELSE '10/10' END,
            CASE WHEN @Severity = 1 AND @Seed % 2 = 0 THEN NULL ELSE '10/10' END,
            CASE WHEN @Severity = 1 AND @Seed % 2 = 0 THEN N'Thị lực hai mắt bình thường, không tật khúc xạ.' ELSE N'Tật khúc xạ cận thị nhẹ hai mắt, có kính đạt 10/10.' END,
            CASE WHEN @Severity = 1 AND @Seed % 2 = 0 THEN N'Loại I' ELSE N'Loại II' END,
            2,
            DATEADD(HOUR, 9, CAST(@CheckupDate AS DATETIME2))
        );

        -- (b) Tai Mũi Họng (ENT)
        INSERT INTO dbo.vc_specialist_exams (
            record_id, specialty_type,
            ear_left_desc, ear_right_desc, nose_desc, throat_desc,
            conclusion, health_class, examining_doctor_id, created_at
        )
        VALUES (
            @RecordId, 'ENT',
            N'Ống tai ngoài sạch, màng nhĩ sáng bóng, còn tam giác sáng.',
            N'Ống tai ngoài sạch, màng nhĩ nguyên vẹn, thính lực tốt.',
            CASE WHEN @Severity >= 3 THEN N'Niêm mạc mũi hơi phù nề nhẹ, vách ngăn thẳng.' ELSE N'Hốc mũi thông thoáng, vách ngăn thẳng, cuốn mũi không quá phát.' END,
            CASE WHEN @Severity >= 3 THEN N'Thành sau họng có ít tổ chức lympho quá phát, viêm họng mạn nhẹ.' ELSE N'Niêm mạc họng hồng, amidan không sưng, thanh quản bình thường.' END,
            CASE WHEN @Severity >= 3 THEN N'Viêm mũi họng mạn tính nhẹ, giữ ấm cổ họng.' ELSE N'Tai - Mũi - Họng bình thường.' END,
            CASE WHEN @Severity >= 3 THEN N'Loại II' ELSE N'Loại I' END,
            3,
            DATEADD(HOUR, 10, CAST(@CheckupDate AS DATETIME2))
        );

        -- (c) Răng Hàm Mặt (DENTAL)
        INSERT INTO dbo.vc_specialist_exams (
            record_id, specialty_type,
            upper_jaw, lower_jaw, teeth_formula,
            conclusion, health_class, examining_doctor_id, created_at
        )
        VALUES (
            @RecordId, 'DENTAL',
            CASE WHEN @Severity >= 2 THEN N'Cao răng độ I vùng răng hàm, không sâu răng mới.' ELSE N'Răng hàm trên đều, lợi hồng săn chắc.' END,
            CASE WHEN @Severity >= 3 THEN N'Răng hàm dưới có 1 lỗ sâu mặt nhai R36 đã hàn, cao răng nhẹ.' ELSE N'Răng hàm dưới ổn định, không viêm lợi.' END,
            CASE WHEN @Severity >= 3 THEN 'R36 (da han)' ELSE 'Binh thuong' END,
            CASE WHEN @Severity >= 2 THEN N'Cao răng độ I, khuyến nghị lấy cao răng định kỳ 6 tháng/lần.' ELSE N'Răng - Hàm - Mặt bình thường.' END,
            CASE WHEN @Severity >= 2 THEN N'Loại II' ELSE N'Loại I' END,
            4,
            DATEADD(HOUR, 10, CAST(@CheckupDate AS DATETIME2))
        );

        -- (d) Sản phụ khoa (OBSTETRICS cho Nữ) hoặc Ngoại khoa (SURGERY cho Nam)
        IF @Gender = 'NU'
        BEGIN
            INSERT INTO dbo.vc_specialist_exams (
                record_id, specialty_type, obstetric_desc,
                conclusion, health_class, examining_doctor_id, created_at
            )
            VALUES (
                @RecordId, 'OBSTETRICS',
                N'Tuyến vú hai bên cân đối, không sờ thấy khối u bất thường; phần phụ mềm, không đau.',
                N'Khám Sản phụ khoa hiện tại chưa phát hiện bất thường.',
                N'Loại I',
                5,
                DATEADD(HOUR, 11, CAST(@CheckupDate AS DATETIME2))
            );
        END
        ELSE
        BEGIN
            INSERT INTO dbo.vc_specialist_exams (
                record_id, specialty_type, surgical_desc,
                conclusion, health_class, examining_doctor_id, created_at
            )
            VALUES (
                @RecordId, 'SURGERY',
                N'Thành bụng mềm, không thấy thoát vị bẹn, hệ vận động tứ chi và cột sống cân đối.',
                N'Ngoại khoa bình thường.',
                N'Loại I',
                5,
                DATEADD(HOUR, 11, CAST(@CheckupDate AS DATETIME2))
            );
        END;

        -- 4.5. Tab 4: 2 Phiếu Chẩn đoán hình ảnh & Thăm dò chức năng (vc_diagnostic_reports)
        -- Phiếu 1: Siêu âm ổ bụng tổng quát (ULTRASOUND) với JSON chuẩn
        SET @UsConclusion = CASE @Severity
            WHEN 1 THEN N'Hình ảnh siêu âm ổ bụng tổng quát hiện tại bình thường.'
            WHEN 2 THEN N'Siêu âm ổ bụng hiện tại chưa ghi nhận tổn thương khu trú bất thường.'
            WHEN 3 THEN N'Gan nhiễm mỡ độ I; các cơ quan ổ bụng khác bình thường.'
            ELSE        N'Gan nhiễm mỡ độ II; theo dõi sỏi nhỏ thận phải kích thước 3mm không gây ứ nước.'
        END;

        SET @UsFindings = CONCAT(
            N'{"technique":"Siêu âm ổ bụng tổng quát bằng đầu dò Convex 3.5MHz qua thành bụng","findings":{',
            N'"liver":[',
                CASE @Severity
                    WHEN 1 THEN N'"Kích thước bình thường","Nhu mô đồng nhất, bờ nhẵn","Tĩnh mạch cửa không giãn","Không thấy khối khu trú"'
                    WHEN 2 THEN N'"Kích thước bình thường","Nhu mô đều, bờ nhẵn","Đường mật trong gan không giãn"'
                    WHEN 3 THEN N'"Kích thước hơi tăng nhẹ","Nhu mô tăng âm lan tỏa vùng sáng phía trước (gan nhiễm mỡ độ I)","Bờ đều, không thấy khối khu trú"'
                    ELSE        N'"Kích thước tăng nhẹ","Nhu mô tăng âm mạnh giảm âm vùng sâu (gan nhiễm mỡ độ II)","Tĩnh mạch cửa không giãn, không thấy u khu trú"'
                END,
            N'],',
            N'"gallbladder":["Kích thước bình thường","Thành không dày, dịch mật trong","Không thấy sỏi hay polyp"],',
            N'"pancreas":["Kích thước bình thường","Nhu mô đồng nhất","Ống tụy không giãn"],',
            N'"spleen":["Kích thước bình thường","Nhu mô đều, không thấy tổn thương khu trú"],',
            N'"right_kidney":[',
                CASE WHEN @Severity = 4 THEN N'"Kích thước bình thường","Đài bể thận không giãn","Nhóm đài dưới có nốt tăng âm 3mm (theo dõi sỏi nhỏ)"'
                     ELSE N'"Kích thước và nhu mô bình thường","Đài bể thận không giãn, không thấy sỏi"' END,
            N'],',
            N'"left_kidney":["Kích thước và nhu mô bình thường","Đài bể thận không giãn, không thấy sỏi"],',
            N'"urinary_bladder":["Thành đều, dịch nước tiểu trong","Không thấy sỏi hay khối bất thường"]',
            N'},"conclusion":"', @UsConclusion, N'"}'
        );

        INSERT INTO dbo.vc_diagnostic_reports (
            record_id, modality_type, exam_title, technique_description,
            findings_data, conclusion, image_urls,
            reading_doctor_id, approving_doctor_id, performed_at
        )
        VALUES (
            @RecordId, 'ULTRASOUND', N'Siêu âm ổ bụng tổng quát',
            N'Siêu âm ổ bụng tổng quát bằng đầu dò Convex 3.5MHz qua thành bụng',
            @UsFindings, @UsConclusion, NULL,
            6, 1, DATEADD(HOUR, 10, CAST(@CheckupDate AS DATETIME2))
        );

        -- Phiếu 2: Xen kẽ Điện tâm đồ 12 chuyển đạo (ECG) và Chụp X-quang tim phổi thẳng (XRAY)
        IF (@PlanId % 2 = 1)
        BEGIN
            SET @SecModality = 'ECG';
            SET @SecTitle = N'Điện tâm đồ 12 chuyển đạo (ECG)';
            SET @SecTech = N'Ghi điện tâm đồ vi tính 12 chuyển đạo (I-III, aVR, aVL, aVF, V1-V6), trạng thái nghỉ.';
            SET @SecConclusion = CASE WHEN @Severity = 4 THEN N'Nhịp xoang hơi nhanh, theo dõi tăng gánh thất trái nhẹ.' ELSE N'Nhịp xoang đều, điện tâm đồ trong giới hạn bình thường.' END;
            SET @SecFindings = CONCAT(
                N'{"technique":"', @SecTech, N'","findings":{',
                N'"rhythm_parameters":["Nhịp xoang đều","Tần số tim: ', CAST(@HeartRate AS NVARCHAR(10)), N' lần/phút","Trục điện tim: Trung gian"],',
                N'"waveforms":["Khoảng PR trong giới hạn bình thường (0.16s)","Phức bộ QRS hẹp, đoạn ST đẳng điện"],',
                N'"clinical_status":[',
                    CASE WHEN @Severity = 4 THEN N'"Theo dõi dày thất trái nhẹ theo chỉ số Sokolow-Lyon","Chưa ghi nhận rối loạn nhịp nguy hiểm"'
                         ELSE N'"Chưa ghi nhận thiếu máu cơ tim hay rối loạn dẫn truyền"' END,
                N']},"conclusion":"', @SecConclusion, N'"}'
            );
        END
        ELSE
        BEGIN
            SET @SecModality = 'XRAY';
            SET @SecTitle = N'Chụp X-quang tim phổi thẳng (KTS)';
            SET @SecTech = N'Chụp X-quang ngực thẳng tư thế đứng bằng máy chụp kỹ thuật số DR.';
            SET @SecConclusion = N'Hình ảnh tim phổi thẳng hiện tại trong giới hạn bình thường.';
            SET @SecFindings = CONCAT(
                N'{"technique":"', @SecTech, N'","findings":{',
                N'"lungs":["Hai trường phổi sáng đều","Không thấy đám mờ hay nốt tổn thương nhu mô"],',
                N'"pleura":["Góc sườn hoành hai bên nhọn, không tràn dịch hay tràn khí màng phổi"],',
                N'"heart_shadow":["Bóng tim không to, chỉ số tim/lồng ngực < 0.5"],',
                N'"ribs":["Khung xương lồng ngực và xương sườn cân đối, không tổn thương"]',
                N'},"conclusion":"', @SecConclusion, N'"}'
            );
        END;

        INSERT INTO dbo.vc_diagnostic_reports (
            record_id, modality_type, exam_title, technique_description,
            findings_data, conclusion, image_urls,
            reading_doctor_id, approving_doctor_id, performed_at
        )
        VALUES (
            @RecordId, @SecModality, @SecTitle, @SecTech,
            @SecFindings, @SecConclusion, NULL,
            6, 1, DATEADD(HOUR, 11, CAST(@CheckupDate AS DATETIME2))
        );

        -- 4.6. Tab 5: Xét nghiệm Cận lâm sàng (2 phiếu: MÁU + NƯỚC TIỂU, đủ toàn bộ 34 chỉ số)
        INSERT INTO dbo.vc_lab_test_orders (record_id, service_id, sample_barcode, sample_type, collected_at, received_at, status)
        VALUES (
            @RecordId, NULL, @SidCode, N'MÁU',
            DATEADD(MINUTE, 450, CAST(@CheckupDate AS DATETIME2)),
            DATEADD(MINUTE, 510, CAST(@CheckupDate AS DATETIME2)),
            'COMPLETED'
        );
        SET @BloodOrderId = SCOPE_IDENTITY();

        INSERT INTO dbo.vc_lab_test_orders (record_id, service_id, sample_barcode, sample_type, collected_at, received_at, status)
        VALUES (
            @RecordId, NULL, @SidCode, N'NƯỚC TIỂU',
            DATEADD(MINUTE, 455, CAST(@CheckupDate AS DATETIME2)),
            DATEADD(MINUTE, 515, CAST(@CheckupDate AS DATETIME2)),
            'COMPLETED'
        );
        SET @UrineOrderId = SCOPE_IDENTITY();

        -- Chèn đủ 26 chỉ số Huyết học (1..15) + Sinh hóa máu (16..26) có giá trị & cờ HIGH/LOW/NORMAL khớp xếp loại
        DECLARE @BloodVals TABLE (
            IndicatorId INT,
            NumVal      DECIMAL(10,4),
            TextVal     NVARCHAR(50)
        );
        DELETE FROM @BloodVals;

        INSERT INTO @BloodVals (IndicatorId, NumVal, TextVal)
        SELECT
            v.IndicatorId,
            v.NumVal,
            CAST(v.NumVal AS NVARCHAR(50))
        FROM (VALUES
            -- HEMATOLOGY (1..15)
            (1,  CAST(ROUND(4.55 + (@Seed * 0.08), 2) AS DECIMAL(10,4))),
            (2,  CAST(ROUND(CASE WHEN @Gender = 'NU' THEN 13.6 + (@Seed * 0.15) ELSE 14.8 + (@Seed * 0.18) END, 1) AS DECIMAL(10,4))),
            (3,  CAST(ROUND(42.5 + (@Seed * 0.35), 1) AS DECIMAL(10,4))),
            (4,  CAST(ROUND(87.0 + (@Seed * 0.6), 1) AS DECIMAL(10,4))),
            (5,  CAST(ROUND(29.0 + (@Seed * 0.2), 1) AS DECIMAL(10,4))),
            (6,  CAST(ROUND(33.2 + (@Seed * 0.2), 1) AS DECIMAL(10,4))),
            (7,  CAST(ROUND(12.4 + (@Seed * 0.2), 1) AS DECIMAL(10,4))),
            (8,  CAST(ROUND(220.0 + (@Seed * 12.0), 0) AS DECIMAL(10,4))),
            (9,  CAST(ROUND(7.8 + (@Seed * 0.15), 1) AS DECIMAL(10,4))),
            (10, CAST(ROUND(0.220 + (@Seed * 0.012), 3) AS DECIMAL(10,4))),
            (11, CAST(ROUND(13.0 + (@Seed * 0.3), 1) AS DECIMAL(10,4))),
            (12, CAST(ROUND(6.1 + (@Seed * 0.25), 2) AS DECIMAL(10,4))),
            (13, CAST(ROUND(56.0 + (@Seed * 1.1), 1) AS DECIMAL(10,4))),
            (14, CAST(ROUND(32.0 + (@Seed * 0.8), 1) AS DECIMAL(10,4))),
            (15, CAST(ROUND(5.5 + (@Seed * 0.25), 1) AS DECIMAL(10,4))),

            -- BIOCHEMISTRY (16..26) - phản ánh rõ ràng bất thường ở Loại III và Loại IV
            (16, CAST(ROUND(CASE @Severity WHEN 4 THEN 44.0 + @Seed * 1.5 WHEN 3 THEN 29.0 + @Seed * 0.6 ELSE 20.0 + @Seed * 0.8 END, 1) AS DECIMAL(10,4))), -- AST (< 34)
            (17, CAST(ROUND(CASE @Severity WHEN 4 THEN 64.0 + @Seed * 2.0 WHEN 3 THEN 46.0 + @Seed * 1.2 ELSE 24.0 + @Seed * 1.1 END, 1) AS DECIMAL(10,4))), -- ALT (< 55)
            (18, CAST(ROUND(CASE @Severity WHEN 4 THEN 78.0 + @Seed * 2.5 WHEN 3 THEN 52.0 + @Seed * 1.5 ELSE 26.0 + @Seed * 1.4 END, 1) AS DECIMAL(10,4))), -- GGT (0 - 64)
            (19, CAST(ROUND(CASE @Severity WHEN 4 THEN 6.50 + @Seed * 0.08 WHEN 3 THEN 5.85 + @Seed * 0.05 WHEN 2 THEN 5.10 + @Seed * 0.04 ELSE 4.60 + @Seed * 0.05 END, 2) AS DECIMAL(10,4))), -- GLU (3.9 - 5.6)
            (20, CAST(ROUND(4.40 + (@Seed * 0.18), 2) AS DECIMAL(10,4))), -- UREA (3.2 - 7.4)
            (21, CAST(ROUND(CASE WHEN @Gender = 'NU' THEN 62.0 + @Seed * 1.5 ELSE 76.0 + @Seed * 1.8 END, 1) AS DECIMAL(10,4))), -- CREAT (53 - 106.1)
            (22, CAST(ROUND(CASE @Severity WHEN 4 THEN 475.0 + @Seed * 6.0 WHEN 3 THEN 425.0 + @Seed * 4.0 ELSE 310.0 + @Seed * 8.0 END, 1) AS DECIMAL(10,4))), -- URIC (220 - 450)
            (23, CAST(ROUND(CASE @Severity WHEN 4 THEN 2.65 + @Seed * 0.09 WHEN 3 THEN 2.05 + @Seed * 0.06 WHEN 2 THEN 1.35 + @Seed * 0.03 ELSE 0.95 + @Seed * 0.04 END, 2) AS DECIMAL(10,4))), -- TRIGLY (0 - 1.7)
            (24, CAST(ROUND(CASE @Severity WHEN 4 THEN 6.20 + @Seed * 0.08 WHEN 3 THEN 5.60 + @Seed * 0.06 WHEN 2 THEN 4.75 + @Seed * 0.04 ELSE 4.20 + @Seed * 0.05 END, 2) AS DECIMAL(10,4))), -- CHOL (2.6 - 5.2)
            (25, CAST(ROUND(CASE WHEN @Severity >= 3 THEN 0.96 + (@Seed % 3) * 0.02 ELSE 1.32 + (@Seed * 0.03) END, 2) AS DECIMAL(10,4))), -- HDL_C (> 1.03)
            (26, CAST(ROUND(CASE @Severity WHEN 4 THEN 4.10 + @Seed * 0.07 WHEN 3 THEN 3.65 + @Seed * 0.05 ELSE 2.45 + @Seed * 0.06 END, 2) AS DECIMAL(10,4)))  -- LDL_C (< 3.4)
        ) AS v(IndicatorId, NumVal);

        INSERT INTO dbo.vc_lab_test_results (order_id, indicator_id, result_value, numeric_value, flag, note, created_at)
        SELECT
            @BloodOrderId,
            bv.IndicatorId,
            -- Format gọn bỏ số 0 thừa ở cuối phần thập phân
            CASE
                WHEN bv.IndicatorId IN (8) THEN CAST(CAST(bv.NumVal AS INT) AS NVARCHAR(20))
                ELSE FORMAT(bv.NumVal, '0.##')
            END,
            bv.NumVal,
            CASE
                WHEN cat.ref_min IS NOT NULL AND bv.NumVal < cat.ref_min THEN 'LOW'
                WHEN cat.ref_max IS NOT NULL AND bv.NumVal > cat.ref_max THEN 'HIGH'
                ELSE 'NORMAL'
            END,
            CASE
                WHEN cat.ref_min IS NOT NULL AND bv.NumVal < cat.ref_min THEN N'Giảm'
                WHEN cat.ref_max IS NOT NULL AND bv.NumVal > cat.ref_max THEN N'Tăng'
                ELSE NULL
            END,
            DATEADD(HOUR, 13, CAST(@CheckupDate AS DATETIME2))
        FROM @BloodVals bv
        INNER JOIN dbo.vc_lab_indicator_catalog cat ON cat.indicator_id = bv.IndicatorId;

        -- Chèn đủ 8 chỉ số Nước tiểu (27..34)
        INSERT INTO dbo.vc_lab_test_results (order_id, indicator_id, result_value, numeric_value, flag, note, created_at)
        VALUES
            (@UrineOrderId, 27, FORMAT(CAST(1.015 + ((@Seed % 5) * 0.002) AS DECIMAL(6,3)), '0.000'), CAST(1.015 + ((@Seed % 5) * 0.002) AS DECIMAL(10,4)), 'NORMAL', NULL, DATEADD(HOUR, 13, CAST(@CheckupDate AS DATETIME2))),
            (@UrineOrderId, 28, FORMAT(CAST(6.0 + ((@Seed % 3) * 0.5) AS DECIMAL(4,1)), '0.0'),       CAST(6.0 + ((@Seed % 3) * 0.5) AS DECIMAL(10,4)),       'NORMAL', NULL, DATEADD(HOUR, 13, CAST(@CheckupDate AS DATETIME2))),
            (@UrineOrderId, 29, N'Âm tính', NULL, 'NORMAL', NULL, DATEADD(HOUR, 13, CAST(@CheckupDate AS DATETIME2))),
            (@UrineOrderId, 30, N'Âm tính', NULL, 'NORMAL', NULL, DATEADD(HOUR, 13, CAST(@CheckupDate AS DATETIME2))),
            (@UrineOrderId, 31, N'Âm tính', NULL, 'NORMAL', NULL, DATEADD(HOUR, 13, CAST(@CheckupDate AS DATETIME2))),
            (@UrineOrderId, 32, CASE WHEN @Severity = 4 AND @Seed % 3 = 0 THEN N'Vết (+)' ELSE N'Âm tính' END, NULL, CASE WHEN @Severity = 4 AND @Seed % 3 = 0 THEN 'HIGH' ELSE 'NORMAL' END, CASE WHEN @Severity = 4 AND @Seed % 3 = 0 THEN N'Theo dõi đường niệu' ELSE NULL END, DATEADD(HOUR, 13, CAST(@CheckupDate AS DATETIME2))),
            (@UrineOrderId, 33, N'Âm tính', NULL, 'NORMAL', NULL, DATEADD(HOUR, 13, CAST(@CheckupDate AS DATETIME2))),
            (@UrineOrderId, 34, N'Âm tính', NULL, 'NORMAL', NULL, DATEADD(HOUR, 13, CAST(@CheckupDate AS DATETIME2)));

        FETCH NEXT FROM curPlan INTO @PlanId, @Username, @StaffId, @Gender, @CampaignId, @CampYear, @CheckupDate, @HealthClass, @RecStatus, @DoctorId;
    END;

    CLOSE curPlan;
    DEALLOCATE curPlan;

    COMMIT TRANSACTION;
    PRINT N'Seed dữ liệu hoàn tất thành công!';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
    RAISERROR(@ErrMsg, 16, 1);
END CATCH;
GO
