-- ============================================================================
-- SEED DU LIEU DEMO HO SO KHAM SUC KHOE QUA CAC NAM (2023 - 2024 - 2025 - 2026)
-- Gom 14 can bo VNUA (staff_id 1..14) chia thanh 3 nhom xu huong:
--   - 6 can bo suc khoe SUY GIAM (phuc vu test bieu do & canh bao Email)
--   - 4 can bo suc khoe TANG / CAI THIEN
--   - 4 can bo suc khoe ON DINH / PHUC HOI
-- Kem theo chi so sinh ton (vc_vital_signs) tuong ung tung nam.
-- ============================================================================

SET NOCOUNT ON;

-- 1. Bo sung 2 dot kham nam 2024 va 2025 (neu chua ton tai)
IF NOT EXISTS (SELECT 1 FROM vc_checkup_campaigns WHERE campaign_code = 'KSK-VNUA-2024')
BEGIN
    INSERT INTO vc_checkup_campaigns (campaign_code, campaign_name, year, start_date, end_date, hospital_partner, status)
    VALUES ('KSK-VNUA-2024', N'Khám sức khỏe định kỳ Cán bộ, Viên chức VNUA năm 2024', 2024, '2024-11-10', '2024-11-28', N'Bệnh viện Đa khoa MEDLATEC', 'COMPLETED');
END

IF NOT EXISTS (SELECT 1 FROM vc_checkup_campaigns WHERE campaign_code = 'KSK-VNUA-2025')
BEGIN
    INSERT INTO vc_checkup_campaigns (campaign_code, campaign_name, year, start_date, end_date, hospital_partner, status)
    VALUES ('KSK-VNUA-2025', N'Khám sức khỏe định kỳ Cán bộ, Viên chức VNUA năm 2025', 2025, '2025-11-05', '2025-11-25', N'Bệnh viện Đa khoa MEDLATEC', 'COMPLETED');
END

DECLARE @Camp2023 INT = (SELECT TOP 1 campaign_id FROM vc_checkup_campaigns WHERE year = 2023);
DECLARE @Camp2024 INT = (SELECT TOP 1 campaign_id FROM vc_checkup_campaigns WHERE year = 2024);
DECLARE @Camp2025 INT = (SELECT TOP 1 campaign_id FROM vc_checkup_campaigns WHERE year = 2025);
DECLARE @Camp2026 INT = (SELECT TOP 1 campaign_id FROM vc_checkup_campaigns WHERE year = 2026);

-- 2. Bang tam chua kich ban 14 can bo x 4 nam (2023, 2024, 2025, 2026)
DECLARE @SeedData TABLE (
    staff_id INT,
    camp_year INT,
    campaign_id INT,
    sid_code VARCHAR(50),
    exam_date DATETIME2,
    health_class NVARCHAR(20),
    conclusion NVARCHAR(MAX),
    recommendation NVARCHAR(MAX),
    doctor_id INT,
    height_cm NUMERIC(5,2),
    weight_kg NUMERIC(5,2),
    systolic_bp INT,
    diastolic_bp INT,
    heart_rate INT,
    spo2 NUMERIC(4,1)
);

-- ==================== NHOM 1: SUC KHOE SUY GIAM (6 CAN BO) ====================
-- Staff 1: Tran Vu Ha (2023 da co record_id=1 Loai II -> 2024 Loai II -> 2025 Loai II -> 2026 Loai III)
INSERT INTO @SeedData VALUES
(1, 2024, @Camp2024, 'SID-2024-CB001', '2024-11-12', N'Loại II',  N'Gan nhiễm mỡ độ 1, thị lực giảm nhẹ.', N'Hạn chế chất béo, tăng cường vận động 30 phút/ngày.', 1, 170.0, 70.5, 125, 80, 76, 98.5),
(1, 2025, @Camp2025, 'SID-2025-CB001', '2025-11-08', N'Loại II',  N'Gan nhiễm mỡ độ 1, huyết áp giới hạn trên.', N'Giảm muối trong khẩu phần ăn, theo dõi huyết áp tại nhà.', 1, 170.0, 73.0, 132, 85, 78, 98.0),
(1, 2026, @Camp2026, 'SID-2026-CB001', '2026-10-18', N'Loại III', N'Tăng huyết áp độ 1, gan nhiễm mỡ độ 2, men gan tăng nhẹ.', N'Khám chuyên khoa Tim mạch và Tiêu hóa, kiểm soát cân nặng và hạn chế rượu bia.', 1, 170.0, 76.5, 145, 92, 84, 97.5);

-- Staff 2: Pham Quang Dung (2023 Loai I -> 2024 Loai II -> 2025 Loai II -> 2026 Loai III)
INSERT INTO @SeedData VALUES
(2, 2023, @Camp2023, 'SID-2023-CB002', '2023-11-21', N'Loại I',   N'Sức khỏe tốt, các chỉ số lâm sàng bình thường.', N'Duy trì chế độ sinh hoạt và tập luyện điều độ.', 2, 172.0, 66.0, 118, 75, 72, 99.0),
(2, 2024, @Camp2024, 'SID-2024-CB002', '2024-11-12', N'Loại II',  N'Thừa cân nhẹ, cholesterol toàn phần hơi cao.', N'Điều chỉnh chế độ ăn giảm tinh bột và dầu mỡ.', 2, 172.0, 71.5, 126, 82, 75, 98.5),
(2, 2025, @Camp2025, 'SID-2025-CB002', '2025-11-09', N'Loại II',  N'Rối loạn lipid máu nhẹ, viêm mũi dị ứng.', N'Tập thể dục thường xuyên, tái kiểm tra mỡ máu sau 6 tháng.', 2, 172.0, 74.0, 130, 84, 78, 98.0),
(2, 2026, @Camp2026, 'SID-2026-CB002', '2026-10-18', N'Loại III', N'Rối loạn lipid máu rõ, gan nhiễm mỡ độ 2, thừa cân BMI 26.4.', N'Cần tư vấn bác sĩ Nội tiết, áp dụng thực đơn giảm cân và xét nghiệm lại sau 3 tháng.', 2, 172.0, 78.0, 138, 88, 82, 97.8);

-- Staff 4: Nguyen Trong Kuong (2023 Loai I -> 2024 Loai I -> 2025 Loai II -> 2026 Loai III)
INSERT INTO @SeedData VALUES
(4, 2023, @Camp2023, 'SID-2023-CB004', '2023-11-22', N'Loại I',   N'Sức khỏe bình thường, chưa phát hiện bệnh lý.', N'Duy trì lối sống lành mạnh, khám định kỳ hàng năm.', 3, 168.0, 63.0, 116, 74, 70, 99.0),
(4, 2024, @Camp2024, 'SID-2024-CB004', '2024-11-14', N'Loại I',   N'Thể trạng tốt, các cơ quan hoạt động bình thường.', N'Tiếp tục duy trì vận động thể chất.', 3, 168.0, 64.5, 120, 76, 72, 99.0),
(4, 2025, @Camp2025, 'SID-2025-CB004', '2025-11-10', N'Loại II',  N'Axit uric máu tăng nhẹ, đau mỏi vai gáy.', N'Giảm thực phẩm giàu purin (hải sản, nội tạng), uống đủ 2 lít nước/ngày.', 3, 168.0, 68.0, 128, 82, 76, 98.2),
(4, 2026, @Camp2026, 'SID-2026-CB004', '2026-10-19', N'Loại III', N'Tăng axit uric máu nguy cơ Gout, men gan ALT tăng gấp 2 lần.', N'Kiêng tuyệt đối rượu bia, tái khám chuyên khoa Cơ xương khớp và Gan mật.', 3, 168.0, 71.5, 136, 86, 80, 97.6);

-- Staff 6: Tran Trung Hieu (2023 Loai II -> 2024 Loai III -> 2025 Loai III -> 2026 Loai IV)
INSERT INTO @SeedData VALUES
(6, 2023, @Camp2023, 'SID-2023-CB006', '2023-11-22', N'Loại II',  N'Thừa cân nhẹ, huyết áp ranh giới 130/85.', N'Ăn nhạt, tập đi bộ nhanh 30 phút mỗi ngày.', 1, 174.0, 75.0, 130, 85, 78, 98.0),
(6, 2024, @Camp2024, 'SID-2024-CB006', '2024-11-15', N'Loại III', N'Tăng huyết áp độ 1, tiền đái tháo đường.', N'Theo dõi đường huyết định kỳ, hạn chế đồ ngọt và tinh bột nhanh.', 1, 174.0, 78.5, 142, 90, 82, 97.5),
(6, 2025, @Camp2025, 'SID-2025-CB006', '2025-11-11', N'Loại III', N'Tăng huyết áp độ 1 đang điều trị, rối loạn chuyển hóa mỡ.', N'Tuân thủ thuốc huyết áp đều đặn, tái khám hàng tháng.', 1, 174.0, 80.0, 146, 92, 84, 97.4),
(6, 2026, @Camp2026, 'SID-2026-CB006', '2026-10-20', N'Loại IV',  N'Tăng huyết áp độ 2 chưa kiểm soát tốt (160/100), đường huyết lúc đói cao.', N'Cần khám chuyên khoa Tim mạch - Nội tiết ngay để điều chỉnh phác đồ điều trị.', 1, 174.0, 83.5, 160, 100, 90, 96.8);

-- Staff 8: Pham Van Cuong (2023 Loai I -> 2024 Loai I -> 2025 Loai I -> 2026 Loai II)
INSERT INTO @SeedData VALUES
(8, 2023, @Camp2023, 'SID-2023-CB008', '2023-11-23', N'Loại I',   N'Sức khỏe rất tốt, không phát hiện bất thường.', N'Duy trì chế độ sinh hoạt hiện tại.', 4, 171.0, 65.0, 115, 72, 68, 99.0),
(8, 2024, @Camp2024, 'SID-2024-CB008', '2024-11-16', N'Loại I',   N'Các chỉ số lâm sàng và cận lâm sàng trong giới hạn bình thường.', N'Khám sức khỏe định kỳ hàng năm.', 4, 171.0, 66.0, 118, 75, 70, 99.0),
(8, 2025, @Camp2025, 'SID-2025-CB008', '2025-11-12', N'Loại I',   N'Sức khỏe tốt, thể lực ổn định.', N'Tiếp tục rèn luyện thể thao.', 4, 171.0, 66.5, 120, 76, 71, 98.8),
(8, 2026, @Camp2026, 'SID-2026-CB008', '2026-10-20', N'Loại II',  N'Giảm thị lực hai mắt (cận nhẹ), thoái hóa nhẹ đốt sống cổ C5-C6.', N'Kiểm tra cắt kính phù hợp, điều chỉnh tư thế làm việc máy tính và tập vật lý trị liệu cổ.', 4, 171.0, 68.5, 124, 80, 74, 98.5);

-- Staff 11: Tran Van Quang (2023 Loai II -> 2024 Loai II -> 2025 Loai II -> 2026 Loai III)
INSERT INTO @SeedData VALUES
(11, 2023, @Camp2023, 'SID-2023-CB011', '2023-11-24', N'Loại II',  N'Viêm họng mạn tính, sâu răng hàm dưới.', N'Điều trị nha khoa và giữ ấm cổ họng khi chuyển mùa.', 5, 169.0, 64.0, 120, 78, 74, 98.5),
(11, 2024, @Camp2024, 'SID-2024-CB011', '2024-11-17', N'Loại II',  N'Trào ngược dạ dày thực quản nhẹ.', N'Ăn đúng giờ, tránh ăn khuya và đồ cay nóng.', 5, 169.0, 65.0, 122, 80, 75, 98.5),
(11, 2025, @Camp2025, 'SID-2025-CB011', '2025-11-13', N'Loại II',  N'Viêm dạ dày nhẹ, sỏi nhỏ thận phải 3mm.', N'Uống đủ nước 2.5 lít/ngày, tái kiểm tra siêu âm bụng sau 6 tháng.', 5, 169.0, 66.0, 124, 80, 76, 98.2),
(11, 2026, @Camp2026, 'SID-2026-CB011', '2026-10-21', N'Loại III', N'Viêm loét hang vị dạ dày HP dương tính, sỏi thận phải tăng kích thước 6mm.', N'Khám chuyên khoa Tiêu hóa để điều trị tiệt trừ HP và theo dõi sỏi tiết niệu.', 5, 169.0, 63.0, 128, 82, 80, 98.0);

-- ==================== NHOM 2: SUC KHOE TANG / CAI THIEN (4 CAN BO) ====================
-- Staff 5: Hoang Thi Ha (2023 Loai III -> 2024 Loai III -> 2025 Loai II -> 2026 Loai I)
INSERT INTO @SeedData VALUES
(5, 2023, @Camp2023, 'SID-2023-CB005', '2023-11-22', N'Loại III', N'Thiếu máu thiếu sắt nhẹ, thể trạng gầy (BMI 17.6).', N'Bổ sung sắt, axit folic và tăng cường dinh dưỡng giàu đạm.', 2, 158.0, 44.0, 98, 62, 82, 97.5),
(5, 2024, @Camp2024, 'SID-2024-CB005', '2024-11-14', N'Loại III', N'Thiếu máu cải thiện một phần, huyết áp thấp nhẹ.', N'Tiếp tục bổ sung dinh dưỡng và ngủ đủ 7-8 giờ/ngày.', 2, 158.0, 46.5, 102, 65, 78, 98.0),
(5, 2025, @Camp2025, 'SID-2025-CB005', '2025-11-10', N'Loại II',  N'Huyết sắc tố gần về mức bình thường, cân nặng cải thiện tốt.', N'Duy trì ăn uống cân bằng và tập yoga nhẹ nhàng.', 2, 158.0, 49.5, 110, 70, 74, 98.6),
(5, 2026, @Camp2026, 'SID-2026-CB005', '2026-10-19', N'Loại I',   N'Sức khỏe phục hồi hoàn toàn, hết thiếu máu, BMI lý tưởng 20.4.', N'Tiếp tục duy trì lối sống và chế độ dinh dưỡng hiện tại.', 2, 158.0, 51.0, 115, 74, 72, 99.0);

-- Staff 7: Do Thi Nham (2023 Loai IV -> 2024 Loai III -> 2025 Loai II -> 2026 Loai II)
INSERT INTO @SeedData VALUES
(7, 2023, @Camp2023, 'SID-2023-CB007', '2023-11-23', N'Loại IV',  N'Tăng huyết áp độ 2, rối loạn đường huyết, béo phì độ 1.', N'Điều trị tích cực theo đơn bác sĩ Tim mạch, giảm cân nghiêm túc.', 1, 156.0, 68.0, 156, 96, 88, 97.0),
(7, 2024, @Camp2024, 'SID-2024-CB007', '2024-11-15', N'Loại III', N'Huyết áp giảm về độ 1 nhờ tuân thủ thuốc, giảm được 5kg.', N'Tiếp tục duy trì chế độ ăn giảm đường, giảm muối.', 1, 156.0, 63.0, 140, 88, 82, 97.8),
(7, 2025, @Camp2025, 'SID-2025-CB007', '2025-11-11', N'Loại II',  N'Huyết áp kiểm soát ổn định (126/80), đường huyết về giới hạn bình thường.', N'Duy trì vận động đều đặn và khám định kỳ 6 tháng/lần.', 1, 156.0, 58.0, 126, 80, 76, 98.5),
(7, 2026, @Camp2026, 'SID-2026-CB007', '2026-10-20', N'Loại II',  N'Sức khỏe duy trì ổn định tốt sau quá trình cải thiện, BMI 22.6.', N'Tiếp tục chế độ sinh hoạt lành mạnh.', 1, 156.0, 55.0, 122, 78, 74, 98.8);

-- Staff 10: Bui Tran Anh Dao (2023 Loai III -> 2024 Loai II -> 2025 Loai II -> 2026 Loai I)
INSERT INTO @SeedData VALUES
(10, 2023, @Camp2023, 'SID-2023-CB010', '2023-11-24', N'Loại III', N'Gan nhiễm mỡ độ 2, rối loạn mỡ máu, men gan tăng nhẹ.', N'Hạn chế bia rượu, tăng cường thể dục thể thao.', 3, 173.0, 80.0, 134, 86, 80, 97.8),
(10, 2024, @Camp2024, 'SID-2024-CB010', '2024-11-16', N'Loại II',  N'Gan nhiễm mỡ giảm xuống độ 1, men gan trở về bình thường.', N'Tiếp tục duy trì chạy bộ và ăn nhiều rau xanh.', 3, 173.0, 75.0, 126, 82, 76, 98.4),
(10, 2025, @Camp2025, 'SID-2025-CB010', '2025-11-12', N'Loại II',  N'Mỡ máu ổn định, cân nặng đạt chuẩn.', N'Duy trì thói quen sinh hoạt tích cực.', 3, 173.0, 71.0, 120, 78, 72, 98.8),
(10, 2026, @Camp2026, 'SID-2026-CB010', '2026-10-21', N'Loại I',   N'Siêu âm gan bình thường, hết gan nhiễm mỡ, thể lực rất tốt.', N'Phát huy thói quen rèn luyện sức khỏe hiện tại.', 3, 173.0, 68.5, 118, 75, 68, 99.2);

-- Staff 13: Nguyen Hai Thanh (2023 Loai III -> 2024 Loai III -> 2025 Loai II -> 2026 Loai I)
INSERT INTO @SeedData VALUES
(13, 2023, @Camp2023, 'SID-2023-CB013', '2023-11-25', N'Loại III', N'Thừa cân béo phì độ 1 (BMI 27.1), tăng huyết áp độ 1.', N'Cần giảm 8-10kg cân nặng, ăn nhạt và tập cardio hàng ngày.', 2, 170.0, 78.5, 142, 90, 82, 97.5),
(13, 2024, @Camp2024, 'SID-2024-CB013', '2024-11-18', N'Loại III', N'Cân nặng bắt đầu giảm, huyết áp cải thiện nhẹ.', N'Kiên trì chế độ tập luyện và kiểm soát calo.', 2, 170.0, 74.0, 134, 85, 78, 98.0),
(13, 2025, @Camp2025, 'SID-2025-CB013', '2025-11-14', N'Loại II',  N'Giảm thành công 10kg, huyết áp ổn định 122/78.', N'Duy trì mức cân nặng lý tưởng.', 2, 170.0, 68.5, 122, 78, 72, 98.8),
(13, 2026, @Camp2026, 'SID-2026-CB013', '2026-10-22', N'Loại I',   N'Sức khỏe rất tốt, huyết áp 116/74, các chỉ số đều đạt chuẩn.', N'Duy trì lối sống năng động hiện tại.', 2, 170.0, 66.0, 116, 74, 68, 99.0);

-- ==================== NHOM 3: SUC KHOE ON DINH / PHUC HOI (4 CAN BO) ====================
-- Staff 3: Pham Quang Dung (004.006.00205) — On dinh Loai I ca 4 nam
INSERT INTO @SeedData VALUES
(3, 2023, @Camp2023, 'SID-2023-CB003', '2023-11-21', N'Loại I', N'Sức khỏe tốt, không có bệnh lý.', N'Duy trì chế độ tập luyện đều đặn.', 4, 175.0, 68.0, 118, 75, 68, 99.0),
(3, 2024, @Camp2024, 'SID-2024-CB003', '2024-11-13', N'Loại I', N'Thể trạng tốt, các chỉ số hoàn toàn bình thường.', N'Tiếp tục giữ gìn sức khỏe.', 4, 175.0, 68.5, 118, 74, 69, 99.0),
(3, 2025, @Camp2025, 'SID-2025-CB003', '2025-11-09', N'Loại I', N'Sức khỏe rất tốt, ổn định qua nhiều năm.', N'Khám định kỳ hàng năm.', 4, 175.0, 69.0, 120, 76, 70, 99.0),
(3, 2026, @Camp2026, 'SID-2026-CB003', '2026-10-18', N'Loại I', N'Sức khỏe xuất sắc, không phát sinh bệnh lý mới.', N'Duy trì phong độ sức khỏe hiện tại.', 4, 175.0, 68.5, 116, 74, 68, 99.2);

-- Staff 9: Nguyen Duc Bach — On dinh Loai II ca 4 nam
INSERT INTO @SeedData VALUES
(9, 2023, @Camp2023, 'SID-2023-CB009', '2023-11-23', N'Loại II', N'Cận thị nhẹ 1.5 diop, nội khoa bình thường.', N'Đeo kính đúng độ, nghỉ mắt sau mỗi 45 phút làm việc.', 5, 167.0, 62.0, 120, 78, 74, 98.6),
(9, 2024, @Camp2024, 'SID-2024-CB009', '2024-11-16', N'Loại II', N'Cận thị ổn định, sức khỏe tổng quát tốt.', N'Tiếp tục bảo vệ thị lực và khám định kỳ.', 5, 167.0, 62.5, 120, 78, 73, 98.6),
(9, 2025, @Camp2025, 'SID-2025-CB009', '2025-11-12', N'Loại II', N'Cận thị nhẹ ổn định, không có bất thường nội khoa.', N'Duy trì sinh hoạt điều độ.', 5, 167.0, 63.0, 122, 78, 74, 98.5),
(9, 2026, @Camp2026, 'SID-2026-CB009', '2026-10-21', N'Loại II', N'Sức khỏe ổn định ở mức Khỏe (Loại II), cận thị không tăng độ.', N'Duy trì thói quen chăm sóc mắt và vận động.', 5, 167.0, 63.0, 120, 76, 72, 98.8);

-- Staff 12: Bui Thi Thu Huong — 2023 Loai I -> 2024 Loai II (giam nhe) -> 2025 Loai I -> 2026 Loai I (phuc hoi)
INSERT INTO @SeedData VALUES
(12, 2023, @Camp2023, 'SID-2023-CB012', '2023-11-25', N'Loại I',  N'Sức khỏe tốt, các chỉ số bình thường.', N'Duy trì chế độ sinh hoạt điều độ.', 6, 160.0, 52.0, 114, 72, 72, 99.0),
(12, 2024, @Camp2024, 'SID-2024-CB012', '2024-11-17', N'Loại II', N'Viêm xoang nhẹ, mệt mỏi do thiếu ngủ.', N'Nghỉ ngơi hợp lý và vệ sinh mũi họng bằng nước muối sinh lý.', 6, 160.0, 51.0, 112, 70, 76, 98.5),
(12, 2025, @Camp2025, 'SID-2025-CB012', '2025-11-13', N'Loại I',  N'Sức khỏe phục hồi hoàn toàn về Loại I.', N'Tiếp tục giữ lối sống lành mạnh.', 6, 160.0, 52.5, 116, 74, 72, 99.0),
(12, 2026, @Camp2026, 'SID-2026-CB012', '2026-10-22', N'Loại I',  N'Sức khỏe rất tốt, ổn định.', N'Duy trì chế độ dinh dưỡng và vận động hiện tại.', 6, 160.0, 52.5, 115, 74, 70, 99.0);

-- Staff 14: Nguyen Huu Thanh — On dinh Loai II ca 4 nam
INSERT INTO @SeedData VALUES
(14, 2023, @Camp2023, 'SID-2023-CB014', '2023-11-26', N'Loại II', N'Viêm mũi dị ứng thời tiết, sức khỏe tổng thể ổn định.', N'Tránh bụi phấn và giữ ấm cơ thể khi trời lạnh.', 6, 168.0, 64.0, 122, 78, 74, 98.5),
(14, 2024, @Camp2024, 'SID-2024-CB014', '2024-11-18', N'Loại II', N'Tình trạng sức khỏe ổn định, không có bệnh mới.', N'Duy trì tập luyện nhẹ nhàng.', 6, 168.0, 64.5, 122, 78, 74, 98.5),
(14, 2025, @Camp2025, 'SID-2025-CB014', '2025-11-14', N'Loại II', N'Các chỉ số nội khoa bình thường, viêm mũi dị ứng nhẹ.', N'Khám sức khỏe định kỳ hàng năm.', 6, 168.0, 65.0, 124, 80, 75, 98.5),
(14, 2026, @Camp2026, 'SID-2026-CB014', '2026-10-22', N'Loại II', N'Sức khỏe duy trì ổn định ở mức Loại II.', N'Tiếp tục giữ thói quen sinh hoạt khoa học.', 6, 168.0, 64.5, 122, 78, 73, 98.6);

-- 3. Chen vao vc_health_checkup_records (bo qua neu da co cap campaign_id + staff_id)
INSERT INTO vc_health_checkup_records (
    campaign_id, staff_id, sid_code, examination_date, actual_checkup_date,
    medical_history_personal, medical_history_family,
    health_classification, general_conclusion, recommendations,
    concluded_by_doctor_id, concluded_at, status, report_pdf_url
)
SELECT
    s.campaign_id, s.staff_id, s.sid_code, s.exam_date, s.exam_date,
    N'Không có tiền sử dị ứng thuốc', N'Gia đình không có bệnh lý di truyền đặc biệt',
    s.health_class, s.conclusion, s.recommendation,
    s.doctor_id, DATEADD(HOUR, 4, s.exam_date), 'COMPLETED', NULL
FROM @SeedData s
WHERE NOT EXISTS (
    SELECT 1 FROM vc_health_checkup_records r
    WHERE r.campaign_id = s.campaign_id AND r.staff_id = s.staff_id
);

-- 4. Chen chi so sinh ton (vc_vital_signs) cho toan bo ho so vua tao (chua co vital signs)
INSERT INTO vc_vital_signs (
    record_id, height_cm, weight_kg, bmi, waist_cm,
    systolic_bp, diastolic_bp, heart_rate_bpm, respiratory_rate, spo2_percent,
    measured_by, created_at
)
SELECT
    r.record_id,
    s.height_cm,
    s.weight_kg,
    CAST(ROUND(s.weight_kg / ((s.height_cm / 100.0) * (s.height_cm / 100.0)), 2) AS NUMERIC(4,2)),
    CAST(ROUND(s.weight_kg * 1.15, 1) AS NUMERIC(5,2)),
    s.systolic_bp,
    s.diastolic_bp,
    s.heart_rate,
    18,
    s.spo2,
    s.doctor_id,
    r.actual_checkup_date
FROM @SeedData s
INNER JOIN vc_health_checkup_records r
    ON r.campaign_id = s.campaign_id AND r.staff_id = s.staff_id
WHERE NOT EXISTS (
    SELECT 1 FROM vc_vital_signs v WHERE v.record_id = r.record_id
);

PRINT 'Seed multi-year health records completed successfully!';
