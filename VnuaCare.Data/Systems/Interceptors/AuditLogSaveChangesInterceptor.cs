/**
 * EF Core Interceptor tự động ghi vết lịch sử chỉnh sửa dữ liệu vào bảng vc_audit_logs
 */

using System.Diagnostics;
using System.Text.Encodings.Web;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Microsoft.EntityFrameworkCore.Diagnostics;
using VnuaCare.Data.Systems.Context;
using VnuaCare.Shared.ContextAccessor;

namespace VnuaCare.Data.Systems.Interceptors;

/// <summary>
/// Bộ chặn SaveChanges :
/// - Thu thập bản ghi Added/Modified/Deleted và lọc đúng các trường thay đổi
/// - Lấy khóa chính thực tế sau khi lưu SQL Server và ghi bản ghi vào vc_audit_logs
/// </summary>
public class AuditLogSaveChangesInterceptor : SaveChangesInterceptor
{
    private readonly Func<IContextAccessor> _contextAccessorFactory;
    private List<PendingAuditEntry> _pendingEntries = new();
    private bool _isSavingAuditLogs;

    // Cấu hình JSON giữ nguyên tiếng Việt có dấu (không escape sang \uXXXX)
    private static readonly JsonSerializerOptions AuditJsonOptions = new()
    {
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
        WriteIndented = false
    };

    // Bỏ qua bảng nhật ký để tránh vòng lặp vô hạn hoặc trùng lặp log
    private static readonly HashSet<string> ExcludedAuditTables = new(StringComparer.OrdinalIgnoreCase)
    {
        "vc_audit_logs",
        "vc_email_logs"
    };

    // Bỏ qua các trường kỹ thuật phiên đăng nhập (tránh ghi log rác mỗi lần login/refresh token)
    private static readonly HashSet<string> IgnoredAuditProperties = new(StringComparer.OrdinalIgnoreCase)
    {
        "RefreshToken",
        "RefreshTokenExpiryTime"
    };

    // Bỏ qua dấu thời gian hệ thống khi so sánh khác biệt cập nhật
    private static readonly HashSet<string> MetadataTimestampProperties = new(StringComparer.OrdinalIgnoreCase)
    {
        "UpdatedAt",
        "CreatedAt"
    };

    // Các trường nhạy cảm cần che giá trị trước khi ghi vào vc_audit_logs
    private static readonly HashSet<string> SensitiveAuditProperties = new(StringComparer.OrdinalIgnoreCase)
    {
        "Password",
        "PasswordHash"
    };

    public AuditLogSaveChangesInterceptor(Func<IContextAccessor> contextAccessorFactory)
    {
        _contextAccessorFactory = contextAccessorFactory;
    }

    public override InterceptionResult<int> SavingChanges(DbContextEventData eventData, InterceptionResult<int> result)
    {
        if (!_isSavingAuditLogs && eventData.Context != null)
        {
            _pendingEntries = CollectPendingAuditEntries(eventData.Context);
        }

        return base.SavingChanges(eventData, result);
    }

    public override ValueTask<InterceptionResult<int>> SavingChangesAsync(
        DbContextEventData eventData,
        InterceptionResult<int> result,
        CancellationToken cancellationToken = default)
    {
        if (!_isSavingAuditLogs && eventData.Context != null)
        {
            _pendingEntries = CollectPendingAuditEntries(eventData.Context);
        }

        return base.SavingChangesAsync(eventData, result, cancellationToken);
    }

    public override int SavedChanges(SaveChangesCompletedEventData eventData, int result)
    {
        if (!_isSavingAuditLogs && eventData.Context != null && _pendingEntries.Count > 0)
        {
            var entriesToPersist = _pendingEntries;
            _pendingEntries = new List<PendingAuditEntry>();
            PersistAuditEntries(eventData.Context, entriesToPersist);
        }

        return base.SavedChanges(eventData, result);
    }

    public override async ValueTask<int> SavedChangesAsync(
        SaveChangesCompletedEventData eventData,
        int result,
        CancellationToken cancellationToken = default)
    {
        if (!_isSavingAuditLogs && eventData.Context != null && _pendingEntries.Count > 0)
        {
            var entriesToPersist = _pendingEntries;
            _pendingEntries = new List<PendingAuditEntry>();
            await PersistAuditEntriesAsync(eventData.Context, entriesToPersist, cancellationToken);
        }

        return await base.SavedChangesAsync(eventData, result, cancellationToken);
    }

    public override void SaveChangesFailed(DbContextErrorEventData eventData)
    {
        _pendingEntries.Clear();
        base.SaveChangesFailed(eventData);
    }

    public override Task SaveChangesFailedAsync(
        DbContextErrorEventData eventData,
        CancellationToken cancellationToken = default)
    {
        _pendingEntries.Clear();
        return base.SaveChangesFailedAsync(eventData, cancellationToken);
    }

    /// <summary>
    /// Pha 1: Thu thập các thực thể Added / Modified / Deleted trước khi EF Core thực thi SQL
    /// </summary>
    private List<PendingAuditEntry> CollectPendingAuditEntries(DbContext context)
    {
        context.ChangeTracker.DetectChanges();

        var pendingEntries = new List<PendingAuditEntry>();
        var contextAccessor = _contextAccessorFactory?.Invoke();
        var currentUserId = contextAccessor?.UserId;
        var currentIp = contextAccessor?.IpAddress;
        var timestamp = DateTime.Now;

        foreach (var entry in context.ChangeTracker.Entries())
        {
            if (entry.Entity is VcAuditLogs || entry.Entity is VcEmailLogs)
            {
                continue;
            }

            if (entry.State is not (EntityState.Added or EntityState.Modified or EntityState.Deleted))
            {
                continue;
            }

            var tableName = entry.Metadata.GetTableName() ?? entry.Metadata.ClrType.Name;
            if (ExcludedAuditTables.Contains(tableName))
            {
                continue;
            }

            if (tableName.Length > 60)
            {
                tableName = tableName[..60];
            }

            var pending = new PendingAuditEntry
            {
                Entry = entry,
                UserId = currentUserId,
                IpAddress = currentIp,
                TargetTable = tableName,
                CreatedAt = timestamp
            };

            if (entry.State == EntityState.Added)
            {
                pending.ActionType = "CREATE";
                // Khóa chính IDENTITY và NewData của bản ghi thêm mới sẽ lấy ở Pha 2 sau khi SQL Server trả về ID thật
                pendingEntries.Add(pending);
            }
            else if (entry.State == EntityState.Deleted)
            {
                pending.ActionType = "DELETE";
                pending.TargetRecordId = ExtractPrimaryKeyInt(entry, useOriginalValues: true);

                var oldValues = new Dictionary<string, object?>();
                foreach (var prop in entry.Properties)
                {
                    var propName = prop.Metadata.Name;
                    if (IgnoredAuditProperties.Contains(propName))
                    {
                        continue;
                    }

                    oldValues[propName] = SanitizePropertyValue(propName, prop.OriginalValue, isModifiedNew: false);
                }

                pending.OldValues = oldValues;
                pendingEntries.Add(pending);
            }
            else if (entry.State == EntityState.Modified)
            {
                pending.ActionType = "UPDATE";
                pending.TargetRecordId = ExtractPrimaryKeyInt(entry, useOriginalValues: false);

                var oldValues = new Dictionary<string, object?>();
                var newValues = new Dictionary<string, object?>();

                foreach (var prop in entry.Properties)
                {
                    if (prop.Metadata.IsPrimaryKey())
                    {
                        continue;
                    }

                    var propName = prop.Metadata.Name;
                    if (IgnoredAuditProperties.Contains(propName) || MetadataTimestampProperties.Contains(propName))
                    {
                        continue;
                    }

                    // So sánh giá trị thực tế trước/sau (tránh ghi các cột không đổi khi gọi DbSet.Update)
                    var originalVal = prop.OriginalValue;
                    var currentVal = prop.CurrentValue;
                    if (AreValuesEqual(originalVal, currentVal))
                    {
                        continue;
                    }

                    oldValues[propName] = SanitizePropertyValue(propName, originalVal, isModifiedNew: false);
                    newValues[propName] = SanitizePropertyValue(propName, currentVal, isModifiedNew: true);
                }

                // Bỏ qua nếu không có trường nghiệp vụ nào thực sự đổi giá trị
                if (newValues.Count == 0)
                {
                    continue;
                }

                pending.OldValues = oldValues;
                pending.NewValues = newValues;
                pendingEntries.Add(pending);
            }
        }

        return pendingEntries;
    }

    /// <summary>
    /// Pha 2: Hoàn thiện danh sách VcAuditLogs với khóa chính thực tế sau khi lệnh ghi chính hoàn tất
    /// </summary>
    private static List<VcAuditLogs> BuildAuditLogEntities(List<PendingAuditEntry> pendingEntries)
    {
        var auditLogs = new List<VcAuditLogs>(pendingEntries.Count);

        foreach (var item in pendingEntries)
        {
            if (item.ActionType == "CREATE")
            {
                item.TargetRecordId = ExtractPrimaryKeyInt(item.Entry, useOriginalValues: false);

                var newValues = new Dictionary<string, object?>();
                foreach (var prop in item.Entry.Properties)
                {
                    var propName = prop.Metadata.Name;
                    if (IgnoredAuditProperties.Contains(propName))
                    {
                        continue;
                    }

                    newValues[propName] = SanitizePropertyValue(propName, prop.CurrentValue, isModifiedNew: false);
                }

                item.NewValues = newValues;
            }

            auditLogs.Add(new VcAuditLogs
            {
                UserId = item.UserId,
                ActionType = item.ActionType,
                TargetTable = item.TargetTable,
                TargetRecordId = item.TargetRecordId,
                OldData = item.OldValues is { Count: > 0 }
                    ? JsonSerializer.Serialize(item.OldValues, AuditJsonOptions)
                    : null,
                NewData = item.NewValues is { Count: > 0 }
                    ? JsonSerializer.Serialize(item.NewValues, AuditJsonOptions)
                    : null,
                IpAddress = item.IpAddress,
                CreatedAt = item.CreatedAt
            });
        }

        return auditLogs;
    }

    private void PersistAuditEntries(DbContext context, List<PendingAuditEntry> pendingEntries)
    {
        var auditLogs = BuildAuditLogEntities(pendingEntries);
        if (auditLogs.Count == 0)
        {
            return;
        }

        try
        {
            _isSavingAuditLogs = true;
            context.Set<VcAuditLogs>().AddRange(auditLogs);
            context.SaveChanges();
        }
        catch (Exception ex)
        {
            Trace.TraceWarning($"[AuditLog] Không thể ghi nhật ký vào vc_audit_logs: {ex.Message}");
            DetachFailedAuditEntries(context, auditLogs);
        }
        finally
        {
            _isSavingAuditLogs = false;
        }
    }

    private async Task PersistAuditEntriesAsync(
        DbContext context,
        List<PendingAuditEntry> pendingEntries,
        CancellationToken cancellationToken)
    {
        var auditLogs = BuildAuditLogEntities(pendingEntries);
        if (auditLogs.Count == 0)
        {
            return;
        }

        try
        {
            _isSavingAuditLogs = true;
            await context.Set<VcAuditLogs>().AddRangeAsync(auditLogs, cancellationToken);
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (Exception ex)
        {
            Trace.TraceWarning($"[AuditLog] Không thể ghi nhật ký vào vc_audit_logs: {ex.Message}");
            DetachFailedAuditEntries(context, auditLogs);
        }
        finally
        {
            _isSavingAuditLogs = false;
        }
    }

    private static void DetachFailedAuditEntries(DbContext context, List<VcAuditLogs> auditLogs)
    {
        foreach (var log in auditLogs)
        {
            context.Entry(log).State = EntityState.Detached;
        }
    }

    private static int? ExtractPrimaryKeyInt(EntityEntry entry, bool useOriginalValues)
    {
        var pkProp = entry.Properties.FirstOrDefault(p => p.Metadata.IsPrimaryKey());
        if (pkProp == null)
        {
            return null;
        }

        var rawVal = useOriginalValues ? pkProp.OriginalValue : pkProp.CurrentValue;
        return rawVal switch
        {
            int intVal => intVal,
            long longVal when longVal is >= int.MinValue and <= int.MaxValue => (int)longVal,
            short shortVal => shortVal,
            _ => int.TryParse(rawVal?.ToString(), out var parsed) ? parsed : null
        };
    }

    private static bool AreValuesEqual(object? left, object? right)
    {
        if (left is DBNull) left = null;
        if (right is DBNull) right = null;

        if (left == null && right == null) return true;
        if (left == null || right == null) return false;

        return Equals(left, right);
    }

    private static object? SanitizePropertyValue(string propName, object? value, bool isModifiedNew)
    {
        if (!SensitiveAuditProperties.Contains(propName))
        {
            return value;
        }

        if (value == null)
        {
            return null;
        }

        return isModifiedNew ? "*** (Đã thay đổi)" : "***";
    }

    private sealed class PendingAuditEntry
    {
        public required EntityEntry Entry { get; init; }
        public int? UserId { get; init; }
        public string? IpAddress { get; init; }
        public string ActionType { get; set; } = string.Empty;
        public string TargetTable { get; init; } = string.Empty;
        public int? TargetRecordId { get; set; }
        public Dictionary<string, object?>? OldValues { get; set; }
        public Dictionary<string, object?>? NewValues { get; set; }
        public DateTime CreatedAt { get; init; }
    }
}
