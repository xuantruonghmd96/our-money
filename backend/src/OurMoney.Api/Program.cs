using System.Threading.RateLimiting;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc.ModelBinding.Metadata;
using Microsoft.AspNetCore.ResponseCompression;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Auth;
using OurMoney.Api.Core;
using OurMoney.Api.Data;
using OurMoney.Api.Sync;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddControllers(options =>
    options.ModelMetadataDetailsProviders.Add(new SystemTextJsonValidationMetadataProvider()));
builder.Services.AddHealthChecks();
builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddSingleton<JwtTokenService>();
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme).AddJwtBearer();
builder.Services.AddOptions<JwtBearerOptions>(JwtBearerDefaults.AuthenticationScheme)
    .Configure<JwtTokenService>((options, jwt) => jwt.Configure(options))
    .ValidateOnStart();
builder.Services.AddHostedService<RefreshSessionCleanupService>();
builder.Services.AddAuthorization();
builder.Services.Configure<PasswordHasherOptions>(options => options.IterationCount = 220_000);
builder.Services.AddIdentityCore<User>(options =>
{
    options.SignIn.RequireConfirmedEmail = true;
    options.User.RequireUniqueEmail = true;
    // The email address doubles as the username and is validated as an email.
    options.User.AllowedUserNameCharacters = string.Empty;
    options.Password.RequiredLength = VerifyEmailRequest.MinimumPasswordLength;
    options.Password.RequireDigit = false;
    options.Password.RequireLowercase = false;
    options.Password.RequireUppercase = false;
    options.Password.RequireNonAlphanumeric = false;
})
    .AddEntityFrameworkStores<MoneyDbContext>()
    .AddSignInManager()
    .AddDefaultTokenProviders();
builder.Services.Configure<DataProtectionTokenProviderOptions>(options => options.TokenLifespan = TimeSpan.FromHours(1));
builder.Services.AddScoped<SessionService>();
builder.Services.AddSingleton<IGoogleVerifier, GoogleVerifier>();
builder.Services.AddTransient<MailKit.Net.Smtp.SmtpClient>();
builder.Services.AddHttpClient<IAuthEmail, AuthEmail>(client => client.Timeout = TimeSpan.FromSeconds(10));
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.AddPolicy("auth", context => RateLimitPartition.GetFixedWindowLimiter(
        (context.Connection.RemoteIpAddress, context.GetEndpoint()?.DisplayName),
        _ => new FixedWindowRateLimiterOptions
        {
            PermitLimit = builder.Configuration.GetValue("Auth:RequestsPerMinute", 10),
            Window = TimeSpan.FromMinutes(1)
        }));
});
builder.Services.AddScoped<AuthService>();
builder.Services.AddScoped<IconPackService>();
builder.Services.AddScoped<WalletService>();
builder.Services.AddScoped<CategoryService>();
builder.Services.AddScoped<EventService>();
builder.Services.AddScoped<ParticipantService>();
builder.Services.AddScoped<TransactionService>();
builder.Services.AddScoped<ReportService>();
builder.Services.AddScoped<SyncMutations>();
builder.Services.AddScoped<SyncPushService>();
builder.Services.AddScoped<SyncPullService>();
builder.Services.AddOptions<SyncOptions>().BindConfiguration("Sync")
    .Validate(options => options.MinimumAppVersion >= 1 && options.PullOverlapSeconds >= 1,
        "Sync requires a positive minimum build and pull overlap.").ValidateOnStart();
builder.Services.AddResponseCompression(options =>
{
    options.Providers.Add<GzipCompressionProvider>();
    options.MimeTypes = ["application/json"];
    options.EnableForHttps = true;
});
builder.Services.AddHttpContextAccessor();
builder.Services.AddDbContext<MoneyDbContext>(options =>
    options.UseNpgsql(builder.Configuration.GetConnectionString("OurMoney"), postgres => postgres.SetPostgresVersion(18, 0)));

var app = builder.Build();

if (args.FirstOrDefault() == "icon-pack")
{
    if (args.Length != 4 || args[1] is not ("grant" or "revoke") || !Guid.TryParse(args[2], out var account))
    {
        throw new ArgumentException("Usage: icon-pack grant|revoke <user-id> <pack-key>");
    }
    await using var scope = app.Services.CreateAsyncScope();
    await scope.ServiceProvider.GetRequiredService<IconPackService>().SetAccessAsync(account, args[3], args[1] == "grant");
    return;
}

if (app.Environment.IsDevelopment())
{
    app.MapGet("/openapi/our-money.yaml", () => Results.Stream(
        typeof(Program).Assembly.GetManifestResourceStream("OurMoney.Api.OpenApi.our-money.yaml")!,
        contentType: "application/yaml"));

    app.UseSwaggerUI(options =>
    {
        options.DocumentTitle = "Our Money API";
        options.SwaggerEndpoint("../openapi/our-money.yaml", "Our Money API v1");
    });
}

app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();
app.UseWhen(context => HttpMethods.IsGet(context.Request.Method) &&
    string.Equals(context.Request.Path.Value, "/api/v1/sync/pull", StringComparison.OrdinalIgnoreCase),
    branch => branch.UseResponseCompression());
app.MapControllers();
app.Run();

// Expose the entry point to WebApplicationFactory in the smoke test.
public partial class Program;
