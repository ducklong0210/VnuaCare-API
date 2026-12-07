/**
 * Nghiệp vụ lấy danh sách Tài khoản người dùng dạng danh mục chọn (Combobox / Dropdown)
 * Hỗ trợ lưu bộ nhớ đệm Cache và lọc theo Vai trò (Role), Trạng thái hoạt động nếu cần.
 */

using MediatR;
using Microsoft.EntityFrameworkCore;
using VnuaCare.Business.Business.Services;
using VnuaCare.Data.Systems.DataContext;
using VnuaCare.Shared.ContextAccessor;
using VnuaCare.Shared.Enums;

namespace VnuaCare.Business.Business.Users.UserQueries;

/// <summary>
/// Query lấy danh sách ngắn gọn các Tài khoản người dùng phục vụ dropdown/select trên giao diện
/// </summary>
public class GetComboxUserQuery : IRequest<List<UserSelectModel>>
{
    /// <summary>
    /// Vai trò người dùng cần lọc (SUPER_ADMIN, HEALTH_ADMIN, STAFF, DOCTOR) - Tùy chọn
    /// </summary>
    public string? Role { get; set; }

    /// <summary>
    /// Trạng thái hoạt động của tài khoản (Mặc định: true)
    /// </summary>
    public bool? IsActive { get; set; }

    public GetComboxUserQuery(string? role = null, bool? isActive = true)
    {
        Role = role;
        IsActive = isActive;
    }

    public class Handler : IRequestHandler<GetComboxUserQuery, List<UserSelectModel>>
    {
        private readonly VnuaCareReadDataContext _dataContext;    // DbContext Đọc để tối ưu hiệu năng
        private readonly ICacheService _cacheService;            // Dịch vụ Cache
        private readonly IContextAccessor _contextAccessor;      // Dịch vụ lấy vai trò người dùng đang đăng nhập

        public Handler(VnuaCareReadDataContext dataContext, ICacheService cacheService, Func<IContextAccessor> contextAccessor)
        {
            _dataContext = dataContext;
            _cacheService = cacheService;
            _contextAccessor = contextAccessor();
        }

        public async Task<List<UserSelectModel>> Handle(GetComboxUserQuery request, CancellationToken cancellationToken)
        {
            // Phân quyền: Chỉ Quản trị hệ thống (SUPER_ADMIN) hoặc Quản trị y tế (HEALTH_ADMIN) mới được xem danh mục tài khoản
            var currentUserRole = _contextAccessor.Role;
            if (currentUserRole != VnuaCare.Shared.Enums.Role.SUPER_ADMIN.ToString() &&
                currentUserRole != VnuaCare.Shared.Enums.Role.HEALTH_ADMIN.ToString())
            {
                throw new UnauthorizedAccessException("Bạn không có quyền xem danh sách tài khoản hệ thống.");
            }
            string cacheKey = UserConstant.BuildCacheKey(
                $"role-{(string.IsNullOrWhiteSpace(request.Role) ? "all" : request.Role.Trim())}-active-{(request.IsActive.HasValue ? request.IsActive.Value.ToString() : "all")}");

            var result = await _cacheService.GetOrCreate<List<UserSelectModel>>(cacheKey, async () =>
            {
                var query = _dataContext.VcUsers.AsNoTracking();

                if (request.IsActive.HasValue)
                {
                    query = query.Where(x => x.IsActive == request.IsActive.Value);
                }

                if (!string.IsNullOrWhiteSpace(request.Role))
                {
                    var roleFilter = request.Role.Trim();
                    query = query.Where(x => x.Role == roleFilter);
                }

                var userList = await query
                    .OrderBy(x => x.Username)
                    .Select(x => new UserSelectModel
                    {
                        UserId = x.UserId,
                        Username = x.Username,
                        FullName = x.FullName,
                        Email = x.Email,
                        Role = x.Role,
                        IsActive = x.IsActive
                    })
                    .ToListAsync(cancellationToken);

                return userList;
            });

            return result ?? new List<UserSelectModel>();
        }
    }
}
