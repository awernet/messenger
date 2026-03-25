using Cassandra;
using Messenger.Shared.DTOs;

namespace Messenger.Infrastructure.Services;

public interface ICassandraService
{
    Task SaveMessageAsync(MessageDto message);
    Task<List<MessageDto>> GetMessagesAsync(Guid chatId, int limit = 50, DateTime? before = null);
    Task MarkMessageReadAsync(Guid chatId, Guid messageId);
    Task DeleteMessageAsync(Guid chatId, DateTime sentAt, Guid messageId);
}

public class CassandraService : ICassandraService
{
    private readonly ISession _session;

    public CassandraService(ISession session)
    {
        _session = session;
        InitializeSchema();
    }

    private void InitializeSchema()
    {
        _session.Execute(@"
            CREATE KEYSPACE IF NOT EXISTS messenger
            WITH replication = {'class': 'SimpleStrategy', 'replication_factor': 1};
        ");
        _session.Execute("USE messenger;");
        _session.Execute(@"
            CREATE TABLE IF NOT EXISTS messages (
                chat_id       UUID,
                sent_at       TIMESTAMP,
                id            UUID,
                sender_id     UUID,
                sender_username TEXT,
                content       TEXT,
                is_edited     BOOLEAN,
                is_read       BOOLEAN,
                PRIMARY KEY (chat_id, sent_at, id)
            ) WITH CLUSTERING ORDER BY (sent_at DESC, id DESC);
        ");
    }

    public async Task SaveMessageAsync(MessageDto msg)
    {
        var ps = await _session.PrepareAsync(@"
            INSERT INTO messenger.messages
            (chat_id, sent_at, id, sender_id, sender_username, content, is_edited, is_read)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ");
        var bound = ps.Bind(
            msg.ChatId, msg.SentAt, msg.Id,
            msg.SenderId, msg.SenderUsername,
            msg.Content, msg.IsEdited, msg.IsRead
        );
        await _session.ExecuteAsync(bound);
    }

    public async Task<List<MessageDto>> GetMessagesAsync(Guid chatId, int limit = 50, DateTime? before = null)
    {
        PreparedStatement ps;
        BoundStatement bound;

        if (before.HasValue)
        {
            ps = await _session.PrepareAsync(@"
                SELECT * FROM messenger.messages
                WHERE chat_id = ? AND sent_at < ?
                LIMIT ?
            ");
            bound = ps.Bind(chatId, before.Value, limit);
        }
        else
        {
            ps = await _session.PrepareAsync(@"
                SELECT * FROM messenger.messages
                WHERE chat_id = ? LIMIT ?
            ");
            bound = ps.Bind(chatId, limit);
        }

        var rows = await _session.ExecuteAsync(bound);
        return rows.Select(r => new MessageDto(
            r.GetValue<Guid>("id"),
            r.GetValue<Guid>("chat_id"),
            r.GetValue<Guid>("sender_id"),
            r.GetValue<string>("sender_username"),
            r.GetValue<string>("content"),
            r.GetValue<DateTime>("sent_at"),
            r.GetValue<bool>("is_edited"),
            r.GetValue<bool>("is_read")
        )).ToList();
    }

    public async Task MarkMessageReadAsync(Guid chatId, Guid messageId)
    {
        var ps = await _session.PrepareAsync(@"
            UPDATE messenger.messages SET is_read = true
            WHERE chat_id = ? AND id = ?
        ");
        await _session.ExecuteAsync(ps.Bind(chatId, messageId));
    }

    public async Task DeleteMessageAsync(Guid chatId, DateTime sentAt, Guid messageId)
    {
        var ps = await _session.PrepareAsync(@"
            DELETE FROM messenger.messages
            WHERE chat_id = ? AND sent_at = ? AND id = ?
        ");
        await _session.ExecuteAsync(ps.Bind(chatId, sentAt, messageId));
    }
}
