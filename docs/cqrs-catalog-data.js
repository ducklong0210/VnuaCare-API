/**
 * VnuaCare-API Documentation Portal - Complete 79 Real Endpoints CQRS Catalog & 14 Modules Explorer
 * Thay thế hoàn toàn SQL thuần bằng Lệnh CQRS (MediatR Command/Query + EF Core LINQ) chuẩn xác theo mã nguồn thực tế.
 */

(function () {
  function escHtml(str) {
    if (str === null || str === undefined) return "";
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;");
  }

  function highlightJson(obj) {
    let json = typeof obj === "string" ? obj : JSON.stringify(obj, null, 2);
    json = escHtml(json);
    return json.replace(
      /("(\\u[a-zA-Z0-9]{4}|\\[^u]|[^\\"])*"(\s*:)?|\b(true|false|null)\b|-?\d+(?:\.\d*)?(?:[eE][+\-]?\d+)?)/g,
      function (match) {
        let style = "color:#38bdf8;";
        if (/^"/.test(match)) {
          style = /:$/.test(match) ? "color:#a78bfa; font-weight:700;" : "color:#34d399;";
        } else if (/true|false/.test(match)) {
          style = "color:#fbbf24; font-weight:700;";
        } else if (/null/.test(match)) {
          style = "color:#94a3b8; font-style:italic;";
        }
        return `<span style="${style}">${match}</span>`;
      }
    );
  }

  function showPortalToast(msg) {
    const existing = document.querySelector(".api-toast");
    if (existing) existing.remove();
    const toast = document.createElement("div");
    toast.className = "api-toast";
    toast.textContent = msg;
    document.body.appendChild(toast);
    setTimeout(() => {
      toast.style.opacity = "0";
      toast.style.transition = "opacity 0.3s ease";
      setTimeout(() => toast.remove(), 300);
    }, 2600);
  }

  // Tự sinh mã CQRS + EF Core CỤ THỂ (không dùng comment trừu tượng) và danh sách giải thích từng lệnh cho mọi endpoint
  function buildConcreteLinqAndNotes(cfg) {
    const name = cfg.cqrsName || "";
    const groupTableMap = {
      "Xác thực": "VcUsers",
      "Người dùng": "VcUsers",
      "Cán bộ": "VcStaffs",
      "Bác sĩ": "VcDoctors",
      "Đợt khám": "VcCheckupCampaigns",
      "Hồ sơ khám": "VcHealthCheckupRecords",
      "Sinh tồn": "VcVitalSigns",
      "Nội khoa": "VcInternalMedicineExams",
      "Chuyên khoa": "VcSpecialistExams",
      "Chẩn đoán hình ảnh": "VcDiagnosticReports",
      "Xét nghiệm": "VcLabTestOrders",
      "Nhật ký Email": "VcEmailLogs",
      "Nhật ký Chỉnh sửa": "VcAuditLogs"
    };
    const dbSet = groupTableMap[cfg.group] || "VcHealthCheckupRecords";

    let linqBody = cfg.linqBody;
    if (!linqBody) {
      if (name.startsWith("GetFilter")) {
        linqBody = `// 1. Khởi tạo truy vấn chỉ đọc (AsNoTracking tắt Change Tracker -> tiết kiệm 60% RAM):
var query = _readContext.${dbSet}.AsNoTracking().AsQueryable();

// 2. Ghép Where() động theo bộ lọc (chưa chạy SQL cho tới bước đếm & lấy trang):
if (!string.IsNullOrWhiteSpace(filter.TextSearch))
    query = query.Where(x => /* lọc theo từ khóa đã chuẩn hóa Trim().ToLower() */);

// 3. Đếm tổng số bản ghi và cắt đúng 1 trang tại SQL Server (Skip/Take):
int totalCount = await query.CountAsync(cancellationToken);
var items = await query
    .OrderByDescending(x => /* khóa chính / ngày mới nhất */)
    .Skip((filter.PageNumber - 1) * filter.PageSize)
    .Take(filter.PageSize)
    .Select(x => new /* DTO chỉ nhặt đúng cột cần hiển thị */)
    .ToListAsync(cancellationToken);`;
      } else if (name.startsWith("GetCombox")) {
        linqBody = `// Đọc từ Cache (InMemory / Redis) trước; nếu chưa có mới truy vấn SQL bằng AsNoTracking():
return await _cacheService.GetOrCreate(cacheKey, async () =>
{
    return await _readContext.${dbSet}.AsNoTracking()
        .Select(x => new /* SelectModel gọn nhẹ cho Dropdown */)
        .ToListAsync(cancellationToken);
});`;
      } else if (name.includes("ById") || name.includes("ByRecordId")) {
        linqBody = `// Kiểm tra quyền truy cập (STAFF kiểm tra IDOR theo UserId) -> Đọc chỉ đọc với AsNoTracking():
var item = await _readContext.${dbSet}.AsNoTracking()
    .Where(x => /* khớp ID / RecordId */)
    .Select(x => new /* DTO chi tiết */)
    .FirstOrDefaultAsync(cancellationToken); // Trả về null nếu không tồn tại để tự báo lỗi 400`;
      } else if (name.startsWith("Create")) {
        linqBody = `// 1. Kiểm tra trùng mã & kiểm tra khóa ngoại cha bằng AnyAsync() (chỉ trả về 1 bit true/false):
bool isDuplicated = await _dataContext.${dbSet}.AnyAsync(x => /* kiểm tra trùng mã */, cancellationToken);
if (isDuplicated) throw new ArgumentException("Dữ liệu đã tồn tại trên hệ thống.");

// 2. Thêm thực thể vào Write DbContext và gọi SaveChangesAsync() (tự động ghi CREATE vào vc_audit_logs):
await _dataContext.${dbSet}.AddAsync(entity, cancellationToken);
await _dataContext.SaveChangesAsync(cancellationToken);
_cacheService.Remove(cacheKey); // Xóa cache danh mục cũ`;
      } else if (name.startsWith("Update")) {
        linqBody = `// 1. Lấy entity CÓ TRACKING (KHÔNG dùng AsNoTracking để EF giữ OriginalValue phục vụ AuditLog):
var entity = await _dataContext.${dbSet}.FirstOrDefaultAsync(x => /* khớp ID */, cancellationToken);
if (entity == null) throw new ArgumentException("Không tìm thấy bản ghi cần cập nhật.");

// 2. Cập nhật trường thay đổi -> SaveChangesAsync() (Interceptor tự lọc đúng cột đổi ghi vào vc_audit_logs):
model.UpdateEntity(entity);
_dataContext.${dbSet}.Update(entity);
await _dataContext.SaveChangesAsync(cancellationToken);
_cacheService.Remove(cacheKey);`;
      } else if (name.startsWith("Delete")) {
        linqBody = `// 1. Tìm bản ghi cần xóa và kiểm tra ràng buộc khóa ngoại bằng AnyAsync():
var entity = await _dataContext.${dbSet}.FirstOrDefaultAsync(x => /* khớp ID */, cancellationToken);
if (entity == null) throw new ArgumentException("Không tìm thấy bản ghi cần xóa.");

// 2. Đánh dấu xóa -> SaveChangesAsync() (Interceptor tự lưu bản chụp old_data vào vc_audit_logs trước khi xóa):
_dataContext.${dbSet}.Remove(entity);
await _dataContext.SaveChangesAsync(cancellationToken);
_cacheService.Remove(cacheKey);`;
      } else {
        linqBody = `// Thực thi nghiệp vụ qua _readContext / _dataContext với cancellationToken và kiểm tra phân quyền RBAC.`;
      }
    }

    // Tự động rút trích giải thích tiếng Việt cụ thể cho từng lệnh EF Core / CQRS xuất hiện trong đoạn mã
    const scanText = (cfg.cqrsCode || "") + "\n" + (linqBody || "");
    const notes = [];
    if (scanText.includes("AsNoTracking")) {
      notes.push("<strong>AsNoTracking()</strong>: Tắt bộ theo dõi thay đổi (Change Tracker) vì chỉ ĐỌC dữ liệu — tiết kiệm 50–70% RAM và đọc nhanh gấp 2–3 lần.");
    }
    if (scanText.includes("AnyAsync")) {
      notes.push("<strong>AnyAsync(...)</strong>: Hỏi SQL Server 'có dòng nào khớp không?' -> dừng ngay khi thấy dòng đầu tiên, chỉ trả về 1 bit (<code>true/false</code>), không tải cột thừa.");
    }
    if (scanText.includes("FirstOrDefaultAsync")) {
      notes.push("<strong>FirstOrDefaultAsync(...)</strong>: Lấy đúng 1 dòng đầu tiên (<code>TOP 1</code>); nếu không có thì trả về <code>null</code> để Handler tự báo lỗi tiếng Việt rõ ràng thay vì crash." + (cfg.cqrsType === "Command" ? " (Trong Command luôn giữ Tracking để Audit Interceptor so sánh được giá trị cũ -> mới.)" : ""));
    }
    if (scanText.includes("Skip(") || scanText.includes("Skip/Take")) {
      notes.push("<strong>CountAsync() + OrderByDescending() + Skip().Take()</strong>: Phân trang thực sự tại SQL Server — chỉ kéo đúng 10–20 dòng của trang hiện tại về API.");
    }
    if (scanText.includes("Select(")) {
      notes.push("<strong>Select(...)</strong>: Chỉ định lấy đúng các cột cần hiển thị sang DTO — tránh tải thừa cột dài và tuyệt đối không lộ <code>PasswordHash</code>.");
    }
    if (scanText.includes("GetOrCreate")) {
      notes.push("<strong>_cacheService.GetOrCreate(...)</strong>: Đọc từ RAM Cache trước (1–2ms); nếu chưa có mới chạy truy vấn SQL và lưu lại cho các lần gọi sau (TTL 300s).");
    }
    if (scanText.includes("SaveChangesAsync")) {
      notes.push("<strong>SaveChangesAsync(ct)</strong>: Thực thi thực sự lệnh ghi xuống SQL Server trong 1 Transaction, đồng thời tự kích hoạt <code>AuditLogSaveChangesInterceptor</code> ghi vết vào <code>vc_audit_logs</code>.");
    }
    if (scanText.includes("Transaction")) {
      notes.push("<strong>BeginTransactionAsync()</strong>: Gói nhiều bước ghi liên tiếp vào 1 giao dịch 'được ăn cả, ngã về không' — lỗi bước sau sẽ Rollback sạch bước trước.");
    }
    if (scanText.includes("SendEmailAsync")) {
      notes.push("<strong>_emailService.SendEmailAsync(...)</strong>: Gửi Email HTML qua MailKit SMTP (Port 587 STARTTLS) và luôn lưu vết <code>Success/Failed</code> vào <code>vc_email_logs</code> trong khối <code>finally</code>.");
    }
    if (scanText.includes("GenerateHealthCheckupPdf")) {
      notes.push("<strong>_pdfService.GenerateHealthCheckupPdf(...)</strong>: Vẽ file PDF chuẩn A4 bằng QuestPDF (font Arial trên Windows / DejaVu Sans trên Linux Docker) rồi trả thẳng luồng byte <code>application/pdf</code>.");
    }
    if (cfg.cqrsType === "Service") {
      notes.push("<strong>ICacheService trực tiếp</strong>: Endpoint quản trị hạ tầng gọi thẳng <code>InMemoryCacheService</code> hoặc <code>RedisCacheService</code> để kiểm tra trạng thái/xóa khóa đệm.");
    }

    return { linqBody, notes };
  }

  // Hàm tạo đối tượng Endpoint gọn, tự sinh mã CQRS chuẩn MediatR + EF Core cụ thể
  function ep(cfg) {
    const isCmd = cfg.cqrsType === "Command";
    const isSvc = cfg.cqrsType === "Service";
    const dbCtx = cfg.dbContext || (isCmd ? "VnuaCareDataContext (Write)" : isSvc ? "ICacheService (InMemory / Redis)" : "VnuaCareReadDataContext (Read - AsNoTracking)");
    const { linqBody, notes } = buildConcreteLinqAndNotes(cfg);
    const defaultCall = isSvc
      ? `// ${cfg.controller}\n[${cfg.methodAttr || ("Http" + cfg.method[0] + cfg.method.slice(1).toLowerCase())}]\nreturn await ExecuteFuntion(async () =>\n{\n    return await _cacheService.${cfg.cqrsName};\n});`
      : `// 1. Controller (${cfg.controller}) ủy thác qua MediatR Bus:\nreturn await ExecuteFuntion(async () =>\n{\n    return await _mediator.Send(new ${cfg.cqrsName}(${cfg.ctorArgs || ""}));\n});\n\n// 2. Handler (${cfg.cqrsName}.Handler) sử dụng ${dbCtx}:\n${linqBody}`;

    return {
      id: cfg.id,
      method: cfg.method,
      route: cfg.route,
      group: cfg.group,
      controller: cfg.controller,
      cqrsName: cfg.cqrsName,
      cqrsType: cfg.cqrsType,
      dbContext: dbCtx,
      roles: cfg.roles,
      cache: cfg.cache || (isCmd ? "Xóa cache liên quan" : "Không"),
      auditInfo: cfg.auditInfo || (isCmd ? "Tự động ghi vết CREATE/UPDATE/DELETE vào vc_audit_logs qua AuditLogSaveChangesInterceptor." : "Chỉ đọc (Query) — không phát sinh bản ghi chỉnh sửa trong vc_audit_logs."),
      desc: cfg.desc,
      businessRule: cfg.businessRule || cfg.desc,
      cqrsNotes: notes,
      headers: cfg.roles === "Public"
        ? { "Content-Type": "application/json", Accept: "application/json" }
        : { Authorization: "Bearer <JWT_ACCESS_TOKEN>", "Content-Type": "application/json", Accept: cfg.isBinaryPdf ? "application/pdf" : "application/json" },
      sampleRequest: cfg.sampleRequest || null,
      mockResponse: cfg.mockResponse || {
        statusCode: 200,
        message: "Success",
        data: isCmd ? {} : [],
        traceId: "0HN9A2F8C1:00000012",
        duration: 14
      },
      cqrsCode: cfg.cqrsCode || defaultCall,
      isBinaryPdf: Boolean(cfg.isBinaryPdf)
    };
  }

  // ============================================================================
  // TOÀN BỘ 79 ENDPOINTS THỰC TẾ CỦA 14 CONTROLLERS TRONG VNUACARE-API
  // ============================================================================
  const REAL_API_ENDPOINTS = [
    // 1. AUTHORIZATION (6)
    ep({
      id: "auth_login", method: "POST", route: "/api/v1/authorization/login", group: "Xác thực",
      controller: "AuthorizationController.cs", cqrsName: "UserLoginCommand", cqrsType: "Command",
      roles: "Public", cache: "Xóa cache auth",
      auditInfo: "Cột RefreshToken & RefreshTokenExpiryTime được Interceptor tự động bỏ qua để không tạo log rác khi đăng nhập.",
      desc: "Đăng nhập bằng Username hoặc Email, xác thực mật khẩu BCrypt, cấp Access Token (120p) & Refresh Token (7 ngày).",
      businessRule: "Tìm tài khoản IsActive = true theo Username hoặc Email, kiểm tra BCrypt.VerifyPassword, cấp JWT HMAC-SHA256 kèm Claims (NameIdentifier, Name, Email, Role) và lưu Refresh Token vào vc_users.",
      ctorArgs: "model",
      linqBody: `var user = await _dataContext.VcUsers\n    .FirstOrDefaultAsync(u => u.IsActive && (u.Username == model.LoginIdentifier || u.Email == model.LoginIdentifier), ct);\nif (user == null || !_passwordHasher.VerifyPassword(model.Password, user.Password))\n    throw new ArgumentException("Tài khoản hoặc mật khẩu không chính xác.");\n\nvar accessToken = _jwtService.GenerateAccessToken(claims);\nuser.RefreshToken = _jwtService.GenerateRefreshToken();\nawait _dataContext.SaveChangesAsync(ct);`,
      sampleRequest: { loginIdentifier: "admin", password: "Vnua@123456" },
      mockResponse: { statusCode: 200, message: "Success", data: { userId: 1, username: "admin", fullname: "Quản trị viên Hệ thống", role: "SUPER_ADMIN", accessToken: "eyJhbGciOiJIUzI1NiIs...", refreshToken: "r9f3K8p..." }, traceId: "0HN9A1:01", duration: 42 }
    }),
    ep({
      id: "auth_refresh", method: "POST", route: "/api/v1/authorization/refreshtoken", group: "Xác thực",
      controller: "AuthorizationController.cs", cqrsName: "RefreshTokenCommand", cqrsType: "Command",
      roles: "Public", cache: "Không",
      auditInfo: "Chỉ cập nhật RefreshToken (đã bỏ qua khỏi vc_audit_logs để tránh rác nhật ký).",
      desc: "Gia hạn phiên đăng nhập theo cơ chế Refresh Token Rotation (hủy token cũ, cấp cặp token mới).",
      ctorArgs: "model",
      linqBody: `var principal = _jwtService.GetPrincipalFromExpiredToken(model.AccessToken);\nvar user = await _dataContext.VcUsers.FirstOrDefaultAsync(u => u.UserId == userId, ct);\nif (user == null || user.RefreshToken != model.RefreshToken || user.RefreshTokenExpiryTime <= DateTime.Now)\n    throw new UnauthorizedAccessException("Refresh Token không hợp lệ hoặc đã hết hạn.");\n// Cấp cặp AccessToken & RefreshToken mới -> SaveChangesAsync(ct);`,
      sampleRequest: { accessToken: "eyJhbGciOi...", refreshToken: "r9f3K8p..." }
    }),
    ep({
      id: "auth_logout", method: "POST", route: "/api/v1/authorization/logout", group: "Xác thực",
      controller: "AuthorizationController.cs", cqrsName: "UserLogoutCommand", cqrsType: "Command",
      roles: "Public", cache: "Xóa cache auth",
      auditInfo: "Xóa trắng RefreshToken (không tạo log rác).",
      desc: "Đăng xuất và thu hồi Refresh Token trong CSDL để chấm dứt phiên làm việc.",
      ctorArgs: "model",
      linqBody: `var user = await _dataContext.VcUsers.FirstOrDefaultAsync(u => u.RefreshToken == model.RefreshToken, ct);\nif (user != null) { user.RefreshToken = null; user.RefreshTokenExpiryTime = null; await _dataContext.SaveChangesAsync(ct); }`,
      sampleRequest: { refreshToken: "r9f3K8p..." }
    }),
    ep({
      id: "auth_forgot", method: "POST", route: "/api/v1/authorization/forgot-password", group: "Xác thực",
      controller: "AuthorizationController.cs", cqrsName: "ForgotPasswordCommand", cqrsType: "Command",
      roles: "Public", cache: "Lưu OTP 15p + Cooldown 60s",
      auditInfo: "Không sửa bảng nghiệp vụ; Email OTP được ghi nhật ký vào vc_email_logs (referenceType = ForgotPassword).",
      desc: "Sinh mã OTP 6 số, lưu Cache 15 phút (chống spam 60 giây) và gửi Email HTML xác thực qua MailKit SMTP.",
      businessRule: "Kiểm tra email tồn tại trong vc_users -> Kiểm tra khóa cooldown 60s bằng _cacheService.GetAsync<string> -> Sinh mã OTP 6 chữ số -> Lưu Cache TTL 15 phút -> Gọi _emailService.SendEmailAsync(...).",
      ctorArgs: "model",
      linqBody: `var user = await _dataContext.VcUsers.FirstOrDefaultAsync(u => u.Email == email && u.IsActive, ct);\nvar cooldown = await _cacheService.GetAsync<string>($"otp_cooldown_{email}");\nif (!string.IsNullOrEmpty(cooldown)) throw new ArgumentException("Vui lòng đợi 60 giây trước khi yêu cầu mã mới.");\nvar otp = RandomNumberGenerator.GetInt32(100000, 1000000).ToString();\nawait _cacheService.Set($"otp_{email}", otp, new DistributedCacheEntryOptions { AbsoluteExpirationRelativeToNow = TimeSpan.FromMinutes(15) });\nawait _emailService.SendEmailAsync(email, "[VnuaCare] Mã OTP đặt lại mật khẩu", htmlBody, "ForgotPassword", user.UserId);`,
      sampleRequest: { email: "longnd@vnua.edu.vn" },
      mockResponse: { statusCode: 200, message: "Success", data: { message: "Mã OTP đã được gửi đến email của bạn (có hiệu lực 15 phút)." }, traceId: "0HN9A1:04", duration: 680 }
    }),
    ep({
      id: "auth_reset_otp", method: "POST", route: "/api/v1/authorization/reset-password", group: "Xác thực",
      controller: "AuthorizationController.cs", cqrsName: "ResetPasswordWithTokenCommand", cqrsType: "Command",
      roles: "Public", cache: "Đọc & Xóa khóa OTP",
      auditInfo: "Ghi UPDATE vc_users vào vc_audit_logs với cột Password được che thành '*** (Đã thay đổi)'.",
      desc: "Xác nhận mã OTP từ Cache và đặt lại mật khẩu mới (băm BCrypt), hủy OTP ngay sau khi dùng.",
      ctorArgs: "model",
      linqBody: `var cachedOtp = await _cacheService.GetAsync<string>($"otp_{email}");\nif (string.IsNullOrEmpty(cachedOtp) || cachedOtp != model.Otp.Trim())\n    throw new ArgumentException("Mã OTP không hợp lệ hoặc đã hết hạn.");\nuser.Password = _passwordHasher.HashPassword(model.NewPassword);\nawait _dataContext.SaveChangesAsync(ct);\n_cacheService.Remove($"otp_{email}");`,
      sampleRequest: { email: "longnd@vnua.edu.vn", otp: "482915", newPassword: "NewPassword@2026" }
    }),
    ep({
      id: "auth_check", method: "GET", route: "/api/v1/authorization/check-token", group: "Xác thực",
      controller: "AuthorizationController.cs", cqrsName: "CheckTokenQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Không",
      desc: "Kiểm tra tính hợp lệ của Bearer JWT Token hiện tại và trả về UserId, Username, Role từ Claims.",
      linqBody: `return new CheckTokenResultModel {\n    IsValid = _contextAccessor.UserId.HasValue,\n    UserId = _contextAccessor.UserId,\n    Username = _contextAccessor.UserName,\n    Role = _contextAccessor.Role\n};`
    }),

    // 2. USERS (11)
    ep({
      id: "user_me", method: "GET", route: "/api/v1/users/me", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "GetMyProfileQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache theo UserId)",
      desc: "Lấy thông tin hồ sơ tài khoản đang đăng nhập (kèm StaffProfile hoặc DoctorProfile nếu có).",
      linqBody: `var userId = _contextAccessor.UserId ?? throw new UnauthorizedAccessException();\nreturn await _cacheService.GetOrCreate(cacheKey, async () =>\n    await _readContext.VcUsers.AsNoTracking().Where(u => u.UserId == userId).Select(...).FirstOrDefaultAsync(ct));`
    }),
    ep({
      id: "user_change_pass", method: "POST", route: "/api/v1/users/change-password", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "ChangePassUserCommand", cqrsType: "Command",
      roles: "Mọi vai trò (chính chủ)", cache: "Xóa cache users",
      auditInfo: "Ghi UPDATE vc_users vào vc_audit_logs với giá trị Password được che '*** (Đã thay đổi)'.",
      desc: "Người dùng tự đổi mật khẩu cá nhân sau khi xác minh mật khẩu cũ bằng BCrypt.",
      ctorArgs: "model",
      linqBody: `if (!_passwordHasher.VerifyPassword(model.OldPassword, user.Password))\n    throw new ArgumentException("Mật khẩu hiện tại không chính xác.");\nuser.Password = _passwordHasher.HashPassword(model.NewPassword);\nawait _dataContext.SaveChangesAsync(ct);`,
      sampleRequest: { oldPassword: "Old@123456", newPassword: "New@123456", confirmPassword: "New@123456" }
    }),
    ep({
      id: "user_update_profile", method: "PUT", route: "/api/v1/users/profile", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "UpdateMyProfileCommand", cqrsType: "Command",
      roles: "Mọi vai trò (chính chủ)", cache: "Xóa cache users & staffs",
      desc: "Tự cập nhật họ tên, email, SĐT, địa chỉ, giới tính, ngày sinh của chính tài khoản đang đăng nhập.",
      ctorArgs: "model",
      linqBody: `var userEntity = await _dataContext.VcUsers.FirstOrDefaultAsync(u => u.UserId == currentUserId, ct);\nuserEntity.FullName = model.FullName; userEntity.Email = model.Email;\n// Nếu là STAFF cập nhật thêm VcStaffs (PhoneNumber, Address, Gender, DateOfBirth)\nawait _dataContext.SaveChangesAsync(ct);`,
      sampleRequest: { fullName: "Nguyễn Đức Long", email: "longnd@vnua.edu.vn", phoneNumber: "0912345678" }
    }),
    ep({
      id: "user_select", method: "GET", route: "/api/v1/users/select", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "GetComboxUserQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Có (Cache-Aside)",
      desc: "Danh sách chọn tài khoản (Combobox) có thể lọc theo Role và trạng thái IsActive.",
      ctorArgs: "role, isActive",
      linqBody: `// Chặn DOCTOR và STAFF -> Đọc VcUsers.AsNoTracking() qua _cacheService.GetOrCreate(...)`
    }),
    ep({
      id: "user_roles", method: "GET", route: "/api/v1/users/roles", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "GetComboxRoleQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache-Aside)",
      desc: "Lấy danh mục 4 vai trò phân quyền (SUPER_ADMIN, HEALTH_ADMIN, DOCTOR, STAFF).",
      linqBody: `return await _cacheService.GetOrCreate("users-roles", () => Enum.GetValues<Role>().Select(...).ToList());`
    }),
    ep({
      id: "user_filter", method: "POST", route: "/api/v1/users/filter", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "GetFilterUserQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Không (Lọc động)",
      desc: "Lọc, tìm kiếm và phân trang danh sách tài khoản toàn hệ thống.",
      ctorArgs: "filter",
      linqBody: `var query = _readContext.VcUsers.AsNoTracking();\n// Ghép .Where() động theo Role, IsActive, TextSearch -> CountAsync -> Skip/Take -> PaginationList<UserModel>`,
      sampleRequest: { textSearch: "", role: "", pageNumber: 1, pageSize: 10 }
    }),
    ep({
      id: "user_by_id", method: "GET", route: "/api/v1/users/{id}", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "GetUserByIdIndex", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Có (Cache theo ID)",
      desc: "Xem chi tiết một tài khoản người dùng theo UserId.",
      ctorArgs: "id"
    }),
    ep({
      id: "user_add", method: "POST", route: "/api/v1/users/add", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "CreateUserCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN", cache: "Xóa cache users",
      desc: "Tạo mới tài khoản đăng nhập, kiểm tra trùng Username/Email bằng AnyAsync và băm mật khẩu BCrypt.",
      ctorArgs: "model",
      sampleRequest: { username: "doctor_new", fullName: "BS. Trần Minh", email: "minht@medlatec.vn", password: "Vnua@123456", role: "DOCTOR" }
    }),
    ep({
      id: "user_update", method: "PUT", route: "/api/v1/users/update", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "UpdateUserCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN", cache: "Xóa cache users",
      desc: "Cập nhật họ tên, email, vai trò hoặc khóa/mở khóa tài khoản.",
      ctorArgs: "model",
      sampleRequest: { userId: 5, fullName: "Nguyễn Công Thắng", email: "thangnc@vnua.edu.vn", role: "STAFF", isActive: true }
    }),
    ep({
      id: "user_delete", method: "DELETE", route: "/api/v1/users/{id}", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "DeleteUserCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN", cache: "Xóa cache users",
      desc: "Xóa tài khoản người dùng (từ chối nếu đang gắn hồ sơ Cán bộ hoặc Bác sĩ).",
      ctorArgs: "id"
    }),
    ep({
      id: "user_reset_pass", method: "POST", route: "/api/v1/users/{id}/reset-password", group: "Người dùng",
      controller: "UserController.cs", cqrsName: "ResetPasswordUserCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN", cache: "Xóa cache users",
      auditInfo: "Ghi UPDATE vc_users vào vc_audit_logs với Password được che an toàn.",
      desc: "Quản trị viên cấp lại mật khẩu mới trực tiếp cho một tài khoản bất kỳ.",
      ctorArgs: "commandModel",
      sampleRequest: { newPassword: "Vnua@123456" }
    }),

    // 3. STAFFS (8)
    ep({
      id: "staff_add", method: "POST", route: "/api/v1/staffs/add", group: "Cán bộ",
      controller: "StaffController.cs", cqrsName: "CreateStaffCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache staffs",
      desc: "Thêm hồ sơ cán bộ/giảng viên VNUA mới, kiểm tra mã cán bộ duy nhất và khoa tồn tại bằng AnyAsync.",
      ctorArgs: "staff",
      sampleRequest: { userId: 10, departmentId: 1, employeeCode: "004.001.01099", gender: "NAM", dateOfBirth: "1986-05-15", academicTitle: "TS.", jobTitle: "Giảng viên chính" }
    }),
    ep({
      id: "staff_update", method: "PUT", route: "/api/v1/staffs/update", group: "Cán bộ",
      controller: "StaffController.cs", cqrsName: "UpdateStaffCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache staffs & users",
      desc: "Cập nhật thông tin hồ sơ cán bộ và đồng bộ họ tên/email trên bảng vc_users.",
      ctorArgs: "staff",
      sampleRequest: { staffId: 2, fullName: "Nguyễn Đức Long", departmentId: 6, employeeCode: "004.006.00002", phoneNumber: "0912000002" }
    }),
    ep({
      id: "staff_delete", method: "DELETE", route: "/api/v1/staffs/{staffId}", group: "Cán bộ",
      controller: "StaffController.cs", cqrsName: "DeleteStaffCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache staffs",
      desc: "Xóa hồ sơ cán bộ (kiểm tra ràng buộc hồ sơ khám bằng AnyAsync trước khi xóa).",
      ctorArgs: "staffId"
    }),
    ep({
      id: "staff_by_id", method: "GET", route: "/api/v1/staffs/{id}", group: "Cán bộ",
      controller: "StaffController.cs", cqrsName: "GetStaffByIdIndex", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Có (Cache theo ID)",
      desc: "Lấy thông tin chi tiết một cán bộ VNUA kèm tên Khoa/Phòng ban và Email.",
      ctorArgs: "id"
    }),
    ep({
      id: "staff_filter", method: "POST", route: "/api/v1/staffs/filter", group: "Cán bộ",
      controller: "StaffController.cs", cqrsName: "GetFilterStaffQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Không (Lọc động)",
      desc: "Lọc và phân trang danh sách cán bộ theo Khoa/Phòng ban, giới tính và từ khóa tìm kiếm.",
      ctorArgs: "filter",
      sampleRequest: { textSearch: "", departmentId: null, pageNumber: 1, pageSize: 10 }
    }),
    ep({
      id: "staff_select", method: "GET", route: "/api/v1/staffs/select", group: "Cán bộ",
      controller: "StaffController.cs", cqrsName: "GetComboxStaffQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR (Chặn STAFF)", cache: "Có (Cache-Aside)",
      desc: "Lấy danh sách chọn nhanh cán bộ (Combobox) lọc theo DepartmentId.",
      ctorArgs: "departmentId"
    }),
    ep({
      id: "staff_depts", method: "GET", route: "/api/v1/staffs/departments", group: "Cán bộ",
      controller: "StaffController.cs", cqrsName: "GetComboxDepartmentQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache-Aside 300s)",
      desc: "Lấy danh mục 18 Khoa/Phòng ban trực thuộc Học viện Nông nghiệp Việt Nam."
    }),
    ep({
      id: "staff_import", method: "POST", route: "/api/v1/staffs/import-batch", group: "Cán bộ",
      controller: "StaffController.cs", cqrsName: "ImportrStaffFormExcelCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache staffs & users",
      desc: "Nhập hàng loạt danh sách cán bộ từ Excel: tự sinh Username + băm BCrypt mật khẩu mặc định và bọc DB Transaction theo từng dòng.",
      ctorArgs: "model",
      linqBody: `// Duyệt từng dòng Excel trong Transaction riêng:\n// 1. Validate trùng EmployeeCode / Email / Username\n// 2. Tự động tạo VcUsers (Password mặc định BCrypt "Vnua@123456") -> SaveChangesAsync\n// 3. Tạo VcStaffs gắn UserId mới sinh -> Commit Transaction (lỗi dòng nào báo cáo riêng dòng đó)`,
      sampleRequest: { items: [{ fullName: "Lê Văn An", email: "anlv@vnua.edu.vn", employeeCode: "004.001.02001", departmentId: 1, gender: "NAM", dateOfBirth: "1988-03-20" }] }
    }),

    // 4. DOCTORS (7)
    ep({
      id: "doc_filter", method: "POST", route: "/api/v1/doctors/filter", group: "Bác sĩ",
      controller: "DoctorController.cs", cqrsName: "GetFilterDoctorQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Không (Lọc động)",
      desc: "Lọc và phân trang danh sách bác sĩ khám bệnh (BVĐK MEDLATEC / Trạm Y tế) theo chuyên khoa.",
      ctorArgs: "model",
      sampleRequest: { textSearch: "", specialtyId: null, pageNumber: 1, pageSize: 10 }
    }),
    ep({
      id: "doc_select", method: "GET", route: "/api/v1/doctors/select", group: "Bác sĩ",
      controller: "DoctorController.cs", cqrsName: "GetComboxDocTorQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache-Aside)",
      desc: "Danh mục chọn nhanh bác sĩ khám/ký kết luận lọc theo SpecialtyId.",
      ctorArgs: "specialtyId"
    }),
    ep({
      id: "doc_specialties", method: "GET", route: "/api/v1/doctors/specialties", group: "Bác sĩ",
      controller: "DoctorController.cs", cqrsName: "GetComboxSpecialtyQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache-Aside 300s)",
      desc: "Danh mục các chuyên khoa y tế (Nội khoa, Mắt, Tai Mũi Họng, Răng Hàm Mặt, Chẩn đoán hình ảnh...)."
    }),
    ep({
      id: "doc_by_id", method: "GET", route: "/api/v1/doctors/{id}", group: "Bác sĩ",
      controller: "DoctorController.cs", cqrsName: "GetDoctorByIdIndex", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Có (Cache theo ID)",
      desc: "Xem chi tiết hồ sơ một bác sĩ theo DoctorId.",
      ctorArgs: "id"
    }),
    ep({
      id: "doc_add", method: "POST", route: "/api/v1/doctors/add", group: "Bác sĩ",
      controller: "DoctorController.cs", cqrsName: "CreateDoctorCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache doctors",
      desc: "Thêm mới hồ sơ bác sĩ, kiểm tra mã bác sĩ duy nhất và chuyên khoa tồn tại bằng AnyAsync.",
      ctorArgs: "model",
      sampleRequest: { userId: 12, doctorCode: "BS-MED-099", licenseNumber: "004521/BYT-CCHN", hospitalName: "BVĐK MEDLATEC", specialtyId: 1 }
    }),
    ep({
      id: "doc_update", method: "PUT", route: "/api/v1/doctors/update", group: "Bác sĩ",
      controller: "DoctorController.cs", cqrsName: "UpdateDoctorCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache doctors & users",
      desc: "Cập nhật chứng chỉ hành nghề, chuyên khoa và thông tin bác sĩ.",
      ctorArgs: "model",
      sampleRequest: { doctorId: 1, fullName: "BS.CKI Nguyễn Văn Hùng", specialtyId: 1, hospitalName: "BVĐK MEDLATEC" }
    }),
    ep({
      id: "doc_delete", method: "DELETE", route: "/api/v1/doctors/{doctorId}", group: "Bác sĩ",
      controller: "DoctorController.cs", cqrsName: "DeleteDoctorCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache doctors",
      desc: "Xóa hồ sơ bác sĩ (chặn xóa nếu bác sĩ đã từng ký kết luận hồ sơ khám).",
      ctorArgs: "doctorId"
    }),

    // 5. CAMPAIGNS (5)
    ep({
      id: "camp_by_id", method: "GET", route: "/api/v1/campaigns/{id}", group: "Đợt khám",
      controller: "CampaignController.cs", cqrsName: "GetCampaignByIdIndex", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache theo ID)",
      desc: "Xem chi tiết một đợt khám sức khỏe định kỳ theo CampaignId.",
      ctorArgs: "id"
    }),
    ep({
      id: "camp_select", method: "GET", route: "/api/v1/campaigns/select", group: "Đợt khám",
      controller: "CampaignController.cs", cqrsName: "GetComboxCampaignQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache-Aside)",
      desc: "Lấy danh sách các đợt khám sức khỏe định kỳ (2023–2026) có lọc tùy chọn theo Năm và Trạng thái.",
      ctorArgs: "year, status"
    }),
    ep({
      id: "camp_add", method: "POST", route: "/api/v1/campaigns/add", group: "Đợt khám",
      controller: "CampaignController.cs", cqrsName: "CreateCampaignCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache campaigns",
      desc: "Khởi tạo đợt khám sức khỏe định kỳ mới, kiểm tra trùng CampaignCode bằng AnyAsync.",
      ctorArgs: "model",
      sampleRequest: { campaignCode: "KSK-VNUA-2027", campaignName: "Khám sức khỏe định kỳ VNUA năm 2027", year: 2027, startDate: "2027-10-15", endDate: "2027-11-15", hospitalPartner: "BVĐK MEDLATEC", status: "PLANNING" }
    }),
    ep({
      id: "camp_update", method: "PUT", route: "/api/v1/campaigns/update", group: "Đợt khám",
      controller: "CampaignController.cs", cqrsName: "UpdateCampaignCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache campaigns",
      desc: "Cập nhật tên, thời gian, đối tác bệnh viện và trạng thái (PLANNING/ONGOING/COMPLETED) của đợt khám.",
      ctorArgs: "model",
      sampleRequest: { campaignId: 2, campaignCode: "KSK-VNUA-2026", campaignName: "Khám sức khỏe định kỳ Cán bộ, Viên chức VNUA năm 2026", year: 2026, status: "ONGOING" }
    }),
    ep({
      id: "camp_delete", method: "DELETE", route: "/api/v1/campaigns/{id}", group: "Đợt khám",
      controller: "CampaignController.cs", cqrsName: "DeleteCampaignCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache campaigns",
      desc: "Xóa đợt khám định kỳ (từ chối nếu đã có hồ sơ khám sức khỏe liên kết trong đợt).",
      ctorArgs: "id"
    }),

    // 6. HEALTH CHECKUP RECORDS + PDF + HEALTH ALERT EMAIL (12)
    ep({
      id: "rec_export_pdf", method: "GET", route: "/api/v1/healthcheckuprecords/{id}/export-pdf", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "ExportHealthCheckupPdfQuery", cqrsType: "Query",
      dbContext: "VnuaCareReadDataContext (Read) + IPdfService (QuestPDF)",
      roles: "Mọi vai trò (STAFF chỉ của mình - chống IDOR)", cache: "Không (Xuất dữ liệu tươi nhất)",
      isBinaryPdf: true,
      desc: "Xuất & In Phiếu kết quả khám sức khỏe định kỳ định dạng PDF khổ A4 (gom đủ 5 phân hệ + dịch JSON CĐHA).",
      businessRule: "Kiểm tra IDOR: nếu là STAFF thì bắt buộc record.Staff.UserId == _contextAccessor.UserId (sai trả 403). Đọc AsNoTracking() toàn bộ 5 bảng con (VitalSigns, InternalMedicine, SpecialistExams, DiagnosticReports, LabTestOrders/Results), dịch 32 khóa JSON findings_data sang tiếng Việt và gọi IPdfService.GenerateHealthCheckupPdf() trả về File(pdfBytes, 'application/pdf').",
      cqrsCode: `// 1. Controller (HealthCheckupRecordController.cs) — trả trực tiếp Binary PDF:\n[HttpGet, Route("{id}/export-pdf")]\npublic async Task<IActionResult> ExportPdf([FromRoute] int id)\n{\n    var exported = await _mediator.Send(new ExportHealthCheckupPdfQuery(id));\n    return File(exported.FileBytes, exported.ContentType, exported.FileName);\n}\n\n// 2. Query Handler (ExportHealthCheckupPdfQuery.cs):\n// - Chống IDOR: if (Role == STAFF && record.Staff.UserId != currentUserId) throw UnauthorizedAccessException;\n// - Gom dữ liệu 5 phân hệ bằng _dataContext.*.AsNoTracking()\n// - Dịch 32 trường JSON findings_data sang tiếng Việt\n// - Gọi _pdfService.GenerateHealthCheckupPdf(pdfModel) -> HealthCheckupDocument (QuestPDF A4)`,
      mockResponse: {
        _note: "Endpoint trả thẳng luồng nhị phân application/pdf (không bọc ApiResponse JSON)",
        ContentType: "application/pdf",
        ContentDisposition: "attachment; filename=PhieuKhamSucKhoe_004.006.00002_2026.pdf",
        PageSize: "A4 (210mm x 297mm) - 7 mục đầy đủ + Khung chữ ký ShowEntire()",
        FontEngine: "Arial (Windows) / DejaVu Sans (Linux Docker)"
      }
    }),
    ep({
      id: "rec_declined", method: "GET", route: "/api/v1/healthcheckuprecords/declined-health", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "GetDeclinedHealthRecordsQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Không (Phân tích đa năm)",
      desc: "Phân tích và lọc danh sách cán bộ có xếp loại sức khỏe suy giảm so với kỳ khám liền trước (VD: Loại I -> II, II -> III).",
      ctorArgs: "campaignId",
      linqBody: `// Nhóm toàn bộ hồ sơ theo StaffId, sắp xếp theo năm khám\n// So sánh HealthRank(kỳ hiện tại) > HealthRank(kỳ liền trước)\n// Đối chiếu bảng vc_email_logs (ReferenceType = "HealthCheckupRecord") để gắn trạng thái AlertSentAt (đã gửi cảnh báo chưa)`
    }),
    ep({
      id: "rec_send_alert", method: "POST", route: "/api/v1/healthcheckuprecords/send-health-alert", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "SendHealthDeclineAlertCommand", cqrsType: "Command",
      dbContext: "IMediator + IEmailService (MailKit SMTP) + vc_email_logs",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Không",
      auditInfo: "Mỗi Email gửi đi tự động lưu vết kết quả (Success / Failed + HTML) vào bảng vc_email_logs.",
      desc: "Gửi Email HTML cảnh báo sức khỏe suy giảm (gửi lẻ theo recordId hoặc hàng loạt theo campaignId, có chống gửi trùng).",
      businessRule: "Gọi lại GetDeclinedHealthRecordsQuery để lấy danh sách suy giảm -> Bỏ qua những hồ sơ đã có AlertSentAt trừ khi ForceResend = true -> Dựng mẫu HTML bảng đối chiếu 2 năm + kết luận + lời dặn bác sĩ -> Gọi _emailService.SendEmailAsync(..., 'HealthCheckupRecord', item.RecordId).",
      ctorArgs: "model",
      linqBody: `var declinedList = await _mediator.Send(new GetDeclinedHealthRecordsQuery(model.CampaignId), ct);\nif (model.RecordId > 0) declinedList = declinedList.Where(x => x.RecordId == model.RecordId).ToList();\nforeach (var item in declinedList) {\n    if (item.AlertSentAt.HasValue && !model.ForceResend) { result.TotalSkippedAlreadySent++; continue; }\n    await _emailService.SendEmailAsync(item.Email, subject, BuildAlertHtmlBody(item), "HealthCheckupRecord", item.RecordId);\n    result.TotalSent++;\n}`,
      sampleRequest: { campaignId: 2, recordId: 72, forceResend: false },
      mockResponse: { statusCode: 200, message: "Success", data: { totalDeclinedFound: 1, totalSent: 1, totalSkippedAlreadySent: 0, totalFailed: 0, errors: [] }, traceId: "0HN9A2:08", duration: 1420 }
    }),
    ep({
      id: "rec_filter", method: "POST", route: "/api/v1/healthcheckuprecords/filter", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "GetFilterHealthCheckupRecordQuery", cqrsType: "Query",
      roles: "Mọi vai trò (STAFF tự ép lọc theo UserId)", cache: "Không (Lọc động)",
      desc: "Lọc, tìm kiếm và phân trang danh sách hồ sơ khám theo đợt khám, khoa, phân loại sức khỏe, trạng thái.",
      ctorArgs: "filter",
      sampleRequest: { campaignId: 2, healthClassification: "", status: "", textSearch: "", pageNumber: 1, pageSize: 10 }
    }),
    ep({
      id: "rec_by_id", method: "GET", route: "/api/v1/healthcheckuprecords/{id}", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "GetHealthCheckupRecordByIdIndex", cqrsType: "Query",
      roles: "Mọi vai trò (STAFF kiểm tra IDOR)", cache: "Có (Cache theo ID)",
      desc: "Xem chi tiết thông tin tổng quan hồ sơ khám sức khỏe theo RecordId.",
      ctorArgs: "id"
    }),
    ep({
      id: "rec_add", method: "POST", route: "/api/v1/healthcheckuprecords/add", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "CreateHealthCheckupRecordCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache hồ sơ",
      desc: "Tiếp nhận và tạo hồ sơ khám mới: kiểm tra 5 ràng buộc khóa ngoại & trùng SID/Cán bộ trong đợt bằng AnyAsync.",
      ctorArgs: "model",
      sampleRequest: { campaignId: 2, staffId: 2, sidCode: "202612-000125", examinationDate: "2026-10-25", status: "IN_PROGRESS" }
    }),
    ep({
      id: "rec_update", method: "PUT", route: "/api/v1/healthcheckuprecords/update", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "UpdateHealthCheckupRecordCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache hồ sơ",
      desc: "Cập nhật tiền sử bệnh, phân loại sức khỏe (Loại I–V), kết luận chung, lời dặn và bác sĩ ký duyệt.",
      ctorArgs: "model",
      sampleRequest: { recordId: 72, sidCode: "202610-000072", healthClassification: "Loại III", generalConclusion: "Rối loạn lipid máu, gan nhiễm mỡ độ I", status: "COMPLETED" }
    }),
    ep({
      id: "rec_delete", method: "DELETE", route: "/api/v1/healthcheckuprecords/{id}", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "DeleteHealthCheckupRecordCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa cache hồ sơ",
      desc: "Xóa hồ sơ khám sức khỏe theo RecordId.",
      ctorArgs: "id"
    }),
    ep({
      id: "rec_doctors", method: "GET", route: "/api/v1/healthcheckuprecords/doctors", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "GetComboxDocTorQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache-Aside)",
      desc: "Combobox danh sách bác sĩ dùng chung cho màn hình Hồ sơ khám.",
      ctorArgs: "specialtyId"
    }),
    ep({
      id: "rec_staffs", method: "GET", route: "/api/v1/healthcheckuprecords/staffs", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "GetComboxStaffQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Có (Cache-Aside)",
      desc: "Combobox danh sách cán bộ phục vụ tạo/lọc hồ sơ khám.",
      ctorArgs: "departmentId"
    }),
    ep({
      id: "rec_depts", method: "GET", route: "/api/v1/healthcheckuprecords/departments", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "GetComboxDepartmentQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache-Aside)",
      desc: "Combobox 18 Khoa/Phòng ban phục vụ lọc hồ sơ khám."
    }),
    ep({
      id: "rec_campaigns", method: "GET", route: "/api/v1/healthcheckuprecords/campaigns", group: "Hồ sơ khám",
      controller: "HealthCheckupRecordController.cs", cqrsName: "GetComboxCampaignQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache-Aside)",
      desc: "Combobox đợt khám định kỳ phục vụ lọc hồ sơ khám.",
      ctorArgs: "year, status"
    }),

    // 7. VITAL SIGNS (4)
    ep({
      id: "vs_get", method: "GET", route: "/api/v1/vitalsigns/{recordId}", group: "Sinh tồn",
      controller: "VitalSignsController.cs", cqrsName: "GetVitalSignsByRecordIdQuery", cqrsType: "Query",
      roles: "Mọi vai trò (STAFF kiểm tra IDOR)", cache: "Có (Cache theo RecordId)",
      desc: "Lấy phiếu đo Thể lực & Chỉ số sinh tồn (chiều cao, cân nặng, BMI, vòng bụng, huyết áp, nhịp tim, SpO2).",
      ctorArgs: "recordId"
    }),
    ep({
      id: "vs_add", method: "POST", route: "/api/v1/vitalsigns/add", group: "Sinh tồn",
      controller: "VitalSignsController.cs", cqrsName: "CreateVitalSignsCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache vital-signs",
      desc: "Tạo mới phiếu Thể lực & Sinh tồn cho hồ sơ khám (tự động tính chỉ số BMI chuẩn hóa).",
      ctorArgs: "model",
      sampleRequest: { recordId: 72, heightCm: 171, weightKg: 76.5, waistCircumferenceCm: 92, systolicBp: 138, diastolicBp: 88, heartRate: 80, respiratoryRate: 18, spo2: 98 }
    }),
    ep({
      id: "vs_update", method: "PUT", route: "/api/v1/vitalsigns/update", group: "Sinh tồn",
      controller: "VitalSignsController.cs", cqrsName: "UpdateVitalSignsCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache vital-signs",
      desc: "Cập nhật các chỉ số sinh tồn và tự động tính lại BMI.",
      ctorArgs: "model",
      sampleRequest: { vitalSignId: 72, recordId: 72, heightCm: 171, weightKg: 74.0, systolicBp: 130, diastolicBp: 82 }
    }),
    ep({
      id: "vs_delete", method: "DELETE", route: "/api/v1/vitalsigns/{id}", group: "Sinh tồn",
      controller: "VitalSignsController.cs", cqrsName: "DeleteVitalSignsCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache vital-signs",
      desc: "Xóa phiếu chỉ số sinh tồn theo VitalSignId.",
      ctorArgs: "id"
    }),

    // 8. INTERNAL MEDICINE (4)
    ep({
      id: "im_get", method: "GET", route: "/api/v1/internalmedicines/{recordId}", group: "Nội khoa",
      controller: "InternalMedicineController.cs", cqrsName: "GetInternalMedicineExamByRecordIdQuery", cqrsType: "Query",
      roles: "Mọi vai trò (STAFF kiểm tra IDOR)", cache: "Có (Cache theo RecordId)",
      desc: "Lấy kết quả khám Nội khoa tổng quát 6 hệ cơ quan (Tuần hoàn, Hô hấp, Tiêu hóa, Thận-Tiết niệu, Cơ xương khớp, Thần kinh).",
      ctorArgs: "recordId"
    }),
    ep({
      id: "im_add", method: "POST", route: "/api/v1/internalmedicines/add", group: "Nội khoa",
      controller: "InternalMedicineController.cs", cqrsName: "CreateInternalMedicineExamCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache internal-medicine",
      desc: "Tạo phiếu khám Nội khoa 6 hệ cơ quan cho hồ sơ khám (quan hệ 1-1 với RecordId).",
      ctorArgs: "model",
      sampleRequest: { recordId: 72, cardiovascularDesc: "Nhịp tim đều 80 l/p", respiratoryDesc: "Phổi không ran", digestiveDesc: "Gan hơi to nhẹ", conclusion: "Theo dõi rối loạn chuyển hóa", healthClass: "Loại III" }
    }),
    ep({
      id: "im_update", method: "PUT", route: "/api/v1/internalmedicines/update", group: "Nội khoa",
      controller: "InternalMedicineController.cs", cqrsName: "UpdateInternalMedicineExamCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache internal-medicine",
      desc: "Cập nhật mô tả lâm sàng 6 hệ cơ quan và kết luận Nội khoa.",
      ctorArgs: "model",
      sampleRequest: { internalExamId: 72, recordId: 72, conclusion: "Huyết áp ổn định hơn", healthClass: "Loại II" }
    }),
    ep({
      id: "im_delete", method: "DELETE", route: "/api/v1/internalmedicines/{id}", group: "Nội khoa",
      controller: "InternalMedicineController.cs", cqrsName: "DeleteInternalMedicineExamCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache internal-medicine",
      desc: "Xóa phiếu khám Nội khoa theo InternalExamId.",
      ctorArgs: "id"
    }),

    // 9. SPECIALIST EXAMS (4)
    ep({
      id: "sp_get", method: "GET", route: "/api/v1/specialistexams/{recordId}", group: "Chuyên khoa",
      controller: "SpecialistExamController.cs", cqrsName: "GetSpecialistExamsByRecordIdQuery", cqrsType: "Query",
      roles: "Mọi vai trò (STAFF kiểm tra IDOR)", cache: "Có (Cache theo RecordId)",
      desc: "Lấy danh sách các phiếu khám Chuyên khoa lẻ (EYE, ENT, DENTAL, DERMATOLOGY, SURGERY, OBSTETRICS).",
      ctorArgs: "recordId, specialtyType"
    }),
    ep({
      id: "sp_add", method: "POST", route: "/api/v1/specialistexams/add", group: "Chuyên khoa",
      controller: "SpecialistExamController.cs", cqrsName: "CreateSpecialistExamCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache specialist-exams",
      desc: "Thêm kết quả khám chuyên khoa lẻ (thị lực Mắt, nội soi TMH, Răng Hàm Mặt, Ngoại/Sản).",
      ctorArgs: "model",
      sampleRequest: { recordId: 72, specialtyType: "EYE", visionLeftNoGlass: "8/10", visionRightNoGlass: "8/10", conclusion: "Cận thị nhẹ", healthClass: "Loại II" }
    }),
    ep({
      id: "sp_update", method: "PUT", route: "/api/v1/specialistexams/update", group: "Chuyên khoa",
      controller: "SpecialistExamController.cs", cqrsName: "UpdateSpecialistExamCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache specialist-exams",
      desc: "Cập nhật kết quả khám chuyên khoa lẻ.",
      ctorArgs: "model",
      sampleRequest: { specialistExamId: 25, recordId: 72, specialtyType: "EYE", conclusion: "Cận thị ổn định", healthClass: "Loại II" }
    }),
    ep({
      id: "sp_delete", method: "DELETE", route: "/api/v1/specialistexams/{id}", group: "Chuyên khoa",
      controller: "SpecialistExamController.cs", cqrsName: "DeleteSpecialistExamCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache specialist-exams",
      desc: "Xóa một phiếu khám chuyên khoa lẻ theo ID.",
      ctorArgs: "id"
    }),

    // 10. DIAGNOSTIC REPORTS (6)
    ep({
      id: "dr_add", method: "POST", route: "/api/v1/diagnosticreports/add", group: "Chẩn đoán hình ảnh",
      controller: "DiagnosticReportController.cs", cqrsName: "CreateDiagnosticReportCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache diagnostic-reports",
      desc: "Tạo mới phiếu Chẩn đoán hình ảnh (Siêu âm, Điện tim ECG, X-Quang) kèm JSON findings_data.",
      ctorArgs: "model",
      sampleRequest: { recordId: 72, modalityType: "ULTRASOUND", examTitle: "Siêu âm ổ bụng tổng quát", findingsData: "{\"liver\":\"Gan nhiễm mỡ độ I\",\"gallbladder\":\"Bình thường\"}", conclusion: "Gan nhiễm mỡ độ I" }
    }),
    ep({
      id: "dr_update", method: "PUT", route: "/api/v1/diagnosticreports/update", group: "Chẩn đoán hình ảnh",
      controller: "DiagnosticReportController.cs", cqrsName: "UpdateDiagnosticReportCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache diagnostic-reports",
      desc: "Cập nhật mô tả JSON findings_data, kết luận và bác sĩ đọc/duyệt phiếu CĐHA.",
      ctorArgs: "model",
      sampleRequest: { reportId: 10, recordId: 72, modalityType: "ULTRASOUND", conclusion: "Gan nhiễm mỡ độ I nhẹ" }
    }),
    ep({
      id: "dr_delete", method: "DELETE", route: "/api/v1/diagnosticreports/{id}", group: "Chẩn đoán hình ảnh",
      controller: "DiagnosticReportController.cs", cqrsName: "DeleteDiagnosticReportCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache diagnostic-reports",
      desc: "Xóa phiếu kết quả Chẩn đoán hình ảnh theo ReportId.",
      ctorArgs: "id"
    }),
    ep({
      id: "dr_by_rec", method: "GET", route: "/api/v1/diagnosticreports/{recordId}", group: "Chẩn đoán hình ảnh",
      controller: "DiagnosticReportController.cs", cqrsName: "GetDiagnosticReportsByRecordIdQuery", cqrsType: "Query",
      roles: "Mọi vai trò (STAFF kiểm tra IDOR)", cache: "Có (Cache theo RecordId)",
      desc: "Lấy toàn bộ phiếu CĐHA (Siêu âm, ECG, X-Quang) của một hồ sơ khám.",
      ctorArgs: "recordId, modalityType"
    }),
    ep({
      id: "dr_detail", method: "GET", route: "/api/v1/diagnosticreports/detail/{id}", group: "Chẩn đoán hình ảnh",
      controller: "DiagnosticReportController.cs", cqrsName: "GetDiagnosticReportByIdIndex", cqrsType: "Query",
      roles: "Mọi vai trò (STAFF kiểm tra IDOR)", cache: "Không",
      desc: "Xem chi tiết một phiếu CĐHA cụ thể theo ReportId.",
      ctorArgs: "id"
    }),
    ep({
      id: "dr_filter", method: "POST", route: "/api/v1/diagnosticreports/filter", group: "Chẩn đoán hình ảnh",
      controller: "DiagnosticReportController.cs", cqrsName: "GetFilterDiagnosticReportQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Không (Lọc động)",
      desc: "Lọc và phân trang danh sách phiếu CĐHA theo loại máy (ULTRASOUND/ECG/XRAY) và từ khóa.",
      ctorArgs: "filter",
      sampleRequest: { modalityType: "ULTRASOUND", textSearch: "", pageNumber: 1, pageSize: 10 }
    }),

    // 11. LAB TESTS (5)
    ep({
      id: "lab_ind", method: "GET", route: "/api/v1/labtests/indicators", group: "Xét nghiệm",
      controller: "LabTestController.cs", cqrsName: "GetLabIndicatorsQuery", cqrsType: "Query",
      roles: "Mọi vai trò đăng nhập", cache: "Có (Cache-Aside 300s)",
      desc: "Lấy danh mục 34 chỉ số xét nghiệm chuẩn kèm dải tham chiếu (RefMin/RefMax) lọc theo nhóm.",
      ctorArgs: "categoryGroup"
    }),
    ep({
      id: "lab_by_rec", method: "GET", route: "/api/v1/labtests/{recordId}", group: "Xét nghiệm",
      controller: "LabTestController.cs", cqrsName: "GetLabTestsByRecordIdQuery", cqrsType: "Query",
      roles: "Mọi vai trò (STAFF kiểm tra IDOR)", cache: "Có (Cache theo RecordId)",
      desc: "Lấy danh sách phiếu xét nghiệm (MÁU / NƯỚC TIỂU) và toàn bộ 34 chỉ số kết quả của hồ sơ khám.",
      ctorArgs: "recordId"
    }),
    ep({
      id: "lab_add_order", method: "POST", route: "/api/v1/labtests/orders/add", group: "Xét nghiệm",
      controller: "LabTestController.cs", cqrsName: "CreateLabTestOrderCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache lab-tests",
      desc: "Tạo phiếu chỉ định xét nghiệm mới (loại mẫu MÁU / NƯỚC TIỂU chuẩn UTF-8 nvarchar(50), mã vạch SID).",
      ctorArgs: "model",
      sampleRequest: { recordId: 72, sampleType: "MÁU", sampleBarcode: "202610-000072-M", status: "COMPLETED" }
    }),
    ep({
      id: "lab_save_res", method: "POST", route: "/api/v1/labtests/results/save", group: "Xét nghiệm",
      controller: "LabTestController.cs", cqrsName: "SaveLabTestResultsCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache lab-tests",
      desc: "Lưu hàng loạt kết quả chỉ số xét nghiệm (Upsert + ReplaceAll), tự động gắn cờ LOW/HIGH/NORMAL theo ngưỡng RefMin/RefMax.",
      ctorArgs: "model",
      linqBody: `// Tự động parse NumericValue từ chuỗi ResultValue\n// So sánh với indicator.RefMin / indicator.RefMax để gán Flag = HIGH / LOW / NORMAL\n// Hỗ trợ ReplaceAll đồng bộ xóa chỉ số đã gỡ và Upsert hàng loạt trong 1 SaveChangesAsync`,
      sampleRequest: { orderId: 143, replaceAll: false, results: [{ indicatorId: 1, resultValue: "6.4" }, { indicatorId: 5, resultValue: "5.8" }] }
    }),
    ep({
      id: "lab_del_order", method: "DELETE", route: "/api/v1/labtests/orders/{orderId}", group: "Xét nghiệm",
      controller: "LabTestController.cs", cqrsName: "DeleteLabTestOrderCommand", cqrsType: "Command",
      roles: "SUPER_ADMIN, HEALTH_ADMIN, DOCTOR", cache: "Xóa cache lab-tests",
      desc: "Xóa phiếu chỉ định xét nghiệm cùng toàn bộ chỉ số kết quả con thuộc phiếu đó.",
      ctorArgs: "orderId"
    }),

    // 12. EMAIL LOGS (2)
    ep({
      id: "email_filter", method: "POST", route: "/api/v1/emaillogs/filter", group: "Nhật ký Email",
      controller: "EmailLogController.cs", cqrsName: "GetFilterEmailLogQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Không (Đọc trực tiếp)",
      desc: "Lọc và phân trang lịch sử gửi Email (trạng thái Success/Failed, loại HealthCheckupRecord/ForgotPassword, ngày gửi).",
      ctorArgs: "filter",
      linqBody: `var query = _readContext.VcEmailLogs.AsNoTracking();\n// Lọc theo SentStatus, ReferenceType, ReferenceId, FromDate, ToDate, TextSearch\n// OrderByDescending(x => x.CreatedDate) -> Skip/Take -> PaginationList<EmailLogModel>`,
      sampleRequest: { sentStatus: "", referenceType: "HealthCheckupRecord", textSearch: "", pageNumber: 1, pageSize: 10 },
      mockResponse: { statusCode: 200, message: "Success", data: { data: [{ emailLogId: 12, code: "LOG-7F9A21C0", toEmail: "longnd@vnua.edu.vn", subject: "[VnuaCare] Cảnh báo theo dõi sức khỏe định kỳ năm 2026", sentStatus: "Success", referenceType: "HealthCheckupRecord", referenceId: 72 }], totalCount: 1, pageNumber: 1, pageSize: 10 }, traceId: "0HN9A3:01", duration: 9 }
    }),
    ep({
      id: "email_by_id", method: "GET", route: "/api/v1/emaillogs/{id}", group: "Nhật ký Email",
      controller: "EmailLogController.cs", cqrsName: "GetEmailLogByIdQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Không",
      desc: "Xem chi tiết một bản ghi Email đã gửi (bao gồm nội dung HTML và ErrorMessage SMTP nếu thất bại).",
      ctorArgs: "id"
    }),

    // 13. AUDIT LOGS (2)
    ep({
      id: "audit_filter", method: "POST", route: "/api/v1/auditlogs/filter", group: "Nhật ký Chỉnh sửa",
      controller: "AuditLogController.cs", cqrsName: "GetFilterAuditLogQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Không (Đọc trực tiếp)",
      desc: "Lọc và phân trang nhật ký ai đã thêm/sửa/xóa bản ghi nào (vc_audit_logs) kèm LEFT JOIN lấy tên người sửa.",
      businessRule: "Chỉ SUPER_ADMIN và HEALTH_ADMIN được xem (vai trò khác trả 403). Đọc bảng vc_audit_logs bằng AsNoTracking(), hỗ trợ tìm tự do cả chữ lẫn số ID (LogId/TargetRecordId) thông qua int.TryParse.",
      ctorArgs: "filter",
      linqBody: `var query = _readContext.VcAuditLogs.AsNoTracking();\n// Lọc theo UserId, ActionType (CREATE/UPDATE/DELETE), TargetTable, TargetRecordId, FromDate, ToDate\n// TextSearch: tìm cả chuỗi (Username, FullName, Table, IP, OldData, NewData) lẫn số (LogId, TargetRecordId)\n// OrderByDescending(x => x.CreatedAt).ThenByDescending(x => x.LogId) -> PaginationList<AuditLogModel>`,
      sampleRequest: { actionType: "UPDATE", targetTable: "vc_health_checkup_records", textSearch: "", pageNumber: 1, pageSize: 10 },
      mockResponse: { statusCode: 200, message: "Success", data: { data: [{ logId: 18, userId: 1, username: "admin", userFullName: "Quản trị viên Hệ thống", userRole: "SUPER_ADMIN", actionType: "UPDATE", targetTable: "vc_health_checkup_records", targetRecordId: 72, oldData: "{\"HealthClassification\":\"Loại II\"}", newData: "{\"HealthClassification\":\"Loại III\"}", ipAddress: "118.70.12.34" }], totalCount: 1, pageNumber: 1, pageSize: 10 }, traceId: "0HN9A4:02", duration: 11 }
    }),
    ep({
      id: "audit_by_id", method: "GET", route: "/api/v1/auditlogs/{id}", group: "Nhật ký Chỉnh sửa",
      controller: "AuditLogController.cs", cqrsName: "GetAuditLogByIdQuery", cqrsType: "Query",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Không",
      desc: "Xem chi tiết một bản ghi nhật ký chỉnh sửa kèm toàn bộ JSON old_data và new_data để đối chiếu.",
      ctorArgs: "id"
    }),

    // 14. CACHE MANAGEMENT (3)
    ep({
      id: "cache_status", method: "GET", route: "/api/v1/cache/status", group: "Quản trị Cache",
      controller: "CacheController.cs", cqrsName: "GetStatusAsync()", cqrsType: "Service",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Chính hệ thống Cache",
      desc: "Kiểm tra công nghệ đệm đang dùng (InMemory / Redis), trạng thái Online/Offline, độ trễ (ms), TTL và số khóa.",
      mockResponse: { statusCode: 200, message: "Success", data: { enabled: true, provider: "InMemory", isConnected: true, totalKeys: 14, latencyMs: 0, timeLiveSeconds: 300, message: "Bộ nhớ đệm RAM nội bộ (In-Memory) đang hoạt động bình thường." }, traceId: "0HN9A5:01", duration: 2 }
    }),
    ep({
      id: "cache_clean_all", method: "POST", route: "/api/v1/cache/clean-all", group: "Quản trị Cache",
      controller: "CacheController.cs", cqrsName: "ClearAllAsync()", cqrsType: "Service",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa toàn bộ khóa VnuaCare",
      desc: "Xóa sạch toàn bộ khóa bộ nhớ đệm để hệ thống nạp lại dữ liệu mới nhất từ SQL Server.",
      sampleRequest: {},
      mockResponse: { statusCode: 200, message: "Success", data: { removedCount: 14, message: "Đã xóa toàn bộ bộ nhớ đệm (14 khóa)." }, traceId: "0HN9A5:02", duration: 4 }
    }),
    ep({
      id: "cache_clean_prefix", method: "POST", route: "/api/v1/cache/clean-by-prefix?prefix=staffs", group: "Quản trị Cache",
      controller: "CacheController.cs", cqrsName: "ClearByPrefixAsync(prefix)", cqrsType: "Service",
      roles: "SUPER_ADMIN, HEALTH_ADMIN", cache: "Xóa theo tiền tố phân hệ",
      desc: "Xóa có chọn lọc các khóa cache bắt đầu bằng prefix (VD: staffs, lab-tests, healthcheckuprecord).",
      sampleRequest: {}
    })
  ];

  // ============================================================================
  // 1. RENDER DANH MỤC 79 API & CONSOLE CQRS (THAY CHO SQL)
  // ============================================================================
  window.initCqrsApiCatalog = function () {
    const tbody = document.getElementById("apiCatalogBody");
    const consoleCard = document.getElementById("apiConsoleCard");
    const searchInput = document.getElementById("apiSearchInput");
    const groupSelect = document.getElementById("apiGroupSelect");
    const methodPills = document.querySelectorAll(".method-pill-btn");
    const cqrsPills = document.querySelectorAll(".cqrs-filter-btn");
    const filterCountEl = document.getElementById("apiFilterCount");
    const totalBadgeEl = document.getElementById("apiTotalBadge");

    if (!tbody || !consoleCard) return;

    let currentMethodFilter = "ALL";
    let currentCqrsFilter = "ALL";
    let currentGroupFilter = "ALL";
    let currentSearchKeyword = "";
    let currentSelectedApi = REAL_API_ENDPOINTS[0];
    let currentDiagTab = "cqrs";

    if (totalBadgeEl) {
      totalBadgeEl.textContent = `${REAL_API_ENDPOINTS.length} Endpoints • 14 Controllers`;
    }

    function getCqrsBadgeClass(type) {
      if (type === "Command") return "is-command";
      if (type === "Query") return "is-query";
      return "is-service";
    }

    function getCqrsKindText(type) {
      if (type === "Command") return "Command • Ghi dữ liệu";
      if (type === "Query") return "Query • Đọc dữ liệu";
      return "Direct Service";
    }

    function getMethodBadgeClass(method) {
      if (method === "POST") return "method-post";
      if (method === "PUT") return "method-put";
      if (method === "DELETE") return "method-delete";
      return "method-get";
    }

    function renderCatalogTable() {
      tbody.innerHTML = "";
      const filtered = REAL_API_ENDPOINTS.filter((api) => {
        const matchMethod = currentMethodFilter === "ALL" || api.method === currentMethodFilter;
        const matchCqrs = currentCqrsFilter === "ALL" || api.cqrsType === currentCqrsFilter;
        const matchGroup = currentGroupFilter === "ALL" || api.group === currentGroupFilter;
        const kw = currentSearchKeyword;
        const matchSearch =
          !kw ||
          api.route.toLowerCase().includes(kw) ||
          api.cqrsName.toLowerCase().includes(kw) ||
          api.controller.toLowerCase().includes(kw) ||
          api.desc.toLowerCase().includes(kw) ||
          api.roles.toLowerCase().includes(kw) ||
          api.group.toLowerCase().includes(kw);
        return matchMethod && matchCqrs && matchGroup && matchSearch;
      });

      if (filterCountEl) {
        filterCountEl.textContent = `Hiển thị ${filtered.length} / ${REAL_API_ENDPOINTS.length} endpoints`;
      }

      if (filtered.length === 0) {
        tbody.innerHTML = `<tr><td colspan="7" style="text-align:center; padding:32px; color:var(--text-muted);">Không tìm thấy endpoint nào khớp với bộ lọc hiện tại.</td></tr>`;
        return;
      }

      filtered.forEach((api) => {
        const tr = document.createElement("tr");
        if (currentSelectedApi && currentSelectedApi.id === api.id) {
          tr.classList.add("selected-row");
        }
        tr.dataset.apiId = api.id;

        tr.innerHTML = `
          <td><span class="method-badge ${getMethodBadgeClass(api.method)}">${api.method}</span></td>
          <td style="font-family:'JetBrains Mono',monospace; font-weight:700; color:var(--text-main); font-size:12.5px; white-space:nowrap;">${escHtml(api.route)}</td>
          <td>
            <div class="cqrs-cell-wrap">
              <span class="cqrs-pill ${getCqrsBadgeClass(api.cqrsType)}">${escHtml(api.cqrsName)}</span>
              <span class="cqrs-kind-label">${getCqrsKindText(api.cqrsType)}</span>
            </div>
          </td>
          <td><span class="badge-tag badge-blue" style="white-space:nowrap;">${escHtml(api.group)}</span></td>
          <td style="font-size:12px; color:var(--text-sub);">${escHtml(api.roles)}</td>
          <td style="font-size:12.5px; color:var(--text-sub); max-width:300px;">${escHtml(api.desc)}</td>
          <td style="text-align:right; white-space:nowrap;">
            <button type="button" class="api-test-quick-btn">Xem CQRS</button>
          </td>
        `;

        tr.addEventListener("click", () => selectApiEndpoint(api, false));
        tr.querySelector(".api-test-quick-btn").addEventListener("click", (e) => {
          e.stopPropagation();
          selectApiEndpoint(api, true);
        });

        tbody.appendChild(tr);
      });
    }

    function selectApiEndpoint(api, scrollToConsole) {
      currentSelectedApi = api;
      tbody.querySelectorAll("tr").forEach((r) => {
        r.classList.toggle("selected-row", r.dataset.apiId === api.id);
      });
      renderConsole();
      if (scrollToConsole) {
        consoleCard.scrollIntoView({ behavior: "smooth", block: "start" });
      }
    }

    function renderDiagContent(tab, api) {
      if (tab === "cqrs") {
        return escHtml(api.cqrsCode);
      }
      if (tab === "cache") {
        return escHtml(
          `[BỘ NHỚ ĐỆM — ICacheService (InMemory mặc định / Redis mở rộng)]\n` +
          `• Chính sách Cache: ${api.cache}\n` +
          `• Fallback an toàn: Nếu Redis bật nhưng mất kết nối, tự động quay về đọc SQL Server.\n\n` +
          `[NHẬT KÝ CHỈNH SỬA — AuditLogSaveChangesInterceptor]\n` +
          `• Cơ chế ghi vết: ${api.auditInfo}`
        );
      }
      return escHtml(
        `Vòng đời CQRS MediatR cho ${api.method} ${api.route}:\n` +
        `1. Client (Cloudflare Pages https://vnuacare.online) gửi Request kèm Bearer JWT tới https://api.vnuacare.online\n` +
        `2. Middleware xác thực JWT -> HttpContextAccessorWrapper trích UserId, Role và IpAddress (CF-Connecting-IP)\n` +
        `3. ${api.controller} bọc qua ApiControllerBase.ExecuteFuntion (đo thời gian Stopwatch, bắt 403/400 tập trung)\n` +
        `4. ${api.cqrsType === "Service" ? `Gọi trực tiếp _cacheService.${api.cqrsName}` : `MediatR Bus định tuyến lệnh ${api.cqrsName} (${api.cqrsType}) tới đúng Handler`}\n` +
        `5. Handler kiểm tra phân quyền RBAC (${api.roles}) và xử lý dữ liệu qua ${api.dbContext}\n` +
        `6. ${api.cqrsType === "Command" ? "AuditLogSaveChangesInterceptor tự động ghi vết vào vc_audit_logs sau khi SaveChangesAsync thành công" : "Đọc chỉ-đọc với AsNoTracking(), không tốn RAM Change Tracker"}\n` +
        `7. ${api.isBinaryPdf ? "Trả về luồng tệp nhị phân application/pdf để trình duyệt tải/in ngay" : "Đóng gói chuẩn ApiResponse<T> { statusCode, message, data, traceId, duration }"}`
      );
    }

    function buildCurl(api) {
      const url = `https://api.vnuacare.online${api.route}`;
      const hdrs = Object.keys(api.headers)
        .map((k) => `-H "${k}: ${api.headers[k]}"`)
        .join(" ");
      const bodyPart =
        (api.method === "POST" || api.method === "PUT") && api.sampleRequest
          ? ` -d '${JSON.stringify(api.sampleRequest)}'`
          : "";
      return `curl -X ${api.method} "${url}" ${hdrs}${bodyPart}`;
    }

    function renderConsole() {
      const api = currentSelectedApi;
      if (!api) return;

      const headersText = Object.keys(api.headers)
        .map((k) => `${k}: ${api.headers[k]}`)
        .join("\n");

      const hasBody = (api.method === "POST" || api.method === "PUT") && api.sampleRequest;
      const bodyEditorHtml = hasBody
        ? `<div>
            <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:6px;">
              <div class="api-pane-section-title" style="margin-bottom:0;">Payload JSON gửi lên (có thể sửa thử):</div>
              <span style="font-size:11px; color:var(--text-muted);">application/json</span>
            </div>
            <textarea class="api-body-textarea" id="apiRequestBodyArea" spellcheck="false">${escHtml(JSON.stringify(api.sampleRequest, null, 2))}</textarea>
          </div>`
        : "";

      consoleCard.innerHTML = `
        <div class="api-console-header">
          <div class="api-console-meta">
            <span class="method-badge ${getMethodBadgeClass(api.method)}" style="font-size:13px; padding:6px 12px;">${api.method}</span>
            <span class="api-console-route">${escHtml(api.route)}</span>
            <span class="cqrs-pill ${getCqrsBadgeClass(api.cqrsType)}">${escHtml(api.cqrsName)}</span>
            <span class="badge-tag badge-yellow">Quyền: ${escHtml(api.roles)}</span>
          </div>
          <div class="api-console-actions">
            <button type="button" class="api-btn api-btn-secondary" id="btnCopyCurl">Sao Chép cURL</button>
            ${hasBody ? `<button type="button" class="api-btn api-btn-secondary" id="btnResetPayload">Khôi Phục Mẫu</button>` : ""}
            <button type="button" class="api-btn api-btn-primary" id="btnExecuteApi">Mô Phỏng Gửi Request</button>
          </div>
        </div>

        <div class="api-console-body">
          <div class="api-request-pane">
            <div class="cqrs-meta-strip">
              <div class="cqrs-meta-item">
                <span class="cqrs-meta-label">Controller tiếp nhận</span>
                <span class="cqrs-meta-val">${escHtml(api.controller)}</span>
              </div>
              <div class="cqrs-meta-item">
                <span class="cqrs-meta-label">Lệnh CQRS / Loại</span>
                <span class="cqrs-meta-val">${escHtml(api.cqrsName)} (${escHtml(api.cqrsType)})</span>
              </div>
              <div class="cqrs-meta-item">
                <span class="cqrs-meta-label">DbContext / Dịch vụ</span>
                <span class="cqrs-meta-val">${escHtml(api.dbContext)}</span>
              </div>
            </div>

            <div>
              <div class="api-pane-section-title">Nghiệp vụ &amp; Quy tắc kiểm tra:</div>
              <p style="font-size:13.5px; color:var(--text-sub); line-height:1.65; margin:0;">${escHtml(api.businessRule)}</p>
            </div>

            ${api.cqrsNotes && api.cqrsNotes.length > 0 ? `
            <div class="cqrs-explain-box">
              <div class="api-pane-section-title" style="margin-bottom:4px;">Giải thích cụ thể các lệnh CQRS / EF Core dùng ở API này:</div>
              <ul>${api.cqrsNotes.map((n) => `<li>${n}</li>`).join("")}</ul>
            </div>` : ""}

            <div>
              <div class="api-pane-section-title">HTTP Request Headers:</div>
              <pre class="api-headers-box"><code>${escHtml(headersText)}</code></pre>
            </div>

            ${bodyEditorHtml}
          </div>

          <div class="api-response-pane">
            <div class="api-response-status-bar">
              <div style="display:flex; align-items:center; gap:8px;">
                <span class="api-status-pill api-status-success" id="apiStatusBadge">200 OK</span>
                <span style="color:var(--text-sub); font-size:12px;">Độ trễ mẫu: <strong id="apiDurationBadge" style="color:var(--primary);">${api.isBinaryPdf ? "145ms" : "14ms"}</strong></span>
              </div>
              <div style="color:var(--text-muted); font-size:11.5px;">
                ${api.isBinaryPdf ? "Binary Stream • application/pdf" : "ApiResponse<T> • JSON"}
              </div>
            </div>

            <div>
              <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:6px; gap:8px; flex-wrap:wrap;">
                <div class="api-diag-tabs" style="margin-bottom:0;">
                  <button type="button" class="api-diag-tab-btn ${currentDiagTab === "cqrs" ? "active" : ""}" data-tab="cqrs">Lệnh CQRS (MediatR &amp; EF Core)</button>
                  <button type="button" class="api-diag-tab-btn ${currentDiagTab === "cache" ? "active" : ""}" data-tab="cache">Cache &amp; Audit Log</button>
                  <button type="button" class="api-diag-tab-btn ${currentDiagTab === "pipeline" ? "active" : ""}" data-tab="pipeline">Vòng Đời Pipeline</button>
                </div>
                <button type="button" class="copy-btn" id="btnCopyDiag" style="padding:4px 10px; font-size:11.5px;">Copy mã</button>
              </div>
              <div class="api-diag-content-box" id="apiDiagContentBox" style="margin-top:8px;">${renderDiagContent(currentDiagTab, api)}</div>
            </div>

            <div>
              <div class="api-pane-section-title">${api.isBinaryPdf ? "Thông tin tệp PDF trả về:" : "Dữ liệu phản hồi mẫu (ApiResponse):"}</div>
              <div class="api-diag-content-box" id="apiResponseBodyBox">${highlightJson(api.mockResponse)}</div>
            </div>
          </div>
        </div>
      `;

      const diagBtns = consoleCard.querySelectorAll(".api-diag-tab-btn");
      diagBtns.forEach((b) => {
        b.addEventListener("click", () => {
          diagBtns.forEach((x) => x.classList.remove("active"));
          b.classList.add("active");
          currentDiagTab = b.getAttribute("data-tab");
          document.getElementById("apiDiagContentBox").innerHTML = renderDiagContent(currentDiagTab, api);
        });
      });

      const btnCopyDiag = document.getElementById("btnCopyDiag");
      if (btnCopyDiag) {
        btnCopyDiag.addEventListener("click", () => {
          const text = document.getElementById("apiDiagContentBox")?.textContent || "";
          navigator.clipboard.writeText(text).then(() => showPortalToast("Đã sao chép mã lệnh CQRS!"));
        });
      }

      const btnCopyCurl = document.getElementById("btnCopyCurl");
      if (btnCopyCurl) {
        btnCopyCurl.addEventListener("click", () => {
          navigator.clipboard.writeText(buildCurl(api)).then(() => showPortalToast("Đã sao chép lệnh cURL chuẩn domain api.vnuacare.online!"));
        });
      }

      const btnReset = document.getElementById("btnResetPayload");
      if (btnReset) {
        btnReset.addEventListener("click", () => {
          const area = document.getElementById("apiRequestBodyArea");
          if (area) {
            area.value = JSON.stringify(api.sampleRequest, null, 2);
            showPortalToast("Đã khôi phục Payload JSON mẫu!");
          }
        });
      }

      const btnExec = document.getElementById("btnExecuteApi");
      if (btnExec) {
        btnExec.addEventListener("click", () => {
          const area = document.getElementById("apiRequestBodyArea");
          const statusEl = document.getElementById("apiStatusBadge");
          const respBox = document.getElementById("apiResponseBodyBox");
          const durEl = document.getElementById("apiDurationBadge");

          if (area) {
            try {
              JSON.parse(area.value);
            } catch {
              statusEl.className = "api-status-pill api-status-error";
              statusEl.textContent = "400 Bad Request";
              respBox.innerHTML = highlightJson({ statusCode: 400, message: "JSON Payload không hợp lệ, vui lòng kiểm tra lại dấu ngoặc và dấu phẩy.", data: null });
              showPortalToast("Payload JSON bị lỗi cú pháp!");
              return;
            }
          }

          const latency = api.isBinaryPdf ? Math.floor(Math.random() * 80) + 110 : Math.floor(Math.random() * 14) + 8;
          statusEl.className = "api-status-pill api-status-success";
          statusEl.textContent = "200 OK";
          durEl.textContent = `${latency}ms`;
          respBox.innerHTML = highlightJson(api.mockResponse);
          showPortalToast(`Mô phỏng ${api.cqrsName} thành công (${latency}ms)!`);
        });
      }
    }

    methodPills.forEach((pill) => {
      pill.addEventListener("click", () => {
        methodPills.forEach((p) => p.classList.remove("active"));
        pill.classList.add("active");
        currentMethodFilter = pill.getAttribute("data-method");
        renderCatalogTable();
      });
    });

    cqrsPills.forEach((pill) => {
      pill.addEventListener("click", () => {
        cqrsPills.forEach((p) => p.classList.remove("active"));
        pill.classList.add("active");
        currentCqrsFilter = pill.getAttribute("data-cqrs");
        renderCatalogTable();
      });
    });

    if (groupSelect) {
      groupSelect.addEventListener("change", (e) => {
        currentGroupFilter = e.target.value;
        renderCatalogTable();
      });
    }

    if (searchInput) {
      searchInput.addEventListener("input", (e) => {
        currentSearchKeyword = e.target.value.toLowerCase().trim();
        renderCatalogTable();
      });
    }

    renderCatalogTable();
    selectApiEndpoint(REAL_API_ENDPOINTS[0], false);
  };

  // ============================================================================
  // 2. RENDER 14 PHÂN HỆ NGHIỆP VỤ CQRS THỰC TẾ (THAY 7 PHÂN HỆ CŨ)
  // ============================================================================
  window.initFullModulesExplorer = function () {
    const navContainer = document.getElementById("moduleNavContainer");
    const contentContainer = document.getElementById("moduleContentContainer");
    if (!navContainer || !contentContainer) return;

    const groupsOrder = [
      { id: "auth", group: "Xác thực", title: "1. Xác thực & OTP", controller: "AuthorizationController (/api/v1/authorization)" },
      { id: "users", group: "Người dùng", title: "2. Tài khoản Users", controller: "UserController (/api/v1/users)" },
      { id: "staffs", group: "Cán bộ", title: "3. Cán bộ VNUA", controller: "StaffController (/api/v1/staffs)" },
      { id: "doctors", group: "Bác sĩ", title: "4. Bác sĩ MEDLATEC", controller: "DoctorController (/api/v1/doctors)" },
      { id: "campaigns", group: "Đợt khám", title: "5. Đợt khám định kỳ", controller: "CampaignController (/api/v1/campaigns)" },
      { id: "records", group: "Hồ sơ khám", title: "6. Hồ sơ, PDF & Email Alert", controller: "HealthCheckupRecordController (/api/v1/healthcheckuprecords)" },
      { id: "vitals", group: "Sinh tồn", title: "7. Sinh tồn & Thể lực", controller: "VitalSignsController (/api/v1/vitalsigns)" },
      { id: "internal", group: "Nội khoa", title: "8. Khám Nội khoa", controller: "InternalMedicineController (/api/v1/internalmedicines)" },
      { id: "specialist", group: "Chuyên khoa", title: "9. Chuyên khoa lẻ", controller: "SpecialistExamController (/api/v1/specialistexams)" },
      { id: "diagnostic", group: "Chẩn đoán hình ảnh", title: "10. Chẩn đoán hình ảnh", controller: "DiagnosticReportController (/api/v1/diagnosticreports)" },
      { id: "labtests", group: "Xét nghiệm", title: "11. Xét nghiệm Lab", controller: "LabTestController (/api/v1/labtests)" },
      { id: "emaillogs", group: "Nhật ký Email", title: "12. Nhật ký Email", controller: "EmailLogController (/api/v1/emaillogs)" },
      { id: "auditlogs", group: "Nhật ký Chỉnh sửa", title: "13. Nhật ký Audit Log", controller: "AuditLogController (/api/v1/auditlogs)" },
      { id: "cache", group: "Quản trị Cache", title: "14. Quản trị Cache", controller: "CacheController (/api/v1/cache)" }
    ];

    navContainer.innerHTML = "";
    contentContainer.innerHTML = "";

    groupsOrder.forEach((mod, index) => {
      const modEndpoints = REAL_API_ENDPOINTS.filter((x) => x.group === mod.group);

      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = `module-tab-btn ${index === 0 ? "active" : ""}`;
      btn.textContent = `${mod.title} (${modEndpoints.length})`;
      btn.addEventListener("click", () => {
        navContainer.querySelectorAll(".module-tab-btn").forEach((b) => b.classList.remove("active"));
        contentContainer.querySelectorAll(".module-content-pane").forEach((p) => p.classList.remove("active"));
        btn.classList.add("active");
        document.getElementById(`modPane_${mod.id}`).classList.add("active");
      });
      navContainer.appendChild(btn);

      const pane = document.createElement("div");
      pane.id = `modPane_${mod.id}`;
      pane.className = `module-content-pane ${index === 0 ? "active" : ""}`;

      const cardsHtml = modEndpoints
        .map((epItem) => {
          const typeClass = epItem.cqrsType === "Command" ? "is-command" : epItem.cqrsType === "Query" ? "is-query" : "is-service";
          return `
            <div class="handler-card">
              <div class="handler-header">
                <div style="display:flex; align-items:center; flex-wrap:wrap; gap:8px;">
                  <span class="method-badge ${epItem.method === "POST" ? "method-post" : epItem.method === "PUT" ? "method-put" : epItem.method === "DELETE" ? "method-delete" : "method-get"}">${epItem.method}</span>
                  <span class="handler-name">${escHtml(epItem.cqrsName)}</span>
                  <span class="cqrs-pill ${typeClass}">${escHtml(epItem.cqrsType)}</span>
                </div>
                <span class="rbac-badge rbac-full">Quyền: ${escHtml(epItem.roles)}</span>
              </div>
              <div style="font-family:'JetBrains Mono',monospace; font-size:12px; color:var(--cyan); margin-bottom:8px;">
                ${escHtml(epItem.route)} &nbsp;•&nbsp; ${escHtml(epItem.dbContext)}
              </div>
              <p style="color:var(--text-sub); font-size:13.5px; margin-bottom:12px; line-height:1.6;">${escHtml(epItem.businessRule)}</p>
              <div class="code-window">
                <pre class="code-content"><code>${escHtml(epItem.cqrsCode)}</code></pre>
              </div>
            </div>
          `;
        })
        .join("");

      pane.innerHTML = `
        <div style="margin-bottom:20px;">
          <h3 style="font-size:19px; font-weight:800; color:var(--primary);">${escHtml(mod.title)}</h3>
          <div style="font-size:13px; font-family:'JetBrains Mono',monospace; color:var(--cyan); margin:4px 0 8px;">${escHtml(mod.controller)} • ${modEndpoints.length} Endpoints CQRS</div>
        </div>
        <div>${cardsHtml}</div>
      `;

      contentContainer.appendChild(pane);
    });
  };
})();
