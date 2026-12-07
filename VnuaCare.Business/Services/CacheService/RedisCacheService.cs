/**
 * Triển khai dịch vụ bộ nhớ đệm phân tán qua Redis (RedisCacheService):
 * Hỗ trợ cơ chế Cache-Aside an toàn (tự động fallback về SQL Server khi Redis gián đoạn),
 * xử lý đúng tiền tố InstanceName ("VnuaCare_") khi xóa hàng loạt hoặc xóa theo prefix,
 * và cung cấp hàm đo độ trễ (Ping) kiểm tra kết nối Redis thực tế.
 */

using System.Diagnostics;
using System.Text.Json;
using Microsoft.Extensions.Caching.Distributed;
using Microsoft.Extensions.Configuration;
using Serilog;
using StackExchange.Redis;

namespace VnuaCare.Business.Business.Services.CacheService;

/// <summary>
/// Dịch vụ bộ nhớ đệm sử dụng máy chủ Redis (kết hợp IDistributedCache và StackExchange.Redis)
/// </summary>
public class RedisCacheService : ICacheService
{
    private readonly IDistributedCache _distributedCache;   // Dịch vụ Cache phân tán chuẩn của ASP.NET Core
    private readonly IConfiguration _config;                // Cấu hình hệ thống
    private readonly int _timeLive;                         // Thời gian sống mặc định của mỗi bản ghi đệm (giây)
    private readonly string _redisConnectionString;         // Chuỗi kết nối máy chủ Redis (VD: localhost:6379)
    private readonly string _instanceName;                  // Tiền tố không gian tên ứng dụng trên Redis (VD: VnuaCare_)

    public RedisCacheService(IDistributedCache distributedCache, IConfiguration config)
    {
        _config = config;
        _distributedCache = distributedCache;

        if (!int.TryParse(_config["RedisSettings:TimeLiveSeconds"] ?? _config["redis:timeLive"], out _timeLive) || _timeLive <= 0)
        {
            _timeLive = 300;
        }

        _redisConnectionString =
            _config["RedisSettings:Configuration"]
            ?? _config.GetConnectionString("Redis")
            ?? _config["redis:configuration"]
            ?? "localhost:6379";

        _instanceName = _config["RedisSettings:InstanceName"] ?? "VnuaCare_";
    }

    private bool IsCacheEnabled => string.Equals(_config["AppSettings:EnableCache"], "true", StringComparison.OrdinalIgnoreCase);

    /// <summary>
    /// Tạo cấu hình kết nối StackExchange.Redis với thời gian chờ ngắn (1.5s) để không làm treo API nếu Redis tắt
    /// </summary>
    private ConfigurationOptions BuildRedisOptions()
    {
        var options = ConfigurationOptions.Parse(_redisConnectionString);
        options.ConnectTimeout = 1500;
        options.SyncTimeout = 1500;
        options.AbortOnConnectFail = false;
        return options;
    }

    /// <summary>
    /// Đọc trực tiếp giá trị từ Redis theo khóa (chỉ đọc, không ghi đè "null" vào Redis nếu không tìm thấy)
    /// </summary>
    public async Task<TItem?> GetAsync<TItem>(string key)
    {
        if (!IsCacheEnabled)
        {
            return default;
        }

        try
        {
            var itemString = await _distributedCache.GetStringAsync(key);
            if (string.IsNullOrEmpty(itemString))
            {
                return default;
            }
            return JsonSerializer.Deserialize<TItem>(itemString);
        }
        catch (Exception ex)
        {
            Log.Error($"[RedisCache] Lỗi khi đọc khóa '{key}': {ex.Message}");
            return default;
        }
    }

    public async Task<TItem> GetOrCreate<TItem>(string key, Func<Task<TItem>> createItem,
        DistributedCacheEntryOptions? options = null)
    {
        if (!IsCacheEnabled)
        {
            return await createItem();
        }

        TItem? cacheEntry;
        try
        {
            var itemString = await _distributedCache.GetStringAsync(key);
            if (string.IsNullOrEmpty(itemString))
            {
                options ??= new DistributedCacheEntryOptions().SetSlidingExpiration(TimeSpan.FromSeconds(_timeLive));
                cacheEntry = await createItem();
                var serialized = JsonSerializer.Serialize(cacheEntry);
                await _distributedCache.SetStringAsync(key, serialized, options);
            }
            else
            {
                cacheEntry = JsonSerializer.Deserialize<TItem>(itemString);
            }
        }
        catch (Exception ex)
        {
            Log.Error($"[RedisCache] Lỗi khi đọc/ghi khóa '{key}', tự động chuyển về truy vấn CSDL: {ex.Message}");
            cacheEntry = await createItem();
        }

        return cacheEntry!;
    }

    public async Task<TItem> GetOrCreate<TItem>(string key, Func<TItem> createItem,
        DistributedCacheEntryOptions? options = null)
    {
        if (!IsCacheEnabled)
        {
            return createItem();
        }

        TItem? cacheEntry;
        try
        {
            var itemString = await _distributedCache.GetStringAsync(key);
            if (string.IsNullOrEmpty(itemString))
            {
                options ??= new DistributedCacheEntryOptions().SetSlidingExpiration(TimeSpan.FromSeconds(_timeLive));
                cacheEntry = createItem();
                var serialized = JsonSerializer.Serialize(cacheEntry);
                await _distributedCache.SetStringAsync(key, serialized, options);
            }
            else
            {
                cacheEntry = JsonSerializer.Deserialize<TItem>(itemString);
            }
        }
        catch (Exception ex)
        {
            Log.Error($"[RedisCache] Lỗi khi đọc/ghi khóa '{key}', tự động chuyển về truy vấn CSDL: {ex.Message}");
            cacheEntry = createItem();
        }

        return cacheEntry!;
    }

    public async Task Set<TItem>(string key, Func<Task<TItem>> createItem,
        DistributedCacheEntryOptions? options = null)
    {
        if (!IsCacheEnabled) return;

        try
        {
            options ??= new DistributedCacheEntryOptions().SetSlidingExpiration(TimeSpan.FromSeconds(_timeLive));
            var cacheEntry = await createItem();
            var serialized = JsonSerializer.Serialize(cacheEntry);
            await _distributedCache.SetStringAsync(key, serialized, options);
        }
        catch (Exception ex)
        {
            Log.Error($"[RedisCache] Lỗi khi ghi khóa '{key}': {ex.Message}");
        }
    }

    public async Task Set<TItem>(string key, Func<TItem> createItem, DistributedCacheEntryOptions? options = null)
    {
        if (!IsCacheEnabled) return;

        try
        {
            options ??= new DistributedCacheEntryOptions().SetSlidingExpiration(TimeSpan.FromSeconds(_timeLive));
            var cacheEntry = createItem();
            var serialized = JsonSerializer.Serialize(cacheEntry);
            await _distributedCache.SetStringAsync(key, serialized, options);
        }
        catch (Exception ex)
        {
            Log.Error($"[RedisCache] Lỗi khi ghi khóa '{key}': {ex.Message}");
        }
    }

    public async Task Set<TItem>(string key, TItem createItem, DistributedCacheEntryOptions? options = null)
    {
        if (!IsCacheEnabled) return;

        try
        {
            options ??= new DistributedCacheEntryOptions().SetSlidingExpiration(TimeSpan.FromSeconds(_timeLive));
            var serialized = JsonSerializer.Serialize(createItem);
            await _distributedCache.SetStringAsync(key, serialized, options);
        }
        catch (Exception ex)
        {
            Log.Error($"[RedisCache] Lỗi khi ghi khóa '{key}': {ex.Message}");
        }
    }

    public void Remove(string key)
    {
        if (!IsCacheEnabled) return;

        try
        {
            _distributedCache.Remove(key);
        }
        catch (Exception ex)
        {
            Log.Error($"[RedisCache] Lỗi khi xóa khóa '{key}': {ex.Message}");
        }
    }

    public void RemoveAll()
    {
        _ = ClearAllAsync().GetAwaiter().GetResult();
    }

    public void RemoveAllWithPrefix(string prefix)
    {
        _ = ClearByPrefixAsync(prefix).GetAwaiter().GetResult();
    }

    /// <summary>
    /// Xóa toàn bộ khóa thuộc phạm vi ứng dụng VnuaCare ("VnuaCare_*") trên Redis mà không ảnh hưởng dự án khác dùng chung Redis
    /// </summary>
    public async Task<int> ClearAllAsync()
    {
        if (!IsCacheEnabled || string.IsNullOrWhiteSpace(_redisConnectionString))
        {
            return 0;
        }

        try
        {
            using var redis = await ConnectionMultiplexer.ConnectAsync(BuildRedisOptions());
            var endpoints = redis.GetEndPoints();
            var server = redis.GetServer(endpoints.First());
            var db = redis.GetDatabase();

            // Chỉ quét và xóa các khóa mang đúng tiền tố InstanceName ("VnuaCare_*") thay vì Flush cả DB Redis
            var pattern = $"{_instanceName}*";
            var keys = server.Keys(pattern: pattern).ToArray();
            if (keys.Length == 0)
            {
                return 0;
            }

            var deleted = await db.KeyDeleteAsync(keys);
            Log.Information($"[RedisCache] Đã xóa toàn bộ {deleted} khóa theo mẫu '{pattern}'.");
            return (int)deleted;
        }
        catch (Exception ex)
        {
            Log.Error($"[RedisCache] Lỗi khi xóa toàn bộ cache: {ex.Message}");
            throw new InvalidOperationException($"Không thể kết nối máy chủ Redis ({_redisConnectionString}): {ex.Message}");
        }
    }

    /// <summary>
    /// Xóa toàn bộ khóa bắt đầu bằng tiền tố phân hệ (tự động ghép đúng InstanceName "VnuaCare_" để tránh lỗi nhân đôi tiền tố)
    /// </summary>
    public async Task<int> ClearByPrefixAsync(string prefix)
    {
        if (!IsCacheEnabled || string.IsNullOrWhiteSpace(prefix) || string.IsNullOrWhiteSpace(_redisConnectionString))
        {
            return 0;
        }

        try
        {
            using var redis = await ConnectionMultiplexer.ConnectAsync(BuildRedisOptions());
            var endpoints = redis.GetEndPoints();
            var server = redis.GetServer(endpoints.First());
            var db = redis.GetDatabase();

            var normalizedPrefix = prefix.Trim();
            var pattern = normalizedPrefix.StartsWith(_instanceName, StringComparison.OrdinalIgnoreCase)
                ? $"{normalizedPrefix}*"
                : $"{_instanceName}{normalizedPrefix}*";

            var keys = server.Keys(pattern: pattern).ToArray();
            if (keys.Length == 0)
            {
                return 0;
            }

            var deleted = await db.KeyDeleteAsync(keys);
            Log.Information($"[RedisCache] Đã xóa {deleted} khóa theo mẫu '{pattern}'.");
            return (int)deleted;
        }
        catch (Exception ex)
        {
            Log.Error($"[RedisCache] Lỗi khi xóa cache theo tiền tố '{prefix}': {ex.Message}");
            throw new InvalidOperationException($"Không thể kết nối máy chủ Redis ({_redisConnectionString}): {ex.Message}");
        }
    }

    /// <summary>
    /// Kiểm tra kết nối trực tiếp tới máy chủ Redis (Ping), đo độ trễ và đếm số khóa thuộc VnuaCare
    /// </summary>
    public async Task<CacheStatusModel> GetStatusAsync()
    {
        if (!IsCacheEnabled)
        {
            return new CacheStatusModel
            {
                Enabled = false,
                Provider = "Redis",
                IsConnected = false,
                TimeLiveSeconds = _timeLive,
                Message = "Bộ nhớ đệm đang bị tắt trong cấu hình (AppSettings:EnableCache = false)."
            };
        }

        var sw = Stopwatch.StartNew();
        try
        {
            using var redis = await ConnectionMultiplexer.ConnectAsync(BuildRedisOptions());
            var db = redis.GetDatabase();
            var pingTime = await db.PingAsync();

            var endpoints = redis.GetEndPoints();
            var server = redis.GetServer(endpoints.First());
            var keys = server.Keys(pattern: $"{_instanceName}*")
                .Select(k => k.ToString())
                .OrderBy(k => k, StringComparer.OrdinalIgnoreCase)
                .ToList();

            sw.Stop();

            return new CacheStatusModel
            {
                Enabled = true,
                Provider = "Redis",
                IsConnected = true,
                LatencyMs = (long)Math.Round(pingTime.TotalMilliseconds),
                TotalKeys = keys.Count,
                TimeLiveSeconds = _timeLive,
                SampleKeys = keys.Take(20).Select(k => k.StartsWith(_instanceName) ? k[_instanceName.Length..] : k).ToList(),
                Message = $"Kết nối máy chủ Redis ({_redisConnectionString}) thành công."
            };
        }
        catch (Exception ex)
        {
            sw.Stop();
            Log.Warning($"[RedisCache] Kiểm tra kết nối Redis thất bại: {ex.Message}");
            return new CacheStatusModel
            {
                Enabled = true,
                Provider = "Redis",
                IsConnected = false,
                LatencyMs = sw.ElapsedMilliseconds,
                TotalKeys = 0,
                TimeLiveSeconds = _timeLive,
                Message = $"Không thể kết nối Redis ({_redisConnectionString}). Hệ thống đang tự động đọc trực tiếp từ SQL Server."
            };
        }
    }
}
