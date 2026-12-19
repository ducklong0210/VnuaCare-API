/**
 * Định nghĩa DTO của Phân hệ Nhật ký gửi Email (EmailLogs)
 */

namespace VnuaCare.Business.Business.EmailLogs;

/// <summary>
/// DTO trả về thông tin chi tiết nhật ký gửi Email
/// </summary>
public record EmailLogModel
{
    public int EmailLogId { get; init; }                  // Khóa chính nhật ký gửi email
    public string Code { get; init; } = string.Empty;     // Mã định danh nhật ký (VD: LOG-XXXXXXXX)
    public string ToEmail { get; init; } = string.Empty;  // Địa chỉ email người nhận
    public string Subject { get; init; } = string.Empty;  // Tiêu đề email đã gửi
    public string? Body { get; init; }                    // Nội dung HTML đã gửi (được ẩn nếu là PasswordReset)
    public string SentStatus { get; init; } = string.Empty; // Trạng thái gửi: Success / Failed
    public string? ErrorMessage { get; init; }            // Thông báo lỗi chi tiết từ SMTP nếu gửi thất bại
    public DateTime CreatedDate { get; init; }            // Thời điểm hệ thống thực hiện gửi email
    public string? ReferenceType { get; init; }           // Phân loại nghiệp vụ (HealthCheckupRecord, PasswordReset, System)
    public int ReferenceId { get; init; }                 // ID bản ghi nghiệp vụ liên kết
}

/// <summary>
/// DTO điều kiện lọc và phân trang danh sách nhật ký gửi Email
/// </summary>
public record EmailLogFilterModel : BaseQueryFilterModel
{
    public string? SentStatus { get; set; }      // Lọc theo trạng thái: Success / Failed
    public string? ReferenceType { get; set; }   // Lọc theo nghiệp vụ: HealthCheckupRecord, System
    public int? ReferenceId { get; set; }        // Lọc theo ID bản ghi liên kết (ví dụ RecordId)
    public DateTime? FromDate { get; set; }      // Lọc từ ngày gửi
    public DateTime? ToDate { get; set; }        // Lọc đến ngày gửi
}
