/**
 * Controller Quản trị Bộ nhớ đệm (CacheController):
 * Cho phép Quản trị viên (SUPER_ADMIN / HEALTH_ADMIN) theo dõi trạng thái hoạt động của Cache (In-Memory / Redis),
 * xem danh sách khóa đang lưu và chủ động làm mới dữ liệu theo từng phân hệ (prefix) hoặc toàn hệ thống.
 */

using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using VnuaCare.Business.Business.Services;
using VnuaCare.Shared.Helper;
using VnuaCare.Shared.Utils;

namespace VnuaCare.API.Controllers;

/// <summary>
/// Quản lý và làm mới bộ nhớ đệm (Cache Service) của hệ thống VnuaCare
/// </summary>
[ApiController]
[Route("api/v1/cache")]
[ApiExplorerSettings(GroupName = "Quản trị Hệ thống & Bộ nhớ đệm")]
[Authorize(Roles = "SUPER_ADMIN,HEALTH_ADMIN")]
public class CacheController : ApiControllerBase
{
    private readonly ICacheService _cacheService; // Dịch vụ bộ nhớ đệm (hỗ trợ cả In-Memory và Redis theo cấu hình)

    public CacheController(ICacheService cacheService)
    {
        _cacheService = cacheService;
    }

    /// <summary>
    /// Kiểm tra trạng thái bộ nhớ đệm (loại Cache, kết nối Online/Offline, độ trễ ms, số khóa đang lưu)
    /// </summary>
    /// <returns>Thông tin trạng thái hiện tại của hệ thống Cache</returns>
    [HttpGet, Route("status")]
    [ProducesResponseType(typeof(ResponseObject<CacheStatusModel>), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetStatus()
    {
        return await ExecuteFuntion(async () =>
        {
            return await _cacheService.GetStatusAsync();
        });
    }

    /// <summary>
    /// Xóa toàn bộ dữ liệu đang lưu trong bộ nhớ đệm của VnuaCare
    /// </summary>
    /// <returns>Số lượng khóa bộ nhớ đệm đã được xóa</returns>
    [HttpPost, Route("clean-all")]
    [ProducesResponseType(typeof(ResponseObject<object>), StatusCodes.Status200OK)]
    public async Task<IActionResult> CleanAllCache()
    {
        return await ExecuteFuntion(async () =>
        {
            var removedCount = await _cacheService.ClearAllAsync();
            return new
            {
                removedCount,
                message = $"Đã xóa toàn bộ bộ nhớ đệm ({removedCount} khóa)."
            };
        });
    }

    /// <summary>
    /// Xóa tất cả bản ghi bộ nhớ đệm bắt đầu bằng tiền tố phân hệ (VD: lab-tests, lab-indicators, staffs, healthcheckuprecord...)
    /// </summary>
    /// <param name="prefix">Tiền tố khóa cần xóa</param>
    /// <returns>Số lượng khóa đã được xóa theo tiền tố</returns>
    [HttpPost, Route("clean-by-prefix")]
    [ProducesResponseType(typeof(ResponseObject<object>), StatusCodes.Status200OK)]
    public async Task<IActionResult> CleanCacheByPrefix([FromQuery] string prefix)
    {
        return await ExecuteFuntion(async () =>
        {
            if (string.IsNullOrWhiteSpace(prefix))
            {
                throw new ArgumentException("Tiền tố khóa (prefix) không được để trống.");
            }

            var removedCount = await _cacheService.ClearByPrefixAsync(prefix.Trim());
            return new
            {
                prefix = prefix.Trim(),
                removedCount,
                message = $"Đã xóa {removedCount} khóa bộ nhớ đệm có tiền tố '{prefix.Trim()}'."
            };
        });
    }
}
