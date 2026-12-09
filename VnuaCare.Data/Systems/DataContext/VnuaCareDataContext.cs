/**
 * DbContext Ghi: Quản lý lưu trữ, thêm, sửa, xóa dữ liệu vào CSDL SQL Server
 */

using Microsoft.EntityFrameworkCore;
using VnuaCare.Data.Systems.Context;
using VnuaCare.Shared.ContextAccessor;

namespace VnuaCare.Data.Systems.DataContext;

/// <summary>
/// DbContext chính dùng cho các tác vụ ghi dữ liệu (Commands) của hệ thống V-Care Health
/// </summary>
public class VnuaCareDataContext : DbContext
{
    private readonly IContextAccessor? _contextAccessor;

    public VnuaCareDataContext(
        DbContextOptions<VnuaCareDataContext> options,
        Func<IContextAccessor> contextAccessorFactory) : base(options)
    {
        _contextAccessor = contextAccessorFactory?.Invoke();
    }

    public DbSet<VcUsers> VcUsers { get; set; }                // Quản lý bảng tài khoản người dùng đăng nhập
    public DbSet<VcStaffs> VcStaffs { get; set; }              // Quản lý bảng hồ sơ cán bộ Học viện Nông nghiệp
    public DbSet<VcDoctors> VcDoctors { get; set; }            // Quản lý bảng hồ sơ bác sĩ BVĐK MEDLATEC
    public DbSet<VcDepartments> VcDepartments { get; set; }    // Quản lý bảng danh mục Khoa / Phòng ban
    public DbSet<VcSpecialties> VcSpecialties { get; set; }    // Quản lý bảng danh mục Chuyên khoa y tế
    public DbSet<VcHealthCheckupRecords> VcHealthCheckupRecords { get; set; }
    public DbSet<VcInternalMedicineExams> VcInternalMedicineExams { get; set; }
    public DbSet<VcVitalSigns> VcVitalSigns { get; set; }                      // Quản lý bảng chỉ số sinh tồn và thể lực (vc_vital_signs)
    public DbSet<VcSpecialistExams> VcSpecialistExams { get; set; }            // Quản lý bảng khám các chuyên khoa lâm sàng lẻ (vc_specialist_exams)
    public DbSet<VcDiagnosticReports> VcDiagnosticReports { get; set; }        // Quản lý bảng kết quả chẩn đoán hình ảnh (vc_diagnostic_reports)
    public DbSet<VcEmailLogs> VcEmailLogs { get; set; }                        // Quản lý bảng nhật ký gửi email thông báo (vc_email_logs)
    public DbSet<VcAuditLogs> VcAuditLogs { get; set; }                        // Quản lý bảng nhật ký chỉnh sửa dữ liệu hệ thống (vc_audit_logs)
    public DbSet<VcLabIndicatorCatalog> VcLabIndicatorCatalog { get; set; }    // Quản lý danh mục chỉ số xét nghiệm (vc_lab_indicator_catalog)
    public DbSet<VcLabTestOrders> VcLabTestOrders { get; set; }                // Quản lý phiếu chỉ định xét nghiệm (vc_lab_test_orders)
    public DbSet<VcLabTestResults> VcLabTestResults { get; set; }              // Quản lý kết quả chỉ số xét nghiệm (vc_lab_test_results)
    public DbSet<VcCheckupCampaigns> VcCheckupCampaigns { get; set; }
    public DbSet<VcCampaignRegistrations> VcCampaignRegistrations { get; set; }
}
