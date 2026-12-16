using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.BearerToken;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;
using OurMoney.Api.Auth;
using OurMoney.Api.Data;

namespace OurMoney.Api.Controllers;

[ApiController]
[Route("api/v1/auth")]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
[ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
public sealed class AuthController(
    AuthService auth,
    SignInManager<User> signIn,
    IOptionsMonitor<BearerTokenOptions> bearer) : ControllerBase
{
    [HttpPost("signup")]
    [ProducesResponseType<SessionResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<SessionResponse>> SignUp(
        [FromBody] SignUpRequest request, CancellationToken cancellationToken)
    {
        var (result, user) = await auth.SignUpAsync(request.Email, request.Password, cancellationToken);
        if (user is null)
        {
            foreach (var error in result.Errors)
            {
                if (error.Code is nameof(IdentityErrorDescriber.DuplicateEmail) or nameof(IdentityErrorDescriber.DuplicateUserName))
                {
                    return Conflict();
                }

                var field = error.Code.StartsWith("Password", StringComparison.Ordinal) ? "password" : "email";
                ModelState.AddModelError(field, error.Description);
            }
            return ValidationProblem(ModelState);
        }

        return StatusCode(StatusCodes.Status201Created, await CreateSessionAsync(user));
    }

    [HttpPost("login")]
    [ProducesResponseType<SessionResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<SessionResponse>> LogIn(
        [FromBody] LoginRequest request, CancellationToken cancellationToken)
    {
        var user = await auth.LogInAsync(request.Email, request.Password, cancellationToken);
        return user is null ? Unauthorized() : Ok(await CreateSessionAsync(user));
    }

    // The built-in bearer sign-in response also issues a refresh token. M0 only returns the access ticket.
    private async Task<SessionResponse> CreateSessionAsync(User user)
    {
        const string scheme = BearerTokenDefaults.AuthenticationScheme;
        var options = bearer.Get(scheme);
        var principal = await signIn.CreateUserPrincipalAsync(user);
        var properties = new AuthenticationProperties
        {
            ExpiresUtc = options.TimeProvider!.GetUtcNow() + options.BearerTokenExpiration
        };
        var ticket = new AuthenticationTicket(principal, properties, scheme);
        return new SessionResponse(user.Id, "Bearer", options.BearerTokenProtector.Protect(ticket),
            (int)options.BearerTokenExpiration.TotalSeconds);
    }
}
