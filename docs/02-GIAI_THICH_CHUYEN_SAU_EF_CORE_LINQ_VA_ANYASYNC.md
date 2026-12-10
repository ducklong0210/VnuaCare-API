# 02. Giải thích Chuyên sâu về EF Core, LINQ & Phương thức AnyAsync

Tài liệu này giải thích chi tiết và chuyên sâu về các phương thức truy vấn cơ sở dữ liệu **Entity Framework Core 9 (EF Core)** và **Language Integrated Query (LINQ)** được sử dụng trong toàn bộ mã nguồn của dự án **VnuaCare-API**, với trọng tâm đặc biệt là **`.AnyAsync(...)`** và cơ chế tối ưu hóa câu lệnh SQL.

---

## 1. Phương thức `.AnyAsync(...)` trong EF Core

### 1.1. `.AnyAsync(...)` là gì?
`AnyAsync` là một phương thức mở rộng (Extension Method) bất đồng bộ thuộc namespace `Microsoft.EntityFrameworkCore`.
- **Mục đích**: Kiểm tra xem trong bảng dữ liệu có **tồn tại ít nhất một bản ghi** thỏa mãn một điều kiện logic (Predicate) nhất định hay không.
- **Giá trị trả về**: Trả về một đối tượng `Task<bool>`:
  - `true`: Nếu tìm thấy ít nhất 1 bản ghi thỏa mãn.
  - `false`: Nếu bảng rỗng hoặc không có bản ghi nào thỏa mãn điều kiện.

---

### 1.2. Cách EF Core chuyển dịch `.AnyAsync` sang câu lệnh SQL
Khi bạn viết trong C#:
```csharp
var isSidExisted = await _dataContext.VcHealthCheckupRecords
    .AnyAsync(x => x.SidCode == model.SidCode.Trim(), cancellationToken);
```

EF Core **không** tải dữ liệu bản ghi về ứng dụng C#, mà chuyển dịch trực tiếp thành câu lệnh SQL tối ưu nhất trên SQL Server:

```sql
SELECT CASE
    WHEN EXISTS (
        SELECT 1
        FROM [vc_health_checkup_records] AS [v]
        WHERE [v].[sid_code] = @__sidCode_0
    ) THEN CAST(1 AS bit)
    ELSE CAST(0 AS bit)
END
```

#### Cơ chế hoạt động của `EXISTS` trong SQL Server:
1. SQL Server sẽ quét chỉ mục (Index) hoặc bảng tìm kiếm bản ghi đầu tiên khớp với điều kiện `sid_code = @__sidCode_0`.
2. **Cơ chế ngắt sớm (Short-circuiting)**: Ngay thời điểm tìm thấy bản ghi đầu tiên, công cụ thực thi SQL Server lập tức dừng việc quét bảng và trả về `1` (True). SQL Server **hoàn toàn không cần quét tiếp** các bản ghi còn lại trong bảng.
3. Kích thước gói tin truyền qua mạng chỉ là **1 byte** (kiểu boolean/bit).

---

### 1.3. Bảng so sánh 3 cách kiểm tra tồn tại trong C# / EF Core

Rất nhiều lập trình viên mới thường mắc sai lầm khi dùng `.CountAsync() > 0` hoặc `.FirstOrDefaultAsync() != null` để kiểm tra sự tồn tại. Dưới đây là bảng so sánh chi tiết:

| Tiêu chí so sánh | `AnyAsync(x => ...)` (Khuyên dùng) | `CountAsync(x => ...) > 0` (Không nên) | `FirstOrDefaultAsync(x => ...) != null` (Lãng phí) |
|:---|:---|:---|:---|
| **Mục đích thiết kế** | Kiểm tra sự tồn tại của dữ liệu. | Đếm số lượng bản ghi thỏa mãn. | Lấy thực thể đầu tiên về để thao tác. |
| **SQL tương ứng** | `WHERE EXISTS (SELECT 1 ...)` | `SELECT COUNT(*) FROM ... WHERE ...` | `SELECT TOP(1) [col1], [col2], ... FROM ...` |
| **Cơ chế quét CSDL** | Dừng ngay khi thấy 1 bản ghi đầu tiên (**Early Exit**). | Phải duyệt qua **toàn bộ** các bản ghi thỏa mãn để đếm đủ số lượng. | Dừng khi thấy 1 bản ghi, nhưng phải đọc toàn bộ các cột của bản ghi đó. |
| **Băng thông mạng** | Cực thấp (chỉ truyền đúng 1 giá trị 0 hoặc 1). | Rất thấp (truyền 1 số nguyên integer). | Tốn kém (truyền toàn bộ dữ liệu các cột của dòng đó). |
| **Bộ nhớ RAM ứng dụng** | 0 bytes (không tạo đối tượng). | 0 bytes (chỉ là 1 biến `int`). | Tốn RAM để khởi tạo đối tượng Entity (ví dụ `VcHealthCheckupRecords` có 15 trường). |
| **Change Tracker** | Không đưa vào Change Tracker. | Không đưa vào Change Tracker. | Mặc định **bị đưa vào Change Tracker** (trừ khi dùng thêm AsNoTracking). |
| **Tốc độ xử lý** | **Nhanh nhất (Tối ưu tuyệt đối)** | Chậm nếu bảng có nhiều bản ghi thỏa mãn. | Chậm hơn `AnyAsync` do overhead cấp phát bộ nhớ. |

---

### 1.4. Phân tích thực tế trong mã nguồn dự án

Trong tệp [CreateHealthCheckupRecordCommand.cs](file:///c:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Business/Business/HealthCheckupRecords/HealthCheckupRecordCommands/CreateHealthCheckupRecordCommand.cs), `.AnyAsync(...)` được sử dụng tại 5 vị trí phòng thủ then chốt:

#### 1. Kiểm tra tồn tại Đợt khám sức khỏe (Foreign Key Validation)
```csharp
var campaignExists = await _dataContext.VcCheckupCampaigns
    .AnyAsync(x => x.CampaignId == model.CampaignId, cancellationToken);
if (!campaignExists)
{
    throw new ArgumentException($"Đợt khám sức khỏe với ID '{model.CampaignId}' không tồn tại.");
}
```
*Tác dụng*: Ngăn chặn lỗi vi phạm khóa ngoại (Foreign Key Constraint Violation) ở tầng CSDL trước khi thực thi lệnh Insert.

#### 2. Kiểm tra tồn tại Cán bộ khám (Foreign Key Validation)
```csharp
var staffExists = await _dataContext.VcStaffs
    .AnyAsync(x => x.StaffId == model.StaffId, cancellationToken);
if (!staffExists)
{
    throw new ArgumentException($"Cán bộ với ID '{model.StaffId}' không tồn tại trên hệ thống.");
}
```

#### 3. Kiểm tra tồn tại Bác sĩ kết luận (Optional Foreign Key)
```csharp
if (model.ConcludedByDoctorId > 0)
{
    var doctorExists = await _dataContext.VcDoctors
        .AnyAsync(x => x.DoctorId == model.ConcludedByDoctorId, cancellationToken);
    if (!doctorExists)
    {
        throw new ArgumentException($"Bác sĩ kết luận với ID '{model.ConcludedByDoctorId}' không tồn tại trên hệ thống.");
    }
}
```

#### 4. Kiểm tra trùng lặp Mã vạch hồ sơ SID (Unique Constraint Check)
```csharp
var isSidExisted = await _dataContext.VcHealthCheckupRecords
    .AnyAsync(x => x.SidCode == model.SidCode.Trim(), cancellationToken);
if (isSidExisted)
{
    throw new ArgumentException($"Mã vạch hồ sơ (SID) '{model.SidCode}' đã tồn tại trên hệ thống. Vui lòng quét hoặc nhập mã khác.");
}
```
*Tác dụng*: Đảm bảo mã vạch SID dán trên phiếu khám hoặc ống nghiệm là duy nhất trên toàn quốc gia/toàn hệ thống y tế.

#### 5. Kiểm tra ràng buộc Nghiệp vụ: Mỗi cán bộ chỉ có 1 hồ sơ trong 1 đợt khám
```csharp
var isStaffAlreadyRecorded = await _dataContext.VcHealthCheckupRecords
    .AnyAsync(x => x.CampaignId == model.CampaignId && x.StaffId == model.StaffId, cancellationToken);
if (isStaffAlreadyRecorded)
{
    throw new ArgumentException("Cán bộ này đã được lập hồ sơ trong đợt khám sức khỏe được chọn.");
}
```
*Tác dụng*: Ngăn ngừa việc tạo trùng 2 hồ sơ cho cùng 1 cán bộ trong cùng 1 đợt khám hàng năm.

---

### 1.5. Ý nghĩa sống còn của tham số `cancellationToken`
Trong tất cả các lệnh gọi `.AnyAsync(predicate, cancellationToken)`:
- `cancellationToken` được truyền từ `HttpContext.RequestAborted` của ASP.NET Core qua MediatR vào Handler.
- **Kịch bản thực tế**: Người dùng đang gửi request tạo hồ sơ nhưng bấm Hủy (Cancel) trên trình duyệt hoặc mất kết nối mạng (Network Drop).
- **Nếu KHÔNG có `cancellationToken`**: SQL Server vẫn tiếp tục chạy câu truy vấn đến cùng, làm tiêu tốn CPU và giữ connection trong Connection Pool vô ích.
- **Khi CÓ `cancellationToken`**: ASP.NET Core sẽ kích hoạt tín hiệu hủy, EF Core lập tức hủy kết nối đến SQL Server (`Command.Cancel()`), giải phóng Connection Pool cho các request của người dùng khác ngay tức khắc.

---

## 2. Giải thích chi tiết các phương thức EF Core & LINQ khác trong dự án

### 2.1. `.AsNoTracking()`
- **Được sử dụng ở**: Toàn bộ các câu truy vấn đọc trong thư mục `Queries/` (ví dụ `GetFilterHealthCheckupRecordQuery`, `GetStaffByIdIndex`, `GetFilterCampaignQuery`).
- **Bản chất**:
  - Mặc định khi EF Core đọc dữ liệu, nó sẽ tạo một bản sao lưu (Snapshot) của từng thực thể trong bộ nhớ `ChangeTracker` để sẵn sàng theo dõi xem thực thể có bị sửa đổi thuộc tính nào không.
  - Khi gọi `.AsNoTracking()`, EF Core sẽ **bỏ qua hoàn toàn Change Tracker**.
- **Lợi ích**:
  - Tiết kiệm **50% - 70% bộ nhớ RAM** cho mỗi request.
  - Tăng tốc độ truy vấn lên gấp **2 đến 3 lần**.
  - Rất thích hợp cho các API chỉ đọc dữ liệu để hiển thị bảng, biểu đồ hoặc xuất báo cáo.

---

### 2.2. `.Select(...)` (Chiếu dữ liệu / Projection)
- **Ví dụ trong dự án**:
  ```csharp
  var list = await query
      .Select(x => new CampaignSelectModel
      {
          CampaignId = x.CampaignId,
          CampaignName = x.CampaignName,
          CampaignCode = x.CampaignCode,
          Year = x.Year,
          Status = x.Status
      })
      .ToListAsync(cancellationToken);
  ```
- **Bản chất SQL**:
  - Nếu không có `.Select(...)`, EF Core sẽ sinh câu lệnh:
    `SELECT [v].[campaign_id], [v].[campaign_name], [v].[campaign_code], [v].[year], [v].[start_date], [v].[end_date], [v].[hospital_partner], [v].[status] FROM [vc_checkup_campaigns] AS [v]`
  - Khi có `.Select(...)`, SQL sinh ra chỉ lấy đúng 5 cột được khai báo:
    `SELECT [v].[campaign_id], [v].[campaign_name], [v].[campaign_code], [v].[year], [v].[status] FROM [vc_checkup_campaigns] AS [v]`
- **Lợi ích**:
  - Chống lỗi **Over-fetching** (lấy thừa các cột dung lượng lớn như mô tả chi tiết, hình ảnh base64, file đính kèm).
  - Tối ưu băng thông truyền giữa SQL Server và Web API.

---

### 2.3. `.Where(...)` kết hợp điều kiện động (Dynamic Query Building)
Trong các truy vấn lọc phân trang (như `GetFilterHealthCheckupRecordQuery.cs`):
```csharp
var query = _dataContext.VcHealthCheckupRecords.AsNoTracking();

if (filter.CampaignId.HasValue && filter.CampaignId.Value > 0)
{
    query = query.Where(x => x.CampaignId == filter.CampaignId.Value);
}

if (!string.IsNullOrWhiteSpace(filter.Status))
{
    var status = filter.Status.Trim();
    query = query.Where(x => x.Status == status);
}
```
- **Bản chất**: Biến `query` có kiểu dữ liệu là `IQueryable<T>`.
- Mỗi lần gọi `query = query.Where(...)`, EF Core **chưa thực thi câu lệnh SQL**, mà chỉ đơn thuần bổ sung thêm các node điều kiện vào cây biểu thức (`Expression Tree`).
- Chỉ khi nào gặp các phương thức kết thúc như `.CountAsync()`, `.ToListAsync()`, `.FirstOrDefaultAsync()`, EF Core mới biên dịch toàn bộ cây biểu thức thành một câu lệnh SQL duy nhất chứa đầy đủ các mệnh đề `AND` gửi tới SQL Server.

---

### 2.4. `.Skip(...)` và `.Take(...)` (Cơ chế phân trang chuẩn SQL Server)
- **Công thức tính toán phân trang**:
  ```csharp
  if (filter.PageSize <= 0) filter.PageSize = 10;
  if (filter.PageNumber <= 0) filter.PageNumber = 1;

  int excludedRows = (filter.PageNumber - 1) * filter.PageSize;

  var listData = await query
      .OrderByDescending(x => x.RecordId)
      .Skip(excludedRows)
      .Take(filter.PageSize)
      .ToListAsync(cancellationToken);
  ```
- **SQL Server sinh ra**:
  ```sql
  SELECT [v].[record_id], [v].[sid_code], ...
  FROM [vc_health_checkup_records] AS [v]
  ORDER BY [v].[record_id] DESC
  OFFSET @excludedRows ROWS
  FETCH NEXT @pageSize ROWS ONLY;
  ```
- **Ý nghĩa**:
  - `OFFSET @excludedRows ROWS`: Bỏ qua số lượng bản ghi của các trang trước đó.
  - `FETCH NEXT @pageSize ROWS ONLY`: Chỉ lấy đúng số lượng bản ghi của trang hiện tại.
  - **Lưu ý bắt buộc**: Trong SQL Server, để sử dụng `OFFSET ... FETCH`, bắt buộc truy vấn phải có mệnh đề sắp xếp `.OrderBy(...)` hoặc `.OrderByDescending(...)`. Nếu thiếu `OrderBy`, SQL Server sẽ báo lỗi syntax.

---

### 2.5. `.FirstOrDefaultAsync(...)` vs `.SingleOrDefaultAsync(...)`
- `.FirstOrDefaultAsync(x => x.Id == id)`:
  - Sinh ra: `SELECT TOP(1) ... FROM ... WHERE [id] = @id`
  - Dừng lại ngay khi tìm thấy bản ghi đầu tiên.
  - Phù hợp nhất cho tìm kiếm theo Khóa chính (Primary Key).
- `.SingleOrDefaultAsync(x => x.Id == id)`:
  - Sinh ra: `SELECT TOP(2) ... FROM ... WHERE [id] = @id`
  - Đọc tối đa 2 bản ghi để kiểm tra xem có bị trùng lặp dữ liệu hay không. Nếu có 2 bản ghi cùng thỏa mãn, nó sẽ ném ra ngoại lệ `InvalidOperationException` (Sequence contains more than one element).

---

### 2.6. Chu trình Unit of Work: `AddAsync`, `Update`, `Remove` & `SaveChangesAsync`
Trong các lệnh Command:
1. `await _dataContext.VcCheckupCampaigns.AddAsync(campaign, cancellationToken);`:
   - Gán trạng thái thực thể là `EntityState.Added`.
   - Lúc này dữ liệu **chưa được ghi vào ổ cứng SQL Server**.
2. `_dataContext.VcCheckupCampaigns.Update(campaign);`:
   - Gán trạng thái thực thể là `EntityState.Modified`.
3. `_dataContext.VcCheckupCampaigns.Remove(campaign);`:
   - Gán trạng thái thực thể là `EntityState.Deleted`.
4. `await _dataContext.SaveChangesAsync(cancellationToken);`:
   - Bắt đầu mở một Transaction ngầm định (Implicit Transaction).
   - Duyệt qua toàn bộ các thực thể đã được đánh dấu trong `ChangeTracker`.
   - Sinh ra các câu lệnh `INSERT INTO ...`, `UPDATE ...`, `DELETE FROM ...`.
   - Thực thi và xác nhận (Commit) dữ liệu vào CSDL. Nếu có bất kỳ lỗi nào xảy ra trong quá trình này, toàn bộ giao dịch sẽ tự động Rollback, đảm bảo tính toàn vẹn dữ liệu (ACID).
