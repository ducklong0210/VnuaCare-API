/**
 * Thiết kế tài liệu PDF Phiếu kết quả khám sức khỏe định kỳ chuẩn khổ A4 bằng QuestPDF (HealthCheckupDocument):
 * Tổng hợp đầy đủ 7 phần: Tiêu đề hành chính, Thông tin cán bộ, Thể lực & Sinh tồn, Nội khoa, Chuyên khoa lẻ,
 * Chẩn đoán hình ảnh, Bảng Xét nghiệm (tự động lặp tiêu đề khi qua trang & tô đỏ chỉ số Cao/Thấp) và Kết luận hội đồng.
 */

using QuestPDF.Fluent;
using QuestPDF.Helpers;
using QuestPDF.Infrastructure;
using VnuaCare.Business.Services;

namespace VnuaCare.Infrastructure.Pdf;

/// <summary>
/// Mẫu bố cục tài liệu PDF Phiếu kết quả khám sức khỏe định kỳ của Trạm Y tế VNUA
/// </summary>
public class HealthCheckupDocument : IDocument
{
    private readonly HealthCheckupPdfModel _model;

    // Bảng màu y tế đồng bộ thương hiệu VnuaCare
    private const string PrimaryTeal = "#0F766E";
    private const string LightTealBg = "#F0FDFA";
    private const string SlateDark = "#0F172A";
    private const string SlateMuted = "#475569";
    private const string BorderColor = "#CBD5E1";
    private const string TableHeaderBg = "#F1F5F9";
    private const string DangerRed = "#DC2626";
    private const string DangerBg = "#FEF2F2";
    private const string WarningAmber = "#B45309";
    private const string WarningBg = "#FFFBEB";
    private const string NormalGreen = "#047857";

    // Tự động chọn phông chữ hỗ trợ đầy đủ tiếng Việt theo hệ điều hành (DejaVu Sans trên Linux, Arial trên Windows)
    private static readonly string DefaultFontFamily = OperatingSystem.IsLinux() ? "DejaVu Sans" : "Arial";

    public HealthCheckupDocument(HealthCheckupPdfModel model)
    {
        _model = model;
    }

    public DocumentMetadata GetMetadata() => new()
    {
        Title = $"Phiếu khám sức khỏe - {_model.StaffFullName} ({_model.CampaignYear})",
        Author = "Hệ thống VnuaCare - Trạm Y tế Học viện Nông nghiệp Việt Nam"
    };

    public void Compose(IDocumentContainer container)
    {
        container.Page(page =>
        {
            page.Size(PageSizes.A4);
            page.MarginVertical(1.4f, Unit.Centimetre);
            page.MarginHorizontal(1.4f, Unit.Centimetre);
            page.PageColor(Colors.White);
            page.DefaultTextStyle(x => x.FontFamily(DefaultFontFamily).FontSize(9.5f).FontColor(SlateDark));

            page.Header().Element(ComposeHeader);
            page.Content().PaddingVertical(10).Element(ComposeContent);
            page.Footer().Element(ComposeFooter);
        });
    }

    /// <summary>
    /// Phần đầu trang hiển thị thông tin đơn vị, tiêu đề phiếu và mã tiếp nhận SID
    /// </summary>
    private void ComposeHeader(IContainer container)
    {
        container.Column(col =>
        {
            col.Item().Row(row =>
            {
                row.RelativeItem(3).Column(left =>
                {
                    left.Item().Text("HỌC VIỆN NÔNG NGHIỆP VIỆT NAM").Bold().FontSize(9.5f).FontColor(PrimaryTeal);
                    left.Item().Text("TRẠM Y TẾ - HỆ THỐNG VNUACARE").SemiBold().FontSize(8.5f).FontColor(SlateMuted);
                    left.Item().PaddingTop(2).Text($"Đơn vị phối hợp: {_model.HospitalPartner}").FontSize(8f).FontColor(SlateMuted);
                });

                row.RelativeItem(4).AlignRight().Column(right =>
                {
                    right.Item().AlignRight().Text("PHIẾU KẾT QUẢ KHÁM SỨC KHỎE ĐỊNH KỲ").Bold().FontSize(12.5f).FontColor(PrimaryTeal);
                    right.Item().AlignRight().Text($"{_model.CampaignName} (Năm {_model.CampaignYear})").SemiBold().FontSize(9f).FontColor(SlateDark);
                    right.Item().AlignRight().Text($"Mã SID: {_model.SidCode}   |   Ngày khám: {_model.CheckupDate:dd/MM/yyyy}").FontSize(8.5f).FontColor(SlateMuted);
                });
            });

            col.Item().PaddingTop(6).LineHorizontal(1.2f).LineColor(PrimaryTeal);
        });
    }

    /// <summary>
    /// Nội dung chính của phiếu khám gồm 7 phần theo trình tự bệnh án y khoa
    /// </summary>
    private void ComposeContent(IContainer container)
    {
        container.Column(col =>
        {
            col.Spacing(10);

            // I. Thông tin hành chính cán bộ
            col.Item().Element(ComposeStaffInfoSection);

            // II. Thể lực & Chỉ số sinh tồn
            col.Item().Element(ComposeVitalSignsSection);

            // III. Khám lâm sàng Nội khoa
            if (_model.InternalMedicine != null)
            {
                col.Item().Element(ComposeInternalMedicineSection);
            }

            // IV. Khám Chuyên khoa lẻ
            if (_model.SpecialistExams.Count > 0)
            {
                col.Item().Element(ComposeSpecialistExamsSection);
            }

            // V. Chẩn đoán hình ảnh & Thăm dò chức năng
            if (_model.DiagnosticReports.Count > 0)
            {
                col.Item().Element(ComposeDiagnosticReportsSection);
            }

            // VI. Xét nghiệm Cận lâm sàng (Máu, Nước tiểu)
            if (_model.LabOrders.Count > 0)
            {
                col.Item().Element(ComposeLabTestsSection);
            }

            // VII. Kết luận tổng quát & Xếp loại sức khỏe
            col.Item().Element(ComposeConclusionSection);
        });
    }

    /// <summary>
    /// Vẽ thanh tiêu đề chung cho từng mục lớn (I -> VII) với nền xanh ngọc nhạt và viền trái đậm
    /// </summary>
    private void ComposeSectionHeading(IContainer container, string title)
    {
        container
            .Background(LightTealBg)
            .BorderLeft(3).BorderColor(PrimaryTeal)
            .PaddingVertical(4).PaddingHorizontal(8)
            .Text(title).Bold().FontSize(10f).FontColor(PrimaryTeal);
    }

    /// <summary>
    /// Mục I: Bảng 2 cột trình bày thông tin hành chính của cán bộ (Họ tên, Mã CB, Giới tính, Ngày sinh, Khoa/Phòng, SĐT, Email)
    /// </summary>
    private void ComposeStaffInfoSection(IContainer container)
    {
        container.Column(col =>
        {
            col.Item().Element(c => ComposeSectionHeading(c, "I. THÔNG TIN HÀNH CHÍNH CÁN BỘ"));
            col.Item().PaddingTop(4).Border(0.75f).BorderColor(BorderColor).Padding(8).Table(table =>
            {
                table.ColumnsDefinition(columns =>
                {
                    columns.RelativeColumn(1);
                    columns.RelativeColumn(1);
                });

                void AddPair(string label1, string value1, string label2, string value2)
                {
                    table.Cell().PaddingVertical(2).PaddingRight(8).Text(t =>
                    {
                        t.Span($"{label1}: ").SemiBold().FontColor(SlateMuted);
                        t.Span(string.IsNullOrWhiteSpace(value1) ? "—" : value1);
                    });
                    table.Cell().PaddingVertical(2).Text(t =>
                    {
                        t.Span($"{label2}: ").SemiBold().FontColor(SlateMuted);
                        t.Span(string.IsNullOrWhiteSpace(value2) ? "—" : value2);
                    });
                }

                AddPair("Họ và tên", _model.StaffFullName.ToUpperInvariant(), "Mã cán bộ", _model.EmployeeCode);
                AddPair("Giới tính", _model.Gender, "Ngày sinh", _model.DateOfBirth?.ToString("dd/MM/yyyy") ?? "—");
                AddPair("Khoa / Phòng ban", _model.DepartmentName, "Chức vụ / Học vị",
                    string.Join(" - ", new[] { _model.AcademicTitle, _model.JobTitle }.Where(s => !string.IsNullOrWhiteSpace(s))));
                AddPair("Điện thoại", _model.PhoneNumber ?? "—", "Email", _model.Email ?? "—");
            });
        });
    }

    /// <summary>
    /// Mục II: Lưới 4 cột hiển thị 8 chỉ số Thể lực và Sinh tồn (Chiều cao, Cân nặng, BMI, Vòng bụng, Huyết áp, Mạch, Nhịp thở, SpO2)
    /// </summary>
    private void ComposeVitalSignsSection(IContainer container)
    {
        container.Column(col =>
        {
            col.Item().Element(c => ComposeSectionHeading(c, "II. THỂ LỰC VÀ CHỈ SỐ SINH TỒN"));

            if (_model.VitalSigns == null)
            {
                col.Item().PaddingTop(4).Text("Chưa ghi nhận dữ liệu đo thể lực và chỉ số sinh tồn.").Italic().FontColor(SlateMuted);
                return;
            }

            var v = _model.VitalSigns;
            col.Item().PaddingTop(4).Table(table =>
            {
                table.ColumnsDefinition(columns =>
                {
                    columns.RelativeColumn(1);
                    columns.RelativeColumn(1);
                    columns.RelativeColumn(1);
                    columns.RelativeColumn(1);
                });

                void AddMetric(string label, string value)
                {
                    table.Cell().Border(0.5f).BorderColor(BorderColor).Padding(6).Column(c =>
                    {
                        c.Item().Text(label).FontSize(8f).FontColor(SlateMuted);
                        c.Item().PaddingTop(2).Text(value).Bold().FontSize(10f);
                    });
                }

                AddMetric("Chiều cao", v.HeightCm.HasValue ? $"{v.HeightCm:0.##} cm" : "—");
                AddMetric("Cân nặng", v.WeightKg.HasValue ? $"{v.WeightKg:0.##} kg" : "—");
                AddMetric("Chỉ số BMI", v.Bmi.HasValue ? $"{v.Bmi:0.##}" : "—");
                AddMetric("Vòng bụng", v.WaistCm.HasValue ? $"{v.WaistCm:0.##} cm" : "—");

                AddMetric("Huyết áp", (v.SystolicBp.HasValue || v.DiastolicBp.HasValue) ? $"{v.SystolicBp}/{v.DiastolicBp} mmHg" : "—");
                AddMetric("Nhịp tim / Mạch", v.HeartRateBpm.HasValue ? $"{v.HeartRateBpm} lần/phút" : "—");
                AddMetric("Nhịp thở", v.RespiratoryRate.HasValue ? $"{v.RespiratoryRate} lần/phút" : "—");
                AddMetric("SpO2", v.Spo2Percent.HasValue ? $"{v.Spo2Percent:0.#} %" : "—");
            });
        });
    }

    /// <summary>
    /// Mục III: Bảng 2 cột trình bày kết quả khám 6 hệ cơ quan Nội khoa và phân loại Nội khoa
    /// </summary>
    private void ComposeInternalMedicineSection(IContainer container)
    {
        var im = _model.InternalMedicine!;
        container.Column(col =>
        {
            col.Item().Element(c => ComposeSectionHeading(c, "III. KHÁM LÂM SÀNG NỘI KHOA TỔNG QUÁT"));
            col.Item().PaddingTop(4).Table(table =>
            {
                table.ColumnsDefinition(columns =>
                {
                    columns.ConstantColumn(135);
                    columns.RelativeColumn();
                });

                void AddRow(string label, string? value)
                {
                    table.Cell().Border(0.5f).BorderColor(BorderColor).Background(TableHeaderBg).Padding(5).Text(label).SemiBold();
                    table.Cell().Border(0.5f).BorderColor(BorderColor).Padding(5).Text(string.IsNullOrWhiteSpace(value) ? "Bình thường" : value);
                }

                AddRow("Hệ Tuần hoàn", im.CirculatoryDesc);
                AddRow("Hệ Hô hấp", im.RespiratoryDesc);
                AddRow("Hệ Tiêu hóa", im.DigestiveDesc);
                AddRow("Hệ Thận - Tiết niệu", im.UrinaryDesc);
                AddRow("Hệ Cơ - Xương - Khớp", im.MusculoskeletalDesc);
                AddRow("Hệ Thần kinh", im.NeurologicalDesc);
                AddRow("Kết luận Nội khoa", $"{im.Conclusion ?? "Bình thường"}{(string.IsNullOrWhiteSpace(im.HealthClass) ? "" : $"   |   Phân loại: {im.HealthClass}")}");
            });
        });
    }

    /// <summary>
    /// Mục IV: Bảng tổng hợp kết quả khám các Chuyên khoa lẻ (Mắt, TMH, RHM, Da liễu, Ngoại, Sản phụ khoa)
    /// </summary>
    private void ComposeSpecialistExamsSection(IContainer container)
    {
        container.Column(col =>
        {
            col.Item().Element(c => ComposeSectionHeading(c, "IV. KHÁM CHUYÊN KHOA LẺ"));
            col.Item().PaddingTop(4).Table(table =>
            {
                table.ColumnsDefinition(columns =>
                {
                    columns.ConstantColumn(115);
                    columns.RelativeColumn(2);
                    columns.RelativeColumn(1.5f);
                    columns.ConstantColumn(65);
                });

                table.Header(header =>
                {
                    void HeadCell(string text) =>
                        header.Cell().Border(0.5f).BorderColor(BorderColor).Background(TableHeaderBg).Padding(5).Text(text).Bold().FontSize(8.5f);

                    HeadCell("Chuyên khoa");
                    HeadCell("Ghi nhận lâm sàng");
                    HeadCell("Kết luận");
                    HeadCell("Phân loại");
                });

                foreach (var exam in _model.SpecialistExams)
                {
                    table.Cell().Border(0.5f).BorderColor(BorderColor).Padding(5).Text(exam.SpecialtyLabel).SemiBold();
                    table.Cell().Border(0.5f).BorderColor(BorderColor).Padding(5).Text(exam.FindingsSummary);
                    table.Cell().Border(0.5f).BorderColor(BorderColor).Padding(5).Text(exam.Conclusion ?? "—");
                    table.Cell().Border(0.5f).BorderColor(BorderColor).Padding(5).AlignCenter().Text(exam.HealthClass ?? "—").SemiBold();
                }
            });
        });
    }

    /// <summary>
    /// Mục V: Danh sách các phiếu Chẩn đoán hình ảnh & Thăm dò chức năng (kèm kỹ thuật, các dòng mô tả giải phẫu và kết luận)
    /// </summary>
    private void ComposeDiagnosticReportsSection(IContainer container)
    {
        container.Column(col =>
        {
            col.Item().Element(c => ComposeSectionHeading(c, "V. CHẨN ĐOÁN HÌNH ẢNH VÀ THĂM DÒ CHỨC NĂNG"));
            col.Item().PaddingTop(4).Column(list =>
            {
                list.Spacing(6);
                foreach (var report in _model.DiagnosticReports)
                {
                    list.Item().Border(0.5f).BorderColor(BorderColor).Padding(7).Column(card =>
                    {
                        card.Item().Text($"[{report.ModalityLabel}] {report.ExamTitle}").Bold().FontColor(PrimaryTeal);

                        if (!string.IsNullOrWhiteSpace(report.TechniqueDescription))
                        {
                            card.Item().PaddingTop(2).Text(t =>
                            {
                                t.Span("Kỹ thuật: ").SemiBold().FontColor(SlateMuted);
                                t.Span(report.TechniqueDescription);
                            });
                        }

                        if (report.FindingLines.Count > 0)
                        {
                            card.Item().PaddingTop(3).Text("Mô tả hình ảnh:").SemiBold().FontColor(SlateMuted);
                            foreach (var line in report.FindingLines)
                            {
                                card.Item().PaddingTop(1).PaddingLeft(8).Text($"- {line}").FontSize(9f);
                            }
                        }

                        card.Item().PaddingTop(3).Text(t =>
                        {
                            t.Span("Kết luận: ").Bold();
                            t.Span(report.Conclusion).SemiBold();
                        });
                    });
                }
            });
        });
    }

    /// <summary>
    /// Mục VI: Bảng kết quả Xét nghiệm cận lâm sàng (tự lặp tiêu đề bảng khi tràn sang trang mới và tô màu chỉ số Cao/Thấp)
    /// </summary>
    private void ComposeLabTestsSection(IContainer container)
    {
        container.Column(col =>
        {
            col.Item().Element(c => ComposeSectionHeading(c, "VI. KẾT QUẢ XÉT NGHIỆM CẬN LÂM SÀNG"));
            col.Item().PaddingTop(4).Column(ordersCol =>
            {
                ordersCol.Spacing(8);
                foreach (var order in _model.LabOrders)
                {
                    ordersCol.Item().Column(orderBlock =>
                    {
                        orderBlock.Item().PaddingBottom(3).Text(
                            $"Phiếu #{order.OrderId} - Mẫu {order.SampleType}" +
                            (string.IsNullOrWhiteSpace(order.SampleBarcode) ? "" : $" (Mã mẫu: {order.SampleBarcode})")
                        ).Bold().FontSize(9.5f).FontColor(SlateDark);

                        if (order.Results.Count == 0)
                        {
                            orderBlock.Item().Text("Phiếu chưa có kết quả chỉ số chi tiết.").Italic().FontColor(SlateMuted);
                            return;
                        }

                        orderBlock.Item().Table(table =>
                        {
                            table.ColumnsDefinition(columns =>
                            {
                                columns.ConstantColumn(60);
                                columns.RelativeColumn(2.4f);
                                columns.ConstantColumn(62);
                                columns.ConstantColumn(56);
                                columns.ConstantColumn(95);
                                columns.ConstantColumn(72);
                            });

                            // Tiêu đề bảng tự động lặp lại nếu bảng xét nghiệm tràn sang trang tiếp theo
                            table.Header(header =>
                            {
                                void HeadCell(string text, bool right = false)
                                {
                                    var cell = header.Cell().Border(0.5f).BorderColor(BorderColor).Background(TableHeaderBg).Padding(4);
                                    if (right) cell.AlignRight().Text(text).Bold().FontSize(8.5f);
                                    else cell.Text(text).Bold().FontSize(8.5f);
                                }

                                HeadCell("Mã");
                                HeadCell("Tên chỉ số xét nghiệm");
                                HeadCell("Kết quả", right: true);
                                HeadCell("Đơn vị");
                                HeadCell("Tham chiếu");
                                HeadCell("Đánh giá");
                            });

                            foreach (var r in order.Results)
                            {
                                var flag = (r.Flag ?? "NORMAL").Trim().ToUpperInvariant();
                                var isHigh = flag == "HIGH" || flag == "ABNORMAL";
                                var isLow = flag == "LOW";
                                var rowBg = isHigh ? DangerBg : isLow ? WarningBg : "#FFFFFF";
                                var valColor = isHigh ? DangerRed : isLow ? WarningAmber : SlateDark;
                                var flagLabel = flag switch
                                {
                                    "HIGH" => "Cao",
                                    "LOW" => "Thấp",
                                    "ABNORMAL" => "Bất thường",
                                    _ => "Bình thường"
                                };
                                var flagColor = isHigh ? DangerRed : isLow ? WarningAmber : NormalGreen;

                                table.Cell().Border(0.5f).BorderColor(BorderColor).Background(rowBg).Padding(4).Text(r.IndicatorCode).SemiBold().FontSize(8.5f).FontColor(PrimaryTeal);
                                table.Cell().Border(0.5f).BorderColor(BorderColor).Background(rowBg).Padding(4).Text(r.IndicatorName).FontSize(8.5f);
                                table.Cell().Border(0.5f).BorderColor(BorderColor).Background(rowBg).Padding(4).AlignRight().Text(r.ResultValue).Bold().FontSize(8.5f).FontColor(valColor);
                                table.Cell().Border(0.5f).BorderColor(BorderColor).Background(rowBg).Padding(4).Text(r.Unit ?? "—").FontSize(8f).FontColor(SlateMuted);
                                table.Cell().Border(0.5f).BorderColor(BorderColor).Background(rowBg).Padding(4).Text(r.RefTextRange ?? "—").FontSize(8f).FontColor(SlateMuted);
                                table.Cell().Border(0.5f).BorderColor(BorderColor).Background(rowBg).Padding(4).AlignCenter().Text(flagLabel).Bold().FontSize(8f).FontColor(flagColor);
                            }
                        });
                    });
                }
            });
        });
    }

    /// <summary>
    /// Mục VII: Khung kết luận hội đồng, xếp loại sức khỏe tổng thể, tiền sử, lời dặn và khối chữ ký bác sĩ
    /// </summary>
    private void ComposeConclusionSection(IContainer container)
    {
        container.Column(col =>
        {
            col.Item().Element(c => ComposeSectionHeading(c, "VII. KẾT LUẬN TỔNG QUÁT VÀ XẾP LOẠI SỨC KHỎE"));
            col.Item().PaddingTop(4).Border(0.75f).BorderColor(PrimaryTeal).Background(LightTealBg).Padding(10).Column(box =>
            {
                box.Spacing(4);

                box.Item().Text(t =>
                {
                    t.Span("PHÂN LOẠI SỨC KHỎE TỔNG THỂ: ").Bold().FontSize(10f);
                    t.Span(string.IsNullOrWhiteSpace(_model.HealthClassification) ? "Chưa phân loại" : _model.HealthClassification.ToUpperInvariant())
                        .Bold().FontSize(11f).FontColor(PrimaryTeal);
                });

                if (!string.IsNullOrWhiteSpace(_model.MedicalHistoryPersonal))
                {
                    box.Item().Text(t =>
                    {
                        t.Span("Tiền sử bệnh bản thân: ").SemiBold().FontColor(SlateMuted);
                        t.Span(_model.MedicalHistoryPersonal);
                    });
                }

                if (!string.IsNullOrWhiteSpace(_model.MedicalHistoryFamily))
                {
                    box.Item().Text(t =>
                    {
                        t.Span("Tiền sử bệnh gia đình: ").SemiBold().FontColor(SlateMuted);
                        t.Span(_model.MedicalHistoryFamily);
                    });
                }

                box.Item().Text(t =>
                {
                    t.Span("Kết luận chung: ").Bold();
                    t.Span(string.IsNullOrWhiteSpace(_model.GeneralConclusion) ? "Chưa có kết luận chung từ bác sĩ." : _model.GeneralConclusion);
                });

                box.Item().Text(t =>
                {
                    t.Span("Lời dặn và đề nghị theo dõi: ").Bold();
                    t.Span(string.IsNullOrWhiteSpace(_model.Recommendations) ? "Duy trì chế độ dinh dưỡng và vận động hợp lý, khám sức khỏe định kỳ hàng năm." : _model.Recommendations);
                });
            });

            // Khối chữ ký bác sĩ kết luận (giữ nguyên khối không bị tách đôi giữa 2 trang)
            col.Item().PaddingTop(14).ShowEntire().Row(row =>
            {
                row.RelativeItem(1);
                row.RelativeItem(1).AlignCenter().Column(sig =>
                {
                    var signDate = _model.ConcludedAt ?? _model.CheckupDate;
                    sig.Item().AlignCenter().Text($"Hà Nội, ngày {signDate:dd} tháng {signDate:MM} năm {signDate:yyyy}").Italic().FontSize(9f).FontColor(SlateMuted);
                    sig.Item().PaddingTop(2).AlignCenter().Text("BÁC SĨ CHỦ TRÌ KẾT LUẬN").Bold().FontSize(9.5f);
                    sig.Item().AlignCenter().Text("(Ký và ghi rõ họ tên)").Italic().FontSize(8f).FontColor(SlateMuted);
                    sig.Item().PaddingTop(36).AlignCenter().Text(string.IsNullOrWhiteSpace(_model.ConcludedDoctorName) ? "Trạm Y tế VNUA" : _model.ConcludedDoctorName).Bold().FontSize(10f);
                });
            });
        });
    }

    /// <summary>
    /// Chân trang hiển thị tên hệ thống và đánh số trang tự động
    /// </summary>
    private void ComposeFooter(IContainer container)
    {
        container.Column(col =>
        {
            col.Item().LineHorizontal(0.5f).LineColor(BorderColor);
            col.Item().PaddingTop(4).Row(row =>
            {
                row.RelativeItem().Text("Hệ thống quản lý sức khỏe cán bộ VnuaCare - Trạm Y tế Học viện Nông nghiệp Việt Nam")
                    .FontSize(8f).FontColor(SlateMuted);
                row.ConstantItem(90).AlignRight().Text(x =>
                {
                    x.Span("Trang ").FontSize(8f).FontColor(SlateMuted);
                    x.CurrentPageNumber().FontSize(8f).SemiBold();
                    x.Span(" / ").FontSize(8f).FontColor(SlateMuted);
                    x.TotalPages().FontSize(8f).SemiBold();
                });
            });
        });
    }
}
