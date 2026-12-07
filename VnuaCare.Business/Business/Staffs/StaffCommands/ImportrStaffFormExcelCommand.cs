/**
 * Nghiệp vụ Import danh sách Cán bộ hàng loạt từ Excel (ImportrStaffFormExcelCommand):
 * Kiểm tra phân quyền Quản trị viên, xác thực dữ liệu từng dòng (Họ tên, Mã CB, Email, Khoa/Phòng, chống trùng lặp),
 * tự sinh tên đăng nhập & băm mật khẩu BCrypt, tạo đồng thời tài khoản VcUsers + hồ sơ VcStaffs trong giao dịch (Transaction)
 * để đảm bảo toàn vẹn dữ liệu, cuối cùng làm mới Cache và trả báo cáo kết quả chi tiết.
 */

using MediatR;
using Microsoft.EntityFrameworkCore;
using Serilog;
using VnuaCare.Business.Business.Services;
using VnuaCare.Business.Business.Users;
using VnuaCare.Business.Services;
using VnuaCare.Data.Systems.Context;
using VnuaCare.Data.Systems.DataContext;
using VnuaCare.Shared.ContextAccessor;
using VnuaCare.Shared.Enums;
using VnuaCare.Shared.Utils;

namespace VnuaCare.Business.Business.Staffs.StaffCommands;

/// <summary>
/// Lệnh nhập hàng loạt hồ sơ cán bộ từ danh sách Excel (tự động cấp tài khoản đăng nhập vai trò STAFF)
/// </summary>
public class ImportrStaffFormExcelCommand : IRequest<ImportStaffResultModel>
{
    private const string DefaultImportPassword = "Vnua@123456"; // Mật khẩu mặc định nếu tệp Excel không chỉ định riêng

    public ImportStaffBatchModel Model { get; }

    public ImportrStaffFormExcelCommand(ImportStaffBatchModel model)
    {
        Model = model;
    }

    public class Handler : IRequestHandler<ImportrStaffFormExcelCommand, ImportStaffResultModel>
    {
        private readonly VnuaCareDataContext _dataContext;          // DbContext kết nối CSDL để ghi User & Staff
        private readonly ICacheService _cacheService;              // Dịch vụ quản lý và xóa bộ nhớ đệm (Cache)
        private readonly IContextAccessor _contextAccessor;        // Dịch vụ lấy vai trò người dùng đang đăng nhập
        private readonly IBcryptPasswordHasher _passwordHasher;    // Dịch vụ băm mật khẩu BCrypt an toàn

        public Handler(
            VnuaCareDataContext dataContext,
            ICacheService cacheService,
            Func<IContextAccessor> contextAccessor,
            IBcryptPasswordHasher passwordHasher)
        {
            _dataContext = dataContext;
            _cacheService = cacheService;
            _contextAccessor = contextAccessor();
            _passwordHasher = passwordHasher;
        }

        /// <summary>
        /// Xử lý nhập từng dòng cán bộ trong danh sách: kiểm tra hợp lệ, kiểm tra trùng lặp và lưu trong Transaction
        /// </summary>
        public async Task<ImportStaffResultModel> Handle(ImportrStaffFormExcelCommand request, CancellationToken cancellationToken)
        {
            var result = new ImportStaffResultModel();

            #region Phân quyền
            // Chỉ SUPER_ADMIN hoặc HEALTH_ADMIN mới được phép nhập danh sách cán bộ hàng loạt
            var currentUserRole = _contextAccessor.Role;
            if (currentUserRole != Role.SUPER_ADMIN.ToString() && currentUserRole != Role.HEALTH_ADMIN.ToString())
            {
                throw new UnauthorizedAccessException("Bạn không có quyền thực hiện import danh sách cán bộ (Yêu cầu quyền Quản trị viên).");
            }
            #endregion

            if (request.Model.Staffs == null || request.Model.Staffs.Count == 0)
            {
                result.Errors.Add("Danh sách cán bộ cần nhập trống.");
                return result;
            }

            int index = 0;
            foreach (var staff in request.Model.Staffs)
            {
                index++;
                try
                {
                    #region Kiểm tra tính hợp lệ và trùng lặp từng dòng
                    if (string.IsNullOrWhiteSpace(staff.FullName))
                    {
                        result.TotalFailed++;
                        result.Errors.Add($"Dòng {index}: Họ và tên không được để trống.");
                        continue;
                    }

                    if (string.IsNullOrWhiteSpace(staff.StaffCode))
                    {
                        result.TotalFailed++;
                        result.Errors.Add($"Dòng {index}: Mã cán bộ không được để trống.");
                        continue;
                    }

                    var normalizedCode = staff.StaffCode.Trim().ToUpperInvariant();
                    var normalizedEmail = staff.Email?.Trim().ToLowerInvariant() ?? string.Empty;

                    if (string.IsNullOrWhiteSpace(normalizedEmail) || !ValidationUtils.IsEmail(normalizedEmail))
                    {
                        result.TotalFailed++;
                        result.Errors.Add($"Dòng {index} ({staff.FullName}): Email không hợp lệ.");
                        continue;
                    }

                    // Kiểm tra Khoa/Phòng ban có tồn tại trong hệ thống hay không
                    var deptExists = await _dataContext.VcDepartments
                        .AnyAsync(d => d.DepartmentId == staff.DepartmentId, cancellationToken);
                    if (!deptExists)
                    {
                        result.TotalFailed++;
                        result.Errors.Add($"Dòng {index} ({staff.FullName}): ID Khoa/Phòng ban '{staff.DepartmentId}' không tồn tại.");
                        continue;
                    }

                    // Kiểm tra trùng mã cán bộ
                    var codeExists = await _dataContext.VcStaffs
                        .AnyAsync(s => s.EmployeeCode.ToUpper() == normalizedCode, cancellationToken);
                    if (codeExists)
                    {
                        result.TotalFailed++;
                        result.Errors.Add($"Dòng {index} ({staff.FullName}): Mã cán bộ '{normalizedCode}' đã tồn tại.");
                        continue;
                    }

                    // Tự sinh tên đăng nhập (ưu tiên cột Username nếu có, mặc định lấy theo mã cán bộ viết thường)
                    var username = string.IsNullOrWhiteSpace(staff.Username)
                        ? normalizedCode.ToLowerInvariant()
                        : staff.Username.Trim().ToLowerInvariant();

                    // Kiểm tra trùng tên đăng nhập trên bảng vc_users
                    var usernameExists = await _dataContext.VcUsers
                        .AnyAsync(u => u.Username.ToLower() == username, cancellationToken);
                    if (usernameExists)
                    {
                        result.TotalFailed++;
                        result.Errors.Add($"Dòng {index} ({staff.FullName}): Tên đăng nhập '{username}' đã tồn tại.");
                        continue;
                    }

                    // Kiểm tra trùng địa chỉ Email trên bảng vc_users
                    var emailExists = await _dataContext.VcUsers
                        .AnyAsync(u => u.Email != null && u.Email.ToLower() == normalizedEmail, cancellationToken);
                    if (emailExists)
                    {
                        result.TotalFailed++;
                        result.Errors.Add($"Dòng {index} ({staff.FullName}): Email '{normalizedEmail}' đã tồn tại.");
                        continue;
                    }
                    #endregion

                    #region Tạo đồng thời VcUsers và VcStaffs trong giao dịch (Transaction)
                    var rawPassword = string.IsNullOrWhiteSpace(staff.Password)
                        ? DefaultImportPassword
                        : staff.Password.Trim();

                    await using var transaction = await _dataContext.Database.BeginTransactionAsync(cancellationToken);
                    try
                    {
                        var user = new VcUsers
                        {
                            Username = username,
                            Password = _passwordHasher.HashPassword(rawPassword),
                            FullName = staff.FullName.Trim(),
                            Email = normalizedEmail,
                            Role = Role.STAFF.ToString(),
                            IsActive = true,
                            CreatedAt = DateTime.Now,
                            UpdatedAt = DateTime.Now
                        };
                        await _dataContext.VcUsers.AddAsync(user, cancellationToken);
                        await _dataContext.SaveChangesAsync(cancellationToken);

                        var staffEntity = new VcStaffs
                        {
                            UserId = user.UserId,
                            EmployeeCode = normalizedCode,
                            Gender = string.IsNullOrWhiteSpace(staff.Gender) ? "NAM" : staff.Gender.Trim(),
                            DateOfBirth = staff.DateOfBirth ?? new DateTime(1990, 1, 1),
                            DepartmentId = staff.DepartmentId,
                            JobTitle = staff.JobTitle?.Trim(),
                            AcademicTitle = staff.AcademicTitle?.Trim(),
                            PhoneNumber = staff.PhoneNumber?.Trim(),
                            Address = staff.Adrress?.Trim(),
                            AvatarUrl = staff.AvatarUrl?.Trim()
                        };
                        await _dataContext.VcStaffs.AddAsync(staffEntity, cancellationToken);
                        await _dataContext.SaveChangesAsync(cancellationToken);

                        await transaction.CommitAsync(cancellationToken);
                        result.TotalSuccess++;
                    }
                    catch
                    {
                        // Hoàn tác nếu lỗi khi tạo hồ sơ cán bộ để không để lại bản ghi tài khoản mồ côi
                        await transaction.RollbackAsync(cancellationToken);
                        throw;
                    }
                    #endregion
                }
                catch (Exception ex)
                {
                    result.TotalFailed++;
                    result.Errors.Add($"Dòng {index} ({staff.FullName}): Lỗi xử lý - {ex.Message}");
                    Log.Error(ex, $"Lỗi import cán bộ dòng {index}");
                }
            }

            #region Xóa Cache
            _cacheService.Remove(StaffConstant.BuildCacheKey());
            _cacheService.Remove(UserConstant.BuildCacheKey());
            _cacheService.Remove(VnuaCareCacheConstant.LIST_SELECT);
            #endregion

            Log.Information($"Hoàn tất import cán bộ: Thành công {result.TotalSuccess}, Thất bại {result.TotalFailed}");
            return result;
        }
    }
}
