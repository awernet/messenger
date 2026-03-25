using Messenger.ChatService;
using Messenger.Infrastructure.Services;
using Messenger.Shared.Constants;
using Messenger.Shared.DTOs;
using Messenger.UserService;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using System.Collections.Concurrent;
using System.Security.Claims;
using System.Text.Json;

namespace Messenger.API.Hubs;

[Authorize]
public class ChatHub : Hub
{
    // connectionId - userId  (in-memory; for multi-server use Redis)
    private static readonly ConcurrentDictionary<string, Guid> _connections = new();

    private readonly IChatService  _chat;
    private readonly IUserService  _users;
    private readonly IRedisService _redis;
    private readonly Messenger.API.Services.IPushService _push;
    private readonly ILogger<ChatHub> _logger;

    public ChatHub(IChatService chat, IUserService users, IRedisService redis, Messenger.API.Services.IPushService push, ILogger<ChatHub> logger)
    {
        _chat   = chat;
        _users  = users;
        _redis  = redis;
        _push   = push;
        _logger = logger;
    }

    // -- Lifecycle -----------------------------------------

    public override async Task OnConnectedAsync()
    {
        var userId = GetUserId();
        _connections[Context.ConnectionId] = userId;

        // Store server mapping in Redis for cross-server routing
        await _redis.SetAsync($"conn:{userId}", Context.ConnectionId, TimeSpan.FromHours(24));
        await _users.SetOnlineAsync(userId, true);

        // Subscribe to personal Redis channel for cross-server message delivery
        await _redis.SubscribeAsync($"user:{userId}", async raw =>
        {
            try
            {
                var msg = JsonSerializer.Deserialize<MessageDto>(raw);
                if (msg is not null)
                    await Clients.Caller.SendAsync(HubEvents.ReceiveMessage, msg);
            }
            catch { /* malformed message */ }
        });

        // Notify contacts that user is online
        await BroadcastOnlineStatusAsync(userId, true);
        await base.OnConnectedAsync();
    }

    public override async Task OnDisconnectedAsync(Exception? exception)
    {
        var userId = GetUserId();
        _connections.TryRemove(Context.ConnectionId, out _);

        await _redis.DeleteAsync($"conn:{userId}");
        await _users.SetOnlineAsync(userId, false);
        await BroadcastOnlineStatusAsync(userId, false);

        await base.OnDisconnectedAsync(exception);
    }

    // -- Client - Server methods ---------------------------

    public async Task SendMessage(SendMessageRequest req)
    {
        var senderId = GetUserId();
        var result   = await _chat.SendMessageAsync(senderId, req);

        if (!result.Success)
        {
            await Clients.Caller.SendAsync("Error", result.Error);
            return;
        }

        var message = result.Data!;

        // Send back to sender immediately
        await Clients.Caller.SendAsync(HubEvents.ReceiveMessage, message);

        // Deliver to all other members
        await DeliverToMembersAsync(req.ChatId, senderId, message);

        // Push to offline members
        var user = await _users.GetByIdAsync(senderId);
        await SendPushToOfflineMembers(req.ChatId, senderId, user?.DisplayName ?? user?.Username ?? "user", req.Content);
    }

    public async Task MarkRead(Guid chatId, Guid messageId)
    {
        var userId = GetUserId();
        await _chat.MarkReadAsync(chatId, messageId, userId);
        // Reset push rate limit when user reads messages
        await _redis.DeleteAsync($"push_sent:{userId}:{chatId}");

        // Notify other members that message was read
        await DeliverReadReceiptAsync(chatId, messageId, userId);
    }

    public async Task StartTyping(Guid chatId)
    {
        var userId = GetUserId();
        await DeliverToMembersAsync(chatId, userId, null, HubEvents.TypingStarted, userId);
    }

    public async Task StopTyping(Guid chatId)
    {
        var userId = GetUserId();
        await DeliverToMembersAsync(chatId, userId, null, HubEvents.TypingStopped, userId);
    }

    public async Task JoinChat(Guid chatId)
    {
        var userId = GetUserId();
        if (await _chat.IsMemberAsync(chatId, userId))
            await Groups.AddToGroupAsync(Context.ConnectionId, chatId.ToString());
    }

    // -- Private helpers -----------------------------------

    private async Task DeliverToMembersAsync(
        Guid chatId, Guid excludeUserId,
        object? payload, string? eventName = null, object? eventPayload = null)
    {
        var evt  = eventName ?? HubEvents.ReceiveMessage;
        var data = eventPayload ?? payload;

        // Find all online members of this chat
        // In production: query DB for member list, then check Redis for their server
        await Clients.GroupExcept(chatId.ToString(), Context.ConnectionId)
                     .SendAsync(evt, data);

        // Cross-server: publish to Redis so other app instances can deliver
        if (payload is not null)
            await _redis.PublishAsync($"chat:{chatId}", payload);
    }

    private async Task DeliverReadReceiptAsync(Guid chatId, Guid messageId, Guid userId)
    {
        await Clients.GroupExcept(chatId.ToString(), Context.ConnectionId)
                     .SendAsync(HubEvents.MessageRead, new { chatId, messageId, userId });
    }

    private async Task SendPushToOfflineMembers(Guid chatId, Guid senderId, string senderName, string content)
    {
        try
        {
            var members = await _chat.GetChatMembersAsync(chatId);
            _logger.LogInformation("Push: chat={ChatId} sender={Sender} members={Count}", chatId, senderName, members.Count);
            foreach (var memberId in members.Where(id => id != senderId))
            {
                _logger.LogInformation("Push: sending to {MemberId}", memberId);
                await _push.SendAsync(memberId, senderName, content, chatId);
            }
        }
        catch (Exception ex) { _logger.LogError("Push error: {Error}", ex.Message); }
    }

    private async Task BroadcastOnlineStatusAsync(Guid userId, bool isOnline)
    {
        var eventName = isOnline ? HubEvents.UserOnline : HubEvents.UserOffline;
        // In production: notify only mutual contacts
        await Clients.Others.SendAsync(eventName, userId);
    }

    private Guid GetUserId() =>
        Guid.Parse(Context.User?.FindFirstValue(ClaimTypes.NameIdentifier)
                   ?? Context.User?.FindFirstValue("sub") ?? "");
}
