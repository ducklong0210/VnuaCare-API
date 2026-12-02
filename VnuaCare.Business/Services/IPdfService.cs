/**
 * Giao diện dịch vụ xuất tệp PDF y khoa (IPdfService) và bộ DTO tổng hợp toàn bộ 5 chuyên khoa của 1 hồ sơ khám
 * Đặt tại tầng Business theo nguyên tắc Clean Architecture để tầng nghiệp vụ không phụ thuộc trực tiếp vào thư viện QuestPDF.
 */

namespace VnuaCare.Business.Services;

/// <summary>
/// Kết quả tệp PDF sau khi sinh thành công trên máy chủ (gồm mảng byte nhị phân và tên tệp tải về)
/// </summary>
public record ExportedPdfFileResult
{
    public byte[] Content { get; init; } = Array.Empty<byte>();       // Nội dung nhị phân của tệp PDF để Controller trả về dạng application/pdf
    public string FileName { get; init; } = "PhieuKhamSucKhoe.pdf";   // Tên tệp không dấu gợi ý khi tải xuống trình duyệt
}

/// <summary>
/// DTO tổng hợp toàn bộ dữ liệu một tờ Phiếu kết quả khám sức khỏe định kỳ (đủ 5 phân hệ chuyên môn)
/// </summary>
public record HealthCheckupPdfModel
{
    // 1. Thông tin hành chính hồ sơ & đợt khám
    public int RecordId { get; init; }                                // ID hồ sơ khám sức khỏe trong bảng vc_health_checkup_records
    public string SidCode { get; init; } = string.Empty;              // Mã vạch / Mã tiếp nhận hồ sơ (SID)
    public string CampaignName { get; init; } = string.Empty;         // Tên đợt khám sức khỏe định kỳ
    public int CampaignYear { get; init; }                            // Năm tổ chức đợt khám
    public string HospitalPartner { get; init; } = string.Empty;      // Đơn vị bệnh viện đối tác phối hợp tổ chức khám
    public DateTime CheckupDate { get; init; }                        // Ngày thực tế cán bộ đến khám

    // 2. Thông tin hành chính cán bộ được khám
    public string StaffFullName { get; init; } = string.Empty;        // Họ và tên đầy đủ của cán bộ (lấy từ bảng vc_users)
    public string EmployeeCode { get; init; } = string.Empty;         // Mã cán bộ / Mã viên chức VNUA
    public string Gender { get; init; } = string.Empty;               // Giới tính đã chuẩn hóa tiếng Việt (Nam / Nữ)
    public DateTime? DateOfBirth { get; init; }                       // Ngày tháng năm sinh
    public string DepartmentName { get; init; } = string.Empty;       // Tên Khoa / Phòng ban công tác
    public string? AcademicTitle { get; init; }                       // Học hàm / Học vị (GS, PGS, TS, ThS...)
    public string? JobTitle { get; init; }                            // Chức vụ công tác
    public string? PhoneNumber { get; init; }                         // Số điện thoại liên hệ
    public string? Email { get; init; }                               // Địa chỉ email liên hệ

    // 3. Kết luận tổng quát & xếp loại sức khỏe hội đồng
    public string? MedicalHistoryPersonal { get; init; }              // Tiền sử bệnh bản thân
    public string? MedicalHistoryFamily { get; init; }                // Tiền sử bệnh gia đình
    public string? HealthClassification { get; init; }                // Xếp loại sức khỏe tổng thể (LOẠI I -> LOẠI V)
    public string? GeneralConclusion { get; init; }                   // Kết luận chung của hội đồng bác sĩ
    public string? Recommendations { get; init; }                     // Lời dặn dò và đề nghị theo dõi / điều trị
    public string? ConcludedDoctorName { get; init; }                 // Họ tên bác sĩ chủ trì ký duyệt kết luận
    public DateTime? ConcludedAt { get; init; }                       // Thời điểm bác sĩ ký duyệt kết luận

    // 4. Chi tiết 5 phần khám chuyên môn
    public PdfVitalSignsModel? VitalSigns { get; init; }                                  // Mục II: Thể lực & Chỉ số sinh tồn
    public PdfInternalMedicineModel? InternalMedicine { get; init; }                      // Mục III: Khám lâm sàng Nội khoa
    public List<PdfSpecialistExamModel> SpecialistExams { get; init; } = new();           // Mục IV: Khám Chuyên khoa lẻ
    public List<PdfDiagnosticReportModel> DiagnosticReports { get; init; } = new();       // Mục V: Chẩn đoán hình ảnh & Thăm dò chức năng
    public List<PdfLabOrderModel> LabOrders { get; init; } = new();                       // Mục VI: Kết quả Xét nghiệm cận lâm sàng
}

/// <summary>
/// DTO chỉ số Thể lực & Sinh tồn phục vụ in PDF (bảng vc_vital_signs)
/// </summary>
public record PdfVitalSignsModel
{
    public decimal? HeightCm { get; init; }                           // Chiều cao (cm)
    public decimal? WeightKg { get; init; }                           // Cân nặng (kg)
    public decimal? Bmi { get; init; }                                // Chỉ số khối cơ thể BMI
    public decimal? WaistCm { get; init; }                            // Số đo vòng bụng (cm)
    public int? SystolicBp { get; init; }                             // Huyết áp tâm thu (mmHg)
    public int? DiastolicBp { get; init; }                            // Huyết áp tâm trương (mmHg)
    public int? HeartRateBpm { get; init; }                           // Nhịp tim / Mạch (lần/phút)
    public int? RespiratoryRate { get; init; }                        // Nhịp thở (lần/phút)
    public decimal? Spo2Percent { get; init; }                        // Độ bão hòa oxy máu SpO2 (%)
}

/// <summary>
/// DTO kết quả Khám Nội khoa tổng quát phục vụ in PDF (bảng vc_internal_medicine_exams)
/// </summary>
public record PdfInternalMedicineModel
{
    public string? CirculatoryDesc { get; init; }                     // Ghi nhận hệ Tuần hoàn / Tim mạch
    public string? RespiratoryDesc { get; init; }                     // Ghi nhận hệ Hô hấp / Phổi
    public string? DigestiveDesc { get; init; }                       // Ghi nhận hệ Tiêu hóa / Ổ bụng
    public string? UrinaryDesc { get; init; }                         // Ghi nhận hệ Thận - Tiết niệu
    public string? MusculoskeletalDesc { get; init; }                 // Ghi nhận hệ Cơ - Xương - Khớp
    public string? NeurologicalDesc { get; init; }                    // Ghi nhận hệ Thần kinh
    public string? Conclusion { get; init; }                          // Kết luận lâm sàng Nội khoa
    public string? HealthClass { get; init; }                         // Phân loại sức khỏe Nội khoa
    public string? ExaminingDoctorName { get; init; }                 // Bác sĩ trực tiếp khám Nội khoa
}

/// <summary>
/// DTO kết quả từng Chuyên khoa lẻ (Mắt, TMH, RHM, Da liễu, Ngoại, Sản phụ khoa) phục vụ in PDF
/// </summary>
public record PdfSpecialistExamModel
{
    public string SpecialtyType { get; init; } = string.Empty;        // Mã chuyên khoa (EYE, ENT, DENTAL, DERMATOLOGY, SURGERY, OBSTETRICS)
    public string SpecialtyLabel { get; init; } = string.Empty;       // Tên hiển thị tiếng Việt của chuyên khoa
    public string FindingsSummary { get; init; } = string.Empty;      // Chuỗi tóm tắt các chỉ số/mô tả lâm sàng đã gom gọn
    public string? Conclusion { get; init; }                          // Kết luận chẩn đoán của chuyên khoa
    public string? HealthClass { get; init; }                         // Phân loại sức khỏe chuyên khoa
    public string? ExaminingDoctorName { get; init; }                 // Bác sĩ khám chuyên khoa
}

/// <summary>
/// DTO kết quả Chẩn đoán hình ảnh & Thăm dò chức năng phục vụ in PDF (bảng vc_diagnostic_reports)
/// </summary>
public record PdfDiagnosticReportModel
{
    public string ModalityLabel { get; init; } = string.Empty;        // Tên kỹ thuật tiếng Việt (Siêu âm, X-quang, Điện tim, Nội soi...)
    public string ExamTitle { get; init; } = string.Empty;            // Tên phiếu chỉ định / Tiêu đề thăm khám
    public string? TechniqueDescription { get; init; }                // Mô tả kỹ thuật thực hiện / thiết bị máy móc
    public List<string> FindingLines { get; init; } = new();          // Danh sách các dòng mô tả tổn thương/giải phẫu đã bóc từ JSON
    public string Conclusion { get; init; } = string.Empty;           // Kết luận chẩn đoán hình ảnh
    public string? ReadingDoctorName { get; init; }                   // Bác sĩ đọc kết quả
    public string? ApprovingDoctorName { get; init; }                 // Bác sĩ duyệt kết quả
}

/// <summary>
/// DTO phiếu chỉ định xét nghiệm và danh sách chỉ số kết quả phục vụ in PDF (bảng vc_lab_test_orders)
/// </summary>
public record PdfLabOrderModel
{
    public int OrderId { get; init; }                                 // ID phiếu chỉ định xét nghiệm
    public string SampleType { get; init; } = string.Empty;           // Loại mẫu bệnh phẩm đã chuẩn hóa (MÁU, NƯỚC TIỂU...)
    public string? SampleBarcode { get; init; }                       // Mã vạch ống mẫu xét nghiệm
    public List<PdfLabResultModel> Results { get; init; } = new();    // Danh sách các chỉ số kết quả con thuộc phiếu
}

/// <summary>
/// DTO từng dòng chỉ số xét nghiệm (kèm ngưỡng tham chiếu và cờ bất thường) phục vụ in PDF
/// </summary>
public record PdfLabResultModel
{
    public string CategoryGroup { get; init; } = string.Empty;        // Nhóm xét nghiệm (HEMATOLOGY, BIOCHEMISTRY, URINALYSIS...)
    public string IndicatorCode { get; init; } = string.Empty;        // Mã viết tắt chỉ số (WBC, RBC, HGB, GLU...)
    public string IndicatorName { get; init; } = string.Empty;        // Tên đầy đủ chỉ số xét nghiệm
    public string ResultValue { get; init; } = string.Empty;          // Giá trị kết quả đo được
    public string? Unit { get; init; }                                // Đơn vị đo
    public string? RefTextRange { get; init; }                        // Chuỗi khoảng tham chiếu bình thường
    public string? Flag { get; init; }                                // Cờ đánh giá (NORMAL, HIGH, LOW, ABNORMAL)
    public string? Note { get; init; }                                // Ghi chú thêm
}

/// <summary>
/// Hợp đồng dịch vụ sinh tệp PDF ở tầng Business (được cài đặt cụ thể bằng QuestPDF ở tầng Infrastructure)
/// </summary>
public interface IPdfService
{
    /// <summary>
    /// Sinh tệp PDF Phiếu kết quả khám sức khỏe định kỳ chuẩn khổ A4 từ dữ liệu tổng hợp
    /// </summary>
    byte[] GenerateHealthCheckupPdf(HealthCheckupPdfModel model);
}
