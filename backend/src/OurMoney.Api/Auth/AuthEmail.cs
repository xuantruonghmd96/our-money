using System.Net.Http.Headers;
using System.Text.Json;
using MailKit;
using MailKit.Net.Smtp;
using MailKit.Security;
using MimeKit;

namespace OurMoney.Api.Auth;

public interface IAuthEmail
{
    Task SendAsync(string address, string subject, string path, CancellationToken ct);
}

public sealed class AuthEmail(HttpClient client, IConfiguration config, IWebHostEnvironment environment,
    SmtpClient smtp) : IAuthEmail
{
    public async Task SendAsync(string address, string subject, string path, CancellationToken ct)
    {
        var capture = config["Auth:CaptureDirectory"];
        var captureEnabled = (environment.IsDevelopment() || environment.IsEnvironment("Testing"))
            && !string.IsNullOrWhiteSpace(capture);
        var allowHttpLoopback = environment.IsDevelopment() || captureEnabled;
        if (!Uri.TryCreate(config["Auth:WebUrl"], UriKind.Absolute, out var origin)
            || !(origin.Scheme == Uri.UriSchemeHttps || (allowHttpLoopback && origin.IsLoopback && origin.Scheme == Uri.UriSchemeHttp)))
        {
            throw new AuthProviderException();
        }

        var link = new Uri(origin, path).AbsoluteUri;
        if (captureEnabled)
        {
            Directory.CreateDirectory(capture!);
            var file = Path.Combine(capture!, $"{Guid.NewGuid():N}.json");
            await File.WriteAllTextAsync(file, JsonSerializer.Serialize(new { address, subject, link }), ct);
            return;
        }

        var from = config["Auth:From"];
        if (string.IsNullOrWhiteSpace(from)) throw new AuthProviderException();
        var text = $"{subject}\n\n{link}\n\nIf you didn't request this, ignore this message.";
        var transport = config["Auth:EmailTransport"] ?? "Resend";
        if (transport.Equals("Smtp", StringComparison.OrdinalIgnoreCase))
        {
            await SendSmtpAsync(from, address, subject, text, ct);
            return;
        }

        var key = config["Auth:ResendApiKey"];
        if (!transport.Equals("Resend", StringComparison.OrdinalIgnoreCase) || string.IsNullOrWhiteSpace(key))
            throw new AuthProviderException();
        using var request = new HttpRequestMessage(HttpMethod.Post, "https://api.resend.com/emails")
        {
            Headers = { Authorization = new AuthenticationHeaderValue("Bearer", key) },
            Content = JsonContent.Create(new { from, to = new[] { address }, subject, text })
        };
        using var response = await client.SendAsync(request, ct);
        if (!response.IsSuccessStatusCode) throw new AuthProviderException();
    }

    private async Task SendSmtpAsync(string from, string address, string subject, string text, CancellationToken ct)
    {
        var host = config["Auth:SmtpHost"] ?? "smtp.resend.com";
        var resend = host.Equals("smtp.resend.com", StringComparison.OrdinalIgnoreCase);
        var username = config["Auth:SmtpUsername"] ?? (resend ? "resend" : from);
        var password = resend ? config["Auth:ResendApiKey"] : config["Auth:SmtpPassword"];
        if (!int.TryParse(config["Auth:SmtpPort"] ?? (resend ? "2587" : "587"), out var port)
            || port is < 1 or > 65535 || string.IsNullOrWhiteSpace(host) || string.IsNullOrWhiteSpace(username)
            || string.IsNullOrWhiteSpace(password) || !MailboxAddress.TryParse(from, out var sender)
            || !MailboxAddress.TryParse(address, out var recipient))
            throw new AuthProviderException();

        using var message = new MimeMessage { Subject = subject, Body = new TextPart("plain") { Text = text } };
        message.From.Add(sender);
        message.To.Add(recipient);
        var security = port is 465 or 2465 ? SecureSocketOptions.SslOnConnect : SecureSocketOptions.StartTls;
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(ct);
        timeout.CancelAfter(TimeSpan.FromSeconds(15));
        try
        {
            await smtp.ConnectAsync(host, port, security, timeout.Token);
            await smtp.AuthenticateAsync(username, password, timeout.Token);
            await smtp.SendAsync(message, timeout.Token);
        }
        catch (Exception ex) when (!ct.IsCancellationRequested && ex is IOException or System.Net.Sockets.SocketException
            or AuthenticationException or CommandException or ProtocolException or OperationCanceledException
            or NotSupportedException or System.Security.Authentication.AuthenticationException)
        {
            throw new AuthProviderException();
        }
    }
}

public sealed class AuthProviderException : Exception;
