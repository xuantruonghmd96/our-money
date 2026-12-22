using System.Net;
using System.Net.Http.Json;
using System.Net.Security;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using System.Text.Json;
using MailKit.Net.Smtp;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using OurMoney.Api.Auth;
using Xunit;

namespace OurMoney.Api.Tests;

public class AuthEmailTests
{
    private sealed class MailHandler(HttpStatusCode status) : HttpMessageHandler
    {
        public JsonElement Message { get; private set; }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
        {
            Assert.Equal("https://api.resend.com/emails", request.RequestUri?.AbsoluteUri);
            Assert.Equal(HttpMethod.Post, request.Method);
            Assert.Equal("Bearer test-key", request.Headers.Authorization?.ToString());
            Message = await request.Content!.ReadFromJsonAsync<JsonElement>(ct);
            return new HttpResponseMessage(status);
        }
    }

    [Theory]
    [InlineData("Development", "http://localhost:4200", true)]
    [InlineData("Development", "http://127.0.0.1:4200", true)]
    [InlineData("Development", "http://localhost.example:4200", false)]
    [InlineData("Production", "http://localhost:4200", false)]
    [InlineData("Testing", "http://localhost:4200", false)]
    public async Task ResendAllowsHttpLinksOnlyForDevelopmentLoopback(string environment, string origin, bool allowed)
    {
        await using var host = new WebApplicationFactory<Program>().WithWebHostBuilder(b => b.UseEnvironment(environment));
        var settings = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["Auth:WebUrl"] = origin,
            ["Auth:From"] = "noreply@om.ap.vn",
            ["Auth:EmailTransport"] = "Resend",
            ["Auth:ResendApiKey"] = "test-key",
            ["Auth:CaptureDirectory"] = ""
        }).Build();
        var handler = new MailHandler(HttpStatusCode.OK);
        using var client = new HttpClient(handler);
        using var smtp = new SmtpClient();
        var mail = new AuthEmail(client, settings, host.Services.GetRequiredService<IWebHostEnvironment>(), smtp);
        var send = mail.SendAsync("user@example.com", "Verify", "/verify-email#token=example", default);
        if (!allowed)
        {
            await Assert.ThrowsAsync<AuthProviderException>(() => send);
            Assert.Equal(JsonValueKind.Undefined, handler.Message.ValueKind);
            return;
        }

        await send;
        Assert.Equal("noreply@om.ap.vn", handler.Message.GetProperty("from").GetString());
        Assert.Contains(origin + "/verify-email#token=example", handler.Message.GetProperty("text").GetString());
    }

    [Theory]
    [InlineData(HttpStatusCode.OK)]
    [InlineData(HttpStatusCode.BadGateway)]
    public async Task ResendUsesConfiguredOriginAndReportsProviderErrors(HttpStatusCode status)
    {
        await using var host = new WebApplicationFactory<Program>().WithWebHostBuilder(b => b.UseEnvironment("Production"));
        var settings = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["Auth:WebUrl"] = "https://money.example",
            ["Auth:From"] = "accounts@money.example",
            ["Auth:ResendApiKey"] = "test-key",
            ["Auth:CaptureDirectory"] = "ignored-in-production"
        }).Build();
        var handler = new MailHandler(status);
        using var client = new HttpClient(handler);
        using var smtp = new SmtpClient();
        var mail = new AuthEmail(client, settings, host.Services.GetRequiredService<IWebHostEnvironment>(), smtp);
        var send = mail.SendAsync("user@example.com", "Verify", "/verify-email#token=example", default);
        if (status == HttpStatusCode.OK) await send;
        else await Assert.ThrowsAsync<AuthProviderException>(() => send);
        Assert.Equal("accounts@money.example", handler.Message.GetProperty("from").GetString());
        Assert.Equal("user@example.com", handler.Message.GetProperty("to")[0].GetString());
        Assert.Contains("https://money.example/verify-email#token=example", handler.Message.GetProperty("text").GetString());
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task SmtpRequiresTlsBeforeAuthenticationAndDelivery(bool offerTls)
    {
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(15));
        var ct = timeout.Token;
        using var listener = new TcpListener(IPAddress.Loopback, 0);
        listener.Start();
        using var key = RSA.Create(2048);
        var request = new CertificateRequest("CN=localhost", key, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
        using var certificate = request.CreateSelfSigned(DateTimeOffset.UtcNow.AddMinutes(-1), DateTimeOffset.UtcNow.AddHours(1));
        using var smtp = new SmtpClient { ServerCertificateValidationCallback = (_, cert, _, _) => certificate.Equals(cert) };
        await using var host = new WebApplicationFactory<Program>();
        var settings = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["Auth:WebUrl"] = "https://money.example",
            ["Auth:From"] = "accounts@money.example",
            ["Auth:EmailTransport"] = "Smtp",
            ["Auth:SmtpHost"] = "127.0.0.1",
            ["Auth:SmtpPort"] = ((IPEndPoint)listener.LocalEndpoint).Port.ToString(),
            ["Auth:SmtpUsername"] = "test-user",
            ["Auth:ResendApiKey"] = "never-forward-this-key"
        }).Build();
        using var client = new HttpClient(new MailHandler(HttpStatusCode.BadRequest));
        var mail = new AuthEmail(client, settings, host.Services.GetRequiredService<IWebHostEnvironment>(), smtp);
        Task Send() => mail.SendAsync("user@example.com", "Verify", "/verify-email#token=example", ct);
        await Assert.ThrowsAsync<AuthProviderException>(Send);
        Assert.False(listener.Pending());
        settings["Auth:SmtpPassword"] = "test-password";
        var sending = Send();
        using var connection = await listener.AcceptTcpClientAsync(ct);
        var stream = connection.GetStream();
        using var reader = new StreamReader(stream, leaveOpen: true);
        using var writer = ReplyWriter(stream);
        await writer.WriteLineAsync("220 localhost ready");
        Assert.StartsWith("EHLO ", await reader.ReadLineAsync(ct));
        if (!offerTls)
        {
            await writer.WriteLineAsync("250-localhost\r\n250 AUTH PLAIN");
            await Assert.ThrowsAsync<AuthProviderException>(() => sending);
            Assert.Null(await reader.ReadLineAsync(ct));
            return;
        }

        await writer.WriteLineAsync("250-localhost\r\n250 STARTTLS");
        Assert.Equal("STARTTLS", await reader.ReadLineAsync(ct));
        await writer.WriteLineAsync("220 Ready");
        using var tls = new SslStream(stream, leaveInnerStreamOpen: true);
        await tls.AuthenticateAsServerAsync(new SslServerAuthenticationOptions { ServerCertificate = certificate }, ct);
        using var secureReader = new StreamReader(tls, leaveOpen: true);
        using var secureWriter = ReplyWriter(tls);
        Assert.StartsWith("EHLO ", await secureReader.ReadLineAsync(ct));
        await secureWriter.WriteLineAsync("250-localhost\r\n250 AUTH PLAIN");
        Assert.Equal("AUTH PLAIN " + Convert.ToBase64String("\0test-user\0test-password"u8), await secureReader.ReadLineAsync(ct));
        await secureWriter.WriteLineAsync("235 Authenticated");
        Assert.Equal("MAIL FROM:<accounts@money.example>", await secureReader.ReadLineAsync(ct));
        await secureWriter.WriteLineAsync("250 OK");
        Assert.Equal("RCPT TO:<user@example.com>", await secureReader.ReadLineAsync(ct));
        await secureWriter.WriteLineAsync("250 OK");
        Assert.Equal("DATA", await secureReader.ReadLineAsync(ct));
        await secureWriter.WriteLineAsync("354 Send message");
        var lines = new List<string>();
        while (await secureReader.ReadLineAsync(ct) is { } line && line != ".") lines.Add(line);
        Assert.Contains("Subject: Verify", lines);
        Assert.Contains("https://money.example/verify-email#token=example", lines);
        await secureWriter.WriteLineAsync("250 Accepted");
        await sending;
    }

    private static StreamWriter ReplyWriter(Stream stream) =>
        new(stream, new UTF8Encoding(false), leaveOpen: true) { AutoFlush = true, NewLine = "\r\n" };
}
