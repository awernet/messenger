using MailKit.Net.Smtp;
using MailKit.Security;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using MimeKit;

namespace Messenger.AuthService;

public interface IEmailService
{
    Task SendVerificationEmailAsync(string toEmail, string toName, string token);
    Task SendPasswordResetEmailAsync(string toEmail, string toName, string token);
    Task SendWelcomeEmailAsync(string toEmail, string toName, string username);
}

public class EmailService : IEmailService
{
    private readonly IConfiguration _cfg;
    private readonly ILogger<EmailService> _log;

    // Берём из конфига — для Postfix это просто localhost:25
    private string Host        => _cfg["Email:Host"]        ?? "localhost";
    private int    Port        => int.Parse(_cfg["Email:Port"] ?? "25");
    private string FromName    => _cfg["Email:FromName"]    ?? "Messenger";
    private string FromAddress => _cfg["Email:FromAddress"] ?? $"noreply@{_cfg["Email:Domain"]}";
    private string BaseUrl     => _cfg["App:BaseUrl"]       ?? "https://yourdomain.com";

    public EmailService(IConfiguration cfg, ILogger<EmailService> log)
    {
        _cfg = cfg;
        _log = log;
    }

    public async Task SendVerificationEmailAsync(string toEmail, string toName, string token)
    {
        var link = $"{BaseUrl}/verify-email?token={token}";

        var body = $"""
            <!DOCTYPE html>
            <html>
            <body style="font-family:Inter,Arial,sans-serif;background:#f4f4f5;margin:0;padding:40px 0;">
              <div style="max-width:520px;margin:0 auto;background:#fff;border-radius:12px;overflow:hidden;box-shadow:0 2px 8px rgba(0,0,0,.08);">
                <div style="background:#5865F2;padding:32px;text-align:center;">
                  <h1 style="color:#fff;margin:0;font-size:24px;font-weight:600;">Messenger</h1>
                </div>
                <div style="padding:40px 32px;">
                  <h2 style="color:#1a1a2e;font-size:20px;margin:0 0 12px;">Подтвердите email</h2>
                  <p style="color:#52525b;line-height:1.6;margin:0 0 24px;">
                    Привет, <strong>{toName}</strong>! Нажмите кнопку ниже, чтобы подтвердить адрес и активировать аккаунт.
                  </p>
                  <div style="text-align:center;margin:32px 0;">
                    <a href="{link}" style="display:inline-block;background:#5865F2;color:#fff;text-decoration:none;padding:14px 32px;border-radius:8px;font-weight:600;font-size:15px;">
                      Подтвердить email
                    </a>
                  </div>
                  <p style="color:#a1a1aa;font-size:13px;margin:0;">
                    Ссылка действует 24 часа. Если вы не регистрировались — просто проигнорируйте письмо.
                  </p>
                </div>
                <div style="background:#f4f4f5;padding:16px 32px;text-align:center;">
                  <p style="color:#a1a1aa;font-size:12px;margin:0;">
                    © Messenger · <a href="{BaseUrl}" style="color:#5865F2;text-decoration:none;">{BaseUrl}</a>
                  </p>
                </div>
              </div>
            </body>
            </html>
            """;

        await SendAsync(toEmail, toName, "Подтвердите ваш email — Messenger", body);
    }

    public async Task SendPasswordResetEmailAsync(string toEmail, string toName, string token)
    {
        var link = $"{BaseUrl}/reset-password?token={token}";

        var body = $"""
            <!DOCTYPE html>
            <html>
            <body style="font-family:Inter,Arial,sans-serif;background:#f4f4f5;margin:0;padding:40px 0;">
              <div style="max-width:520px;margin:0 auto;background:#fff;border-radius:12px;overflow:hidden;box-shadow:0 2px 8px rgba(0,0,0,.08);">
                <div style="background:#5865F2;padding:32px;text-align:center;">
                  <h1 style="color:#fff;margin:0;font-size:24px;font-weight:600;">Messenger</h1>
                </div>
                <div style="padding:40px 32px;">
                  <h2 style="color:#1a1a2e;font-size:20px;margin:0 0 12px;">Сброс пароля</h2>
                  <p style="color:#52525b;line-height:1.6;margin:0 0 24px;">
                    Привет, <strong>{toName}</strong>! Вы запросили сброс пароля. Нажмите кнопку ниже:
                  </p>
                  <div style="text-align:center;margin:32px 0;">
                    <a href="{link}" style="display:inline-block;background:#5865F2;color:#fff;text-decoration:none;padding:14px 32px;border-radius:8px;font-weight:600;font-size:15px;">
                      Сбросить пароль
                    </a>
                  </div>
                  <p style="color:#a1a1aa;font-size:13px;margin:0;">
                    Ссылка действует 1 час. Если вы не запрашивали сброс — проигнорируйте письмо.
                  </p>
                </div>
              </div>
            </body>
            </html>
            """;

        await SendAsync(toEmail, toName, "Сброс пароля — Messenger", body);
    }

    public async Task SendWelcomeEmailAsync(string toEmail, string toName, string username)
    {
        var body = $"""
            <!DOCTYPE html>
            <html>
            <body style="font-family:Inter,Arial,sans-serif;background:#f4f4f5;margin:0;padding:40px 0;">
              <div style="max-width:520px;margin:0 auto;background:#fff;border-radius:12px;overflow:hidden;box-shadow:0 2px 8px rgba(0,0,0,.08);">
                <div style="background:#5865F2;padding:32px;text-align:center;">
                  <h1 style="color:#fff;margin:0;font-size:24px;font-weight:600;">Messenger</h1>
                </div>
                <div style="padding:40px 32px;">
                  <h2 style="color:#1a1a2e;font-size:20px;margin:0 0 12px;">Добро пожаловать! 🎉</h2>
                  <p style="color:#52525b;line-height:1.6;margin:0 0 16px;">
                    Привет, <strong>{toName}</strong>! Ваш аккаунт активирован.
                  </p>
                  <div style="background:#f4f4f5;border-radius:8px;padding:16px;margin:0 0 24px;">
                    <p style="margin:0;color:#52525b;font-size:14px;">Ваш username:</p>
                    <p style="margin:4px 0 0;color:#5865F2;font-size:20px;font-weight:700;">@{username}</p>
                  </div>
                  <p style="color:#52525b;line-height:1.6;margin:0 0 24px;">
                    Поделитесь своим @username с друзьями — они смогут найти вас в поиске.
                  </p>
                  <div style="text-align:center;">
                    <a href="{BaseUrl}" style="display:inline-block;background:#5865F2;color:#fff;text-decoration:none;padding:14px 32px;border-radius:8px;font-weight:600;font-size:15px;">
                      Открыть Messenger
                    </a>
                  </div>
                </div>
              </div>
            </body>
            </html>
            """;

        await SendAsync(toEmail, toName, $"Добро пожаловать в Messenger, {toName}!", body);
    }

    // ── Ядро отправки ─────────────────────────────────────
    private async Task SendAsync(string toEmail, string toName, string subject, string htmlBody)
    {
        try
        {
            var msg = new MimeMessage();
            msg.From.Add(new MailboxAddress(FromName, FromAddress));
            msg.To.Add(new MailboxAddress(toName, toEmail));
            msg.Subject = subject;

            // Multipart: plain text fallback + HTML
            var plain  = new TextPart("plain") { Text = HtmlToPlain(htmlBody) };
            var html   = new TextPart("html")  { Text = htmlBody };
            var alt    = new Multipart("alternative") { plain, html };
            msg.Body   = alt;

            using var smtp = new SmtpClient();

            // Postfix на localhost — без TLS, без аутентификации
            await smtp.ConnectAsync(Host, Port, SecureSocketOptions.None);
            await smtp.SendAsync(msg);
            await smtp.DisconnectAsync(true);

            _log.LogInformation("Email sent to {Email} | Subject: {Subject}", toEmail, subject);
        }
        catch (Exception ex)
        {
            _log.LogError(ex, "Failed to send email to {Email}", toEmail);
            // Не бросаем исключение наружу — не блокируем регистрацию из-за почты
        }
    }

    // Простой strip HTML для plain-text версии
    private static string HtmlToPlain(string html) =>
        System.Text.RegularExpressions.Regex
              .Replace(html, "<[^>]+>", "")
              .Replace("&nbsp;", " ")
              .Replace("&amp;", "&")
              .Trim();
}
