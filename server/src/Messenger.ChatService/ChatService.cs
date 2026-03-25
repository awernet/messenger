using Messenger.Infrastructure.Data;
using Messenger.Infrastructure.Services;
using Messenger.Shared.DTOs;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Messenger.ChatService;

public interface IChatService
{
    Task<ApiResponse<ChatDto>>          CreateDirectChatAsync(Guid userId, Guid targetId);
    Task<ApiResponse<List<ChatDto>>>    GetUserChatsAsync(Guid userId);
    Task<ApiResponse<MessageDto>>       SendMessageAsync(Guid senderId, SendMessageRequest req);
    Task<ApiResponse<List<MessageDto>>> GetMessagesAsync(Guid chatId, Guid userId, int limit, DateTime? before);
    Task<ApiResponse>                   MarkReadAsync(Guid chatId, Guid messageId, Guid userId);
    Task<bool>                          IsMemberAsync(Guid chatId, Guid userId);
    Task<List<Guid>>                     GetChatMembersAsync(Guid chatId);
    Task                                ClearHistoryAsync(Guid chatId);
    Task                                DeleteChatAsync(Guid chatId, Guid userId);
}

public class ChatService : IChatService
{
    private readonly AppDbContext       _db;
    private readonly ICassandraService  _cassandra;
    private readonly IRedisService      _redis;

    public ChatService(AppDbContext db, ICassandraService cassandra, IRedisService redis)
    {
        _db        = db;
        _cassandra = cassandra;
        _redis     = redis;
    }

    public async Task<ApiResponse<ChatDto>> CreateDirectChatAsync(Guid userId, Guid targetId)
    {
        if (userId == targetId)
            return Fail<ChatDto>("Cannot create chat with yourself");

        // Check if direct chat already exists between these two users
        var existing = await _db.Chats
            .Include(c => c.Members).ThenInclude(m => m.User)
            .Where(c => c.Type == ChatType.Direct &&
                        c.Members.Any(m => m.UserId == userId) &&
                        c.Members.Any(m => m.UserId == targetId))
            .FirstOrDefaultAsync();

        if (existing is not null)
            return Ok(await MapChatAsync(existing, userId));

        var target = await _db.Users.FindAsync(targetId);
        if (target is null) return Fail<ChatDto>("User not found");

        var chat = new Chat { Type = ChatType.Direct };
        chat.Members.Add(new ChatMember { UserId = userId });
        chat.Members.Add(new ChatMember { UserId = targetId });

        _db.Chats.Add(chat);
        await _db.SaveChangesAsync();

        await _db.Entry(chat).Collection(c => c.Members).Query()
                 .Include(m => m.User).LoadAsync();

        return Ok(await MapChatAsync(chat, userId));
    }

    public async Task<ApiResponse<List<ChatDto>>> GetUserChatsAsync(Guid userId)
    {
        var chats = await _db.Chats
            .Include(c => c.Members).ThenInclude(m => m.User)
            .Where(c => c.Members.Any(m => m.UserId == userId))
            .OrderByDescending(c => c.CreatedAt)
            .ToListAsync();

        var dtos = new List<ChatDto>();
        foreach (var c in chats)
            dtos.Add(await MapChatAsync(c, userId));

        return Ok(dtos);
    }

    public async Task<ApiResponse<MessageDto>> SendMessageAsync(Guid senderId, SendMessageRequest req)
    {
        if (!await IsMemberAsync(req.ChatId, senderId))
            return Fail<MessageDto>("Access denied");

        if (string.IsNullOrWhiteSpace(req.Content) || req.Content.Length > 4096)
            return Fail<MessageDto>("Invalid message content");

        var sender = await _db.Users.FindAsync(senderId);
        if (sender is null) return Fail<MessageDto>("User not found");

        var message = new MessageDto(
            Id:              Guid.NewGuid(),
            ChatId:          req.ChatId,
            SenderId:        senderId,
            SenderUsername:  sender.Username,
            Content:         req.Content.Trim(),
            SentAt:          DateTime.UtcNow,
            IsEdited:        false,
            IsRead:          false
        );

        await _cassandra.SaveMessageAsync(message);

        // Publish to Redis so other servers can push to WebSocket clients
        await _redis.PublishAsync($"chat:{req.ChatId}", message);

        return Ok(message);
    }

    public async Task<ApiResponse<List<MessageDto>>> GetMessagesAsync(
        Guid chatId, Guid userId, int limit, DateTime? before)
    {
        if (!await IsMemberAsync(chatId, userId))
            return Fail<List<MessageDto>>("Access denied");

        var messages = await _cassandra.GetMessagesAsync(chatId, Math.Min(limit, 100), before);
        return Ok(messages);
    }

    public async Task<ApiResponse> MarkReadAsync(Guid chatId, Guid messageId, Guid userId)
    {
        if (!await IsMemberAsync(chatId, userId))
            return new ApiResponse(false, "Access denied");

        await _cassandra.MarkMessageReadAsync(chatId, messageId);
        await _redis.PublishAsync($"read:{chatId}", new { MessageId = messageId, UserId = userId });
        return new ApiResponse(true, null);
    }

    public async Task<bool> IsMemberAsync(Guid chatId, Guid userId) =>
        await _db.ChatMembers.AnyAsync(m => m.ChatId == chatId && m.UserId == userId);

    public async Task<List<Guid>> GetChatMembersAsync(Guid chatId) =>
        await _db.ChatMembers
            .Where(m => m.ChatId == chatId)
            .Select(m => m.UserId)
            .ToListAsync();

    public async Task ClearHistoryAsync(Guid chatId)
    {
        // Delete all messages from Cassandra for this chat
        var messages = await _cassandra.GetMessagesAsync(chatId, 10000);
        foreach (var msg in messages)
            await _cassandra.DeleteMessageAsync(chatId, msg.SentAt, msg.Id);
    }

    public async Task DeleteChatAsync(Guid chatId, Guid userId)
    {
        // Clear messages first
        await ClearHistoryAsync(chatId);

        // Remove the chat and all members from PostgreSQL
        var chat = await _db.Chats.FindAsync(chatId);
        if (chat != null)
        {
            _db.Chats.Remove(chat);
            await _db.SaveChangesAsync();
        }
    }

    // ── Mapping ───────────────────────────────────────────
    private async Task<ChatDto> MapChatAsync(Chat chat, Guid currentUserId)
    {
        var messages = await _cassandra.GetMessagesAsync(chat.Id, 1);
        var lastMsg  = messages.FirstOrDefault();

        var members = chat.Members.Select(m => new UserDto(
            m.User.Id, m.User.Email, m.User.Username,
            m.User.DisplayName, m.User.AvatarUrl, false, m.User.CreatedAt
        )).ToList();

        // For direct chats, use the other person's name
        string? name = null;
        if (chat.Type == ChatType.Direct)
        {
            var other = chat.Members.FirstOrDefault(m => m.UserId != currentUserId);
            name = other?.User.DisplayName ?? other?.User.Username;
        }
        else
        {
            name = chat.Name;
        }

        return new ChatDto(chat.Id, chat.Type.ToString(), name, members, lastMsg, 0);
    }

    private static ApiResponse<T> Ok<T>(T d) => new(true, d, null);
    private static ApiResponse<T> Fail<T>(string e) => new(false, default, e);
}

public static class ChatServiceExtensions
{
    public static IServiceCollection AddChatServices(this IServiceCollection services)
    {
        services.AddScoped<IChatService, ChatService>();
        return services;
    }
}
