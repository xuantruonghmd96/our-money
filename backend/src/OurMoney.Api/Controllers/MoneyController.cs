using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.EntityFrameworkCore;
using Npgsql;
using OurMoney.Api.Data;
using OurMoney.Api.Auth;

namespace OurMoney.Api.Controllers;

[ApiController]
[Authorize]
[TypeFilter<LiveAccountFilter>]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
[ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
[ProducesResponseType(StatusCodes.Status401Unauthorized)]
[ProducesResponseType(StatusCodes.Status404NotFound)]
[WriteConflict]
public abstract class MoneyController : ControllerBase;

// An opaque bearer ticket can outlive the account that issued it.
internal sealed class LiveAccountFilter(SessionService sessions) : IAsyncAuthorizationFilter
{
    public async Task OnAuthorizationAsync(AuthorizationFilterContext context)
    {
        if (!await sessions.IsActiveAsync(context.HttpContext.RequestAborted))
        {
            context.Result = new ChallengeResult();
        }
    }
}

internal sealed class WriteConflictAttribute : ExceptionFilterAttribute
{
    public override void OnException(ExceptionContext context)
    {
        var title = context.Exception switch
        {
            DbUpdateConcurrencyException => "The record was changed or deleted.",
            CategoryReferenceException or DbUpdateException
            {
                InnerException: PostgresException
                {
                    SqlState: PostgresErrorCodes.ForeignKeyViolation,
                    ConstraintName: "fk_transactions_live_category"
                }
            } => "A live transaction requires an available category.",
            _ => null
        };

        if (title is not null)
        {
            context.Result = new ConflictObjectResult(new ProblemDetails
            {
                Status = StatusCodes.Status409Conflict,
                Title = title
            })
            {
                ContentTypes = { "application/problem+json" }
            };
        }
    }
}
