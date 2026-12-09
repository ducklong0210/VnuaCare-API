/**
 * Thực thể ánh xạ bảng Nhật ký chỉnh sửa dữ liệu hệ thống (vc_audit_logs)
 * Tự động ghi vết người thực hiện, hành động (CREATE/UPDATE/DELETE), bảng bị tác động và dữ liệu trước/sau khi thay đổi
 */

using System;
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace VnuaCare.Data.Systems.Context;

/// <summary>
/// Bảng lưu lịch sử thao tác thêm/sửa/xóa dữ liệu của người dùng trong hệ thống (vc_audit_logs)
/// </summary>
[Table("vc_audit_logs")]
public class VcAuditLogs
{
    [Key]
    [DatabaseGenerated(DatabaseGeneratedOption.Identity)]
    [Column("log_id", TypeName = "int")]
    public int LogId { get; set; } // Khóa chính: ID bản ghi nhật ký chỉnh sửa

    [Column("user_id", TypeName = "int")]
    public int? UserId { get; set; } // Khóa ngoại tới vc_users: ID tài khoản thực hiện thao tác (null nếu tác vụ hệ thống/chưa đăng nhập)

    [Required]
    [Column("action_type", TypeName = "varchar(60)")]
    public string ActionType { get; set; } = string.Empty; // Loại hành động: CREATE, UPDATE, DELETE

    [Column("target_table", TypeName = "varchar(60)")]
    public string? TargetTable { get; set; } // Tên bảng dữ liệu trong CSDL bị tác động (VD: vc_health_checkup_records)

    [Column("target_record_id", TypeName = "int")]
    public int? TargetRecordId { get; set; } // ID bản ghi cụ thể trong bảng đích bị thêm/sửa/xóa

    [Column("old_data", TypeName = "nvarchar(max)")]
    public string? OldData { get; set; } // Dữ liệu JSON các trường trước khi chỉnh sửa hoặc xóa

    [Column("new_data", TypeName = "nvarchar(max)")]
    public string? NewData { get; set; } // Dữ liệu JSON các trường mới tạo hoặc sau khi chỉnh sửa

    [Column("ip_address", TypeName = "varchar(45)")]
    public string? IpAddress { get; set; } // Địa chỉ IP của máy khách thực hiện thao tác

    [Column("created_at", TypeName = "datetime2")]
    public DateTime? CreatedAt { get; set; } = DateTime.Now; // Thời điểm phát sinh thao tác

    [ForeignKey("UserId")]
    public virtual VcUsers? User { get; set; } // Điều hướng: Thông tin tài khoản người thực hiện
}
