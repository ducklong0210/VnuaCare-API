/**
 * VnuaCare-API Documentation Portal - Interactive Deep-Dive Renderers
 * 1. Xuất & In Sổ Khám Sức Khỏe PDF (QuestPDF A4)
 * 2. Hệ Thống Gửi Email (MailKit SMTP), Cảnh Báo Suy Giảm Sức Khỏe & OTP Quên Mật Khẩu
 * 3. Nhật Ký Chỉnh Sửa Tự Động (AuditLogSaveChangesInterceptor & vc_audit_logs)
 */

(function () {
  function esc(str) {
    if (str === null || str === undefined) return "";
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;");
  }

  function codeBox(title, code, id) {
    return `
      <div class="code-window" style="margin-top:12px;">
        <div class="window-header">
          <span class="window-title">${esc(title)}</span>
          <button type="button" class="copy-btn" onclick="copyCode('${id}')">Copy</button>
        </div>
        <pre class="code-content" id="${id}"><code>${esc(code)}</code></pre>
      </div>
    `;
  }

  // ============================================================================
  // 1. XUẤT & IN SỔ KHÁM SỨC KHỎE PDF (QUESTPDF)
  // ============================================================================
  window.initPdfSection = function () {
    const tabBar = document.getElementById("pdfTabBar");
    const container = document.getElementById("pdfTabContent");
    if (!tabBar || !container) return;

    const tabs = {
      "cqrs-flow": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            1. Luồng Lệnh CQRS Xuất PDF &amp; Phòng Chống Truy Cập Chéo (IDOR)
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            Khác với các endpoint trả về JSON bọc trong <code>ApiResponse&lt;T&gt;</code>, endpoint <code>GET /api/v1/healthcheckuprecords/{id}/export-pdf</code> ủy thác lệnh CQRS <code>ExportHealthCheckupPdfQuery</code> rồi trả thẳng mảng byte <code>application/pdf</code> để trình duyệt tải xuống hoặc mở hộp thoại in tức thì.
          </p>

          <div class="feature-detail-grid">
            <div>
              <h4 style="font-size:14px; font-weight:800; color:var(--text-main);">Điểm mấu chốt về Bảo mật &amp; Phân quyền</h4>
              <ul class="feature-bullet-list">
                <li><strong>SUPER_ADMIN, HEALTH_ADMIN, DOCTOR:</strong> Được phép xuất phiếu PDF của bất kỳ cán bộ nào thuộc hệ thống.</li>
                <li><strong>STAFF (Cán bộ / Giảng viên):</strong> Bắt buộc kiểm tra <code>record.Staff.UserId == _contextAccessor.UserId</code>. Nếu cố tình thay đổi <code>{id}</code> trên URL sang hồ sơ người khác, Handler ném <code>UnauthorizedAccessException</code> và Controller trả về <strong>HTTP 403 Forbidden</strong>.</li>
                <li><strong>Hiệu năng đọc:</strong> 100% truy vấn đọc 5 phân hệ dùng <code>VnuaCareReadDataContext</code> kèm <code>.AsNoTracking()</code>, không nạp vào Change Tracker.</li>
              </ul>
              <table class="feature-kv-table">
                <thead><tr><th>Thành phần</th><th>Tệp mã nguồn thực tế</th></tr></thead>
                <tbody>
                  <tr><td>Controller</td><td><code>VnuaCare.API/Controllers/Business/HealthCheckupRecordController.cs</code></td></tr>
                  <tr><td>CQRS Query</td><td><code>VnuaCare.Business/.../ExportHealthCheckupPdfQuery.cs</code></td></tr>
                  <tr><td>Interface</td><td><code>VnuaCare.Business/Services/IPdfService.cs</code></td></tr>
                  <tr><td>Triển khai PDF</td><td><code>VnuaCare.Infrastructure/Pdf/QuestPdfService.cs</code> &amp; <code>HealthCheckupDocument.cs</code></td></tr>
                </tbody>
              </table>
            </div>

            <div>
              ${codeBox("HealthCheckupRecordController.cs & ExportHealthCheckupPdfQuery.cs", `// 1. Controller nhận yêu cầu và trả luồng nhị phân PDF:
[HttpGet, Route("{id}/export-pdf")]
public async Task<IActionResult> ExportPdf([FromRoute] int id)
{
    try
    {
        var exported = await _mediator.Send(new ExportHealthCheckupPdfQuery(id));
        return File(exported.FileBytes, exported.ContentType, exported.FileName);
    }
    catch (UnauthorizedAccessException ex)
    {
        return StatusCode(StatusCodes.Status403Forbidden, new { statusCode = 403, message = ex.Message });
    }
}

// 2. Trong ExportHealthCheckupPdfQuery.Handler — Chống IDOR:
if (_contextAccessor.Role == Role.STAFF.ToString())
{
    var currentUserId = _contextAccessor.UserId;
    if (!currentUserId.HasValue || record.Staff?.UserId != currentUserId.Value)
    {
        throw new UnauthorizedAccessException(
            "Bạn chỉ có quyền xuất phiếu PDF của chính hồ sơ sức khỏe của mình.");
    }
}`, "pdfCodeCqrs")}
            </div>
          </div>
        </div>
      `,

      "json-mapping": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            2. Tổng Hợp Đủ 7 Mục Y Khoa &amp; Bộ Dịch 32 Khóa JSON Chẩn Đoán Hình Ảnh
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            <code>ExportHealthCheckupPdfQuery</code> thực hiện 6 truy vấn đọc tuần tự an toàn trên <code>VnuaCareReadDataContext</code> để gom đủ dữ liệu vào DTO <code>HealthCheckupPdfModel</code>, sau đó chuẩn hóa toàn bộ trường JSON ở bảng <code>vc_diagnostic_reports.findings_data</code> sang tiếng Việt dễ đọc trước khi chuyển xuống QuestPDF.
          </p>

          <div class="feature-detail-grid">
            <div>
              <h4 style="font-size:14px; font-weight:800; color:var(--text-main);">Cấu trúc 7 mục chuẩn trên Phiếu A4</h4>
              <table class="feature-kv-table">
                <thead><tr><th>Mục</th><th>Nội dung &amp; Bảng nguồn</th></tr></thead>
                <tbody>
                  <tr><td><strong>I. Hành chính</strong></td><td>Họ tên, Mã CB, Khoa/Phòng, Giới tính, Ngày sinh, Mã SID, Đợt khám (<code>vc_health_checkup_records</code>, <code>vc_staffs</code>).</td></tr>
                  <tr><td><strong>II. Thể lực &amp; Sinh tồn</strong></td><td>Chiều cao, Cân nặng, BMI, Vòng bụng, Huyết áp, Nhịp tim, SpO2 (<code>vc_vital_signs</code>).</td></tr>
                  <tr><td><strong>III. Nội khoa tổng quát</strong></td><td>6 hệ cơ quan: Tuần hoàn, Hô hấp, Tiêu hóa, Thận-Tiết niệu, Cơ xương khớp, Thần kinh (<code>vc_internal_medicine_exams</code>).</td></tr>
                  <tr><td><strong>IV. Chuyên khoa lẻ</strong></td><td>Mắt (thị lực có/không kính), Tai Mũi Họng, Răng Hàm Mặt, Ngoại/Sản (<code>vc_specialist_exams</code>).</td></tr>
                  <tr><td><strong>V. Chẩn đoán hình ảnh</strong></td><td>Siêu âm ổ bụng, Điện tim ECG, X-Quang kèm mô tả từng cơ quan đã dịch từ JSON (<code>vc_diagnostic_reports</code>).</td></tr>
                  <tr><td><strong>VI. Xét nghiệm Lab</strong></td><td>Phiếu mẫu MÁU &amp; NƯỚC TIỂU với 34 chỉ số, giá trị đo, ngưỡng tham chiếu và tô màu cờ <code>HIGH</code>/<code>LOW</code> (<code>vc_lab_test_orders</code>, <code>vc_lab_test_results</code>).</td></tr>
                  <tr><td><strong>VII. Kết luận &amp; Ký duyệt</strong></td><td>Xếp loại Bộ Y tế (Loại I–V), kết luận chung, lời dặn bác sĩ và chữ ký xác nhận.</td></tr>
                </tbody>
              </table>
            </div>

            <div>
              ${codeBox("ExportHealthCheckupPdfQuery.cs — Gom 5 phân hệ & Dịch JSON findings_data", `// Đọc đủ 5 phân hệ chuyên môn bằng AsNoTracking():
var vitalEntity = await _dataContext.VcVitalSigns.AsNoTracking()
    .FirstOrDefaultAsync(v => v.RecordId == request.RecordId, ct);
var internalEntity = await _dataContext.VcInternalMedicineExams.AsNoTracking()
    .Include(i => i.ExaminingDoctor).ThenInclude(d => d!.User)
    .FirstOrDefaultAsync(i => i.RecordId == request.RecordId, ct);
var specialistEntities = await _dataContext.VcSpecialistExams.AsNoTracking()
    .Where(s => s.RecordId == request.RecordId).ToListAsync(ct);
var diagnosticEntities = await _dataContext.VcDiagnosticReports.AsNoTracking()
    .Where(d => d.RecordId == request.RecordId).ToListAsync(ct);
var labOrders = await _dataContext.VcLabTestOrders.AsNoTracking()
    .Include(o => o.Results).ThenInclude(r => r.Indicator)
    .Where(o => o.RecordId == request.RecordId).ToListAsync(ct);

// Bộ từ điển dịch tự động 32 khóa JSON findings_data sang tiếng Việt:
// "liver" -> "Gan", "gallbladder" -> "Túi mật", "pancreas" -> "Tụy",
// "spleen" -> "Lách", "rightKidney" -> "Thận phải", "leftKidney" -> "Thận trái",
// "bladder" -> "Bàng quang", "rhythm" -> "Nhịp tim", "heartRate" -> "Tần số tim", ...`, "pdfCodeMap")}
            </div>
          </div>
        </div>
      `,

      "a4-layout": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            3. Vẽ Bản In A4 Với QuestPDF &amp; Khắc Phục Font Chữ Linux Docker
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            Tầng <code>VnuaCare.Infrastructure/Pdf</code> tách biệt hoàn toàn thư viện vẽ PDF khỏi tầng Business. Tài liệu được thiết kế chịu tải tốt khi dữ liệu xét nghiệm dài sang trang 2–3 mà không bao giờ bị vỡ bố cục hay cắt đôi chữ ký.
          </p>

          <div class="feature-detail-grid">
            <div>
              <h4 style="font-size:14px; font-weight:800; color:var(--text-main);">Các kỹ thuật xử lý quan trọng trong HealthCheckupDocument.cs</h4>
              <ul class="feature-bullet-list">
                <li><strong>Font đa nền tảng (Windows &amp; Linux VPS):</strong> Kiểm tra <code>OperatingSystem.IsLinux() ? "DejaVu Sans" : "Arial"</code> (Dockerfile Linux đã cài gói <code>fonts-dejavu-core</code> và <code>fontconfig</code> để không bao giờ bị lỗi ô vuông tiếng Việt).</li>
                <li><strong>Chống crash tràn trang (Layout Overflow):</strong> Không bọc <code>ShowEntire()</code> cho bảng dài như Xét nghiệm 34 chỉ số (cho phép bảng tự ngắt trang và lặp lại tiêu đề cột), chỉ dùng <code>ShowEntire()</code> cho khối <strong>Chữ ký bác sĩ</strong> ở cuối phiếu.</li>
                <li><strong>Cảnh báo trực quan:</strong> Các chỉ số xét nghiệm có cờ <code>HIGH</code> tự động tô đỏ đậm, <code>LOW</code> tô xanh đậm, giúp bác sĩ và cán bộ nhận ra bất thường ngay trên bản in.</li>
                <li><strong>Bản quyền Community:</strong> Thiết lập <code>QuestPDF.Settings.License = LicenseType.Community</code> ngay khi khởi tạo <code>QuestPdfService</code>.</li>
              </ul>
            </div>

            <div>
              ${codeBox("QuestPdfService.cs & HealthCheckupDocument.cs", `// QuestPdfService.cs
public byte[] GenerateHealthCheckupPdf(HealthCheckupPdfModel model)
{
    QuestPDF.Settings.License = LicenseType.Community;
    var document = new HealthCheckupDocument(model);
    return document.GeneratePdf();
}

// HealthCheckupDocument.cs — Chọn font chuẩn tiếng Việt cho cả Windows và Linux Docker
private static readonly string FontFamilyName =
    OperatingSystem.IsLinux() ? "DejaVu Sans" : "Arial";

public void Compose(IDocumentContainer container)
{
    container.Page(page =>
    {
        page.Size(PageSizes.A4);
        page.Margin(1.4f, Unit.Centimetre);
        page.DefaultTextStyle(x => x.FontFamily(FontFamilyName).FontSize(9.5f));
        page.Header().Element(ComposeHeader);
        page.Content().Element(ComposeContent);
        page.Footer().AlignCenter().Text(t => {
            t.Span("Trang "); t.CurrentPageNumber(); t.Span(" / "); t.TotalPages();
        });
    });
}`, "pdfCodeQuest")}
            </div>
          </div>
        </div>
      `,

      "react-ui": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            4. Tích Hợp Tải &amp; In PDF Trên Giao Diện React (VnuaCare-UI)
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            Do endpoint xuất PDF trả về dữ liệu nhị phân (<code>Blob</code>) thay vì JSON, tầng API Frontend viết riêng hàm <code>exportHealthRecordPdfApi</code> và gắn nút tải ở cả 2 cổng: <strong>Quản trị / Bác sĩ</strong> (<code>RecordDetailModal.jsx</code>) và <strong>Cổng Cán bộ STAFF</strong> (<code>StaffPortalPage.jsx</code>).
          </p>
          ${codeBox("VnuaCare-UI/src/api/recordApi.js", `export async function exportHealthRecordPdfApi(recordId) {
  const token = localStorage.getItem('token');
  const endpoint = \`\${API_BASE_URL}\${healthRecordRouter.exportPdf(recordId)}\`;
  const response = await fetch(endpoint, {
    method: 'GET',
    headers: token ? { Authorization: \`Bearer \${token}\` } : {},
  });

  // Nếu phiên đăng nhập hết hạn (401), tự động dọn session và đẩy về màn hình Login
  if (response.status === 401) {
    clearAuthSessionOnUnauthorized();
    throw new Error('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.');
  }
  if (!response.ok) throw new Error('Không thể xuất phiếu khám PDF.');

  const blob = await response.blob();
  const url = window.URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = \`PhieuKhamSucKhoe_\${recordId}.pdf\`;
  link.click();
  window.URL.revokeObjectURL(url);
}`, "pdfCodeUi")}
        </div>
      `
    };

    function render(key) {
      tabBar.querySelectorAll(".feature-tab-btn").forEach((b) => {
        b.classList.toggle("active", b.getAttribute("data-pdf-tab") === key);
      });
      container.innerHTML = tabs[key] || "";
    }

    tabBar.querySelectorAll(".feature-tab-btn").forEach((btn) => {
      btn.addEventListener("click", () => render(btn.getAttribute("data-pdf-tab")));
    });

    render("cqrs-flow");
  };

  // ============================================================================
  // 2. HỆ THỐNG GỬI EMAIL (MAILKIT SMTP), CẢNH BÁO SỨC KHỎE & OTP
  // ============================================================================
  window.initEmailSection = function () {
    const tabBar = document.getElementById("emailTabBar");
    const container = document.getElementById("emailTabContent");
    if (!tabBar || !container) return;

    const tabs = {
      "smtp-service": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            1. Cấu Hình SMTP &amp; Cơ Chế Gửi An Toàn Trong EmailService (MailKit)
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            Hệ thống sử dụng bộ đôi <strong>MailKit + MimeKit</strong> (chuẩn khuyến nghị thay thế <code>System.Net.Mail.SmtpClient</code> cũ của .NET) để gửi Email HTML qua Gmail SMTP Port 587 với mã hóa <code>STARTTLS</code>.
          </p>

          <div class="feature-detail-grid">
            <div>
              <h4 style="font-size:14px; font-weight:800; color:var(--text-main);">Thông số cấu hình EmailSettings</h4>
              <table class="feature-kv-table">
                <thead><tr><th>Khóa cấu hình</th><th>Giá trị mặc định / Biến Docker</th></tr></thead>
                <tbody>
                  <tr><td><code>EmailSettings:SmtpServer</code></td><td><code>smtp.gmail.com</code> (<code>SMTP_SERVER</code>)</td></tr>
                  <tr><td><code>EmailSettings:SmtpPort</code></td><td><code>587</code> (<code>SMTP_PORT</code>)</td></tr>
                  <tr><td><code>EmailSettings:EnableSsl</code></td><td><code>true</code> — kích hoạt <code>StartTlsWhenAvailable</code></td></tr>
                  <tr><td><code>EmailSettings:SenderName</code></td><td><code>Hệ thống VnuaCare - Trạm Y tế VNUA</code></td></tr>
                  <tr><td><code>EmailSettings:SmtpUser / SmtpPass</code></td><td>Tài khoản Gmail &amp; Google App Password 16 ký tự</td></tr>
                </tbody>
              </table>

              <ul class="feature-bullet-list" style="margin-top:14px;">
                <li><strong>Ghi log bất biến trong khối <code>finally</code>:</strong> Dù gửi thành công (<code>Success</code>) hay gặp lỗi mạng/sai App Password (<code>Failed</code> + <code>ErrorMessage</code>), hệ thống luôn tạo một DI Scope riêng qua <code>IServiceScopeFactory</code> để ghi vào bảng <code>vc_email_logs</code>.</li>
                <li><strong>Ẩn nội dung nhạy cảm:</strong> Khi <code>referenceType == "PasswordReset"</code>, cột <code>body</code> lưu thành <code>[Nội dung xác thực đã được ẩn]</code> để bảo mật.</li>
              </ul>
            </div>

            <div>
              ${codeBox("VnuaCare.Infrastructure/Services/EmailService.cs", `public async Task SendEmailAsync(string to, string subject, string htmlContent,
    string referenceType = "System", int referenceId = 0)
{
    string status = "Success", errorMessage = string.Empty;
    try
    {
        var message = new MimeMessage();
        message.From.Add(new MailboxAddress(_emailSettings.SenderName, _emailSettings.SenderEmail));
        message.To.Add(new MailboxAddress(string.Empty, to));
        message.Subject = subject;
        message.Body = new TextPart("html") { Text = htmlContent };

        using var client = new MailKit.Net.Smtp.SmtpClient();
        var socketOption = _emailSettings.EnableSsl
            ? SecureSocketOptions.StartTlsWhenAvailable : SecureSocketOptions.None;

        await client.ConnectAsync(_emailSettings.SmtpServer, _emailSettings.SmtpPort, socketOption);
        await client.AuthenticateAsync(_emailSettings.SmtpUser, _emailSettings.SmtpPass);
        await client.SendAsync(new MailKit.SendRequest(message));
        await client.DisconnectAsync(true);
    }
    catch (Exception ex)
    {
        status = "Failed"; errorMessage = ex.Message;
        throw new Exception($"Email sending failed: {ex.Message}");
    }
    finally
    {
        using var scope = _serviceScopeFactory.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<VnuaCareDataContext>();
        await db.VcEmailLogs.AddAsync(new VcEmailLogs {
            Code = $"LOG-{Guid.NewGuid().ToString()[..8].ToUpper()}",
            ToEmail = to, Subject = subject, Body = htmlContent,
            SentStatus = status, ErrorMessage = errorMessage,
            ReferenceType = referenceType, ReferenceId = referenceId
        });
        await db.SaveChangesAsync();
    }
}`, "emailCodeService")}
            </div>
          </div>
        </div>
      `,

      "health-alert": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            2. Luồng CQRS Cảnh Báo Suy Giảm Sức Khỏe Đa Năm
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            Đây là nghiệp vụ chủ lực giúp Trạm Y tế VNUA chủ động phát hiện các cán bộ có phân loại sức khỏe tụt hạng giữa hai kỳ khám gần nhất (ví dụ: năm 2025 <strong>Loại II</strong> -> năm 2026 <strong>Loại III</strong>) và gửi thư cảnh báo cá nhân hóa.
          </p>

          <div class="feature-detail-grid">
            <div>
              <h4 style="font-size:14px; font-weight:800; color:var(--text-main);">Quy trình 2 lệnh CQRS phối hợp</h4>
              <ul class="feature-bullet-list">
                <li><strong>Bước 1 — <code>GetDeclinedHealthRecordsQuery</code></strong> (<code>GET /api/v1/healthcheckuprecords/declined-health</code>): Gom nhóm hồ sơ theo từng cán bộ, quy đổi xếp loại <code>Loại I..V</code> sang bậc số <code>1..5</code>, lọc ra các cán bộ có <code>CurrentRank &gt; PreviousRank</code> và đối chiếu <code>vc_email_logs</code> để biết ai đã được gửi cảnh báo rồi.</li>
                <li><strong>Bước 2 — <code>SendHealthDeclineAlertCommand</code></strong> (<code>POST /api/v1/healthcheckuprecords/send-health-alert</code>): Cho phép gửi lẻ 1 hồ sơ (<code>recordId</code>) hoặc gửi hàng loạt theo đợt khám (<code>campaignId</code>).</li>
                <li><strong>Chống gửi trùng thông minh:</strong> Nếu hồ sơ đã có <code>AlertSentAt</code> và <code>forceResend == false</code>, Command tự bỏ qua và cộng vào <code>TotalSkippedAlreadySent</code>.</li>
                <li><strong>Chống XSS trong HTML:</strong> Toàn bộ họ tên, khoa phòng, kết luận bác sĩ đều qua <code>WebUtility.HtmlEncode(...)</code> trước khi ghép vào bảng HTML gửi mail.</li>
              </ul>
            </div>

            <div>
              ${codeBox("SendHealthDeclineAlertCommand.cs", `// Gọi Query nội bộ qua MediatR để lấy đúng danh sách cán bộ sức khỏe suy giảm:
var declinedList = await _mediator.Send(
    new GetDeclinedHealthRecordsQuery(model.CampaignId), cancellationToken);

if (model.RecordId.HasValue && model.RecordId.Value > 0)
    declinedList = declinedList.Where(x => x.RecordId == model.RecordId.Value).ToList();

foreach (var item in declinedList)
{
    // Chống gửi trùng nếu đã từng gửi cảnh báo thành công cho hồ sơ này
    if (item.AlertSentAt.HasValue && !model.ForceResend)
    {
        result.TotalSkippedAlreadySent++;
        continue;
    }

    string subject = $"[VnuaCare] Cảnh báo theo dõi sức khỏe định kỳ năm {item.CurrentYear}";
    string htmlBody = BuildAlertHtmlBody(item); // Bảng so sánh 2 kỳ khám + Lời dặn bác sĩ

    await _emailService.SendEmailAsync(
        to: item.Email.Trim(), subject: subject, htmlContent: htmlBody,
        referenceType: "HealthCheckupRecord", referenceId: item.RecordId);
    result.TotalSent++;
}`, "emailCodeAlert")}
            </div>
          </div>
        </div>
      `,

      "forgot-otp": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            3. Luồng CQRS Quên Mật Khẩu &amp; Xác Thực Mã OTP 6 Số
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            Khi người dùng quên mật khẩu, hệ thống phối hợp <strong>Cache (InMemory / Redis)</strong> và <strong>MailKit SMTP</strong> để cấp mã OTP ngắn hạn an toàn mà không cần thêm bảng tạm trong SQL Server.
          </p>
          <div class="feature-detail-grid">
            <div>
              <ul class="feature-bullet-list">
                <li><strong>Chống spam gửi mail (Rate Limit 60s):</strong> Trước khi gửi OTP, <code>ForgotPasswordCommand</code> kiểm tra khóa <code>otp_cooldown_{email}</code> bằng <code>_cacheService.GetAsync&lt;string&gt;</code> (chỉ đọc, không ghi đè null).</li>
                <li><strong>OTP ngẫu nhiên chuẩn mật mã:</strong> Sinh 6 chữ số bằng <code>RandomNumberGenerator</code>, lưu Cache với <code>AbsoluteExpirationRelativeToNow = 15 phút</code>.</li>
                <li><strong>Ghi nhận nhật ký đồng nhất:</strong> Gửi qua <code>_emailService.SendEmailAsync(..., referenceType: "ForgotPassword", referenceId: user.UserId)</code> để đồng bộ bộ lọc phân loại trên UI.</li>
                <li><strong>Đặt lại mật khẩu một lần dùng:</strong> <code>ResetPasswordWithTokenCommand</code> đối chiếu OTP -> băm mật khẩu mới bằng BCrypt -> <strong>xóa ngay khóa OTP khỏi Cache</strong> để không thể tái sử dụng.</li>
              </ul>
            </div>
            <div>
              ${codeBox("ForgotPasswordCommand.cs", `// Bước 1: Yêu cầu gửi OTP (POST /api/v1/authorization/forgot-password)
var cooldown = await _cacheService.GetAsync<string>(cooldownKey);
if (!string.IsNullOrEmpty(cooldown))
    throw new ArgumentException("Vui lòng đợi 60 giây trước khi gửi lại mã OTP.");

await _cacheService.Set(cooldownKey, "1", new DistributedCacheEntryOptions {
    AbsoluteExpirationRelativeToNow = TimeSpan.FromSeconds(60)
});
await _cacheService.Set(cacheKey, otp, new DistributedCacheEntryOptions {
    AbsoluteExpirationRelativeToNow = TimeSpan.FromMinutes(15)
});
await _emailService.SendEmailAsync(user.Email, "[VnuaCare] Mã OTP đặt lại mật khẩu",
    htmlBody, referenceType: "ForgotPassword", referenceId: user.UserId);

// Bước 2: Xác thực OTP & Đổi mật khẩu (POST /api/v1/authorization/reset-password)
var cachedOtp = await _cacheService.GetAsync<string>(cacheKey);
if (string.IsNullOrEmpty(cachedOtp) || cachedOtp != model.Otp.Trim())
    throw new ArgumentException("Mã OTP không hợp lệ hoặc đã hết hạn.");`, "emailCodeOtp")}
            </div>
          </div>
        </div>
      `,

      "email-logs": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            4. Tra Cứu Nhật Ký Email (EmailLogController) &amp; Màn Hình Quản Trị UI
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            Mọi Email đi qua <code>EmailService</code> đều hiển thị ngay tại mục <strong>Nhật ký gửi email</strong> trong giao diện Quản trị (chỉ dành cho <code>SUPER_ADMIN</code> và <code>HEALTH_ADMIN</code>).
          </p>
          <div class="feature-detail-grid">
            <div>
              <ul class="feature-bullet-list">
                <li><strong>POST /api/v1/emaillogs/filter</strong> (<code>GetFilterEmailLogQuery</code>): Lọc theo trạng thái (<code>Success</code>/<code>Failed</code>), loại nghiệp vụ (<code>HealthCheckupRecord</code>/<code>ForgotPassword</code>/<code>System</code>), khoảng ngày gửi và tìm theo mã log/email/tiêu đề.</li>
                <li><strong>GET /api/v1/emaillogs/{id}</strong> (<code>GetEmailLogByIdQuery</code>): Lấy đầy đủ nội dung HTML và thông báo lỗi SMTP chi tiết.</li>
                <li><strong>Xem trước HTML an toàn trên UI:</strong> <code>EmailDetailModal.jsx</code> hiển thị nội dung email trong thẻ <code>&lt;iframe srcDoc={body} sandbox="" /&gt;</code> cách ly hoàn toàn JavaScript.</li>
                <li><strong>Nút gửi cảnh báo trực tiếp:</strong> Từ màn hình <code>SearchEmailList.jsx</code> có thể mở <code>HealthAlertModal.jsx</code> xem danh sách 19 cán bộ suy giảm sức khỏe, gửi lẻ từng người hoặc gửi hàng loạt theo đợt khám.</li>
              </ul>
            </div>
            <div>
              ${codeBox("EmailLogController.cs", `[ApiController]
[Route("api/v1/emaillogs")]
[Authorize]
public class EmailLogController : ApiControllerBase
{
    [HttpPost, Route("filter")]
    public async Task<IActionResult> Filter([FromBody] EmailLogFilterModel filter)
        => await ExecuteFuntion(() => _mediator.Send(new GetFilterEmailLogQuery(filter)));

    [HttpGet, Route("{id}")]
    public async Task<IActionResult> GetById([FromRoute] int id)
        => await ExecuteFuntion(() => _mediator.Send(new GetEmailLogByIdQuery(id)));
}`, "emailCodeLog")}
            </div>
          </div>
        </div>
      `
    };

    function render(key) {
      tabBar.querySelectorAll(".feature-tab-btn").forEach((b) => {
        b.classList.toggle("active", b.getAttribute("data-email-tab") === key);
      });
      container.innerHTML = tabs[key] || "";
    }

    tabBar.querySelectorAll(".feature-tab-btn").forEach((btn) => {
      btn.addEventListener("click", () => render(btn.getAttribute("data-email-tab")));
    });

    render("smtp-service");
  };

  // ============================================================================
  // 3. NHẬT KÝ CHỈNH SỬA TỰ ĐỘNG (AUDITLOGSAVECHANGESINTERCEPTOR)
  // ============================================================================
  window.initAuditSection = function () {
    const tabBar = document.getElementById("auditTabBar");
    const container = document.getElementById("auditTabContent");
    if (!tabBar || !container) return;

    const tabs = {
      "interceptor-2phase": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            1. Kiến Trúc EF Core SaveChangesInterceptor 2 Pha Độc Lập
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            Thay vì chèn code ghi log lặp lại vào hơn 30 Command hoặc làm phình to <code>VnuaCareDataContext.cs</code>, toàn bộ logic ghi vết được tách riêng vào <code>AuditLogSaveChangesInterceptor.cs</code> và gắn qua <code>.AddInterceptors(...)</code> trong <code>Program.cs</code>. Nhờ đó <code>VnuaCareDataContext</code> giữ nguyên form 42 dòng chỉ khai báo <code>DbSet</code>.
          </p>
          ${codeBox("Program.cs & AuditLogSaveChangesInterceptor.cs", `// 1. Đăng ký Scoped Interceptor trong Program.cs:
builder.Services.AddScoped<AuditLogSaveChangesInterceptor>();
builder.Services.AddDbContext<VnuaCareDataContext>((sp, options) =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection"))
           .AddInterceptors(sp.GetRequiredService<AuditLogSaveChangesInterceptor>()));

// 2. Vòng đời 2 pha trong AuditLogSaveChangesInterceptor:
// - SavingChangesAsync (Pha 1): Quét ChangeTracker trước khi SQL thực thi -> Thu thập Added/Modified/Deleted.
// - SavedChangesAsync  (Pha 2): Lấy khóa chính IDENTITY thật sau khi lưu -> Ghi vào vc_audit_logs với cờ _isSavingAuditLogs = true.
// - SaveChangesFailedAsync: Xóa bộ đệm _pendingEntries nếu lệnh nghiệp vụ chính gặp lỗi.`, "auditCodePhase")}
        </div>
      `,

      "smart-diff": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            2. Lọc Đúng Cột Thay Đổi, Che Mật Khẩu &amp; Lấy IP Thực Qua Cloudflare
          </h3>
          <div class="feature-detail-grid">
            <div>
              <ul class="feature-bullet-list">
                <li><strong>Chống ghi thừa khi gọi <code>DbSet.Update(entity)</code>:</strong> So sánh trực tiếp <code>OriginalValue</code> với <code>CurrentValue</code> từng cột. Chỉ những trường thực sự đổi giá trị mới được đưa vào <code>old_data</code> / <code>new_data</code>.</li>
                <li><strong>Chống rác đăng nhập:</strong> Bỏ qua <code>RefreshToken</code> và <code>RefreshTokenExpiryTime</code> để login/refresh/logout không làm ngập bảng log.</li>
                <li><strong>Bảo mật mật khẩu:</strong> Cột <code>Password</code> luôn bị che thành <code>"***"</code> -> <code>"*** (Đã thay đổi)"</code>, tuyệt đối không lưu mật khẩu hay chuỗi băm BCrypt.</li>
                <li><strong>JSON tiếng Việt rõ dấu:</strong> Dùng <code>JavaScriptEncoder.UnsafeRelaxedJsonEscaping</code> để lưu trực tiếp <code>"Loại III"</code> thay vì <code>\\u1EA1i</code>.</li>
                <li><strong>IP thực sau Cloudflare Tunnel:</strong> <code>HttpContextAccessorWrapper.IpAddress</code> ưu tiên <code>CF-Connecting-IP</code> -> <code>X-Forwarded-For</code> -> <code>RemoteIpAddress</code>.</li>
              </ul>
            </div>
            <div>
              ${codeBox("Ví dụ 1 bản ghi thực tế trong bảng vc_audit_logs", `{
  "logId": 18,
  "userId": 1,
  "username": "admin",
  "userFullName": "Quản trị viên Hệ thống",
  "userRole": "SUPER_ADMIN",
  "actionType": "UPDATE",
  "targetTable": "vc_health_checkup_records",
  "targetRecordId": 72,
  "oldData": "{\\"HealthClassification\\":\\"Loại II\\",\\"Status\\":\\"IN_PROGRESS\\"}",
  "newData": "{\\"HealthClassification\\":\\"Loại III\\",\\"Status\\":\\"COMPLETED\\"}",
  "ipAddress": "118.70.12.34",
  "createdAt": "2026-12-09T20:15:30"
}`, "auditCodeSample")}
            </div>
          </div>
        </div>
      `,

      "audit-api-ui": `
        <div class="card feature-detail-card">
          <h3 style="font-size:18px; font-weight:800; color:var(--primary); margin-bottom:8px;">
            3. CQRS Query Tra Cứu &amp; Giao Diện Đối Chiếu Trước / Sau Trên VnuaCare-UI
          </h3>
          <p style="color:var(--text-sub); font-size:14px; line-height:1.65;">
            Theo đúng chuẩn <code>EmailLogs</code>, chỉ <code>SUPER_ADMIN</code> và <code>HEALTH_ADMIN</code> được truy cập <code>AuditLogController</code> (<code>POST /api/v1/auditlogs/filter</code> và <code>GET /api/v1/auditlogs/{id}</code>). Trên UI, mục menu <strong>Nhật ký chỉnh sửa</strong> hiển thị bảng phân trang kèm hộp thoại <code>AuditLogDetailModal.jsx</code> so sánh từng trường <strong>Giá trị trước khi sửa (nền đỏ nhạt)</strong> -> <strong>Giá trị sau khi sửa (nền xanh nhạt)</strong>.
          </p>
          ${codeBox("GetFilterAuditLogQuery.cs — Tìm tự do cả chữ lẫn số ID", `if (!string.IsNullOrWhiteSpace(filter.TextSearch) && filter.TextSearch != "string")
{
    string ts = filter.TextSearch.Trim().ToLower();
    bool isNumeric = int.TryParse(ts, out int numericVal);

    query = query.Where(x =>
        (x.User != null && x.User.Username.ToLower().Contains(ts)) ||
        (x.User != null && x.User.FullName != null && x.User.FullName.ToLower().Contains(ts)) ||
        (x.TargetTable != null && x.TargetTable.ToLower().Contains(ts)) ||
        (x.IpAddress != null && x.IpAddress.ToLower().Contains(ts)) ||
        (x.OldData != null && x.OldData.ToLower().Contains(ts)) ||
        (x.NewData != null && x.NewData.ToLower().Contains(ts)) ||
        (isNumeric && (x.LogId == numericVal || x.TargetRecordId == numericVal)));
}`, "auditCodeQuery")}
        </div>
      `
    };

    function render(key) {
      tabBar.querySelectorAll(".feature-tab-btn").forEach((b) => {
        b.classList.toggle("active", b.getAttribute("data-audit-tab") === key);
      });
      container.innerHTML = tabs[key] || "";
    }

    tabBar.querySelectorAll(".feature-tab-btn").forEach((btn) => {
      btn.addEventListener("click", () => render(btn.getAttribute("data-audit-tab")));
    });

    render("interceptor-2phase");
  };

  // ============================================================================
  // 4. CẨM NANG 10 LỆNH CQRS & EF CORE GIẢI THÍCH CỤ THỂ (KHÔNG TRỪU TƯỢNG)
  // ============================================================================
  window.initConcreteCqrsGuide = function () {
    const tabBar = document.getElementById("concreteCqrsTabBar");
    const detailEl = document.getElementById("concreteCqrsDetail");
    if (!tabBar || !detailEl) return;

    const commands = [
      {
        key: "anyasync",
        short: "1. AnyAsync()",
        title: "AnyAsync(...) — Hỏi 'Có dòng nào khớp không?' rồi DỪNG NGAY khi gặp dòng đầu tiên",
        file: "CreateHealthCheckupRecordCommand.cs, DeleteCampaignCommand.cs, CreateUserCommand.cs",
        plain: "Hãy tưởng tượng bạn cần tìm xem trong danh sách 500 hồ sơ khám đã có ai mang mã vạch SID '202610-000072' chưa. Thay vì đếm hết từ dòng 1 đến dòng 500 (CountAsync) hay lôi cả 15 cột của hồ sơ đó lên máy chủ (FirstOrDefaultAsync), AnyAsync chỉ ngó từng dòng và vừa thấy dòng đầu tiên khớp là trả về true ngay lập tức, không đọc tiếp và không lấy bất kỳ cột dữ liệu nào.",
        steps: [
          "<strong>Bước 1 (Đầu vào):</strong> Người dùng bấm Lưu hồ sơ mới với mã <code>SidCode = \"202610-000072\"</code>.",
          "<strong>Bước 2 (SQL Server chạy):</strong> EF Core gửi lệnh hỏi đúng 1 câu: <em>Có tồn tại ít nhất 1 dòng có sid_code = '202610-000072' không?</em> -> SQL Server chỉ trả về đúng <strong>1 bit</strong> (<code>1 = Có</code> hoặc <code>0 = Không</code>).",
          "<strong>Bước 3 (Trong RAM .NET):</strong> Nhận biến <code>bool isSidExisted</code> (tốn 1 byte, không tạo object <code>VcHealthCheckupRecords</code> nặng hàng KB).",
          "<strong>Bước 4 (Quyết định):</strong> Nếu <code>true</code> -> lập tức ném lỗi <code>ArgumentException(\"Mã SID đã tồn tại\")</code> trả về HTTP 400 cho UI."
        ],
        whenDo: "Dùng khi CHỈ cần biết <strong>CÓ hay KHÔNG</strong>: kiểm tra trùng mã SID, trùng Username/Email, kiểm tra khóa ngoại (CampaignId/StaffId có tồn tại không), hoặc kiểm tra trước khi xóa (Đợt khám này đã có hồ sơ nào chưa -> có thì cấm xóa).",
        whenDont: "KHÔNG dùng nếu ngay sau đó bạn cần đọc giá trị bên trong bản ghi đó (ví dụ cần lấy <code>user.Password</code> hoặc <code>record.Staff.UserId</code> để sửa/kiểm tra). Lúc đó dùng <code>FirstOrDefaultAsync()</code> để chỉ hỏi DB 1 lần thay vì hỏi 2 lần.",
        goodCode: `// CÁCH ĐÚNG đang dùng trong VnuaCare (chỉ trả về true/false):
bool isSidExisted = await _dataContext.VcHealthCheckupRecords
    .AnyAsync(x => x.SidCode == model.SidCode.Trim(), cancellationToken);

if (isSidExisted)
    throw new ArgumentException("Mã vạch hồ sơ (SID) đã tồn tại!");`,
        badCode: `// CÁCH VIẾT DỞ (tránh dùng):
// 1. Đếm hết cả bảng mới biết > 0 -> chậm khi bảng lớn:
if (await _dataContext.VcHealthCheckupRecords.CountAsync(x => x.SidCode == sid) > 0) ...

// 2. Kéo toàn bộ 15 cột hồ sơ + kết luận dài lên RAM chỉ để check != null -> tốn RAM:
var rec = await _dataContext.VcHealthCheckupRecords.FirstOrDefaultAsync(x => x.SidCode == sid);
if (rec != null) ...`
      },
      {
        key: "asnotracking",
        short: "2. AsNoTracking()",
        title: "AsNoTracking() — Bảo EF Core 'Tôi chỉ ĐỌC để hiển thị, ĐỪNG ghi nhớ để theo dõi sửa đổi'",
        file: "Tất cả file trong Queries/ (GetFilterStaffQuery.cs, GetFilterAuditLogQuery.cs, ExportHealthCheckupPdfQuery.cs...)",
        plain: "Bình thường khi EF Core đọc 100 bản ghi từ SQL Server lên, nó sẽ TỰ ĐỘNG tạo thêm 100 bản sao dự phòng (Snapshot) cất trong bộ nhớ RAM (gọi là Change Tracker) để lát nữa nếu bạn sửa 1 trường rồi gọi SaveChangesAsync(), nó biết trường nào bị sửa. Nhưng ở màn hình XEM danh sách (Query), bạn chỉ trả JSON ra trình duyệt rồi bỏ đi, KHÔNG hề sửa gì cả — giữ 100 bản sao trong RAM là hoàn toàn thừa và làm chậm API. Gắn .AsNoTracking() là tắt hẳn việc tạo bản sao đó.",
        steps: [
          "<strong>Bước 1:</strong> Query đọc 50 cán bộ từ <code>_readContext.VcStaffs.AsNoTracking()</code>.",
          "<strong>Bước 2:</strong> EF Core lấy dữ liệu từ SQL Server, đổ thẳng ra list kết quả rồi <strong>quên luôn</strong>, không lưu vào Change Tracker.",
          "<strong>Bước 3:</strong> Kết quả thực tế: giảm 50–70% lượng RAM tiêu thụ trên mỗi request đọc và tốc độ đọc nhanh hơn gấp 2–3 lần.",
          "<strong>Bước 4:</strong> Trong dự án, toàn bộ <code>Queries/</code> đều dùng <code>VnuaCareReadDataContext</code> + <code>.AsNoTracking()</code>."
        ],
        whenDo: "BẮT BUỘC dùng ở 100% các <strong>Query chỉ đọc</strong>: lấy danh sách phân trang (<code>GetFilter*</code>), xem chi tiết (<code>GetById*</code>), lấy Combobox (<code>GetCombox*</code>), xuất PDF (<code>ExportHealthCheckupPdfQuery</code>).",
        whenDont: "<strong>CẤM DÙNG</strong> ở các <strong>Command Sửa (Update)</strong> khi bạn cần lấy entity ra để sửa rồi gọi <code>SaveChangesAsync()</code>! Lý do cực kỳ quan trọng trong VnuaCare: nếu dùng <code>AsNoTracking()</code> khi sửa, EF không còn giữ <code>OriginalValue</code> (giá trị cũ) nên <code>AuditLogSaveChangesInterceptor</code> sẽ không biết trước khi sửa cột đó mang giá trị gì để ghi <code>old_data</code>!",
        goodCode: `// TRONG QUERY (Đọc danh sách) -> PHẢI có AsNoTracking():
var query = _readContext.VcHealthCheckupRecords.AsNoTracking();
var list = await query.OrderByDescending(x => x.RecordId).Take(10).ToListAsync(ct);

// TRONG UPDATE COMMAND (Sửa dữ liệu) -> KHÔNG dùng AsNoTracking():
var entity = await _dataContext.VcHealthCheckupRecords
    .FirstOrDefaultAsync(x => x.RecordId == model.RecordId, ct); // Có Tracking giữ OriginalValue!
entity.HealthClassification = "Loại III";
await _dataContext.SaveChangesAsync(ct); // AuditLog bắt chính xác Loại II -> Loại III`,
        badCode: `// SAI LẦM 1: Quên AsNoTracking() khi xuất 3.774 dòng xét nghiệm
// -> EF tạo 3.774 bản sao Snapshot trong RAM vô ích rồi vứt đi.

// SAI LẦM 2: Dùng AsNoTracking() trong UpdateHealthCheckupRecordCommand
// -> Không còn giá trị cũ trong Change Tracker, mất khả năng so sánh diff để ghi vc_audit_logs!`
      },
      {
        key: "firstordefault",
        short: "3. FirstOrDefaultAsync()",
        title: "FirstOrDefaultAsync(...) — Lấy ĐÚNG 1 bản ghi về để kiểm tra chi tiết hoặc chỉnh sửa",
        file: "UserLoginCommand.cs, UpdateHealthCheckupRecordCommand.cs, GetEmailLogByIdQuery.cs",
        plain: "Lệnh này bảo SQL Server: 'Tìm cho tôi dòng đầu tiên khớp điều kiện (TOP 1). Nếu thấy thì trả về đối tượng đó, nếu KHÔNG thấy thì trả về null (không làm sập chương trình)'.",
        steps: [
          "<strong>Bước 1:</strong> Truyền điều kiện khóa chính hoặc định danh duy nhất (VD: <code>x => x.RecordId == 72</code> hoặc <code>u => u.Username == \"longnd\"</code>).",
          "<strong>Bước 2:</strong> Nếu không tìm thấy bản ghi nào -> biến nhận được là <code>null</code>.",
          "<strong>Bước 3:</strong> Code kiểm tra <code>if (entity == null) throw new ArgumentException(\"Không tìm thấy...\")</code> -> ApiControllerBase tự trả về HTTP 400 rõ ràng tiếng Việt cho Frontend."
        ],
        whenDo: "Dùng khi cần lấy đúng 1 bản ghi để: đăng nhập (kiểm tra mật khẩu <code>user.Password</code>), xem chi tiết 1 hồ sơ theo ID, hoặc tải entity lên để cập nhật/xóa.",
        whenDont: "Không dùng chỉ để hỏi 'có tồn tại không' (dùng <code>AnyAsync</code> nhẹ hơn). Không dùng <code>FirstAsync()</code> (không có chữ OrDefault) vì nếu không thấy nó sẽ ném lỗi hệ thống tiếng Anh khó hiểu thay vì trả <code>null</code> cho mình tự báo lỗi tiếng Việt.",
        goodCode: `// Lấy đúng 1 hồ sơ theo ID, nếu không có thì trả null để tự báo lỗi tiếng Việt rõ ràng:
var entity = await _dataContext.VcHealthCheckupRecords
    .FirstOrDefaultAsync(x => x.RecordId == model.RecordId, cancellationToken);

if (entity == null)
    throw new ArgumentException($"Không tìm thấy hồ sơ khám có ID '{model.RecordId}'.");`,
        badCode: `// TRÁNH DÙNG FirstAsync() không kiểm tra null:
// Nếu ID = 9999 không tồn tại -> EF ném lỗi thô: "Sequence contains no elements" ra giao diện!
var entity = await _dataContext.VcHealthCheckupRecords
    .FirstAsync(x => x.RecordId == 9999);`
      },
      {
        key: "where",
        short: "4. Where() Động",
        title: "Dynamic Where(...) trên IQueryable — Ghép nhiều bộ lọc nhưng CHỈ gọi SQL đúng 1 lần",
        file: "GetFilterAuditLogQuery.cs, GetFilterHealthCheckupRecordQuery.cs, GetFilterStaffQuery.cs",
        plain: "Trên màn hình Admin có 5 ô lọc: Từ khóa, Đợt khám, Khoa, Xếp loại, Từ ngày–Đến ngày. Người dùng có thể chỉ chọn 1 ô, hoặc chọn cả 5 ô, hoặc không chọn ô nào. Nhờ kiểu IQueryable, mỗi dòng query = query.Where(...) CHƯA chạy xuống SQL ngay, nó mới chỉ 'ghi chú thêm điều kiện'. Đến cuối hàm khi gọi CountAsync() và ToListAsync(), EF Core mới gom tất cả các ô người dùng thực sự đã nhập thành ĐÚNG 1 câu truy vấn duy nhất.",
        steps: [
          "<strong>Bước 1:</strong> Khởi tạo <code>var query = _readContext.VcAuditLogs.AsNoTracking().AsQueryable();</code> (chưa có câu SQL nào chạy).",
          "<strong>Bước 2:</strong> Nếu user chọn <code>ActionType = \"UPDATE\"</code> -> gắn thêm <code>query = query.Where(x => x.ActionType == \"UPDATE\")</code>.",
          "<strong>Bước 3:</strong> Nếu user KHÔNG nhập <code>FromDate</code> -> bỏ qua, câu truy vấn gọn hơn, không thừa điều kiện.",
          "<strong>Bước 4:</strong> Chỉ khi gặp <code>await query.CountAsync()</code> và <code>await query.ToListAsync()</code> thì EF Core mới gửi lệnh xuống SQL Server."
        ],
        whenDo: "Dùng cho mọi màn hình có thanh tìm kiếm & lọc nhiều tiêu chí tùy chọn (<code>GetFilter*Query</code>).",
        whenDont: "TUYỆT ĐỐI KHÔNG gọi <code>.ToListAsync()</code> trước rồi mới <code>.Where()</code>! Nếu gọi <code>ToListAsync()</code> sớm, máy chủ sẽ kéo TOÀN BỘ hàng nghìn dòng từ SQL Server lên RAM rồi mới lọc bằng C# -> cực chậm và tốn bộ nhớ.",
        goodCode: `// CÁCH ĐÚNG: Gắn điều kiện trên IQueryable -> Lọc ngay tại SQL Server:
var query = _readContext.VcAuditLogs.AsNoTracking().AsQueryable();
if (!string.IsNullOrWhiteSpace(filter.ActionType))
    query = query.Where(x => x.ActionType == filter.ActionType);
if (filter.FromDate.HasValue)
    query = query.Where(x => x.CreatedAt >= filter.FromDate.Value);

// Lúc này mới chạy xuống SQL Server (chỉ lấy đúng các dòng thỏa mãn):
var list = await query.OrderByDescending(x => x.CreatedAt).Take(10).ToListAsync(ct);`,
        badCode: `// CÁCH SAI: Kéo hết cả bảng lên RAM rồi mới lọc!
var allLogs = await _readContext.VcAuditLogs.ToListAsync(ct); // Tải cả 100.000 dòng lên RAM!
var filtered = allLogs.Where(x => x.ActionType == "UPDATE").ToList();`
      },
      {
        key: "select",
        short: "5. Select() Projection",
        title: "Select(x => new DTO { ... }) — Chỉ nhặt đúng cột cần hiện, KHÔNG lấy thừa & KHÔNG lộ mật khẩu",
        file: "GetFilterUserQuery.cs, GetFilterAuditLogQuery.cs, GetComboxDepartmentQuery.cs",
        plain: "Bảng vc_users có cột password_hash và refresh_token rất nhạy cảm. Nếu bạn trả thẳng entity VcUsers ra API hoặc lấy hết tất cả cột, vừa nặng mạng vừa có nguy cơ lộ chuỗi băm mật khẩu. Lệnh .Select(x => new UserModel { ... }) bảo SQL Server: 'Chỉ đọc đúng 5 cột UserId, Username, FullName, Email, Role thôi — những cột còn lại đừng đọc và đừng gửi qua mạng'.",
        steps: [
          "<strong>Bước 1:</strong> Trong <code>.Select(x => new AuditLogModel { ... })</code>, ta còn lấy được luôn <code>Username = x.User != null ? x.User.Username : null</code>.",
          "<strong>Bước 2:</strong> EF Core tự động dịch thành <code>LEFT JOIN vc_users</code> và chỉ lấy đúng 3 cột của user thay vì kéo cả bảng <code>vc_users</code>.",
          "<strong>Bước 3:</strong> Không cần dùng <code>.Include(x => x.User)</code> thừa thãi khi đã dùng <code>.Select(...)</code>."
        ],
        whenDo: "Dùng ở hầu hết các <code>Query</code> trả danh sách hoặc Combobox để vừa nhanh vừa bảo mật (không bao giờ lộ cột nhạy cảm).",
        whenDont: "Không dùng khi bạn cần đối tượng Entity gốc để sửa rồi gọi <code>SaveChangesAsync()</code> (vì DTO tạo ra từ <code>Select</code> không phải Entity được EF theo dõi).",
        goodCode: `// Chỉ nhặt đúng cột cần hiển thị (tự sinh LEFT JOIN lấy Username, không bao giờ đụng Password):
var listData = await query
    .Select(x => new AuditLogModel
    {
        LogId = x.LogId,
        Username = x.User != null ? x.User.Username : null,
        UserFullName = x.User != null ? x.User.FullName : null,
        ActionType = x.ActionType,
        TargetTable = x.TargetTable,
        CreatedAt = x.CreatedAt
    })
    .ToListAsync(cancellationToken);`,
        badCode: `// CÁCH SAI: Trả thẳng bảng gốc VcUsers ra Frontend
// -> Lộ thẳng cột Password (BCrypt hash) và RefreshToken trong JSON Response!
return await _readContext.VcUsers.ToListAsync(cancellationToken);`
      },
      {
        key: "include",
        short: "6. Include() / ThenInclude()",
        title: "Include() & ThenInclude() — Gom dữ liệu từ bảng cha/con liên kết (JOIN) trong 1 lượt",
        file: "ExportHealthCheckupPdfQuery.cs, GetLabTestsByRecordIdQuery.cs",
        plain: "Khi xuất 1 phiếu PDF khám sức khỏe, từ 1 hồ sơ (vc_health_checkup_records) ta cần biết tên Đợt khám (vc_checkup_campaigns), tên Cán bộ + tên Khoa (vc_staffs -> vc_users, vc_departments), tên Bác sĩ ký duyệt (vc_doctors -> vc_users). Thay vì phải viết 5 câu truy vấn rời rạc bằng vòng lặp for (lỗi N+1 query), .Include() bảo EF Core tự nối (JOIN) các bảng liên quan và nạp sẵn vào các thuộc tính điều hướng trong 1 lần hỏi DB.",
        steps: [
          "<strong>Include(r => r.Staff):</strong> Nối từ <code>vc_health_checkup_records</code> sang <code>vc_staffs</code> (cấp 1).",
          "<strong>ThenInclude(s => s.Department):</strong> Từ <code>vc_staffs</code> nối tiếp sang <code>vc_departments</code> (cấp 2) để lấy tên Khoa.",
          "<strong>Lưu ý thực tế trong ExportHealthCheckupPdfQuery:</strong> Với 5 bảng con độc lập (Sinh hiệu, Nội khoa, Chuyên khoa, CĐHA, Xét nghiệm), ta tách thành 5 câu truy vấn nhỏ riêng biệt thay vì 1 câu Include 5 nhánh cùng lúc để tránh hiện tượng nhân chéo dòng (Cartesian Explosion)."
        ],
        whenDo: "Dùng khi cần lấy trọn bộ object lồng nhau (ví dụ: Phiếu xét nghiệm <code>VcLabTestOrders</code> kèm danh sách <code>Results</code> và <code>Indicator</code> ngưỡng chuẩn để vẽ bảng PDF).",
        whenDont: "Không nên <code>Include</code> nhiều bảng 1-nhiều song song trong CÙNG 1 câu truy vấn (sẽ bị nhân số dòng lên hàng trăm lần). Hãy tách thành các truy vấn nhỏ theo <code>RecordId</code> như cách <code>ExportHealthCheckupPdfQuery.cs</code> đang làm.",
        goodCode: `// Gom đủ phiếu xét nghiệm -> các dòng kết quả -> thông tin ngưỡng chuẩn (RefMin/RefMax):
var labOrders = await _dataContext.VcLabTestOrders.AsNoTracking()
    .Include(o => o.Results)
        .ThenInclude(r => r.Indicator)
    .Where(o => o.RecordId == request.RecordId)
    .OrderBy(o => o.OrderId)
    .ToListAsync(cancellationToken);`,
        badCode: `// CÁCH SAI (lỗi N+1 query): Chạy truy vấn DB bên trong vòng lặp foreach!
var orders = await _dataContext.VcLabTestOrders.Where(o => o.RecordId == id).ToListAsync();
foreach (var o in orders) {
    // Nếu có 10 phiếu -> bắn thêm 10 câu SQL lẻ tẻ vào SQL Server!
    o.Results = await _dataContext.VcLabTestResults.Where(r => r.OrderId == o.OrderId).ToListAsync();
}`
      },
      {
        key: "paging",
        short: "7. Skip() & Take()",
        title: "CountAsync() + OrderByDescending() + Skip() + Take() — Phân trang thực sự tại SQL Server",
        file: "Tất cả GetFilter*Query.cs (Hồ sơ khám, Cán bộ, Bác sĩ, Người dùng, EmailLog, AuditLog)",
        plain: "Hệ thống có 111 hồ sơ khám (sau này có thể lên tới 10.000 hồ sơ), nhưng trên màn hình mỗi trang chỉ hiện 10 dòng. Bộ tứ lệnh này làm đúng 2 việc: (1) CountAsync() đếm tổng số dòng thỏa điều kiện để UI vẽ nút trang 1, 2, 3...; (2) OrderByDescending -> Skip((trang-1)*10) -> Take(10) chỉ tải đúng 10 dòng của trang đang đứng.",
        steps: [
          "<strong>Bước 1:</strong> Người dùng bấm sang <strong>Trang 3</strong>, cỡ <strong>10 dòng/trang</strong> -> <code>excludedRows = (3 - 1) * 10 = 20</code>.",
          "<strong>Bước 2:</strong> <code>int totalCount = await query.CountAsync(ct);</code> -> trả về <code>111</code> để UI hiện 'Tổng 111 hồ sơ (12 trang)'.",
          "<strong>Bước 3:</strong> <code>.OrderByDescending(x => x.CreatedAt).Skip(20).Take(10).ToListAsync(ct)</code> -> SQL Server bỏ qua 20 dòng mới nhất và chỉ gửi đúng dòng số 21 đến 30 về API.",
          "<strong>Bước 4:</strong> Đóng gói vào <code>PaginationList&lt;T&gt;</code> gồm <code>Data</code>, <code>TotalCount</code>, <code>PageNumber</code>, <code>PageSize</code>."
        ],
        whenDo: "Bắt buộc dùng cho mọi bảng danh sách có phân trang để giữ thời gian phản hồi luôn ổn định vài mili-giây dù dữ liệu tăng lên hàng chục nghìn dòng.",
        whenDont: "KHÔNG được quên <code>OrderBy</code> / <code>OrderByDescending</code> trước <code>Skip().Take()</code>! Nếu không sắp xếp, SQL Server có thể trả thứ tự ngẫu nhiên khiến dòng ở trang 1 bị lặp lại ở trang 2.",
        goodCode: `int totalCount = await query.CountAsync(cancellationToken);
int excludedRows = (filter.PageNumber - 1) * filter.PageSize;

var listData = await query
    .OrderByDescending(x => x.CreatedAt)
    .ThenByDescending(x => x.LogId) // Chốt thứ tự ổn định nếu 2 dòng trùng giờ
    .Skip(excludedRows)
    .Take(filter.PageSize)
    .ToListAsync(cancellationToken);`,
        badCode: `// SAI: Bỏ qua OrderBy trước Skip/Take -> thứ tự các trang bị nhảy lộn xộn!
var wrong = await query.Skip(20).Take(10).ToListAsync();`
      },
      {
        key: "savechanges",
        short: "8. Add/Update/Remove + SaveChangesAsync()",
        title: "AddAsync() / Update() / Remove() + SaveChangesAsync() — Ghi dữ liệu & Tự động kích hoạt Audit Log",
        file: "Tất cả file trong Commands/ + AuditLogSaveChangesInterceptor.cs",
        plain: "Các lệnh AddAsync (thêm), Update (sửa), Remove / RemoveRange (xóa) mới chỉ ĐÁNH DẤU trạng thái của đối tượng trong bộ nhớ C# (Added / Modified / Deleted), CHƯA hề ghi xuống SQL Server. Chỉ đến giây phút gọi await _dataContext.SaveChangesAsync(ct), EF Core mới thực sự chạy lệnh INSERT/UPDATE/DELETE xuống SQL Server trong 1 giao dịch an toàn, đồng thời tự động gọi AuditLogSaveChangesInterceptor ghi lại vết chỉnh sửa vào bảng vc_audit_logs.",
        steps: [
          "<strong>Bước 1 (Đánh dấu):</strong> <code>AddAsync(entity)</code> đánh dấu <code>Added</code>; sửa thuộc tính trên entity đang Track (hoặc gọi <code>Update</code>) đánh dấu <code>Modified</code>; <code>Remove(entity)</code> đánh dấu <code>Deleted</code>.",
          "<strong>Bước 2 (Pha 1 Interceptor):</strong> Trước khi lưu, <code>AuditLogSaveChangesInterceptor</code> quét ChangeTracker nhặt đúng các cột thay đổi (<code>OriginalValue != CurrentValue</code>).",
          "<strong>Bước 3 (Ghi SQL):</strong> EF Core thực thi INSERT/UPDATE/DELETE và tự điền lại khóa chính tự tăng <code>IDENTITY</code> vào <code>entity.RecordId</code>.",
          "<strong>Bước 4 (Pha 2 Interceptor & Xóa Cache):</strong> Interceptor ghi bản ghi vết vào <code>vc_audit_logs</code>, sau đó Command gọi <code>_cacheService.Remove(...)</code> để xóa dữ liệu cũ trong Cache."
        ],
        whenDo: "Dùng trong mọi <strong>Command (Ghi)</strong> trên <code>VnuaCareDataContext</code>. Nên gom nhiều thay đổi (như lưu 34 chỉ số xét nghiệm trong <code>SaveLabTestResultsCommand</code>) rồi gọi <code>SaveChangesAsync()</code> ĐÚNG 1 LẦN ở cuối để chạy trong 1 Transaction duy nhất.",
        whenDont: "Không gọi <code>SaveChangesAsync()</code> lặp đi lặp lại bên trong vòng lặp <code>foreach</code> 34 lần (chậm gấp 30 lần và dễ hỏng nửa chừng nếu dòng thứ 20 bị lỗi).",
        goodCode: `// Gom toàn bộ thêm/sửa/xóa 34 chỉ số xét nghiệm rồi lưu 1 lần duy nhất (SaveLabTestResultsCommand.cs):
if (resultsToRemove.Count > 0)
    _dataContext.VcLabTestResults.RemoveRange(resultsToRemove);

foreach (var item in incomingResults) {
    if (existingResults.TryGetValue(item.IndicatorId, out var existing)) {
        existing.ResultValue = item.ResultValue.Trim();
        _dataContext.VcLabTestResults.Update(existing);
    } else {
        await _dataContext.VcLabTestResults.AddAsync(newResult, cancellationToken);
    }
}
await _dataContext.SaveChangesAsync(cancellationToken); // 1 Transaction + Tự ghi AuditLog!`,
        badCode: `// CÁCH SAI: Gọi SaveChangesAsync() trong vòng lặp foreach!
foreach (var item in incomingResults) {
    await _dataContext.VcLabTestResults.AddAsync(item);
    await _dataContext.SaveChangesAsync(); // Mở 34 kết nối ghi rời rạc -> lỗi giữa chừng bị nửa vời!
}`
      },
      {
        key: "transaction",
        short: "9. BeginTransactionAsync()",
        title: "BeginTransactionAsync() / CommitAsync() / RollbackAsync() — 'Hoặc thành công hết, hoặc hủy sạch'",
        file: "ImportrStaffFormExcelCommand.cs (Nhập hàng loạt cán bộ từ Excel)",
        plain: "Khi tạo 1 cán bộ mới từ file Excel, hệ thống phải gọi SaveChangesAsync() tới 2 LẦN: Lần 1 lưu bảng vc_users để SQL Server sinh ra user_id mới; Lần 2 mới lấy user_id đó lưu sang bảng vc_staffs. Điều gì xảy ra nếu Lần 1 thành công nhưng Lần 2 bị lỗi (VD: sai DepartmentId)? Nếu không có Transaction, bảng vc_users sẽ bị dính 1 tài khoản 'mồ côi' không có hồ sơ cán bộ! BeginTransactionAsync() gói cả 2 lần lưu đó lại: xong cả 2 thì CommitAsync(), lỗi ở bước 2 thì RollbackAsync() xóa sạch cả bước 1.",
        steps: [
          "<strong>Bước 1:</strong> Mở giao dịch: <code>await using var tx = await _dataContext.Database.BeginTransactionAsync(ct);</code>.",
          "<strong>Bước 2:</strong> Lưu <code>VcUsers</code> -> gọi <code>SaveChangesAsync</code> -> lấy được <code>newUser.UserId</code> vừa sinh.",
          "<strong>Bước 3:</strong> Gán <code>newStaff.UserId = newUser.UserId</code> -> lưu <code>VcStaffs</code> -> gọi <code>SaveChangesAsync</code>.",
          "<strong>Bước 4:</strong> Cả hai bước ổn -> <code>await tx.CommitAsync(ct)</code> chốt dữ liệu vĩnh viễn. Nếu có exception ở bất kỳ đâu -> <code>await tx.RollbackAsync(ct)</code> trả DB về y nguyên như chưa hề chạy."
        ],
        whenDo: "Dùng khi một nghiệp vụ phải gọi <code>SaveChangesAsync()</code> từ <strong>2 lần trở lên</strong> trên nhiều bảng phụ thuộc nhau (như tạo User rồi tạo Staff/Doctor).",
        whenDont: "Không cần mở tay nếu nghiệp vụ chỉ gọi <code>SaveChangesAsync()</code> đúng 1 lần (vì bản thân 1 lần <code>SaveChangesAsync()</code> đã được EF Core tự bọc Transaction sẵn rồi).",
        goodCode: `// Trong ImportrStaffFormExcelCommand.cs — Đảm bảo không bao giờ sinh User mồ côi:
await using var transaction = await _dataContext.Database.BeginTransactionAsync(ct);
try
{
    await _dataContext.VcUsers.AddAsync(newUser, ct);
    await _dataContext.SaveChangesAsync(ct); // Sinh UserId thật

    newStaff.UserId = newUser.UserId;
    await _dataContext.VcStaffs.AddAsync(newStaff, ct);
    await _dataContext.SaveChangesAsync(ct);

    await transaction.CommitAsync(ct); // Chốt cả 2 bảng cùng lúc!
}
catch
{
    await transaction.RollbackAsync(ct); // Hủy sạch cả VcUsers nếu VcStaffs lỗi!
    throw;
}`,
        badCode: `// KHÔNG CÓ TRANSACTION:
await _dataContext.VcUsers.AddAsync(newUser);
await _dataContext.SaveChangesAsync(); // Đã lưu cứng vào DB!
// Nếu dòng dưới bị lỗi -> bảng vc_users bị rác 1 tài khoản không có hồ sơ vc_staffs!
await _dataContext.VcStaffs.AddAsync(newStaff);
await _dataContext.SaveChangesAsync();`
      },
      {
        key: "canceltoken",
        short: "10. cancellationToken",
        title: "cancellationToken — Công tắc ngắt khẩn cấp khi người dùng đóng tab hoặc gõ tìm kiếm liên tục",
        file: "Truyền xuyên suốt Controller -> MediatR -> mọi hàm *Async(..., cancellationToken)",
        plain: "Hãy tưởng tượng người dùng đang mở trang lọc 111 hồ sơ hoặc bấm Xuất PDF, nhưng chưa kịp tải xong thì họ bấm chuyển sang trang khác hoặc đóng tab trình duyệt. Tham số cancellationToken giống như sợi dây nối từ trình duyệt sang tận SQL Server: vừa thấy trình duyệt ngắt kết nối, ASP.NET Core bật tín hiệu hủy -> EF Core lập tức bảo SQL Server 'Dừng lệnh đó lại, không cần chạy nữa!' để trả RAM & CPU cho người dùng khác.",
        steps: [
          "<strong>Bước 1:</strong> ASP.NET Core tự tạo tín hiệu hủy từ <code>HttpContext.RequestAborted</code> và MediatR truyền vào tham số <code>CancellationToken cancellationToken</code> của từng Handler.",
          "<strong>Bước 2:</strong> Handler truyền tiếp biến đó xuống <code>.AnyAsync(..., cancellationToken)</code>, <code>.ToListAsync(cancellationToken)</code>, <code>.SaveChangesAsync(cancellationToken)</code>.",
          "<strong>Bước 3:</strong> Khi người dùng tắt trình duyệt giữa chừng, EF Core gọi <code>SqlCommand.Cancel()</code> ngay lập tức, tránh tình trạng máy chủ bị treo bởi các truy vấn 'bóng ma' không còn ai chờ nhận kết quả."
        ],
        whenDo: "Luôn truyền <code>cancellationToken</code> vào TẤT CẢ các lệnh bất đồng bộ có chữ <code>Async</code> (<code>ToListAsync</code>, <code>FirstOrDefaultAsync</code>, <code>AnyAsync</code>, <code>CountAsync</code>, <code>SaveChangesAsync</code>).",
        whenDont: "Chỉ bỏ qua khi có tác vụ hậu trường bắt buộc phải chạy tới cùng dù client đã ngắt (ví dụ: khối <code>finally</code> ghi nhật ký <code>vc_email_logs</code> trong <code>EmailService.cs</code> cố tình không truyền token để đảm bảo email đã gửi đi luôn được lưu log).",
        goodCode: `// Mọi truy vấn đọc/ghi đều truyền cancellationToken xuyên suốt:
public async Task<PaginationList<StaffModel>> Handle(
    GetFilterStaffQuery request, CancellationToken cancellationToken)
{
    int total = await query.CountAsync(cancellationToken);
    var items = await query.Skip(skip).Take(size).ToListAsync(cancellationToken);
    return new PaginationList<StaffModel> { Data = items, TotalCount = total };
}`,
        badCode: `// BỎ QUÊN cancellationToken:
// Khi 50 người bấm F5 liên tục, 50 câu truy vấn cũ vẫn chạy tiếp đến cùng làm nghẽn SQL Server!
int total = await query.CountAsync();
var items = await query.Skip(skip).Take(size).ToListAsync();`
      }
    ];

    tabBar.innerHTML = "";
    commands.forEach((cmd, idx) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = `feature-tab-btn ${idx === 0 ? "active" : ""}`;
      btn.textContent = cmd.short;
      btn.setAttribute("data-cqrs-guide", cmd.key);
      btn.addEventListener("click", () => renderCommand(cmd.key));
      tabBar.appendChild(btn);
    });

    function renderCommand(key) {
      const cmd = commands.find((c) => c.key === key);
      if (!cmd) return;

      tabBar.querySelectorAll(".feature-tab-btn").forEach((b) => {
        b.classList.toggle("active", b.getAttribute("data-cqrs-guide") === key);
      });

      const stepsHtml = cmd.steps.map((s) => `<li>${s}</li>`).join("");

      detailEl.innerHTML = `
        <div style="margin-top:4px;">
          <div style="display:flex; justify-content:space-between; align-items:flex-start; flex-wrap:wrap; gap:8px; margin-bottom:10px;">
            <h3 style="font-size:17.5px; font-weight:800; color:var(--primary); margin:0;">${esc(cmd.title)}</h3>
            <span class="badge-tag badge-cyan" style="font-family:'JetBrains Mono',monospace; font-size:11.5px;">${esc(cmd.file)}</span>
          </div>

          <div class="cqrs-plain-box">
            <strong>Giải thích dễ hiểu (đời thường):</strong> ${esc(cmd.plain)}
          </div>

          <div>
            <h4 style="font-size:13.5px; font-weight:800; color:var(--text-main); margin-bottom:6px;">Chạy từng bước cụ thể trong VnuaCare:</h4>
            <ul class="feature-bullet-list">${stepsHtml}</ul>
          </div>

          <div class="cqrs-do-dont-grid">
            <div class="cqrs-rule-card is-do">
              <div class="cqrs-rule-title">Khi nào PHẢI dùng</div>
              <div>${cmd.whenDo}</div>
            </div>
            <div class="cqrs-rule-card is-dont">
              <div class="cqrs-rule-title">Khi nào CẤM / TRÁNH dùng</div>
              <div>${cmd.whenDont}</div>
            </div>
          </div>

          <div class="feature-detail-grid" style="margin-top:16px;">
            <div>${codeBox("Code ĐÚNG đang áp dụng trong VnuaCare", cmd.goodCode, `guideGood_${cmd.key}`)}</div>
            <div>${codeBox("Code SAI / Chưa tối ưu cần tránh", cmd.badCode, `guideBad_${cmd.key}`)}</div>
          </div>
        </div>
      `;
    }

    renderCommand("anyasync");
  };
})();
