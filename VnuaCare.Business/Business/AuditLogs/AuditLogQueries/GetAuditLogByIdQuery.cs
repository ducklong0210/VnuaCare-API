/**
 * Nghiệp vụ lấy chi tiết một bản ghi Nhật ký chỉnh sửa dữ liệu theo ID (GetAuditLogByIdQuery)
 */

using MediatR;
using Microsoft.EntityFrameworkCore;
using VnuaCare.Data.Systems.DataContext;
using VnuaCare.Shared.ContextAccessor;
using VnuaCare.Shared.Enums;

namespace VnuaCare.Business.Business.AuditLogs.AuditLogQueries;

/// <summary>
/// Query lấy chi tiết bản ghi nhật ký chỉnh sửa (kèm toàn bộ JSON OldData / NewData và người thực hiện)
/// </summary>
public class GetAuditLogByIdQuery : IRequest<AuditLogModel>
{
    public int Id { get; set; }

    public GetAuditLogByIdQuery(int id)
    {
        Id = id;
    }

    public class Handler : IRequestHandler<GetAuditLogByIdQuery, AuditLogModel>
    {
        private readonly VnuaCareReadDataContext _dataContext;
        private readonly IContextAccessor _contextAccessor;

        public Handler(VnuaCareReadDataContext dataContext, Func<IContextAccessor> contextAccessor)
        {
            _dataContext = dataContext;
            _contextAccessor = contextAccessor();
        }

        public async Task<AuditLogModel> Handle(GetAuditLogByIdQuery request, CancellationToken cancellationToken)
        {
            var currentUserRole = _contextAccessor.Role;
            if (currentUserRole != Role.SUPER_ADMIN.ToString() &&
                currentUserRole != Role.HEALTH_ADMIN.ToString())
            {
                throw new UnauthorizedAccessException("Bạn không có quyền xem chi tiết nhật ký chỉnh sửa hệ thống.");
            }

            var log = await _dataContext.VcAuditLogs
                .AsNoTracking()
                .Where(x => x.LogId == request.Id)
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
                .FirstOrDefaultAsync(cancellationToken);

            if (log == null)
            {
                throw new ArgumentException($"Không tìm thấy bản ghi nhật ký chỉnh sửa với ID: {request.Id}");
            }

            return log;
        }
    }
}
