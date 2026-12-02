/**
 * Nghiệp vụ tổng hợp toàn bộ hồ sơ khám sức khỏe và xuất tệp PDF chuẩn A4 (ExportHealthCheckupPdfQuery):
 * Kiểm tra phân quyền chống truy cập chéo hồ sơ (IDOR) đối với tài khoản Cán bộ (STAFF),
 * truy vấn đầy đủ cả 5 phân hệ chuyên môn (Sinh tồn, Nội khoa, Chuyên khoa lẻ, CĐHA, Xét nghiệm) từ ReadDbContext,
 * chuẩn hóa dữ liệu và gọi IPdfService (QuestPDF) để tạo tệp PDF trả về cho Controller.
 */

using System.Globalization;
using System.Text;
using System.Text.Json;
using MediatR;
using Microsoft.EntityFrameworkCore;
using VnuaCare.Business.Services;
using VnuaCare.Data.Systems.DataContext;
using VnuaCare.Shared.ContextAccessor;
using VnuaCare.Shared.Enums;

namespace VnuaCare.Business.Business.HealthCheckupRecords.HealthCheckupRecordQueries;

/// <summary>
/// Truy vấn xuất Phiếu kết quả khám sức khỏe định kỳ định dạng PDF theo ID hồ sơ khám
/// </summary>
public class ExportHealthCheckupPdfQuery : IRequest<ExportedPdfFileResult>
{
    public int RecordId { get; } // ID hồ sơ khám sức khỏe cần xuất tệp PDF

    public ExportHealthCheckupPdfQuery(int recordId)
    {
        RecordId = recordId;
    }

    public class Handler : IRequestHandler<ExportHealthCheckupPdfQuery, ExportedPdfFileResult>
    {
        private readonly VnuaCareReadDataContext _dataContext;  // DbContext chỉ đọc phục vụ truy vấn tổng hợp hồ sơ
        private readonly IContextAccessor _contextAccessor;    // Dịch vụ lấy thông tin vai trò và UserId đang đăng nhập
        private readonly IPdfService _pdfService;              // Dịch vụ vẽ tệp PDF chuẩn A4 (triển khai ở tầng Infrastructure)

        public Handler( VnuaCareReadDataContext dataContext, Func<IContextAccessor> contextAccessor, IPdfService pdfService)
        {
            _dataContext = dataContext;
            _contextAccessor = contextAccessor();
            _pdfService = pdfService;
        }

        /// <summary>
        /// Xử lý xuất PDF hồ sơ khám: Kiểm tra quyền sở hữu, nạp đủ 5 phân hệ khám và sinh file PDF
        /// </summary>
        public async Task<ExportedPdfFileResult> Handle(ExportHealthCheckupPdfQuery request, CancellationToken cancellationToken)
        {
            #region Nạp thông tin tổng quan hồ sơ và kiểm tra phân quyền
            var record = await _dataContext.VcHealthCheckupRecords.AsNoTracking()
                .Include(r => r.Campaign)
                .Include(r => r.Staff).ThenInclude(s => s!.User)
                .Include(r => r.Staff).ThenInclude(s => s!.Department)
                .Include(r => r.Doctor).ThenInclude(d => d!.User)
                .FirstOrDefaultAsync(r => r.RecordId == request.RecordId, cancellationToken);

            if (record == null)
            {
                throw new ArgumentException($"Không tìm thấy hồ sơ khám sức khỏe với ID: {request.RecordId}");
            }

            // Tài khoản Cán bộ (STAFF) chỉ được xuất PDF hồ sơ khám thuộc chính tài khoản của mình
            if (_contextAccessor.Role == Role.STAFF.ToString())
            {
                var currentUserId = _contextAccessor.UserId;
                if (!currentUserId.HasValue || record.Staff?.UserId != currentUserId.Value)
                {
                    throw new UnauthorizedAccessException("Bạn chỉ có quyền xuất phiếu PDF của chính hồ sơ sức khỏe của mình.");
                }
            }
            #endregion

            #region Nạp chi tiết 5 phân hệ khám chuyên môn từ CSDL
            // 1. Chỉ số Thể lực & Sinh tồn
            var vitalEntity = await _dataContext.VcVitalSigns.AsNoTracking()
                .FirstOrDefaultAsync(v => v.RecordId == request.RecordId, cancellationToken);

            // 2. Khám Nội khoa tổng quát
            var internalEntity = await _dataContext.VcInternalMedicineExams.AsNoTracking()
                .Include(i => i.ExaminingDoctor).ThenInclude(d => d!.User)
                .FirstOrDefaultAsync(i => i.RecordId == request.RecordId, cancellationToken);

            // 3. Khám Chuyên khoa lẻ
            var specialistEntities = await _dataContext.VcSpecialistExams.AsNoTracking()
                .Include(s => s.ExaminingDoctor).ThenInclude(d => d!.User)
                .Where(s => s.RecordId == request.RecordId)
                .OrderBy(s => s.SpecialistExamId)
                .ToListAsync(cancellationToken);

            // 4. Chẩn đoán hình ảnh & Thăm dò chức năng
            var diagnosticEntities = await _dataContext.VcDiagnosticReports.AsNoTracking()
                .Include(d => d.ReadingDoctor).ThenInclude(doc => doc!.User)
                .Include(d => d.ApprovingDoctor).ThenInclude(doc => doc!.User)
                .Where(d => d.RecordId == request.RecordId)
                .OrderBy(d => d.ReportId)
                .ToListAsync(cancellationToken);

            // 5. Xét nghiệm Cận lâm sàng (Phiếu chỉ định + Danh sách chỉ số kết quả + Danh mục chuẩn)
            var labOrders = await _dataContext.VcLabTestOrders.AsNoTracking()
                .Include(o => o.Results).ThenInclude(r => r.Indicator)
                .Where(o => o.RecordId == request.RecordId)
                .OrderBy(o => o.OrderId)
                .ToListAsync(cancellationToken);
            #endregion

            #region Chuẩn hóa dữ liệu sang DTO HealthCheckupPdfModel và sinh tệp PDF
            var pdfModel = new HealthCheckupPdfModel
            {
                RecordId = record.RecordId,
                SidCode = record.SidCode ?? string.Empty,
                CampaignName = record.Campaign?.CampaignName ?? "Khám sức khỏe định kỳ",
                CampaignYear = record.Campaign?.Year ?? record.ActualCheckupDate.Year,
                HospitalPartner = record.Campaign?.HospitalPartner ?? "Trạm Y tế Học viện Nông nghiệp Việt Nam",
                CheckupDate = record.ActualCheckupDate == default ? record.ExaminationDate : record.ActualCheckupDate,

                StaffFullName = record.Staff?.User?.FullName ?? "Chưa cập nhật",
                EmployeeCode = record.Staff?.EmployeeCode ?? "—",
                Gender = FormatGender(record.Staff?.Gender),
                DateOfBirth = record.Staff?.DateOfBirth,
                DepartmentName = record.Staff?.Department?.DepartmentName ?? "—",
                AcademicTitle = record.Staff?.AcademicTitle,
                JobTitle = record.Staff?.JobTitle,
                PhoneNumber = record.Staff?.PhoneNumber,
                Email = record.Staff?.User?.Email,

                MedicalHistoryPersonal = record.MedicalHistoryPersonal,
                MedicalHistoryFamily = record.MedicalHistoryFamily,
                HealthClassification = record.HealthClassification,
                GeneralConclusion = record.GeneralConclusion,
                Recommendations = record.Recommendations,
                ConcludedDoctorName = record.Doctor?.User?.FullName,
                ConcludedAt = record.ConcludedAt == default ? null : record.ConcludedAt,

                VitalSigns = vitalEntity == null ? null : new PdfVitalSignsModel
                {
                    HeightCm = vitalEntity.HeightCm,
                    WeightKg = vitalEntity.WeightKg,
                    Bmi = vitalEntity.Bmi,
                    WaistCm = vitalEntity.WaistCm,
                    SystolicBp = vitalEntity.SystolicBp,
                    DiastolicBp = vitalEntity.DiastolicBp,
                    HeartRateBpm = vitalEntity.HeartRateBpm,
                    RespiratoryRate = vitalEntity.RespiratoryRate,
                    Spo2Percent = vitalEntity.Spo2Percent
                },

                InternalMedicine = internalEntity == null ? null : new PdfInternalMedicineModel
                {
                    CirculatoryDesc = internalEntity.CirculatoryDesc,
                    RespiratoryDesc = internalEntity.RespiratoryDesc,
                    DigestiveDesc = internalEntity.DigestiveDesc,
                    UrinaryDesc = internalEntity.UrinaryDesc,
                    MusculoskeletalDesc = internalEntity.MusculoskeletalDesc,
                    NeurologicalDesc = internalEntity.NeurologicalDesc,
                    Conclusion = internalEntity.Conclusion,
                    HealthClass = internalEntity.HealthClass,
                    ExaminingDoctorName = internalEntity.ExaminingDoctor?.User?.FullName
                },

                SpecialistExams = specialistEntities.Select(s => new PdfSpecialistExamModel
                {
                    SpecialtyType = s.SpecialtyType,
                    SpecialtyLabel = GetSpecialtyLabel(s.SpecialtyType),
                    FindingsSummary = BuildSpecialistSummary(s),
                    Conclusion = s.Conclusion,
                    HealthClass = s.HealthClass,
                    ExaminingDoctorName = s.ExaminingDoctor?.User?.FullName
                }).ToList(),

                DiagnosticReports = diagnosticEntities.Select(d => new PdfDiagnosticReportModel
                {
                    ModalityLabel = GetModalityLabel(d.ModalityType),
                    ExamTitle = d.ExamTitle,
                    TechniqueDescription = !string.IsNullOrWhiteSpace(d.TechniqueDescription)
                        ? d.TechniqueDescription
                        : ExtractTechniqueFromFindings(d.FindingsData),
                    FindingLines = ParseDiagnosticFindings(d.FindingsData),
                    Conclusion = d.Conclusion,
                    ReadingDoctorName = d.ReadingDoctor?.User?.FullName,
                    ApprovingDoctorName = d.ApprovingDoctor?.User?.FullName
                }).ToList(),

                LabOrders = labOrders.Select(o => new PdfLabOrderModel
                {
                    OrderId = o.OrderId,
                    SampleType = NormalizeSampleType(o.SampleType),
                    SampleBarcode = o.SampleBarcode,
                    Results = o.Results
                        .OrderBy(r => r.Indicator?.CategoryGroup ?? "")
                        .ThenBy(r => r.IndicatorId)
                        .Select(r => new PdfLabResultModel
                        {
                            CategoryGroup = r.Indicator?.CategoryGroup ?? "OTHER",
                            IndicatorCode = r.Indicator?.IndicatorCode ?? string.Empty,
                            IndicatorName = r.Indicator?.IndicatorName ?? string.Empty,
                            ResultValue = r.ResultValue,
                            Unit = r.Indicator?.Unit,
                            RefTextRange = r.Indicator?.RefTextRange,
                            Flag = r.Flag,
                            Note = r.Note
                        }).ToList()
                }).ToList()
            };

            var pdfBytes = _pdfService.GenerateHealthCheckupPdf(pdfModel);

            var safeCode = SanitizeFileNameSegment(pdfModel.EmployeeCode);
            var safeName = SanitizeFileNameSegment(pdfModel.StaffFullName);
            var fileName = $"PhieuKham_VNUA_{pdfModel.CampaignYear}_{safeCode}_{safeName}.pdf";

            return new ExportedPdfFileResult
            {
                Content = pdfBytes,
                FileName = fileName
            };
            #endregion
        }

        private static string FormatGender(string? gender)
        {
            var g = (gender ?? string.Empty).Trim().ToUpperInvariant();
            if (g is "MALE" or "NAM" or "M") return "Nam";
            if (g is "FEMALE" or "NỮ" or "NU" or "F") return "Nữ";
            return string.IsNullOrWhiteSpace(gender) ? "—" : gender;
        }

        private static string GetSpecialtyLabel(string? code) => (code ?? "").Trim().ToUpperInvariant() switch
        {
            "EYE" => "Mắt (Nhãn khoa)",
            "ENT" => "Tai - Mũi - Họng",
            "DENTAL" => "Răng - Hàm - Mặt",
            "DERMATOLOGY" => "Da liễu",
            "SURGERY" => "Ngoại khoa",
            "OBSTETRICS" => "Sản phụ khoa",
            _ => string.IsNullOrWhiteSpace(code) ? "Chuyên khoa khác" : code
        };

        private static string BuildSpecialistSummary(VnuaCare.Data.Systems.Context.VcSpecialistExams exam)
        {
            var parts = new List<string>();
            var type = (exam.SpecialtyType ?? "").Trim().ToUpperInvariant();

            if (type == "EYE")
            {
                if (!string.IsNullOrWhiteSpace(exam.VisionLeftNoGlass)) parts.Add($"Mắt trái (KK): {exam.VisionLeftNoGlass}");
                if (!string.IsNullOrWhiteSpace(exam.VisionRightNoGlass)) parts.Add($"Mắt phải (KK): {exam.VisionRightNoGlass}");
                if (!string.IsNullOrWhiteSpace(exam.VisionLeftGlass)) parts.Add($"Mắt trái (CK): {exam.VisionLeftGlass}");
                if (!string.IsNullOrWhiteSpace(exam.VisionRightGlass)) parts.Add($"Mắt phải (CK): {exam.VisionRightGlass}");
            }
            else if (type == "ENT")
            {
                if (!string.IsNullOrWhiteSpace(exam.EarLeftDesc)) parts.Add($"Tai trái: {exam.EarLeftDesc}");
                if (!string.IsNullOrWhiteSpace(exam.EarRightDesc)) parts.Add($"Tai phải: {exam.EarRightDesc}");
                if (!string.IsNullOrWhiteSpace(exam.NoseDesc)) parts.Add($"Mũi: {exam.NoseDesc}");
                if (!string.IsNullOrWhiteSpace(exam.ThroatDesc)) parts.Add($"Họng: {exam.ThroatDesc}");
            }
            else if (type == "DENTAL")
            {
                if (!string.IsNullOrWhiteSpace(exam.UpperJaw)) parts.Add($"Hàm trên: {exam.UpperJaw}");
                if (!string.IsNullOrWhiteSpace(exam.LowerJaw)) parts.Add($"Hàm dưới: {exam.LowerJaw}");
                if (!string.IsNullOrWhiteSpace(exam.TeethFormula)) parts.Add($"Công thức răng: {exam.TeethFormula}");
            }
            else
            {
                if (!string.IsNullOrWhiteSpace(exam.SkinDesc)) parts.Add(exam.SkinDesc);
                if (!string.IsNullOrWhiteSpace(exam.SurgicalDesc)) parts.Add(exam.SurgicalDesc);
                if (!string.IsNullOrWhiteSpace(exam.ObstetricDesc)) parts.Add(exam.ObstetricDesc);
            }

            return parts.Count > 0 ? string.Join("; ", parts) : "Bình thường / Chưa ghi nhận bất thường";
        }

        private static string GetModalityLabel(string? modality) => (modality ?? "").Trim().ToUpperInvariant() switch
        {
            "ULTRASOUND" => "Siêu âm",
            "XRAY" => "X-quang",
            "ECG" => "Điện tim (ECG)",
            "ENDOSCOPY" => "Nội soi",
            "CT" => "Chụp CT",
            "MRI" => "Cộng hưởng từ (MRI)",
            _ => string.IsNullOrWhiteSpace(modality) ? "CĐHA" : modality
        };

        /// <summary>
        /// Bảng ánh xạ mã cơ quan/phân vùng giải phẫu (snake_case trong JSON) sang tên tiếng Việt chuẩn y khoa
        /// </summary>
        private static readonly Dictionary<string, string> SectionTitleMap = new(StringComparer.OrdinalIgnoreCase)
        {
            ["mo_ta"] = "Mô tả chi tiết",
            ["general_description"] = "Mô tả chi tiết",
            ["liver"] = "Gan",
            ["gallbladder"] = "Túi mật & Đường mật",
            ["pancreas"] = "Tụy",
            ["spleen"] = "Lách",
            ["right_kidney"] = "Thận phải",
            ["left_kidney"] = "Thận trái",
            ["urinary_bladder"] = "Bàng quang",
            ["pelvic_prostate"] = "Tiền liệt tuyến & Tiểu khung",
            ["right_lobe"] = "Thùy phải",
            ["left_lobe"] = "Thùy trái",
            ["isthmus"] = "Eo tuyến",
            ["salivary_glands"] = "Tuyến nước bọt",
            ["cervical_soft_tissue"] = "Phần mềm vùng cổ & Hạch",
            ["chest_wall"] = "Lồng ngực & Thành ngực",
            ["lungs"] = "Nhu mô phổi hai bên",
            ["pleura"] = "Khoang màng phổi",
            ["trachea_mediastinum"] = "Khí phế quản & Trung thất",
            ["heart_shadow"] = "Bóng tim",
            ["aorta"] = "Cung động mạch chủ",
            ["ribs"] = "Khung xương sườn",
            ["rhythm_parameters"] = "Nhịp tim & Tần số",
            ["waveforms"] = "Hình thái sóng điện tim",
            ["clinical_status"] = "Đánh giá buồng tim & Dẫn truyền",
            ["right_breast"] = "Tuyến vú phải",
            ["left_breast"] = "Tuyến vú trái",
            ["axillary_lymph_nodes"] = "Hạch hố nách",
            ["nipples"] = "Núm vú hai bên",
            ["ears"] = "Tai (Hai bên)",
            ["nose_nasopharynx"] = "Hốc mũi & Vòm họng",
            ["throat_pharynx"] = "Họng miệng & Amidan",
            ["larynx"] = "Thanh quản"
        };

        private static string FormatSectionTitle(string key)
        {
            if (SectionTitleMap.TryGetValue(key, out var vietnameseTitle))
            {
                return vietnameseTitle;
            }
            return string.Join(" ", key.Split('_', StringSplitOptions.RemoveEmptyEntries)
                .Select(w => char.ToUpperInvariant(w[0]) + w[1..]));
        }

        private static string? ExtractTechniqueFromFindings(string? findingsData)
        {
            if (string.IsNullOrWhiteSpace(findingsData)) return null;
            var trimmed = findingsData.Trim();
            if (!trimmed.StartsWith("{")) return null;
            try
            {
                using var doc = JsonDocument.Parse(trimmed);
                if (doc.RootElement.ValueKind == JsonValueKind.Object &&
                    doc.RootElement.TryGetProperty("technique", out var tech) &&
                    tech.ValueKind == JsonValueKind.String)
                {
                    var val = tech.GetString()?.Trim();
                    return string.IsNullOrEmpty(val) ? null : val;
                }
            }
            catch
            {
                // Bỏ qua nếu không phải JSON chuẩn
            }
            return null;
        }

        /// <summary>
        /// Phân tích chuỗi JSON findings_data của CĐHA (hỗ trợ cả dạng bọc {"technique","findings":{...}} và dạng phẳng) thành các dòng tiếng Việt chuẩn cho PDF
        /// </summary>
        private static List<string> ParseDiagnosticFindings(string? findingsData)
        {
            var lines = new List<string>();
            if (string.IsNullOrWhiteSpace(findingsData)) return lines;

            var trimmed = findingsData.Trim();
            if (trimmed.StartsWith("{") || trimmed.StartsWith("["))
            {
                try
                {
                    using var doc = JsonDocument.Parse(trimmed);
                    if (doc.RootElement.ValueKind == JsonValueKind.Object)
                    {
                        // Nếu có bọc trường "findings" thì bóc trực tiếp object bên trong (tránh in lặp technique/conclusion)
                        var targetElement = doc.RootElement.TryGetProperty("findings", out var findingsProp) &&
                                            findingsProp.ValueKind == JsonValueKind.Object
                            ? findingsProp
                            : doc.RootElement;

                        foreach (var prop in targetElement.EnumerateObject())
                        {
                            // Bỏ qua technique và conclusion vì đã có vùng hiển thị riêng trên phiếu PDF
                            if (string.Equals(prop.Name, "technique", StringComparison.OrdinalIgnoreCase) ||
                                string.Equals(prop.Name, "conclusion", StringComparison.OrdinalIgnoreCase))
                            {
                                continue;
                            }

                            var sectionTitle = FormatSectionTitle(prop.Name);

                            if (prop.Value.ValueKind == JsonValueKind.Array)
                            {
                                var items = prop.Value.EnumerateArray()
                                    .Select(e => e.ToString().Trim())
                                    .Where(s => !string.IsNullOrEmpty(s))
                                    .ToList();
                                if (items.Count > 0)
                                {
                                    lines.Add($"{sectionTitle}: {string.Join("; ", items)}");
                                }
                            }
                            else if (prop.Value.ValueKind == JsonValueKind.Object)
                            {
                                var title = prop.Value.TryGetProperty("title", out var t) && !string.IsNullOrWhiteSpace(t.GetString())
                                    ? t.GetString()!
                                    : sectionTitle;

                                if (prop.Value.TryGetProperty("bullets", out var b) && b.ValueKind == JsonValueKind.Array)
                                {
                                    var items = b.EnumerateArray()
                                        .Select(e => e.ToString().Trim())
                                        .Where(s => !string.IsNullOrEmpty(s))
                                        .ToList();
                                    if (items.Count > 0)
                                    {
                                        lines.Add($"{title}: {string.Join("; ", items)}");
                                    }
                                }
                                else
                                {
                                    var subItems = prop.Value.EnumerateObject()
                                        .Select(sub => $"{FormatSectionTitle(sub.Name)}: {sub.Value.ToString().Trim()}")
                                        .Where(s => !string.IsNullOrWhiteSpace(s))
                                        .ToList();
                                    if (subItems.Count > 0)
                                    {
                                        lines.Add($"{title}: {string.Join("; ", subItems)}");
                                    }
                                }
                            }
                            else
                            {
                                var val = prop.Value.ToString().Trim();
                                if (!string.IsNullOrEmpty(val))
                                {
                                    lines.Add($"{sectionTitle}: {val}");
                                }
                            }
                        }
                        return lines;
                    }
                }
                catch
                {
                    // Nếu chuỗi không phải JSON hợp lệ thì hiển thị nguyên văn bên dưới
                }
            }

            lines.Add(trimmed);
            return lines;
        }

        private static string NormalizeSampleType(string? sampleType)
        {
            var raw = (sampleType ?? string.Empty).Trim();
            var upper = raw.ToUpperInvariant();
            if (upper.Contains("TI?U") || upper.Contains("TIỂU") || upper.Contains("URINE")) return "NƯỚC TIỂU";
            if (upper.Contains("MÁU") || upper.Contains("MAU") || upper.Contains("BLOOD")) return "MÁU";
            return string.IsNullOrWhiteSpace(raw) ? "MẪU XÉT NGHIỆM" : raw;
        }

        /// <summary>
        /// Loại bỏ dấu tiếng Việt và ký tự đặc biệt để tên tệp PDF tải về tương thích mọi hệ điều hành và header HTTP
        /// </summary>
        private static string SanitizeFileNameSegment(string? input)
        {
            if (string.IsNullOrWhiteSpace(input)) return "Record";
            var normalized = input.Replace('đ', 'd').Replace('Đ', 'D').Normalize(NormalizationForm.FormD);
            var sb = new StringBuilder();
            foreach (var ch in normalized)
            {
                var cat = CharUnicodeInfo.GetUnicodeCategory(ch);
                if (cat == UnicodeCategory.NonSpacingMark) continue;
                if (char.IsLetterOrDigit(ch)) sb.Append(ch);
                else if (ch == '-' || ch == '_') sb.Append(ch);
            }
            return sb.Length > 0 ? sb.ToString() : "Record";
        }
    }
}
