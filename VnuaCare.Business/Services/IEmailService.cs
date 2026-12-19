/**
 * Giao diện dịch vụ gửi Email thông báo (IEmailService)
 * Đặt tại tầng Business theo nguyên tắc Clean Architecture để tầng nghiệp vụ không phụ thuộc trực tiếp vào MailKit/SMTP.
 */

namespace VnuaCare.Business.Services;

/// <summary>
/// Hợp đồng dịch vụ gửi Email qua SMTP và ghi nhận lịch sử gửi vào cơ sở dữ liệu (vc_email_logs)
/// </summary>
public interface IEmailService
{
    /// <summary>
    /// Gửi một email định dạng HTML tới địa chỉ đích và tự động lưu nhật ký trạng thái gửi
    /// </summary>
    /// <param name="to">Địa chỉ email người nhận</param>
    /// <param name="subject">Tiêu đề email</param>
    /// <param name="htmlContent">Nội dung email dạng HTML</param>
    /// <param name="referenceType">Phân loại nghiệp vụ phát sinh email (VD: HealthCheckupRecord, PasswordReset, System)</param>
    /// <param name="referenceId">ID bản ghi nghiệp vụ liên kết (VD: RecordId hoặc UserId)</param>
    Task SendEmailAsync(string to, string subject, string htmlContent, string referenceType = "System", int referenceId = 0);
}