/**
 * Cấu hình kết nối máy chủ gửi Email SMTP (EmailSettings)
 */

namespace VnuaCare.Shared.Configurations;

/// <summary>
/// Cấu hình máy chủ SMTP dùng để gửi Email thông báo (ánh xạ từ mục EmailSettings trong appsettings.json hoặc biến môi trường Docker)
/// </summary>
public class EmailSettings
{
    public string SmtpServer { get; set; } = string.Empty;  // Địa chỉ máy chủ SMTP (VD: smtp.gmail.com)
    public int SmtpPort { get; set; } = 587;                // Cổng kết nối SMTP (587 cho STARTTLS, 465 cho SSL)
    public string SmtpUser { get; set; } = string.Empty;    // Tài khoản đăng nhập máy chủ SMTP
    public string SmtpPass { get; set; } = string.Empty;    // Mật khẩu ứng dụng (App Password 16 ký tự đối với Gmail)
    public string SenderName { get; set; } = string.Empty;  // Tên hiển thị của người gửi trong hộp thư đến
    public string SenderEmail { get; set; } = string.Empty; // Địa chỉ email hiển thị ở mục From
    public bool EnableSsl { get; set; } = true;             // Bật/tắt mã hóa đường truyền STARTTLS/SSL
}