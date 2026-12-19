/**
 * Hằng số khóa bộ nhớ đệm (Cache Key) của Phân hệ Nhật ký gửi Email (EmailLogs)
 */

using VnuaCare.Shared.Enums;

namespace VnuaCare.Business.Business.EmailLogs;

/// <summary>
/// Định nghĩa tiền tố và hàm sinh khóa Cache cho danh sách và chi tiết Nhật ký gửi Email
/// </summary>
public class EmailLogConstant
{
    public const string CachePrefix = "email-logs";                                // Tiền tố khóa cache của phân hệ EmailLogs
    public const string SelectItemCacheSubfix = VnuaCareCacheConstant.LIST_SELECT; // Hậu tố khóa cache cho danh sách tổng hợp

    /// <summary>
    /// Tạo khóa cache theo ID bản ghi cụ thể hoặc khóa danh sách nếu để trống
    /// </summary>
    public static string BuildCacheKey(string id = "")
    {
        if (string.IsNullOrEmpty(id))
        {
            return $"{CachePrefix}-{SelectItemCacheSubfix}";
        }
        else
        {
            return $"{CachePrefix}-{id}";
        }
    }
}
