# 10. Giải Thích Chi Tiết Toàn Bộ Cấu Hình Docker, Docker Compose, Nginx & Triển Khai VnuaCare

> **Phạm vi tài liệu**: Giải thích tường tận từ A đến Z toàn bộ phần đóng gói & triển khai bằng **Docker** đã được thêm ở cả 2 kho mã nguồn:
> - **`VnuaCare-API`** (commit `b278a5b` — 7 file: `Dockerfile`, `docker-compose.yml`, `.dockerignore`, `.env.example`, `.gitignore`, `docker/db-init/init-db.sh`, `docker/db-init/init.sql`)
> - **`VnuaCare-UI`** (commit `a5b9752` — 3 file: `Dockerfile`, `nginx.conf`, `.dockerignore`)
>
> Kèm sơ đồ luồng mạng giữa các Container, giải thích ý nghĩa từng dòng cấu hình, bảng lệnh vận hành thực tế và **5 điểm kỹ thuật quan trọng đã rà soát kỹ** cần xử lý trước khi đưa lên VPS chạy thật.

---

## 1. Docker Trong Dự Án Này Đã Làm Những Gì? (Bức Tranh Tổng Thể)

Thay vì khi chạy demo hoặc đưa lên máy chủ (VPS) bạn phải tự tay cài từng thứ: SQL Server, .NET SDK, Node.js, Nginx, cấu hình cổng, tạo DB, nạp file `.sql` thủ công... thì toàn bộ cấu hình Docker vừa thêm đã **đóng gói trọn bộ hệ thống thành 5 Container (hộp chạy độc lập)** giao tiếp với nhau trong cùng 1 mạng ảo nội bộ **`vnuacare-net`** (kiểu `bridge`). Chỉ cần **1 lệnh `docker compose up -d --build`** là cả CSDL + Backend + Frontend tự dựng và nối với nhau hoàn chỉnh.

```mermaid
flowchart LR
    INTERNET["Người dùng Internet\nTrình duyệt / Điện thoại"] -->|"HTTPS\nvnuacare.online"| CF["5. vnuacare-cloudflared\nCloudflare Tunnel\n(Bật khi có --profile tunnel)"]
    CF -->|"HTTP :80"| UI["4. vnuacare-ui\nNginx 1.27 Alpine\nPhục vụ React build + Proxy"]
    LOCAL["Truy cập Local\nhttp://localhost:8080"] --> UI

    UI -->|"File tĩnh SPA\nindex.html, /assets/*"| UI
    UI -->|"Reverse Proxy\n/api/* và /hubs/*"| API["3. vnuacare-api\nASP.NET Core API\nCổng nội bộ :5049"]
    CF -.->|"Tùy chọn tách domain\napi.vnuacare.online"| API

    API -->|"TDS :1433\nEF Core + Dapper"| SQL[("1. vnuacare-sqlserver\nSQL Server 2022 Express\n127.0.0.1:1433")]
    INIT["2. vnuacare-sqlserver-init\nContainer chạy 1 lần\ninit-db.sh -> init.sql"] -->|"Tạo DB & 25 bảng\n(chỉ chạy nếu chưa có bảng)"| SQL
    SQL --- VOL[("Docker Volume bền vững\nvnuacare_sqlserver_data")]
```

### Bảng tổng hợp 5 Container trong `docker-compose.yml`

| STT | Service / Tên Container | Nguồn Image | Cổng (Port) | Chính sách khởi động lại | Nhiệm vụ cụ thể |
| :---: | :--- | :--- | :--- | :--- | :--- |
| 1 | `sqlserver` (`vnuacare-sqlserver`) | `mcr.microsoft.com/mssql/server:2022-latest` (`linux/amd64`) | `127.0.0.1:1433 -> 1433` | `unless-stopped` | Máy chủ SQL Server 2022 Express lưu toàn bộ `VnuaCareDB` vào Volume bền vững `vnuacare_sqlserver_data`. |
| 2 | `sqlserver-init` (`vnuacare-sqlserver-init`) | `mcr.microsoft.com/mssql/server:2022-latest` | Không mở cổng | `"no"` (chạy 1 lần) | Đợi `sqlserver` đạt trạng thái `healthy` rồi chạy `init-db.sh` để tự tạo DB và nạp `init.sql` (25 bảng + dữ liệu mẫu). |
| 3 | `api` (`vnuacare-api`) | Build từ `VnuaCare-API/Dockerfile` | `${API_PORT:-5049} -> 5049` | `unless-stopped` | Máy chủ Backend ASP.NET Core (13 Controller, CQRS, JWT, MailKit, QuestPDF, Cache). Chỉ bật sau khi `sqlserver-init` chạy thành công. |
| 4 | `ui` (`vnuacare-ui`) | Build từ `../VnuaCare-UI/Dockerfile` | `${UI_PORT:-8080} -> 80` | `unless-stopped` | Web Server **Nginx 1.27 Alpine** chứa bản build tĩnh React/Vite và làm Reverse Proxy (máy chủ trung gian) chuyển `/api/*` sang `http://api:5049`. |
| 5 | `cloudflared` (`vnuacare-cloudflared`) | `cloudflare/cloudflared:latest` | Không mở cổng | `unless-stopped` (chỉ chạy với `--profile tunnel`) | Tạo đường hầm mã hóa từ VPS ra tên miền thật (`vnuacare.online`) có sẵn HTTPS của Cloudflare mà không cần mở cổng 80/443 hay cài chứng chỉ SSL trên VPS. |

---

## 2. Giải Thích Chi Tiết Từng File Trong `VnuaCare-API`

### 2.1. `VnuaCare-API/Dockerfile` — Đóng gói Backend 2 giai đoạn (Multi-stage Build)

File `Dockerfile` chia thành **2 giai đoạn (Stage)** để image cuối cùng vừa gọn nhẹ vừa bảo mật:

- **Stage 1 (`build`) — Dùng `mcr.microsoft.com/dotnet/sdk:11.0`**:
  1. `WORKDIR /src`: Đặt thư mục làm việc bên trong container build.
  2. `COPY ["global.json", "./"]` và `COPY` riêng 5 file `.csproj` (`API`, `Business`, `Data`, `Infrastructure`, `Shared`) trước, sau đó chạy `RUN dotnet restore "VnuaCare.API/VnuaCare.API.csproj"`.
     - **Lý do kỹ thuật**: Tận dụng **Docker Layer Cache** (bộ nhớ đệm từng lớp khi build). Khi bạn chỉ sửa code `.cs` mà không thêm/sửa gói NuGet trong `.csproj`, Docker tái sử dụng lớp `dotnet restore` cũ, rút ngắn thời gian build từ vài phút xuống chỉ còn vài giây.
  3. `COPY . .` -> `RUN dotnet publish "VnuaCare.API/VnuaCare.API.csproj" -c Release -o /app/publish --no-restore`: Biên dịch toàn bộ mã nguồn sang bản tối ưu `Release` vào `/app/publish`.

- **Stage 2 (`final`) — Dùng `mcr.microsoft.com/dotnet/aspnet:11.0`**:
  1. Chỉ chứa Runtime ASP.NET Core (không chứa SDK biên dịch, không chứa mã nguồn `.cs` gốc).
  2. Chuyển sang `USER root` tạm để cài 3 gói hệ thống Linux bằng `apt-get`:
     - `libfontconfig1`: Thư viện quản lý phông chữ cho thư viện vẽ PDF (`QuestPDF`).
     - `fonts-dejavu-core`: Bộ phông chữ Unicode hỗ trợ tiếng Việt có dấu trên Linux.
     - `curl`: Tiện ích kiểm tra trạng thái sức khỏe (healthcheck) bên trong container.
     - `rm -rf /var/lib/apt/lists/*`: Dọn rác cache của `apt` để giữ dung lượng image nhỏ.
  3. `COPY --from=build /app/publish .`: Chỉ chép thành phẩm `.dll` từ Stage 1 sang `/app`.
  4. **Bảo mật Non-root (chạy không dùng quyền quản trị tối cao)**:
     - `RUN chown -R $APP_UID:$APP_UID /app` và `USER $APP_UID`: Ép tiến trình `dotnet VnuaCare.API.dll` chạy dưới người dùng thường của Linux, hạn chế rủi ro nếu kẻ tấn công khai thác được lỗ hổng trong ứng dụng.
  5. `ENV ASPNETCORE_ENVIRONMENT=Production` và `ASPNETCORE_HTTP_PORTS=5049`, `EXPOSE 5049`, `ENTRYPOINT ["dotnet", "VnuaCare.API.dll"]`: Khởi chạy API lắng nghe HTTP ở cổng `5049`.

---

### 2.2. `VnuaCare-API/.dockerignore` — Lọc file rác & bảo vệ mật khẩu

Khi chạy `docker build`, Docker sẽ **bỏ qua hoàn toàn** các mục sau để không bị gửi vào Build Context:
- Thư mục công cụ & biên dịch cục bộ: `.git`, `.vs`, `.vscode`, `.idea`, `bin`, `obj`, `logs`.
- Tài liệu & file triển khai: `docs/`, `docker/`, `docker-compose*.yml`, `*.md`.
- **File chứa thông tin mật**: `.env`, `.env.*`, và đặc biệt là **`VnuaCare.API/appsettings.json`**.
  - **Ý nghĩa**: Đảm bảo mật khẩu SQL Server (`sa`), mật khẩu ứng dụng Gmail (`SmtpPass`) và khóa bí mật JWT ở máy cá nhân **không bao giờ bị đóng gói cứng vào Docker Image**. Mọi thông số môi trường thật được bơm động từ file `.env` thông qua `docker-compose.yml`.

---

### 2.3. `VnuaCare-API/docker-compose.yml` — Điều phối 5 Container theo đúng thứ tự

File `docker-compose.yml` giải quyết bài toán khó nhất khi chạy nhiều container cùng lúc: **thứ tự khởi động (Startup Ordering)** và **truyền cấu hình không sửa code**:

1. **Bước 1 — `sqlserver` khởi động trước**:
   - `ACCEPT_EULA: "Y"`, `MSSQL_PID: "Express"` (bản SQL Server 2022 Express miễn phí), `TZ: "Asia/Ho_Chi_Minh"` (đồng bộ giờ Việt Nam).
   - `MSSQL_SA_PASSWORD: "${MSSQL_SA_PASSWORD:?...}"`: Cú pháp `:?` bắt buộc bạn phải điền mật khẩu trong `.env`, nếu quên Docker Compose báo lỗi ngay thay vì chạy với mật khẩu rỗng.
   - `ports: - "127.0.0.1:${SQL_PORT:-1433}:1433"`: **Rất an toàn** — chỉ lắng nghe trên `127.0.0.1` của máy chủ VPS (người ngoài Internet không thể quét trực tiếp cổng `1433` để dò mật khẩu `sa`, trong khi container `api` vẫn nối được qua mạng nội bộ `vnuacare-net`).
   - `volumes: - vnuacare_sqlserver_data:/var/opt/mssql`: Lưu toàn bộ file `.mdf`/`.ldf` của SQL Server vào ổ đĩa ảo bền vững của Docker -> khi xóa/tạo lại container hoặc cập nhật code mới, **dữ liệu khám sức khỏe vẫn còn nguyên 100%**.
   - `healthcheck`: Cứ 10 giây chạy `sqlcmd -Q "SELECT 1"` (tối đa 15 lần, đợi khởi động 30 giây). Chỉ khi SQL Server trả lời được truy vấn thật thì trạng thái mới chuyển sang **`healthy`**.

2. **Bước 2 — `sqlserver-init` chạy sau khi `sqlserver` đạt `service_healthy`**:
   - Khai báo `depends_on: sqlserver: condition: service_healthy`.
   - Gắn thư mục `./docker/db-init` vào `/init:ro` (`ro` = Read-Only, chỉ đọc) và chạy `/bin/bash /init/init-db.sh`.
   - `restart: "no"`: Chạy xong nhiệm vụ khởi tạo DB là tự kết thúc với mã thoát `0`.

3. **Bước 3 — `api` chỉ chạy sau khi `sqlserver-init` đạt `service_completed_successfully`**:
   - Đảm bảo 100% cơ sở dữ liệu và bảng biểu đã có sẵn trước khi Backend mở cổng nhận Request.
   - **Cơ chế truyền biến môi trường chuẩn .NET**: Trong ASP.NET Core, dấu hai gạch dưới `__` tự động thay cho dấu `:` trong `appsettings.json`. Ví dụ:
     - `ConnectionStrings__DefaultConnection`: Kết nối bằng tên container `Server=sqlserver,1433` (DNS nội bộ của Docker tự phân giải `sqlserver` sang IP container DB).
     - `JwtSettings__Secret`, `JwtSettings__Issuer`, `JwtSettings__Audience`, `JwtSettings__AccessTokenExpirationMinutes`.
     - `CorsSettings__AllowedOrigins__0`, `__1`, `__2` (mảng tên miền được phép gọi API).
     - `EmailSettings__SmtpServer`, `SmtpPort`, `SmtpUser`, `SmtpPass`, `SenderName`, `SenderEmail`, `EnableSsl`.

4. **Bước 4 — `ui` build trực tiếp từ `../VnuaCare-UI`**:
   - `context: ../VnuaCare-UI`: Docker Compose đứng từ thư mục `VnuaCare-API` nhưng sang thư mục anh em `../VnuaCare-UI` để build Frontend!
   - **Điều kiện bắt buộc**: Trên máy local hoặc VPS, hai thư mục `VnuaCare-API` và `VnuaCare-UI` **phải nằm cùng một thư mục cha**.
   - Truyền đối số lúc build `args: VITE_API_BASE_URL: "${VITE_API_BASE_URL:-}"` (mặc định chuỗi rỗng).

5. **Bước 5 — `cloudflared` (tùy chọn với `profiles: ["tunnel"]`)**:
   - Khi chạy bình thường `docker compose up -d`, service có `profiles: ["tunnel"]` sẽ **không chạy** (tiện cho chạy test nội bộ `localhost:8080`).
   - Khi chạy trên VPS có tên miền thật, chạy `docker compose --profile tunnel up -d`: container sẽ dùng `CLOUDFLARE_TUNNEL_TOKEN` mở kết nối ra mạng Cloudflare Zero Trust. Trên bảng điều khiển Cloudflare chỉ cần trỏ:
     - `vnuacare.online` -> `http://ui:80`
     - `api.vnuacare.online` -> `http://api:5049` (nếu muốn mở riêng cổng API/Swagger).

---

### 2.4. Tự động khởi tạo Cơ sở dữ liệu (`docker/db-init/init-db.sh` & `init.sql`)

#### Cách chạy an toàn (Idempotent) của `init-db.sh`
1. Đặt mã hóa UTF-8 (`LANG=C.UTF-8`, `LC_ALL=C.UTF-8`) và bật `set -euo pipefail` (dừng ngay nếu có bất kỳ lệnh nào lỗi).
2. Vòng lặp kiểm tra kết nối `sqlserver:1433` tối đa 60 lần (mỗi 2 giây).
3. Tạo database `[VnuaCareDB]` nếu chưa có: `IF DB_ID(N'VnuaCareDB') IS NULL CREATE DATABASE [VnuaCareDB];`.
4. Kiểm tra xem bảng `dbo.vc_users` đã tồn tại chưa (`OBJECT_ID(N'dbo.vc_users', N'U')`):
   - **Nếu đã có (`1`)**: Bỏ qua bước nạp `init.sql` -> **bảo toàn toàn bộ dữ liệu cũ** khi restart hệ thống.
   - **Nếu chưa có (`0`)**: Chạy `sqlcmd ... -f 65001 -b -i /init/init.sql` (cờ `-f 65001` bắt buộc để nạp chuẩn tiếng Việt UTF-8 không bị lỗi dấu `?`, cờ `-b` dừng ngay nếu có lỗi SQL).

#### Nội dung chi tiết của `docker/db-init/init.sql` (843 dòng)
- Đã loại bỏ `CREATE SCHEMA dbo;` và tiền tố tên DB cứng để chạy được trên mọi môi trường SQL Server / Cloud.
- Đã đồng bộ cột `dbo.vc_users.full_name` và bảng `dbo.vc_email_logs` khớp EF Core hiện tại; đổi `full_name` ở `vc_staffs`/`vc_doctors` sang cho phép `NULL` để không lỗi khi EF Core thêm mới.
- Sắp xếp đúng thứ tự Khóa ngoại (bảng cha -> bảng con), tạo đủ **25 bảng** (gồm **15 bảng lõi đang dùng trực tiếp trong Backend/UI** + **10 bảng mở rộng** thiết kế sẵn: `vc_disease_catalog`, `vc_health_record_diagnoses`, `vc_medical_services`, `vc_staff_registered_services`, `vc_campaign_registrations`, `vc_medication_catalog`, `vc_prescriptions`, `vc_prescription_details`, `vc_imaging_attachments`, `vc_audit_logs`).
- Nạp sẵn dữ liệu mẫu ban đầu: Đợt khám, Khoa/Phòng, Chuyên khoa, Tài khoản, Bác sĩ, Cán bộ, 34 chỉ số xét nghiệm chuẩn, và 1 hồ sơ khám mẫu đủ Sinh tồn + Nội khoa + Chuyên khoa lẻ + CĐHA + Xét nghiệm.

---

### 2.5. File mẫu biến môi trường (`.env.example`)
Chứa 6 nhóm biến cần sao chép sang `.env` (`cp .env.example .env`) trước khi chạy:
1. SQL Server (`MSSQL_SA_PASSWORD`, `DB_NAME`, `SQL_PORT`)
2. Cổng mở ra ngoài (`UI_PORT=8080`, `API_PORT=5049`)
3. Frontend (`VITE_API_BASE_URL=` để trống dùng chung domain qua Nginx)
4. JWT & CORS (`JWT_SECRET`, `JWT_ISSUER`, `JWT_AUDIENCE`, `JWT_EXPIRATION_MINUTES`, `CORS_ORIGIN_1..3`)
5. SMTP Email (`SMTP_SERVER`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `SMTP_SENDER_NAME`, `SMTP_SENDER_EMAIL`, `SMTP_ENABLE_SSL`)
6. Cloudflare Tunnel (`CLOUDFLARE_TUNNEL_TOKEN`)

---

## 3. Giải Thích Chi Tiết Từng File Trong `VnuaCare-UI`

### 3.1. `VnuaCare-UI/Dockerfile` — Multi-stage Build (`Node 22` -> `Nginx 1.27`)
- **Stage 1 (`node:22-alpine`)**:
  - `COPY package.json package-lock.json ./` rồi `RUN npm ci` (cài đúng phiên bản khóa trong lockfile, tận dụng Docker Layer Cache).
  - Nhận biến build `ARG VITE_API_BASE_URL=""` và `ENV VITE_API_BASE_URL=${VITE_API_BASE_URL}`.
  - Chạy `RUN npm run build` để Vite đóng gói React thành các file tĩnh trong `/app/dist`.
- **Stage 2 (`nginx:1.27-alpine`)**:
  - Chép `nginx.conf` vào `/etc/nginx/conf.d/default.conf`.
  - Chép toàn bộ thư mục `/app/dist` sang `/usr/share/nginx/html`.
  - Mở cổng `80` và chạy `nginx -g "daemon off;"` (giữ Nginx chạy ở foreground để Docker không tưởng container đã tắt).
  - **Lợi ích**: Image cuối chỉ khoảng ~45 MB (bỏ toàn bộ Node.js và `node_modules` nặng hàng trăm MB) và không lộ mã nguồn React gốc.

### 3.2. `VnuaCare-UI/nginx.conf` — Web Server & Reverse Proxy
| Chỉ thị trong `nginx.conf` | Cơ chế hoạt động & Lý do cần có |
|---|---|
| `resolver 127.0.0.11 valid=30s ipv6=off;` + `set $api_upstream http://api:5049;` | Dùng máy chủ DNS nội bộ `127.0.0.11` của Docker để phân giải tên `api` ở thời điểm có request. Nếu viết thẳng `proxy_pass http://api:5049` không qua biến, Nginx sẽ **chết ngay lúc khởi động** nếu container `api` đang restart hoặc đổi IP. |
| `gzip on;` (`gzip_min_length 1024;`) | Tự nén file JS, CSS, JSON, SVG lớn hơn 1 KB trước khi trả về trình duyệt, giúp giảm ~60–70% dung lượng tải trang. |
| `location /api/` (`proxy_pass`, `X-Real-IP`, `X-Forwarded-For`, `X-Forwarded-Proto`, `client_max_body_size 25M`) | Chuyển tiếp mọi gọi API `/api/v1/...` từ trình duyệt sang container Backend `api:5049`. Vì trình duyệt chỉ gọi cùng một tên miền (`https://vnuacare.online/api/...` — Same-Origin), **triệt tiêu hoàn toàn lỗi CORS**! Đồng thời cho phép tải lên dữ liệu tối đa 25 MB. |
| `location /hubs/` (`Upgrade`, `Connection "upgrade"`) | Hỗ trợ kết nối WebSocket cho SignalR nếu sau này bật thông báo thời gian thực. |
| `location /assets/` (`expires 30d; Cache-Control "public, immutable"`) | File build của Vite luôn có mã băm (hash) trong tên file, nên cho phép trình duyệt lưu cache 30 ngày giúp tải lại cực nhanh mà không lo dính code cũ. |
| `location / { try_files $uri $uri/ /index.html; }` | **SPA Fallback** (dự phòng cho ứng dụng đơn trang React): Khi người dùng bấm F5 ở bất kỳ đường dẫn nào, Nginx đều trả về `index.html` để React Router xử lý, tránh lỗi `404 Not Found`. |

### 3.3. `VnuaCare-UI/.dockerignore`
Loại bỏ `.git`, `node_modules`, `dist`, `docs`, `.env`, `.env.*`, `*.md` để tăng tốc build và tránh gửi `node_modules` cục bộ vào container Linux.

---

## 4. Rà Soát Kỹ: 5 Điểm Kỹ Thuật Quan Trọng Cần Chú Ý / Sửa Trước Khi Chạy Docker Thật

Qua quá trình đối chiếu chéo toàn bộ file Docker vừa thêm với mã nguồn thực tế trong `VnuaCare-API`, có **5 điểm rất quan trọng** bạn cần biết rõ:

### Điểm 1 (Cần sửa): Bộ nhớ đệm (Cache) đang bị TẮT khi chạy bằng Docker
- **Nguyên nhân**: `.dockerignore` đã loại `VnuaCare.API/appsettings.json`, còn trong `docker-compose.yml` mục `api.environment` **chưa khai báo** các biến môi trường cho Cache.
- **Hệ quả**: Khi chạy trong Docker, `AppSettings:EnableCache` bị `null` -> `InMemoryCacheService` tắt hoàn toàn; vào Tab 3 *Hệ thống & Bộ nhớ đệm* sẽ báo **Đang tắt**.
- **Cách khắc phục**: Bổ sung vào `api.environment` trong `docker-compose.yml`:
  ```yaml
  AppSettings__EnableCache: "${ENABLE_CACHE:-true}"
  AppSettings__CacheProvider: "${CACHE_PROVIDER:-InMemory}"
  RedisSettings__TimeLiveSeconds: "${CACHE_TTL_SECONDS:-300}"
  ```
  *(Nếu sau này muốn chạy Redis thật trong Docker, chỉ cần thêm 1 service `redis:7-alpine` trong `docker-compose.yml`, đổi `CACHE_PROVIDER=Redis` và truyền `RedisSettings__Configuration: "redis:6379"`.)*

### Điểm 2 (Cần sửa): Font chữ `Arial` khi xuất PDF (`QuestPDF`) trên Linux Docker
- **Nguyên nhân**: Trong [HealthCheckupDocument.cs](file:///C:/Users/Admin/Documents/GitHub/VnuaCare-API/VnuaCare.Infrastructure/Pdf/HealthCheckupDocument.cs#L52) đang đặt `.FontFamily("Arial")`. Trên Windows có sẵn font `Arial`, nhưng trong `VnuaCare-API/Dockerfile` (Linux Debian) chỉ cài gói `fonts-dejavu-core` (chứa font `DejaVu Sans`, **không có font `Arial`**).
- **Hệ quả**: Khi triển khai lên VPS Linux và bấm **Xuất phiếu PDF**, `QuestPDF 2023.12.6` có thể ném lỗi không tìm thấy font `Arial` hoặc hiển thị sai dấu tiếng Việt.
- **Cách khắc phục**: Đổi `.FontFamily("Arial")` sang `.FontFamily("DejaVu Sans")` (hoặc nhúng file font `.ttf` tiếng Việt trực tiếp vào project và đăng ký bằng `FontManager.RegisterFont`).

### Điểm 3 (Cần kiểm tra kỹ khi build): Khác lệch `TargetFramework` (`.NET 11` vs `.NET 9`)
- **Hiện trạng thực tế kiểm tra từ 5 file `.csproj` và `global.json`**:
  - `global.json` đang đặt `"version": "11.0.0", "allowPrerelease": true`.
  - `VnuaCare.API.csproj` đang đặt `<TargetFramework>net11.0</TargetFramework>`, trong khi 4 project còn lại (`Business`, `Data`, `Infrastructure`, `Shared`) đang là `net9.0`, và các gói NuGet đang dùng bản `9.0.2`.
  - `VnuaCare-API/Dockerfile` đang kéo `mcr.microsoft.com/dotnet/sdk:11.0` và `mcr.microsoft.com/dotnet/aspnet:11.0`.
- **Rủi ro**: Nếu thời điểm build trên VPS, tag chính thức `11.0` chưa phát hành hoặc đổi sang tag `11.0-preview`, lệnh `docker compose build` có thể báo lỗi `manifest unknown`.
- **Khuyến nghị**: Nếu muốn build ổn định 100% ở mọi VPS và khớp toàn bộ 5 project + gói NuGet `9.0.2`, nên đồng bộ `VnuaCare.API.csproj` về `net9.0` và `Dockerfile` về `mcr.microsoft.com/dotnet/sdk:9.0` + `aspnet:9.0` (hoặc giữ `11.0` nếu VPS/Docker Hub đã có sẵn image `11.0` chính thức).

### Điểm 4 (Khuyến nghị bảo mật trên VPS): Khóa cổng `5049` của container `api`
- Hiện tại `sqlserver` đã khóa rất tốt với `127.0.0.1:1433:1433`, nhưng `api` đang mở `"${API_PORT:-5049}:5049"` ra toàn mạng (`0.0.0.0`).
- Nếu trên VPS mọi truy cập từ người dùng đều đi qua Nginx (`ui`) hoặc Cloudflare Tunnel (`cloudflared`), nên đổi thành `"127.0.0.1:${API_PORT:-5049}:5049"` để tránh phơi cổng HTTP thô của Backend trực tiếp ra IP công cộng VPS.

### Điểm 5 (Cảnh báo nhẹ trong log): `UseHttpsRedirection()` phía sau Reverse Proxy
- Trong `Program.cs`, ở môi trường `Production`, `app.UseHttpsRedirection()` đang được bật. Vì trong mạng Docker nội bộ, Nginx/Cloudflare gọi vào `http://api:5049` (HTTP thuần, SSL đã được Cloudflare xử lý ở lớp ngoài — SSL Termination), ASP.NET Core sẽ ghi 1 dòng cảnh báo nhẹ *"Failed to determine the https port for redirect"* khi khởi động. Điều này không làm hỏng API, nhưng nếu muốn log sạch tuyệt đối thì chỉ bật `UseHttpsRedirection()` khi có cấu hình HTTPS trực tiếp, hoặc thêm `UseForwardedHeaders()` nhận `X-Forwarded-Proto`.

---

## 5. Bộ Lệnh Chạy & Vận Hành Docker Thực Tế

### Cấu trúc thư mục bắt buộc trên máy / VPS
```text
/opt/vnuacare/  (hoặc C:\Users\Admin\Documents\GitHub\)
├── VnuaCare-API/   <-- Chứa docker-compose.yml, .env, Dockerfile, docker/db-init/
└── VnuaCare-UI/    <-- Chứa Dockerfile, nginx.conf
```

### Các lệnh vận hành chuẩn

```bash
# 1. Vào thư mục Backend và tạo file cấu hình thật .env từ file mẫu
cd VnuaCare-API
cp .env.example .env
# (Mở file .env để điền MSSQL_SA_PASSWORD, JWT_SECRET, SMTP_PASS, CLOUDFLARE_TUNNEL_TOKEN...)

# 2A. Chạy nội bộ (Local / Demo — truy cập Web tại http://localhost:8080)
docker compose up -d --build

# 2B. Chạy trên VPS có tên miền thật qua Cloudflare Tunnel (https://vnuacare.online)
docker compose --profile tunnel up -d --build

# 3. Kiểm tra trạng thái các container (sqlserver: healthy, sqlserver-init: Exited 0, api & ui: Up)
docker compose ps

# 4. Xem log khởi tạo CSDL lần đầu hoặc theo dõi log API/Nginx
docker compose logs sqlserver-init
docker compose logs -f api
docker compose logs -f ui

# 5. Cập nhật code mới mà KHÔNG làm mất dữ liệu SQL Server
docker compose up -d --build api ui

# 6. Tắt toàn bộ hệ thống (GIỮ NGUYÊN dữ liệu CSDL trong Volume)
docker compose down

# 7. CHỈ DÙNG KHI MUỐN XÓA SẠCH DATABASE ĐỂ NẠP LẠI init.sql TỪ ĐẦU
docker compose down -v
```
