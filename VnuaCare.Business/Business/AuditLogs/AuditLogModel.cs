/**
 * Định nghĩa DTO của Phân hệ Nhật ký chỉnh sửa dữ liệu hệ thống (AuditLogs)
 */

namespace VnuaCare.Business.Business.AuditLogs;

/// <summary>
/// DTO trả về thông tin chi tiết một bản ghi nhật ký chỉnh sửa (kèm thông tin người thực hiện)
/// </summary>
public record AuditLogModel
{
    public int LogId { get; init; }
    public int? UserId { get; init; }
    public string? Username { get; init; }
    public string? UserFullName { get; init; }
    public string? UserRole { get; init; }
    public string ActionType { get; init; } = string.Empty;
    public string? TargetTable { get; init; }
    public int? TargetRecordId { get; init; }
    public string? OldData { get; init; }
    public string? NewData { get; init; }
    public string? IpAddress { get; init; }
    public DateTime? CreatedAt { get; init; }
}

/// <summary>
/// DTO điều kiện lọc và phân trang danh sách nhật ký chỉnh sửa hệ thống
/// </summary>
public record AuditLogFilterModel : BaseQueryFilterModel
{
    public int? UserId { get; set; }             // Lọc theo ID tài khoản người chỉnh sửa
    public string? ActionType { get; set; }      // Lọc theo loại thao tác: CREATE, UPDATE, DELETE
    public string? TargetTable { get; set; }     // Lọc theo tên bảng dữ liệu (VD: vc_health_checkup_records)
    public int? TargetRecordId { get; set; }     // Lọc theo ID bản ghi bị tác động
    public DateTime? FromDate { get; set; }      // Lọc từ thời điểm phát sinh
    public DateTime? ToDate { get; set; }        // Lọc đến thời điểm phát sinh
}
