using Google.Apis.Auth;

namespace OurMoney.Api.Auth;

public interface IGoogleVerifier
{
    Task<GoogleJsonWebSignature.Payload?> VerifyAsync(string token);
}

public sealed class GoogleVerifier(IConfiguration config) : IGoogleVerifier
{
    public async Task<GoogleJsonWebSignature.Payload?> VerifyAsync(string token)
    {
        var clientId = config["Auth:GoogleClientId"];
        if (string.IsNullOrWhiteSpace(clientId)) throw new AuthProviderException();
        try
        {
            return await GoogleJsonWebSignature.ValidateAsync(token,
                new GoogleJsonWebSignature.ValidationSettings { Audience = [clientId] });
        }
        catch (InvalidJwtException)
        {
            return null;
        }
    }
}
