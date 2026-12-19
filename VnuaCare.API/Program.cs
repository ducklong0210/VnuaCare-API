using System.Reflection;
using System.Text;
using Dapper;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Localization;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi.Models;
using VnuaCare.Business.Business.Authorizations.AuthorizationCommands;
using VnuaCare.Business.Business.Services;
using VnuaCare.Business.Business.Services.CacheService;
using VnuaCare.Business.Services;
using VnuaCare.Data.Systems.DataContext;
using VnuaCare.Data.Systems.Interceptors;
using VnuaCare.Infrastructure.Pdf;
using VnuaCare.Infrastructure.Services;
using VnuaCare.Shared.Configurations;
using VnuaCare.Shared.ContextAccessor;

// Cấu hình Dapper tự động map tên cột dạng snake_case (user_id, password_hash) sang PascalCase (UserId, PasswordHash)
DefaultTypeMap.MatchNamesWithUnderscores = true;

var builder = WebApplication.CreateBuilder(args);

// Thêm Controllers và Swagger Explorer
builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();

// Cấu hình Swagger UI kèm hỗ trợ JWT Bearer Token
builder.Services.AddSwaggerGen(c =>
{
    c.SwaggerDoc("v1", new OpenApiInfo { Title = "V-Care Health API", Version = "v1" });

    // Đọc comment XML từ code để hiển thị mô tả API trên Swagger
    var xmlFile = $"{Assembly.GetExecutingAssembly().GetName().Name}.xml";
    var xmlPath = Path.Combine(AppContext.BaseDirectory, xmlFile);
    if (File.Exists(xmlPath))
    {
        c.IncludeXmlComments(xmlPath);
    }

    // Cấu hình nút Authorize trên Swagger UI
    c.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Description = "Nhập JWT Bearer Token theo định dạng: Bearer {token}",
        Name = "Authorization",
        In = ParameterLocation.Header,
        Type = SecuritySchemeType.ApiKey,
        Scheme = "Bearer"
    });

    c.AddSecurityRequirement(new OpenApiSecurityRequirement
    {
        {
            new OpenApiSecurityScheme
            {
                Reference = new OpenApiReference
                {
                    Type = ReferenceType.SecurityScheme,
                    Id = "Bearer"
                }
            },
            Array.Empty<string>()
        }
    });
    c.DocInclusionPredicate((docName, apiDesc) => true);
    c.TagActionsBy(api =>
    {
        if (api.GroupName != null)
        {
            return new[] { api.GroupName };
        }
        if (api.ActionDescriptor is Microsoft.AspNetCore.Mvc.Controllers.ControllerActionDescriptor controllerActionDescriptor)
        {
            return new[] { controllerActionDescriptor.ControllerName };
        }
        return new[] { "Uncategorized" };
    });
});

// Kết nối CSDL SQL Server qua Entity Framework Core (gắn AuditLogSaveChangesInterceptor tự động ghi vc_audit_logs)
builder.Services.AddScoped<AuditLogSaveChangesInterceptor>();
builder.Services.AddDbContext<VnuaCareDataContext>((sp, options) =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection"))
           .AddInterceptors(sp.GetRequiredService<AuditLogSaveChangesInterceptor>()));
builder.Services.AddDbContext<VnuaCareReadDataContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));

// Đăng ký MediatR xử lý Command & Query
builder.Services.AddMediatR(cfg => cfg.RegisterServicesFromAssembly(typeof(UserLoginCommand).Assembly));

// Đăng ký các dịch vụ cốt lõi (PasswordHasher, JwtService, EmailService, PdfService)
builder.Services.Configure<EmailSettings>(builder.Configuration.GetSection("EmailSettings")); // Ánh xạ cấu hình SMTP từ appsettings.json / .env
builder.Services.AddScoped<IEmailService, EmailService>();                                    // Dịch vụ gửi Email SMTP (MailKit) & ghi nhật ký vc_email_logs
builder.Services.AddScoped<IPdfService, QuestPdfService>();                                   // Dịch vụ xuất PDF Phiếu kết quả khám sức khỏe chuẩn A4 (QuestPDF)
builder.Services.AddScoped<IBcryptPasswordHasher, PasswordHasher>();
builder.Services.AddScoped<IJwtService, JwtService>();
builder.Services.AddLocalization();

// Cấu hình xác thực người dùng bằng JWT Bearer Token
builder.Services.AddAuthentication(options =>
{
    options.DefaultAuthenticateScheme = JwtBearerDefaults.AuthenticationScheme;
    options.DefaultChallengeScheme = JwtBearerDefaults.AuthenticationScheme;
})
.AddJwtBearer(options =>
{
    options.TokenValidationParameters = new TokenValidationParameters
    {
        ValidateIssuer = true,
        ValidateAudience = true,
        ValidateLifetime = true,
        ValidateIssuerSigningKey = true,
        ValidIssuer = builder.Configuration["JwtSettings:Issuer"],
        ValidAudience = builder.Configuration["JwtSettings:Audience"],
        IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(builder.Configuration["JwtSettings:Secret"] ?? "VnuaCareHealthSecretKey2026SuperSecureKeyDefault123456!"))
    };

    // Cấu hình nhận Token từ Query String khi kết nối SignalR realtime
    options.Events = new JwtBearerEvents
    {
        OnMessageReceived = context =>
        {
            var accessToken = context.Request.Query["access_token"];
            var path = context.HttpContext.Request.Path;
            if (!string.IsNullOrEmpty(accessToken) && path.StartsWithSegments("/hubs"))
            {
                context.Token = accessToken;
            }
            return Task.CompletedTask;
        }
    };
});
// Cấu hình CORS
var webAppPolicy = "WebAppPolicy";
builder.Services.AddCors(options =>
{
    // Môi trường Production: Đọc từ appsettings.json
    var allowedOrigins = builder.Configuration.GetSection("CorsSettings:AllowedOrigins").Get<string[]>() ?? Array.Empty<string>();
    options.AddPolicy(webAppPolicy, policy =>
    {
        if (allowedOrigins.Length > 0)
        {
            policy.WithOrigins(allowedOrigins)
                .AllowAnyMethod()
                .AllowAnyHeader()
                .AllowCredentials();
        }
    });
    // Môi trường Development: Mở cho mọi Frontend truy cập thoải mái
    options.AddPolicy("AllowAll_Dev", policy =>
    {
        policy.AllowAnyOrigin()
            .AllowAnyMethod()
            .AllowAnyHeader();
    });
});

// tạm thời chưa cần bản dịch
// builder.Services.AddSingleton<IStringLocalizerFactory, JsonStringLocalizerFactory>();
// builder.Services.AddSingleton<IStringLocalizer, JsonStringLocalizer>();

// Đăng ký HttpContextAccessor và ContextAccessor Wrapper
builder.Services.AddHttpContextAccessor();
builder.Services.AddScoped<IContextAccessor, HttpContextAccessorWrapper>();
builder.Services.AddScoped<Func<IContextAccessor>>(sp => () => sp.GetRequiredService<IContextAccessor>());

// Đăng ký Cache Service linh hoạt theo cấu hình AppSettings:CacheProvider ("InMemory" hoặc "Redis")
var cacheProvider = builder.Configuration["AppSettings:CacheProvider"] ?? "InMemory";
if (string.Equals(cacheProvider, "Redis", StringComparison.OrdinalIgnoreCase))
{
    builder.Services.AddStackExchangeRedisCache(options =>
    {
        options.Configuration =
            builder.Configuration["RedisSettings:Configuration"]
            ?? builder.Configuration.GetConnectionString("Redis")
            ?? "localhost:6379";
        options.InstanceName = builder.Configuration["RedisSettings:InstanceName"] ?? "VnuaCare_";
    });
    builder.Services.AddScoped<ICacheService, RedisCacheService>();
}
else
{
    // Mặc định dùng InMemoryCacheService (Singleton) để bộ nhớ đệm RAM hoạt động ngay cả khi chưa bật dịch vụ Redis local
    builder.Services.AddSingleton<ICacheService, InMemoryCacheService>();
}

var app = builder.Build();

// Configure the HTTP request pipeline.
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI(c =>
    {
        c.SwaggerEndpoint("/swagger/v1/swagger.json", "VNUA CARE API v1");
        c.DisplayRequestDuration(); 
        c.EnableDeepLinking();      
        c.ShowExtensions();
        
        // Inject file JS để thêm nút Copy
        c.InjectJavascript("/js/custom-swagger.js");
    });
}

// Bỏ qua HTTPS Redirection khi chạy sau Reverse Proxy / Cloudflare Tunnel (DisableHttpsRedirection=true) hoặc Mobile LAN dev
var disableHttpsRedirect =
    builder.Configuration.GetValue<bool>("DisableHttpsRedirection") ||
    (app.Environment.IsDevelopment() && builder.Configuration.GetValue<bool>("MobileLanEnabled"));
if (!disableHttpsRedirect)
{
    app.UseHttpsRedirection();
}
app.UseStaticFiles(); 
app.UseRouting();
// KÍCH HOẠT CORS
if (app.Environment.IsDevelopment()) {
    app.UseCors("AllowAll_Dev"); 
}
else {
    app.UseCors(webAppPolicy);  
}
// Kích hoạt Authentication & Authorization middleware
app.UseAuthentication();
app.UseAuthorization();

app.MapControllers();

app.Run();
