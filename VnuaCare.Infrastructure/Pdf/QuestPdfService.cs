/**
 * Dịch vụ triển khai xuất PDF bằng thư viện QuestPDF (QuestPdfService) đặt tại tầng Infrastructure
 */

using QuestPDF.Fluent;
using QuestPDF.Infrastructure;
using VnuaCare.Business.Services;

namespace VnuaCare.Infrastructure.Pdf;

/// <summary>
/// Cài đặt cụ thể của IPdfService dùng QuestPDF để vẽ tệp PDF chuẩn A4 ngay trên máy chủ
/// </summary>
public class QuestPdfService : IPdfService
{
    static QuestPdfService()
    {
        // Khai báo giấy phép Community (miễn phí theo chuẩn QuestPDF cho dự án học thuật/doanh nghiệp nhỏ)
        QuestPDF.Settings.License = LicenseType.Community;
    }

    /// <summary>
    /// Khởi tạo bố cục HealthCheckupDocument từ dữ liệu hồ sơ và xuất ra mảng byte PDF
    /// </summary>
    public byte[] GenerateHealthCheckupPdf(HealthCheckupPdfModel model)
    {
        var document = new HealthCheckupDocument(model);
        return document.GeneratePdf();
    }
}
