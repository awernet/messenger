using FirebaseAdmin.Messaging;
using Messenger.Infrastructure.Services;

namespace Messenger.API.Services;

public interface IPushService
{
    Task SendAsync(Guid userId, string senderName, string content, Guid chatId);
}

public class PushService : IPushService
{
    private readonly IRedisService _redis;
    private readonly ILogger<PushService> _logger;

    public PushService(IRedisService redis, ILogger<PushService> logger)
    {
        _redis  = redis;
        _logger = logger;
    }

    public async Task SendAsync(Guid userId, string senderName, string content, Guid chatId)
    {
        try
        {
            var token = await _redis.GetAsync<string>($"push:{userId}");
            if (string.IsNullOrEmpty(token)) return;

            // Skip if app is open and in foreground
            var isBackground = await _redis.GetAsync<string>($"push_bg:{userId}");
            var isOnline      = await _redis.ExistsAsync($"online:{userId}");
            if (isOnline && string.IsNullOrEmpty(isBackground)) return;

            // No rate limit - CollapseKey replaces previous notification on device

            // Build body
            var preview = content.Contains("![image]") ? "Photo" : content;
            if (preview.Length > 100) preview = preview[..100] + "...";
            var body = preview;

            // Send data-only message - Flutter handles display via flutter_local_notifications
            // This prevents double notifications (FCM auto-display + our local notification)
            var message = new Message
            {
                Token  = token,
                Data   = new Dictionary<string, string>
                {
                    { "chatId", chatId.ToString() },
                    { "title",  senderName },
                    { "body",   body },
                },
                Android = new AndroidConfig
                {
                    Priority    = Priority.High,
                    CollapseKey = $"chat_{chatId}",
                },
                Apns = new ApnsConfig
                {
                    Aps = new Aps { ContentAvailable = true }
                }
            };

            await FirebaseMessaging.DefaultInstance.SendAsync(message);
            _logger.LogInformation("Push sent to {UserId}: {Title} - {Body}", userId, senderName, body);
        }
        catch (Exception ex)
        {
            _logger.LogWarning("Push failed for {UserId}: {Error}", userId, ex.Message);
        }
    }
}
