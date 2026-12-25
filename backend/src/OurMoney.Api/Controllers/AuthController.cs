using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.AspNetCore.RateLimiting;
using OurMoney.Api.Auth;

namespace OurMoney.Api.Controllers;

[ApiController]
[Route("api/v1/auth")]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
[EnableRateLimiting("auth")]
[ProviderErrors]
public sealed class AuthController(AuthService auth, SessionService sessions) : ControllerBase
{
    [HttpGet("options")]
    [DisableRateLimiting]
    public IActionResult Options() => Ok(new { auth.RegistrationEnabled, auth.GoogleClientId });

    [HttpPost("signup")]
    public async Task<IActionResult> SignUp(EmailRequest request, CancellationToken ct)
    {
        if (!auth.RegistrationEnabled) return StatusCode(403);
        return await auth.SendVerificationAsync(request.Email, ct) ? NoContent() : Conflict();
    }

    [HttpPost("login")]
    public async Task<IActionResult> LogIn(LoginRequest request, CancellationToken ct)
    {
        var user = await auth.CheckPasswordAsync(request);
        if (user is null) return Unauthorized();
        if (!user.EmailConfirmed) return StatusCode(403);
        return Ok(await sessions.StartAsync(user, ct));
    }

    [HttpPost("verify-email/preview")]
    public async Task<IActionResult> Preview(VerificationToken request)
    {
        var address = await auth.PreviewAsync(request.Token);
        if (address is null) return InvalidSignup();
        return Ok(new EmailRequest { Email = address });
    }

    [HttpPost("verify-email")]
    public async Task<IActionResult> Verify(VerifyEmailRequest request, CancellationToken ct)
    {
        var user = await auth.VerifyAsync(request, ct);
        if (user is null) return InvalidSignup();
        return Ok(await sessions.StartAsync(user, ct));
    }

    private IActionResult InvalidSignup() => auth.RegistrationEnabled ? BadRequest() : StatusCode(403);

    [HttpPost("resend-verification")]
    public async Task<IActionResult> Resend(EmailRequest request, CancellationToken ct)
    {
        await auth.SendVerificationAsync(request.Email, ct);
        return NoContent();
    }

    [HttpPost("forgot-password")]
    public async Task<IActionResult> Forgot(EmailRequest request, CancellationToken ct)
    {
        await auth.RequestResetAsync(request.Email, ct);
        return NoContent();
    }

    [HttpPost("reset-password")]
    public async Task<IActionResult> Reset(ResetRequest request, CancellationToken ct) =>
        await auth.ResetAsync(request, ct) ? NoContent() : BadRequest();

    [HttpPost("google")]
    public async Task<IActionResult> Google(GoogleRequest request, CancellationToken ct)
    {
        var (user, status) = await auth.GoogleAsync(request, ct);
        return user is null ? StatusCode(status) : Ok(await sessions.StartAsync(user, ct));
    }

    [HttpPost("google/reauth")]
    public async Task<IActionResult> ReauthenticateGoogle(GoogleReauthRequest request, CancellationToken ct)
    {
        if (request.ExpectedUserId.Version != 7)
        {
            ModelState.AddModelError(nameof(request.ExpectedUserId), "Expected a UUIDv7 account ID.");
            return ValidationProblem(ModelState);
        }
        var (user, status) = await auth.ReauthenticateGoogleAsync(request, ct);
        return user is null ? StatusCode(status) : Ok(await sessions.StartAsync(user, ct));
    }

    [HttpPost("refresh")]
    public async Task<IActionResult> Refresh(CancellationToken ct) =>
        await sessions.RefreshAsync(ct) is { } session ? Ok(session) : Unauthorized();

    [HttpPost("logout")]
    public async Task<IActionResult> Logout(CancellationToken ct)
    {
        await sessions.LogoutAsync(ct);
        return NoContent();
    }
}

internal sealed class ProviderErrorsAttribute : ExceptionFilterAttribute
{
    public override void OnException(ExceptionContext context)
    {
        if (context.Exception is AuthProviderException or HttpRequestException ||
            (context.Exception is TaskCanceledException && !context.HttpContext.RequestAborted.IsCancellationRequested))
            context.Result = new StatusCodeResult(StatusCodes.Status503ServiceUnavailable);
    }
}
