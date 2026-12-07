/**
 * Giao diện dịch vụ bộ nhớ đệm (Cache Service) hỗ trợ cả In-Memory (RAM nội bộ) và Redis phân tán
 */

using Microsoft.Extensions.Caching.Distributed;

namespace VnuaCare.Business.Business.Services;

/// <summary>
/// DTO phản ánh trạng thái vận hành hiện tại của hệ thống bộ nhớ đệm (Cache)
/// </summary>
public record CacheStatusModel
{
    public bool Enabled { get; init; }                                // Trạng thái bật/tắt Cache theo cấu hình AppSettings:EnableCache
    public string Provider { get; init; } = "InMemory";               // Loại bộ nhớ đệm đang dùng (InMemory hoặc Redis)
    public bool IsConnected { get; init; }                            // Trạng thái kết nối (true: hoạt động bình thường, false: mất kết nối)
    public long? LatencyMs { get; init; }                             // Độ trễ kiểm tra kết nối tính bằng mili-giây (ms)
    public int TotalKeys { get; init; }                               // Tổng số khóa dữ liệu đang lưu trong phạm vi VnuaCare
    public int TimeLiveSeconds { get; init; }                         // Thời gian sống mặc định của mỗi bản ghi đệm (TTL - giây)
    public List<string> SampleKeys { get; init; } = new();            // Danh sách tối đa 20 khóa mẫu đang lưu để quản trị viên kiểm tra trực quan
    public string Message { get; init; } = string.Empty;              // Thông điệp mô tả trạng thái kết nối chi tiết
}

/// <summary>
/// Giao diện chuẩn hóa các thao tác tương tác với hệ thống bộ nhớ đệm Cache
/// </summary>
public interface ICacheService
{
    /// <summary>
    /// Đọc trực tiếp dữ liệu từ cache theo khóa (chỉ đọc, không tự ghi giá trị mặc định nếu không tìm thấy)
    /// </summary>
    Task<TItem?> GetAsync<TItem>(string cacheKey);

    /// <summary>
    /// Lấy dữ liệu từ cache hoặc tự động gọi hàm tạo mới bất đồng bộ nếu chưa có
    /// </summary>
    Task<TItem> GetOrCreate<TItem>(string cacheKey, Func<Task<TItem>> createItemFunc,
        DistributedCacheEntryOptions? options = null);

    /// <summary>
    /// Lấy dữ liệu từ cache hoặc tự động gọi hàm tạo mới đồng bộ nếu chưa có
    /// </summary>
    Task<TItem> GetOrCreate<TItem>(string cacheKey, Func<TItem> createItemFunc,
        DistributedCacheEntryOptions? options = null);

    /// <summary>
    /// Ghi dữ liệu vào cache từ hàm bất đồng bộ
    /// </summary>
    Task Set<TItem>(string cacheKey, Func<Task<TItem>> createItemFunc, DistributedCacheEntryOptions? options = null);

    /// <summary>
    /// Ghi dữ liệu vào cache từ hàm đồng bộ
    /// </summary>
    Task Set<TItem>(string cacheKey, Func<TItem> createItemFunc, DistributedCacheEntryOptions? options = null);

    /// <summary>
    /// Ghi trực tiếp một đối tượng dữ liệu vào cache
    /// </summary>
    Task Set<TItem>(string cacheKey, TItem createItem, DistributedCacheEntryOptions? options = null);

    /// <summary>
    /// Xóa một bản ghi cache theo khóa
    /// </summary>
    void Remove(string cacheKey);

    /// <summary>
    /// Xóa toàn bộ dữ liệu trong cache (đồng bộ)
    /// </summary>
    void RemoveAll();

    /// <summary>
    /// Xóa tất cả các bản ghi cache có tiền tố khớp với prefix (đồng bộ)
    /// </summary>
    void RemoveAllWithPrefix(string prefix);

    /// <summary>
    /// Xóa toàn bộ dữ liệu trong cache bất đồng bộ và trả về số lượng khóa đã xóa
    /// </summary>
    Task<int> ClearAllAsync();

    /// <summary>
    /// Xóa tất cả các bản ghi cache theo tiền tố bất đồng bộ và trả về số lượng khóa đã xóa
    /// </summary>
    Task<int> ClearByPrefixAsync(string prefix);

    /// <summary>
    /// Kiểm tra tình trạng kết nối, độ trễ và thống kê số khóa hiện có trong bộ nhớ đệm
    /// </summary>
    Task<CacheStatusModel> GetStatusAsync();
}
