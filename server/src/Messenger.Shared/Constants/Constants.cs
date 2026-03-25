namespace Messenger.Shared.Constants;

public static class HubEvents
{
    public const string ReceiveMessage    = "ReceiveMessage";
    public const string MessageRead       = "MessageRead";
    public const string UserOnline        = "UserOnline";
    public const string UserOffline       = "UserOffline";
    public const string ChatCreated       = "ChatCreated";
    public const string MessageEdited     = "MessageEdited";
    public const string MessageDeleted    = "MessageDeleted";
    public const string TypingStarted     = "TypingStarted";
    public const string TypingStopped     = "TypingStopped";
}

public static class CacheKeys
{
    public static string UserSession(Guid userId)  => $"session:{userId}";
    public static string UserOnline(Guid userId)   => $"online:{userId}";
    public static string ChatMembers(Guid chatId)  => $"chat_members:{chatId}";
}

public static class Roles
{
    public const string User  = "User";
    public const string Admin = "Admin";
}
