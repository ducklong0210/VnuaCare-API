/**
 * Nghiệp vụ Quên mật khẩu và Đặt lại mật khẩu qua Email (ForgotPasswordCommand & ResetPasswordWithTokenCommand)
 */

using System.Security.Cryptography;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Distributed;
using Serilog;
using VnuaCare.Business.Business.Services;
using VnuaCare.Business.Services;
using VnuaCare.Data.Systems.DataContext;
using VnuaCare.Shared.Utils;

namespace VnuaCare.Business.Business.Authorizations.AuthorizationCommands;

/// <summary>
/// Command yêu cầu cấp mã xác thực đặt lại mật khẩu gửi qua email
/// </summary>
public class ForgotPasswordCommand : IRequest<string>
{
    public ForgotPasswordModel Model { get; }

    public ForgotPasswordCommand(ForgotPasswordModel model)
    {
        Model = model;
    }

    public class Handler : IRequestHandler<ForgotPasswordCommand, string>
    {
        private readonly VnuaCareDataContext _dataContext;
        private readonly ICacheService _cacheService;
        private readonly IEmailService _emailService;

        public Handler(VnuaCareDataContext dataContext, ICacheService cacheService, IEmailService emailService)
        {
            _dataContext = dataContext;
            _cacheService = cacheService;
            _emailService = emailService;
        }

        public async Task<string> Handle(ForgotPasswordCommand request, CancellationToken cancellationToken)
        {
            var email = request.Model.Email.Trim().ToLower();
            const string confirmation = "Nếu email liên kết với tài khoản đang hoạt động, mã xác thực sẽ được gửi và có hiệu lực trong 15 phút.";

            if (!ValidationUtils.IsEmail(email))
            {
                throw new ArgumentException("Email không đúng định dạng.");
            }

            var user = await _dataContext.VcUsers.FirstOrDefaultAsync(x => x.Email != null && x.Email.ToLower() == email && x.IsActive, cancellationToken);
            if (user == null)
            {
                return confirmation;
            }

            // Kiểm tra thời gian chờ gửi lại OTP (60 giây) bằng GetAsync chỉ đọc để không ghi giá trị null rác vào Cache
            string cooldownKey = $"pwd-reset-cooldown-{user.UserId}";
            var cooldown = await _cacheService.GetAsync<string>(cooldownKey);
            if (!string.IsNullOrEmpty(cooldown)) return confirmation;
            await _cacheService.Set(cooldownKey, "1", new DistributedCacheEntryOptions
            {
                AbsoluteExpirationRelativeToNow = TimeSpan.FromSeconds(60)
            });

            // Tạo mã OTP 6 số bảo mật
            string otp = RandomNumberGenerator.GetInt32(100000, 1000000).ToString();

            // Lưu mã OTP vào Cache thời hạn 15 phút
            string cacheKey = $"pwd-reset-{email}";
            await _cacheService.Set(cacheKey, otp, new DistributedCacheEntryOptions
            {
                AbsoluteExpirationRelativeToNow = TimeSpan.FromMinutes(15)
            });

            try
            {
                string resetHtmlBody = $@"
<div style=""font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 8px; overflow: hidden;"">
  <div style=""background-color: #0f766e; color: #ffffff; padding: 20px 24px;"">
    <h2 style=""margin: 0; font-size: 18px;"">ĐẶT LẠI MẬT KHẨU TÀI KHOẢN</h2>
    <p style=""margin: 6px 0 0; font-size: 13px; opacity: 0.9;"">Hệ thống Quản lý Sức khỏe Cán bộ - Học viện Nông nghiệp Việt Nam (VnuaCare)</p>
  </div>
  <div style=""padding: 24px; color: #1e293b; line-height: 1.6; font-size: 14px;"">
    <p style=""margin-top: 0;"">Chào bạn,</p>
    <p>Hệ thống vừa nhận được yêu cầu đặt lại mật khẩu cho tài khoản liên kết với email này. Mã xác thực (OTP) của bạn là:</p>
    <div style=""margin: 20px 0; padding: 16px; background-color: #f0fdfa; border: 1px dashed #0f766e; border-radius: 8px; text-align: center;"">
      <span style=""font-size: 30px; font-weight: bold; letter-spacing: 8px; color: #0f766e;"">{otp}</span>
    </div>
    <p>Mã xác thực có hiệu lực trong <strong>15 phút</strong>. Tuyệt đối không chia sẻ mã này với bất kỳ ai.</p>
    <p style=""font-size: 13px; color: #64748b; margin-bottom: 0;"">Nếu bạn không yêu cầu đặt lại mật khẩu, vui lòng bỏ qua email này để đảm bảo an toàn tài khoản.</p>
  </div>
  <div style=""background-color: #f8fafc; border-top: 1px solid #e2e8f0; padding: 16px 24px; text-align: center; font-size: 12px; color: #64748b; line-height: 1.6;"">
    <p style=""margin: 0; font-weight: bold; color: #0f766e;"">VnuaCare - Trạm Y tế Học viện Nông nghiệp Việt Nam</p>
    <p style=""margin: 4px 0 0;"">Địa chỉ: Trâu Quỳ, Gia Lâm, Hà Nội &bull; Cổng thông tin: <a href=""https://vnuacare.online"" style=""color: #0f766e; text-decoration: none;"">vnuacare.online</a></p>
    <p style=""margin: 6px 0 0; font-size: 11px; color: #94a3b8;"">Đây là email tự động từ hệ thống, vui lòng không trả lời trực tiếp email này.<br/>&copy; {DateTime.Now.Year} VnuaCare. Bảo lưu mọi quyền.</p>
  </div>
</div>";

                // Ghi đúng referenceType = "ForgotPassword" để khớp bộ lọc Nhật ký Email trên giao diện
                await _emailService.SendEmailAsync(email, "VnuaCare - Mã xác thực đặt lại mật khẩu",
                    resetHtmlBody,
                    "ForgotPassword", user.UserId);
            }
            catch
            {
                _cacheService.Remove(cacheKey);
                // Preserve the same public response for unknown accounts and SMTP failures.
                Log.Warning("Không thể gửi email đặt lại mật khẩu cho UserId={UserId}.", user.UserId);
            }

            return confirmation;
        }
    }
}

/// <summary>
/// Command xác nhận mã OTP và cập nhật mật khẩu mới
/// </summary>
public class ResetPasswordWithTokenCommand : IRequest<Unit>
{
    public ResetPasswordRequestModel Model { get; }

    public ResetPasswordWithTokenCommand(ResetPasswordRequestModel model)
    {
        Model = model;
    }

    public class Handler : IRequestHandler<ResetPasswordWithTokenCommand, Unit>
    {
        private readonly VnuaCareDataContext _dataContext;
        private readonly ICacheService _cacheService;
        private readonly IBcryptPasswordHasher _passwordHasher;

        public Handler(
            VnuaCareDataContext dataContext,
            ICacheService cacheService,
            IBcryptPasswordHasher passwordHasher)
        {
            _dataContext = dataContext;
            _cacheService = cacheService;
            _passwordHasher = passwordHasher;
        }

        public async Task<Unit> Handle(ResetPasswordWithTokenCommand request, CancellationToken cancellationToken)
        {
            var model = request.Model;
            var email = model.Email.Trim().ToLower();

            Log.Information($"Xác nhận đặt lại mật khẩu cho email: {email}");

            if (model.NewPassword != model.ConfirmPassword)
            {
                throw new ArgumentException("Mật khẩu mới và xác nhận mật khẩu không khớp.");
            }

            if (model.NewPassword.Length < 6)
            {
                throw new ArgumentException("Mật khẩu mới phải có tối thiểu 6 ký tự.");
            }

            // Kiểm tra mã OTP trong cache bằng GetAsync chỉ đọc (tránh ghi giá trị null vào Redis khi sai email/OTP)
            string cacheKey = $"pwd-reset-{email}";
            var cachedOtp = await _cacheService.GetAsync<string>(cacheKey);

            if (string.IsNullOrEmpty(cachedOtp) || cachedOtp != model.TokenOrOtp.Trim())
            {
                throw new ArgumentException("Mã xác thực không hợp lệ hoặc đã hết hạn (Mã có hiệu lực trong 15 phút).");
            }

            var user = await _dataContext.VcUsers.FirstOrDefaultAsync(x => x.Email != null && x.Email.ToLower() == email && x.IsActive, cancellationToken);
            if (user == null)
            {
                throw new ArgumentException("Tài khoản không tồn tại hoặc đã bị khóa.");
            }

            // Đổi mật khẩu
            user.Password = _passwordHasher.HashPassword(model.NewPassword);
            user.RefreshToken = null;
            user.RefreshTokenExpiryTime = null;
            user.UpdatedAt = DateTime.Now;

            await _dataContext.SaveChangesAsync(cancellationToken);

            // Xóa mã OTP khỏi cache
            _cacheService.Remove(cacheKey);

            Log.Information($"Đặt lại mật khẩu thành công cho tài khoản {user.Username}.");
            return Unit.Value;
        }
    }
}
