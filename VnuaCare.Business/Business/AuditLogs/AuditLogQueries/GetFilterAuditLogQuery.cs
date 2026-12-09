/**
 * Nghiệp vụ lọc, tìm kiếm và phân trang danh sách Nhật ký chỉnh sửa dữ liệu (GetFilterAuditLogQuery)
 */

using MediatR;
using Microsoft.EntityFrameworkCore;
using VnuaCare.Data.Systems.DataContext;
using VnuaCare.Shared.ContextAccessor;
using VnuaCare.Shared.Enums;
using VnuaCare.Shared.Utils;

namespace VnuaCare.Business.Business.AuditLogs.AuditLogQueries;

/// <summary>
/// Lấy danh sách lịch sử chỉnh sửa dữ liệu (vc_audit_logs) có lọc đa tiêu chí và phân trang
/// </summary>
public class GetFilterAuditLogQuery : IRequest<PaginationList<AuditLogModel>>
{
    public AuditLogFilterModel Filter { get; set; }

    public GetFilterAuditLogQuery(AuditLogFilterModel filter)
    {
        Filter = filter;
    }

    public class Handler : IRequestHandler<GetFilterAuditLogQuery, PaginationList<AuditLogModel>>
    {
        private readonly VnuaCareReadDataContext _dataContext;
        private readonly IContextAccessor _contextAccessor;

        public Handler(VnuaCareReadDataContext dataContext, Func<IContextAccessor> contextAccessor)
        {
            _dataContext = dataContext;
            _contextAccessor = contextAccessor();
        }

        public async Task<PaginationList<AuditLogModel>> Handle(GetFilterAuditLogQuery request, CancellationToken cancellationToken)
        {
            var filter = request.Filter;
            var currentUserRole = _contextAccessor.Role;

            if (currentUserRole != Role.SUPER_ADMIN.ToString() &&
                currentUserRole != Role.HEALTH_ADMIN.ToString())
            {
                throw new UnauthorizedAccessException("Bạn không có quyền xem nhật ký chỉnh sửa hệ thống.");
            }

            // Truy vấn chỉ đọc trên bảng 
            var query = _dataContext.VcAuditLogs
                .AsNoTracking()
                .AsQueryable();

            // Lọc theo người thực hiện
            if (filter.UserId.HasValue && filter.UserId.Value > 0)
            {
                query = query.Where(x => x.UserId == filter.UserId.Value);
            }

            // Lọc theo loại hành động (CREATE / UPDATE / DELETE)
            if (!string.IsNullOrWhiteSpace(filter.ActionType) && filter.ActionType != "string")
            {
                string action = filter.ActionType.Trim().ToUpper();
                query = query.Where(x => x.ActionType.ToUpper() == action);
            }

            // Lọc theo bảng dữ liệu bị chỉnh sửa
            if (!string.IsNullOrWhiteSpace(filter.TargetTable) && filter.TargetTable != "string")
            {
                string table = filter.TargetTable.Trim().ToLower();
                query = query.Where(x => x.TargetTable != null && x.TargetTable.ToLower() == table);
            }

            // Lọc theo ID bản ghi bị tác động
            if (filter.TargetRecordId.HasValue && filter.TargetRecordId.Value > 0)
            {
                query = query.Where(x => x.TargetRecordId == filter.TargetRecordId.Value);
            }

            // Lọc theo khoảng thời gian phát sinh
            if (filter.FromDate.HasValue)
            {
                query = query.Where(x => x.CreatedAt >= filter.FromDate.Value);
            }

            if (filter.ToDate.HasValue)
            {
                var toDate = filter.ToDate.Value;
                if (toDate.TimeOfDay == TimeSpan.Zero)
                {
                    toDate = toDate.Date.AddDays(1).AddTicks(-1);
                }
                query = query.Where(x => x.CreatedAt <= toDate);
            }

            // Tìm kiếm tự do theo tên đăng nhập, họ tên người sửa, tên bảng, IP, mã bản ghi hoặc nội dung thay đổi
            if (!string.IsNullOrWhiteSpace(filter.TextSearch) && filter.TextSearch != "string")
            {
                string ts = filter.TextSearch.Trim().ToLower();
                bool isNumeric = int.TryParse(ts, out int numericVal);

                query = query.Where(x =>
                    (x.User != null && x.User.Username.ToLower().Contains(ts)) ||
                    (x.User != null && x.User.FullName != null && x.User.FullName.ToLower().Contains(ts)) ||
                    (x.TargetTable != null && x.TargetTable.ToLower().Contains(ts)) ||
                    x.ActionType.ToLower().Contains(ts) ||
                    (x.IpAddress != null && x.IpAddress.ToLower().Contains(ts)) ||
                    (x.OldData != null && x.OldData.ToLower().Contains(ts)) ||
                    (x.NewData != null && x.NewData.ToLower().Contains(ts)) ||
                    (isNumeric && (x.LogId == numericVal || x.TargetRecordId == numericVal)));
            }

            // Chuẩn hóa phân trang
            if (filter.PageSize <= 0) filter.PageSize = 10;
            if (filter.PageNumber <= 0) filter.PageNumber = 1;

            int totalCount = await query.CountAsync(cancellationToken);
            int excludedRows = (filter.PageNumber - 1) * filter.PageSize;

            var listData = await query
                .OrderByDescending(x => x.CreatedAt)
                .ThenByDescending(x => x.LogId)
                .Skip(excludedRows)
                .Take(filter.PageSize)
                .Select(x => new AuditLogModel
                {
                    LogId = x.LogId,
                    UserId = x.UserId,
                    Username = x.User != null ? x.User.Username : null,
                    UserFullName = x.User != null ? x.User.FullName : null,
                    UserRole = x.User != null ? x.User.Role : null,
                    ActionType = x.ActionType,
                    TargetTable = x.TargetTable,
                    TargetRecordId = x.TargetRecordId,
                    OldData = x.OldData,
                    NewData = x.NewData,
                    IpAddress = x.IpAddress,
                    CreatedAt = x.CreatedAt
                })
                .ToListAsync(cancellationToken);

            return new PaginationList<AuditLogModel>
            {
                Data = listData,
                DataCount = listData.Count,
                TotalCount = totalCount,
                PageSize = filter.PageSize,
                PageNumber = filter.PageNumber
            };
        }
    }
}
