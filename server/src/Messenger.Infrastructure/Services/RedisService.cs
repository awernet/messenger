using StackExchange.Redis;
using System.Text.Json;

namespace Messenger.Infrastructure.Services;

public interface IRedisService
{
    Task SetAsync<T>(string key, T value, TimeSpan? expiry = null);
    Task<T?> GetAsync<T>(string key);
    Task DeleteAsync(string key);
    Task<IEnumerable<string>> GetKeysAsync(string pattern);
    Task DeleteByPatternAsync(string pattern);
    Task PublishAsync(string channel, object message);
    Task SubscribeAsync(string channel, Action<string> handler);
    Task<bool> ExistsAsync(string key);
    Task<bool> SetIfNotExistsAsync(string key, string value, TimeSpan expiry);
}

public class RedisService : IRedisService
{
    private readonly IConnectionMultiplexer _redis;
    private readonly IDatabase _db;

    public RedisService(IConnectionMultiplexer redis)
    {
        _redis = redis;
        _db    = redis.GetDatabase();
    }

    public async Task SetAsync<T>(string key, T value, TimeSpan? expiry = null)
    {
        var json = JsonSerializer.Serialize(value);
        await _db.StringSetAsync(key, json, expiry);
    }

    public async Task<T?> GetAsync<T>(string key)
    {
        var val = await _db.StringGetAsync(key);
        if (!val.HasValue) return default;
        return JsonSerializer.Deserialize<T>(val!);
    }

    public async Task DeleteAsync(string key) =>
        await _db.KeyDeleteAsync(key);

    public async Task<IEnumerable<string>> GetKeysAsync(string pattern)
    {
        var server = _redis.GetServer(_redis.GetEndPoints().First());
        var keys   = server.Keys(pattern: pattern);
        return keys.Select(k => k.ToString());
    }

    public async Task DeleteByPatternAsync(string pattern)
    {
        var server = _redis.GetServer(_redis.GetEndPoints().First());
        var keys   = server.Keys(pattern: pattern).ToArray();
        if (keys.Length > 0)
            await _db.KeyDeleteAsync(keys);
    }

    public async Task<bool> ExistsAsync(string key) =>
        await _db.KeyExistsAsync(key);

    public async Task<bool> SetIfNotExistsAsync(string key, string value, TimeSpan expiry) =>
        await _db.StringSetAsync(key, value, expiry, When.NotExists);

    public async Task PublishAsync(string channel, object message)
    {
        var pub  = _redis.GetSubscriber();
        var json = JsonSerializer.Serialize(message);
        await pub.PublishAsync(RedisChannel.Literal(channel), json);
    }

    public async Task SubscribeAsync(string channel, Action<string> handler)
    {
        var sub = _redis.GetSubscriber();
        await sub.SubscribeAsync(RedisChannel.Literal(channel), (_, msg) =>
        {
            if (msg.HasValue) handler(msg!);
        });
    }
}
