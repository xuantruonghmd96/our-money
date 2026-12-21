using Microsoft.AspNetCore.Authentication.BearerToken;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc.ModelBinding.Metadata;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Auth;
using OurMoney.Api.Core;
using OurMoney.Api.Data;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddControllers(options =>
    options.ModelMetadataDetailsProviders.Add(new SystemTextJsonValidationMetadataProvider()));
builder.Services.AddHealthChecks();
builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddAuthentication(BearerTokenDefaults.AuthenticationScheme)
    .AddBearerToken(options => options.BearerTokenExpiration = TimeSpan.FromMinutes(15));
builder.Services.AddAuthorization();
builder.Services.Configure<PasswordHasherOptions>(options => options.IterationCount = 220_000);
builder.Services.AddIdentityCore<User>(options =>
{
    options.User.RequireUniqueEmail = true;
    // The email address doubles as the username and is validated as an email.
    options.User.AllowedUserNameCharacters = string.Empty;
    options.Password.RequiredLength = SignUpRequest.MinimumPasswordLength;
    options.Password.RequireDigit = false;
    options.Password.RequireLowercase = false;
    options.Password.RequireUppercase = false;
    options.Password.RequireNonAlphanumeric = false;
})
    .AddEntityFrameworkStores<MoneyDbContext>()
    .AddSignInManager();
builder.Services.AddScoped<AuthService>();
builder.Services.AddScoped<WalletService>();
builder.Services.AddScoped<CategoryService>();
builder.Services.AddScoped<TransactionService>();
builder.Services.AddScoped<ReportService>();
builder.Services.AddHttpContextAccessor();
builder.Services.AddDbContext<MoneyDbContext>(options =>
    options.UseNpgsql(builder.Configuration.GetConnectionString("OurMoney"), postgres => postgres.SetPostgresVersion(18, 0)));

var app = builder.Build();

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

app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();
app.Run();

// Expose the entry point to WebApplicationFactory in the smoke test.
public partial class Program;
