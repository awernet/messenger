namespace Messenger.Shared.DTOs;

public record RegisterRequest(
    string Email,
    string Password,
    string Username,
    string DisplayName
);

public record LoginRequest(
    string Email,
    string Password
);

public record AuthResponse(
    string AccessToken,
    string RefreshToken,
    UserDto User
);

public record RefreshTokenRequest(string RefreshToken);

public record UserDto(
    Guid Id,
    string Email,
    string Username,
    string DisplayName,
    string? AvatarUrl,
    bool IsOnline,
    DateTime CreatedAt,
    DateTime? LastSeenAt = null
);

public record MessageDto(
    Guid Id,
    Guid ChatId,
    Guid SenderId,
    string SenderUsername,
    string Content,
    DateTime SentAt,
    bool IsEdited,
    bool IsRead
);

public record ChatDto(
    Guid Id,
    string Type,
    string? Name,
    List<UserDto> Members,
    MessageDto? LastMessage,
    int UnreadCount
);

public record SendMessageRequest(
    Guid ChatId,
    string Content
);

public record CreateDirectChatRequest(Guid TargetUserId);

public record SearchUsersRequest(string Query, int Page = 1, int PageSize = 20);

public record PagedResult<T>(
    List<T> Items,
    int TotalCount,
    int Page,
    int PageSize
);

public record ApiResponse<T>(bool Success, T? Data, string? Error);
public record ApiResponse(bool Success, string? Error);
