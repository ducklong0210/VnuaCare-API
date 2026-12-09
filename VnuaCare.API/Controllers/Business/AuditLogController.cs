/**
 * Controller Tra cứu Nhật ký chỉnh sửa dữ liệu hệ thống (AuditLogs - vc_audit_logs)
 * Phục vụ Quản trị viên kiểm tra lịch sử ai đã thêm/sửa/xóa bản ghi nào và chi tiết thay đổi trước/sau
 */

using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using VnuaCare.Business.Business.AuditLogs;
using VnuaCare.Business.Business.AuditLogs.AuditLogQueries;
using VnuaCare.Shared.Helper;
using VnuaCare.Shared.Utils;

namespace VnuaCare.API.Controllers.Business;

/// <summary>
/// Tra cứu lịch sử chỉnh sửa dữ liệu của người dùng trên toàn hệ thống
/// </summary>
[ApiController]
[Route("api/v1/auditlogs")]
[ApiExplorerSettings(GroupName = "Nhật ký chỉnh sửa")]
[Authorize]
public class AuditLogController : ApiControllerBase
{
    private readonly IMediator _auditMediator;

    public AuditLogController(IMediator mediator)
    {
        _auditMediator = mediator;
    }

    /// <summary>
    /// Lọc, tìm kiếm và phân trang danh sách nhật ký chỉnh sửa dữ liệu
    /// </summary>
    /// <param name="filter">Điều kiện lọc theo người thực hiện, hành động (CREATE/UPDATE/DELETE), bảng dữ liệu, khoảng ngày hoặc từ khóa</param>
    /// <returns>Danh sách nhật ký chỉnh sửa phân trang</returns>
    [HttpPost, Route("filter")]
    [ProducesResponseType(typeof(ResponseObject<PaginationList<AuditLogModel>>), StatusCodes.Status200OK)]
    public async Task<IActionResult> Filter([FromBody] AuditLogFilterModel filter)
    {
        return await ExecuteFuntion(async () =>
        {
            return await _auditMediator.Send(new GetFilterAuditLogQuery(filter));
        });
    }

    /// <summary>
    /// Xem chi tiết một bản ghi nhật ký chỉnh sửa theo ID (kèm dữ liệu JSON trước/sau thay đổi)
    /// </summary>
    /// <param name="id">ID bản ghi nhật ký (logId)</param>
    /// <returns>Chi tiết thao tác chỉnh sửa</returns>
    [HttpGet, Route("{id}")]
    [ProducesResponseType(typeof(ResponseObject<AuditLogModel>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetById([FromRoute] int id)
    {
        return await ExecuteFuntion(async () =>
        {
            return await _auditMediator.Send(new GetAuditLogByIdQuery(id));
        });
    }
}
