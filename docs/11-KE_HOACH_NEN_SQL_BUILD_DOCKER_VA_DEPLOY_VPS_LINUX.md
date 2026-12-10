# 11. Kế Hoạch Chi Tiết: Nén SQL Server, Build Docker & Đưa VnuaCare-API Lên VPS Linux

> **Kiến trúc mục tiêu**:
> - **Frontend (`VnuaCare-UI`)**: Đã triển khai trên **Cloudflare Pages** (`https://vnuacare.online`, biến môi trường `VITE_API_BASE_URL=https://api.vnuacare.online`).
> - **Backend + SQL Server (`VnuaCare-API`)**: Chạy trên **VPS Linux (Ubuntu)** bằng **Docker Compose** (4 container: `sqlserver`, `sqlserver-init`, `api`, `cloudflared`), mở HTTPS ra ngoài qua **Cloudflare Tunnel** (`api.vnuacare.online -> http://api:5049`).

---

## Sơ Đồ Tổng Quan Quy Trình 6 Giai Đoạn

```mermaid
flowchart TD
    P0["Giai đoạn 0: Chuẩn bị\nVPS Linux + Push code mới nhất + Cloudflare Tunnel"] --> P1
    P1["Giai đoạn 1: Sao lưu & Nén SQL trên Windows\nBACKUP DATABASE WITH COMPRESSION -> VnuaCareDB.bak.tar.gz (~1-2 MB)"] --> P2
    P2["Giai đoạn 2: Cài Docker & Bảo mật VPS\nDocker Engine + Compose + UFW Firewall + Swap 2GB"] --> P3
    P3["Giai đoạn 3: Kéo code & Build Docker trên VPS\ngit clone VnuaCare-API -> tạo .env -> docker compose --profile tunnel up -d --build"] --> P4
    P4["Giai đoạn 4: Đẩy file nén SQL lên VPS & Restore\nscp -> docker cp -> RESTORE DATABASE WITH MOVE (đủ 61 hồ sơ, 29 user)"] --> P5
    P5["Giai đoạn 5: Kiểm thử Online End-to-End\nLogin, 5 Tab khám, Xuất PDF tiếng Việt Linux, Cache, Email SMTP"] --> P6
    P6["Giai đoạn 6: Vận hành, Cập nhật code & Sao lưu định kỳ"]
```

---

## Giai Đoạn 0: Checklist Chuẩn Bị Trước Khi Triển Khai

1. **Thông số VPS Linux khuyến nghị**:
   - Hệ điều hành: **Ubuntu 22.04 LTS** hoặc **Ubuntu 24.04 LTS** kiến trúc `x86_64` (`amd64`).
   - Cấu hình: Tối thiểu **2 GB RAM** (SQL Server 2022 Docker yêu cầu tối thiểu 2 GB RAM), **khuyên dùng 4 GB RAM / 2 vCPU / 30 GB SSD** để chạy ổn định 24/7.
2. **Kiểm tra Cloudflare**:
   - Cloudflare Pages (`VnuaCare-UI`): Đã có `NODE_VERSION=22` và `VITE_API_BASE_URL=https://api.vnuacare.online`.
   - Cloudflare Zero Trust -> Tunnel -> Public Hostname: `api.vnuacare.online` trỏ **`http://api:5049`** *(lưu ý là `http://`, không phải `https://`)*.
   - Đã lưu sẵn chuỗi `CLOUDFLARE_TUNNEL_TOKEN` (bắt đầu bằng `eyJ...`).
3. **Đẩy code mới nhất lên GitHub** (bạn tự chạy khi sẵn sàng):
   - Đảm bảo `VnuaCare-API` đã có đầy đủ bản sửa mới nhất: `docker-compose.yml` (đã bỏ service `ui` và bật Cache), `.env.example`, `.gitattributes`, `docker/db-init/init-db.sh` (chuẩn xuống dòng Unix LF), phông chữ PDF tự chọn `DejaVu Sans` trên Linux (`HealthCheckupDocument.cs`), sửa lỗi `ImportrStaffFormExcelCommand` và `ForgotPasswordCommand`.

---

## Giai Đoạn 1: Sao Lưu & Nén CSDL `VnuaCareDB` Từ SQL Server Trên Máy Windows

### Tại sao nên sao lưu `.bak` nén thay vì chỉ dùng `init.sql`?
- Hiện tại SQL Server trên máy Windows của bạn là **SQL Server 2022 Developer Edition (`16.0.1000.6`)**, **khớp hoàn toàn phiên bản** với container `mcr.microsoft.com/mssql/server:2022-latest` trên VPS và hỗ trợ **nén trực tiếp (`WITH COMPRESSION`)**.
- Dữ liệu hiện có trong SQL Server máy bạn đầy đủ hơn rất nhiều so với `init.sql`:
  - **61 hồ sơ khám sức khỏe** (đủ dữ liệu đa năm 2023–2026 để test cảnh báo tăng/giảm sức khỏe), **61 dòng sinh tồn**, **29 tài khoản** (tiếng Việt UTF-8 chuẩn), **17 cán bộ**, **8 bác sĩ**, **8 phiếu CĐHA**, **34 chỉ số xét nghiệm + 2 phiếu mẫu (`MÁU`, `NƯỚC TIỂU`)**, **6 nhật ký Email**.
- Tên file logic thực tế đã kiểm tra của `VnuaCareDB`:
  - File dữ liệu (Data): **`VnuaCareDB`**
  - File nhật ký (Log): **`VnuaCareDB_log`**

### Lệnh thực hiện trên Windows PowerShell

```powershell
# 1. Tạo thư mục tạm chứa bản sao lưu
New-Item -ItemType Directory -Path "C:\VnuaCareBackup" -Force | Out-Null

# 2. Sao lưu trực tiếp có nén bằng SQL Server 2022 (mất khoảng 2 giây)
sqlcmd -S . -U sa -P "123456aA@$" -Q "BACKUP DATABASE [VnuaCareDB] TO DISK = N'C:\VnuaCareBackup\VnuaCareDB.bak' WITH FORMAT, INIT, COMPRESSION, STATS = 10;"

# 3. Nén thêm thành file .tar.gz siêu nhẹ (chỉ còn khoảng 1-2 MB) để đẩy lên VPS cực nhanh
tar -czf "C:\VnuaCareBackup\VnuaCareDB.bak.tar.gz" -C "C:\VnuaCareBackup" "VnuaCareDB.bak"

# 4. Kiểm tra dung lượng file nén
Get-Item "C:\VnuaCareBackup\VnuaCareDB.bak*" | Select-Object Name, @{N='SizeMB';E={[math]::Round($_.Length/1MB,2)}}
```

---

## Giai Đoạn 2: Cài Đặt Docker & Chuẩn Bị VPS Linux (Ubuntu)

SSH vào VPS từ PowerShell trên Windows (`ssh root@<IP-VPS>` hoặc `ssh ubuntu@<IP-VPS>`):

```bash
# 1. Cập nhật hệ thống
sudo apt update && sudo apt upgrade -y

# 2. Cài đặt Docker Engine & Docker Compose Plugin bản chính chủ
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER

# Kiểm tra Docker và Docker Compose đã sẵn sàng
docker --version
docker compose version

# 3. (Nên làm nếu VPS chỉ có 2 GB RAM) Tạo thêm 2 GB Swap để tránh hết RAM lúc build .NET
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab

# 4. Bật tường lửa UFW (chỉ mở cổng SSH 22 — API đi qua Cloudflare Tunnel nên không cần mở 80/443/1433/5049)
sudo ufw allow 22/tcp
sudo ufw --force enable
sudo ufw status
```

*(Nếu vừa chạy `usermod -aG docker $USER` bằng user thường không phải `root`, hãy thoát SSH và đăng nhập lại để nhóm `docker` có hiệu lực.)*

---

## Giai Đoạn 3: Kéo Code `VnuaCare-API`, Cấu Hình `.env` & Build Docker Trên VPS

```bash
# 1. Tạo thư mục dự án và clone duy nhất kho VnuaCare-API (không cần clone VnuaCare-UI)
mkdir -p /opt/vnuacare && cd /opt/vnuacare
git clone https://github.com/<tai-khoan-cua-ban>/VnuaCare-API.git
cd VnuaCare-API

# 2. Tạo file biến môi trường thật từ file mẫu
cp .env.example .env
nano .env
```

### Các dòng BẮT BUỘC điền/kiểm tra kỹ trong file `.env` trên VPS

```env
# Mật khẩu SA mạnh (>= 8 ký tự, có HOA, thường, số, ký tự đặc biệt)
MSSQL_SA_PASSWORD=VnuaCare@2026StrongPass!
DB_NAME=VnuaCareDB
SQL_PORT=1433
API_PORT=5049

# BẮT BUỘC bật true để Quên mật khẩu OTP và Bộ nhớ đệm hoạt động
ENABLE_CACHE=true
CACHE_PROVIDER=InMemory
CACHE_TTL_SECONDS=300

# Đổi sang chuỗi bí mật ngẫu nhiên dài >= 32 ký tự
JWT_SECRET=DoiThanhChuoiBiMatDaiNgauNhienItNhat32KyTu2026!
JWT_ISSUER=VnuaCare
JWT_AUDIENCE=VnuaCareClient
JWT_EXPIRATION_MINUTES=120

# Cho phép đúng tên miền Frontend Cloudflare Pages gọi sang API
CORS_ORIGIN_1=https://vnuacare.online
CORS_ORIGIN_2=https://www.vnuacare.online
# (Nếu muốn test thêm link preview của Cloudflare Pages thì đổi dòng 3 thành https://<du-an>.pages.dev)
CORS_ORIGIN_3=http://localhost:5173

# Cấu hình Gmail SMTP (điền App Password 16 ký tự)
SMTP_SERVER=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=nguyenduclongtbb@gmail.com
SMTP_PASS=<dien-app-password-16-ky-tu>
SMTP_SENDER_NAME=Hệ thống VnuaCare - Trạm Y tế VNUA
SMTP_SENDER_EMAIL=nguyenduclongtbb@gmail.com
SMTP_ENABLE_SSL=true

# Dán chuỗi token dài bắt đầu bằng eyJ... lấy từ Cloudflare Zero Trust
CLOUDFLARE_TUNNEL_TOKEN=eyJ...
```

### Build & Khởi chạy toàn bộ 4 Container

```bash
# Khởi chạy SQL Server + Init DB + Build .NET API + Cloudflare Tunnel
docker compose --profile tunnel up -d --build

# Kiểm tra trạng thái từng container
docker compose ps
```

**Trạng thái chuẩn cần thấy**:
- `vnuacare-sqlserver`: `Up (healthy)`
- `vnuacare-sqlserver-init`: `Exited (0)` *(đã chạy xong lần đầu)*
- `vnuacare-api`: `Up`
- `vnuacare-cloudflared`: `Up`

Nếu muốn xem log quá trình khởi chạy:
```bash
docker compose logs -f api
docker compose logs -f cloudflared
```

---

## Giai Đoạn 4: Đẩy File Nén SQL (`.bak.tar.gz`) Lên VPS & Restore Đủ 61 Hồ Sơ

### Bước 4.1: Từ máy Windows PowerShell, chuyển file nén lên VPS
```powershell
scp "C:\VnuaCareBackup\VnuaCareDB.bak.tar.gz" root@<IP-VPS>:/opt/vnuacare/
```

### Bước 4.2: Trên VPS Linux, giải nén và Restore vào container `vnuacare-sqlserver`
```bash
cd /opt/vnuacare

# 1. Giải nén ra file VnuaCareDB.bak
tar -xzf VnuaCareDB.bak.tar.gz

# 2. Tạo thư mục backup trong container SQL Server và chép file .bak vào
docker exec vnuacare-sqlserver mkdir -p /var/opt/mssql/backup
docker cp /opt/vnuacare/VnuaCareDB.bak vnuacare-sqlserver:/var/opt/mssql/backup/VnuaCareDB.bak

# 3. Nạp biến mật khẩu SA từ file .env
source /opt/vnuacare/VnuaCare-API/.env

# 4. Tạm dừng container API để ngắt mọi kết nối đang mở tới VnuaCareDB
cd /opt/vnuacare/VnuaCare-API
docker compose stop api

# 5. Chạy lệnh RESTORE DATABASE đè toàn bộ dữ liệu thực tế từ Windows vào SQL Server Linux
docker exec vnuacare-sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -C \
  -Q "ALTER DATABASE [VnuaCareDB] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
      RESTORE DATABASE [VnuaCareDB]
      FROM DISK = N'/var/opt/mssql/backup/VnuaCareDB.bak'
      WITH REPLACE,
           MOVE N'VnuaCareDB' TO N'/var/opt/mssql/data/VnuaCareDB.mdf',
           MOVE N'VnuaCareDB_log' TO N'/var/opt/mssql/data/VnuaCareDB_log.ldf',
           STATS = 10;
      ALTER DATABASE [VnuaCareDB] SET MULTI_USER;"

# 6. Khởi động lại container API và xóa file .bak tạm trên VPS cho nhẹ ổ đĩa
docker compose start api
rm -f /opt/vnuacare/VnuaCareDB.bak /opt/vnuacare/VnuaCareDB.bak.tar.gz
docker exec vnuacare-sqlserver rm -f /var/opt/mssql/backup/VnuaCareDB.bak
```

### Bước 4.3: Kiểm chứng dữ liệu sau khi Restore trên VPS
```bash
docker exec vnuacare-sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -d VnuaCareDB -C -W \
  -Q "SET NOCOUNT ON;
      SELECT 'vc_users' AS Bang, COUNT(*) AS SoDong FROM vc_users
      UNION ALL SELECT 'vc_health_checkup_records', COUNT(*) FROM vc_health_checkup_records
      UNION ALL SELECT 'vc_vital_signs', COUNT(*) FROM vc_vital_signs
      UNION ALL SELECT 'vc_lab_test_results', COUNT(*) FROM vc_lab_test_results;"
```
Kết quả khớp **`vc_users = 29`**, **`vc_health_checkup_records = 61`**, **`vc_vital_signs = 61`**, **`vc_lab_test_results = 34`** là thành công 100%!

---

## Giai Đoạn 5: Kiểm Thử Online End-to-End (7 Bài Test Bắt Buộc)

1. **Cloudflare Tunnel**: Vào Cloudflare Zero Trust -> Networks -> Tunnels -> xác nhận trạng thái màu xanh **`HEALTHY`**.
2. **Kiểm tra thông cổng API trên VPS và ngoài Internet**:
   - Trên VPS: `curl -i http://127.0.0.1:5049/api/v1/authorization/check-token` -> trả HTTP `401`.
   - Trên trình duyệt máy bạn: mở `https://api.vnuacare.online/api/v1/authorization/check-token` -> trả HTTP `401` (không phải lỗi `502`/`530`).
3. **Đăng nhập trên `https://vnuacare.online`**: Đăng nhập bằng tài khoản `SUPER_ADMIN` và `STAFF`, mở F12 -> Network kiểm tra không có lỗi `CORS`.
4. **Kiểm tra đủ 5 Tab khám**: Mở chi tiết **Hồ sơ ID 1 (Trần Vũ Hà)**, kiểm tra Tab 1 -> Tab 5 (đủ 2 phiếu Máu + Nước tiểu và 34 chỉ số có cờ Cao/Thấp).
5. **Kiểm tra Xuất Phiếu PDF trên VPS Linux**: Bấm nút **`Xuất phiếu PDF`**, mở file `.pdf` vừa tải xuống kiểm tra đầy đủ 7 mục và **dấu tiếng Việt hiển thị sắc nét** (dùng phông `DejaVu Sans` trên Linux).
6. **Kiểm tra Bộ nhớ đệm**: Vào **Cài đặt -> Tab `3. Hệ thống & Bộ nhớ đệm`** -> xác nhận hiện `InMemory` + `Đang hoạt động` + có số khóa > 0, bấm thử **`Xóa bộ nhớ đệm`**.
7. **Kiểm tra Email SMTP**: Thử chức năng **Quên mật khẩu OTP** hoặc **Cảnh báo suy giảm sức khỏe** -> kiểm tra hòm thư nhận được email và có bản ghi trong **Nhật ký gửi email**.

---

## Giai Đoạn 6: Vận Hành, Cập Nhật Code & Sao Lưu Định Kỳ

### 1. Khi bạn sửa code Backend và muốn cập nhật lên VPS (KHÔNG mất dữ liệu SQL)
```bash
cd /opt/vnuacare/VnuaCare-API
git pull
docker compose --profile tunnel up -d --build api
```

### 2. Sao lưu định kỳ dữ liệu từ VPS về máy Windows
```bash
# Chạy trên VPS để tạo bản backup nén theo ngày
source /opt/vnuacare/VnuaCare-API/.env
DATE=$(date +%Y%m%d_%H%M)
docker exec vnuacare-sqlserver mkdir -p /var/opt/mssql/backup
docker exec vnuacare-sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -C \
  -Q "BACKUP DATABASE [VnuaCareDB] TO DISK = N'/var/opt/mssql/backup/VnuaCareDB_${DATE}.bak' WITH FORMAT, INIT, COMPRESSION;"
docker cp "vnuacare-sqlserver:/var/opt/mssql/backup/VnuaCareDB_${DATE}.bak" "/opt/vnuacare/VnuaCareDB_${DATE}.bak"
tar -czf "/opt/vnuacare/VnuaCareDB_${DATE}.bak.tar.gz" -C /opt/vnuacare "VnuaCareDB_${DATE}.bak"
rm -f "/opt/vnuacare/VnuaCareDB_${DATE}.bak"
```

### 3. Bảng xử lý nhanh 5 lỗi hay gặp nhất khi triển khai VPS

| Lỗi gặp phải | Nguyên nhân phổ biến | Cách xử lý ngay |
|---|---|---|
| **HTTP `502 Bad Gateway` từ Cloudflare** | Ô Service URL trên Cloudflare Tunnel gõ nhầm `https://api:5049` hoặc `localhost:5049`, hoặc container `api` chưa khởi chạy xong. | Đổi Service URL thành **`http://api:5049`** và kiểm tra `docker compose logs api`. |
| **Lỗi `CORS policy` trên `https://vnuacare.online`** | Tên miền trong `CORS_ORIGIN_1..3` của file `.env` thiếu hoặc có dấu `/` thừa ở cuối (hoặc đang truy cập qua link `*.pages.dev`). | Ghi đúng không có `/` ở cuối (VD: `https://vnuacare.online`), sau đó chạy `docker compose --profile tunnel up -d api`. |
| **Lỗi `manifest unknown` khi build `Dockerfile` (`.NET 11`)** | Image `mcr.microsoft.com/dotnet/sdk:11.0` trên MCR đổi sang tag preview cụ thể (VD: `11.0-preview`) tại thời điểm build trên VPS. | Kiểm tra tag đang có trên MCR (`mcr.microsoft.com/v2/dotnet/sdk/tags/list`) và chỉnh dòng `FROM` trong `Dockerfile` theo đúng tag đó. |
| **Container `vnuacare-sqlserver` tự tắt (`Exited 137`)** | VPS thiếu RAM (< 2 GB RAM thực và chưa bật Swap). | Tạo Swap 2 GB như Giai đoạn 2 (hoặc nâng VPS lên 4 GB RAM). |
| **Quên mật khẩu báo "Mã xác thực không hợp lệ"** | `ENABLE_CACHE` trong `.env` bị đặt `false` hoặc quên điền. | Đặt `ENABLE_CACHE=true`, `CACHE_PROVIDER=InMemory` rồi `docker compose --profile tunnel up -d api`. |
