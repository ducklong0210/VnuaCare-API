/**
 * Triển khai dịch vụ bộ nhớ đệm trong RAM nội bộ (InMemoryCacheService):
 * Hỗ trợ cơ chế Cache-Aside an toàn luồng (SemaphoreSlim theo từng khóa), theo dõi danh sách khóa đang hoạt động
 * để cho phép kiểm tra trạng thái, xóa toàn bộ hoặc xóa theo tiền tố phân hệ (prefix) ngay lập tức.
 */

using System.Collections.Concurrent;
using System.Diagnostics;
using Microsoft.Extensions.Caching.Distributed;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Serilog;

namespace VnuaCare.Business.Business.Services.CacheService;

/// <summary>
/// Dịch vụ bộ nhớ đệm lưu trực tiếp trong RAM của tiến trình API (đăng ký dạng Singleton)
/// </summary>
public class InMemoryCacheService : ICacheService
{
    private readonly MemoryCache _cache;                                                      // Kho lưu trữ dữ liệu đệm trong RAM
    private readonly ConcurrentDictionary<string, SemaphoreSlim> _locks = new();              // Khóa chống truy vấn trùng lặp cùng 1 key (Cache Stampede)
    private readonly ConcurrentDictionary<string, byte> _trackedKeys = new();                 // Danh sách theo dõi các khóa đang còn trong RAM
    private readonly IConfiguration _config;                                                  // Cấu hình hệ thống (AppSettings, RedisSettings)
    private readonly int _timeLive;                                                           // Thời gian sống mặc định của mỗi bản ghi (giây)

    public InMemoryCacheService(IConfiguration config)
    {
        _config = config;
        _cache = new MemoryCache(new MemoryCacheOptions());

        // Đọc thời gian sống (TTL) từ cấu hình, mặc định 300 giây (5 phút)
        if (!int.TryParse(_config["RedisSettings:TimeLiveSeconds"] ?? _config["redis:timeLive"], out _timeLive) || _timeLive <= 0)
        {
            _timeLive = 300;
        }
    }

    private bool IsCacheEnabled => string.Equals(_config["AppSettings:EnableCache"], "true", StringComparison.OrdinalIgnoreCase);

    /// <summary>
    /// Tạo cấu hình thời gian hết hạn cho mục lưu trong RAM kèm callback tự gỡ khóa khi hết hạn
    /// </summary>
    private MemoryCacheEntryOptions BuildEntryOptions(string key)
    {
        var options = new MemoryCacheEntryOptions
        {
            AbsoluteExpirationRelativeToNow = TimeSpan.FromMinutes(60),
            SlidingExpiration = TimeSpan.FromSeconds(_timeLive),
            Priority = CacheItemPriority.High
        };

        options.RegisterPostEvictionCallback((evictedKey, _, _, _) =>
        {
            if (evictedKey is string keyStr)
            {
                _trackedKeys.TryRemove(keyStr, out _);
            }
        });

        return options;
    }

    /// <summary>
    /// Đọc trực tiếp giá trị từ bộ nhớ đệm RAM (chỉ đọc, trả về default nếu chưa có khóa)
    /// </summary>
    public Task<TItem?> GetAsync<TItem>(string key)
    {
        if (!IsCacheEnabled)
        {
            return Task.FromResult<TItem?>(default);
        }

        if (_cache.TryGetValue(key, out TItem? cacheEntry))
        {
            return Task.FromResult<TItem?>(cacheEntry);
        }

        return Task.FromResult<TItem?>(default);
    }

    public async Task<TItem> GetOrCreate<TItem>(string key, Func<Task<TItem>> createItem,
        DistributedCacheEntryOptions? options = null)
    {
        if (!IsCacheEnabled)
        {
            return await createItem();
        }

        if (_cache.TryGetValue(key, out TItem? cacheEntry) && cacheEntry is not null)
        {
            return cacheEntry;
        }

        var myLock = _locks.GetOrAdd(key, _ => new SemaphoreSlim(1, 1));
        await myLock.WaitAsync();
        try
        {
            if (!_cache.TryGetValue(key, out cacheEntry) || cacheEntry is null)
            {
                cacheEntry = await createItem();
                if (cacheEntry is not null)
                {
                    _cache.Set(key, cacheEntry, BuildEntryOptions(key));
                    _trackedKeys.TryAdd(key, 0);
                }
            }
        }
        finally
        {
            myLock.Release();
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

        if (_cache.TryGetValue(key, out TItem? cacheEntry) && cacheEntry is not null)
        {
            return cacheEntry;
        }

        var myLock = _locks.GetOrAdd(key, _ => new SemaphoreSlim(1, 1));
        await myLock.WaitAsync();
        try
        {
            if (!_cache.TryGetValue(key, out cacheEntry) || cacheEntry is null)
            {
                cacheEntry = createItem();
                if (cacheEntry is not null)
                {
                    _cache.Set(key, cacheEntry, BuildEntryOptions(key));
                    _trackedKeys.TryAdd(key, 0);
                }
            }
        }
        finally
        {
            myLock.Release();
        }

        return cacheEntry!;
    }

    public async Task Set<TItem>(string key, Func<Task<TItem>> createItem, DistributedCacheEntryOptions? options = null)
    {
        if (!IsCacheEnabled) return;

        try
        {
            var myLock = _locks.GetOrAdd(key, _ => new SemaphoreSlim(1, 1));
            await myLock.WaitAsync();
            try
            {
                var cacheEntry = await createItem();
                if (cacheEntry is not null)
                {
                    _cache.Set(key, cacheEntry, BuildEntryOptions(key));
                    _trackedKeys.TryAdd(key, 0);
                }
            }
            finally
            {
                myLock.Release();
            }
        }
        catch (Exception ex)
        {
            Log.Error($"Có lỗi xảy ra khi ghi dữ liệu vào InMemory Cache: {ex.Message}");
        }
    }

    public async Task Set<TItem>(string key, Func<TItem> createItem, DistributedCacheEntryOptions? options = null)
    {
        if (!IsCacheEnabled) return;

        try
        {
            var myLock = _locks.GetOrAdd(key, _ => new SemaphoreSlim(1, 1));
            await myLock.WaitAsync();
            try
            {
                var cacheEntry = createItem();
                if (cacheEntry is not null)
                {
                    _cache.Set(key, cacheEntry, BuildEntryOptions(key));
                    _trackedKeys.TryAdd(key, 0);
                }
            }
            finally
            {
                myLock.Release();
            }
        }
        catch (Exception ex)
        {
            Log.Error($"Có lỗi xảy ra khi ghi dữ liệu vào InMemory Cache: {ex.Message}");
        }
    }

    public async Task Set<TItem>(string key, TItem createItem, DistributedCacheEntryOptions? options = null)
    {
        if (!IsCacheEnabled) return;

        try
        {
            var myLock = _locks.GetOrAdd(key, _ => new SemaphoreSlim(1, 1));
            await myLock.WaitAsync();
            try
            {
                if (createItem is not null)
                {
                    _cache.Set(key, createItem, BuildEntryOptions(key));
                    _trackedKeys.TryAdd(key, 0);
                }
            }
            finally
            {
                myLock.Release();
            }
        }
        catch (Exception ex)
        {
            Log.Error($"Có lỗi xảy ra khi ghi dữ liệu vào InMemory Cache: {ex.Message}");
        }
    }

    public void Remove(string key)
    {
        if (!IsCacheEnabled) return;
        _cache.Remove(key);
        _trackedKeys.TryRemove(key, out _);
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
    /// Xóa toàn bộ các khóa đang lưu trong RAM và trả về số lượng khóa đã xóa
    /// </summary>
    public Task<int> ClearAllAsync()
    {
        var keys = _trackedKeys.Keys.ToList();
        var count = 0;
        foreach (var key in keys)
        {
            _cache.Remove(key);
            if (_trackedKeys.TryRemove(key, out _))
            {
                count++;
            }
        }

        Log.Information($"[InMemoryCache] Đã xóa toàn bộ {count} khóa bộ nhớ đệm.");
        return Task.FromResult(count);
    }

    /// <summary>
    /// Xóa toàn bộ các khóa bắt đầu bằng tiền tố prefix (không phân biệt hoa thường) và trả về số khóa đã xóa
    /// </summary>
    public Task<int> ClearByPrefixAsync(string prefix)
    {
        if (string.IsNullOrWhiteSpace(prefix))
        {
            return Task.FromResult(0);
        }

        var normalizedPrefix = prefix.Trim();
        var matchedKeys = _trackedKeys.Keys
            .Where(k => k.StartsWith(normalizedPrefix, StringComparison.OrdinalIgnoreCase))
            .ToList();

        var count = 0;
        foreach (var key in matchedKeys)
        {
            _cache.Remove(key);
            if (_trackedKeys.TryRemove(key, out _))
            {
                count++;
            }
        }

        Log.Information($"[InMemoryCache] Đã xóa {count} khóa bộ nhớ đệm theo tiền tố '{normalizedPrefix}'.");
        return Task.FromResult(count);
    }

    /// <summary>
    /// Trả về trạng thái hoạt động, số khóa và tối đa 20 khóa mẫu hiện đang nằm trong bộ nhớ đệm RAM
    /// </summary>
    public Task<CacheStatusModel> GetStatusAsync()
    {
        var sw = Stopwatch.StartNew();

        // Lọc lại các khóa thực sự còn sống trong MemoryCache
        var activeKeys = new List<string>();
        foreach (var key in _trackedKeys.Keys)
        {
            if (_cache.TryGetValue(key, out _))
            {
                activeKeys.Add(key);
            }
            else
            {
                _trackedKeys.TryRemove(key, out _);
            }
        }

        activeKeys.Sort(StringComparer.OrdinalIgnoreCase);
        sw.Stop();

        return Task.FromResult(new CacheStatusModel
        {
            Enabled = IsCacheEnabled,
            Provider = "InMemory",
            IsConnected = IsCacheEnabled,
            LatencyMs = sw.ElapsedMilliseconds,
            TotalKeys = activeKeys.Count,
            TimeLiveSeconds = _timeLive,
            SampleKeys = activeKeys.Take(20).ToList(),
            Message = IsCacheEnabled
                ? "Bộ nhớ đệm RAM nội bộ (In-Memory Cache) đang hoạt động bình thường."
                : "Bộ nhớ đệm đang bị tắt trong cấu hình (AppSettings:EnableCache = false)."
        });
    }
}
