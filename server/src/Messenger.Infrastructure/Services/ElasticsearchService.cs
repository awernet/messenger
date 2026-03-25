using Elastic.Clients.Elasticsearch;
using Elastic.Clients.Elasticsearch.QueryDsl;
using Messenger.Shared.DTOs;

namespace Messenger.Infrastructure.Services;

public interface ISearchService
{
    Task IndexUserAsync(UserDto user);
    Task<List<UserDto>> SearchUsersAsync(string query, int size = 20);
    Task RemoveUserAsync(Guid userId);
}

public class ElasticsearchService : ISearchService
{
    private readonly ElasticsearchClient _client;
    private const string IndexName = "users";

    public ElasticsearchService(ElasticsearchClient client)
    {
        _client = client;
        EnsureIndexAsync().GetAwaiter().GetResult();
    }

    private async Task EnsureIndexAsync()
    {
        var exists = await _client.Indices.ExistsAsync(IndexName);
        if (!exists.Exists)
            await _client.Indices.CreateAsync(IndexName);
    }

    public async Task IndexUserAsync(UserDto user)
    {
        var doc = new UserSearchDoc(
            user.Id.ToString(),
            user.Username,
            user.DisplayName,
            user.AvatarUrl
        );
        await _client.IndexAsync(doc, i => i.Index(IndexName).Id(doc.Id));
    }

    public async Task<List<UserDto>> SearchUsersAsync(string query, int size = 20)
    {
        var q = query.TrimStart('@').Trim().ToLower();

        var response = await _client.SearchAsync<UserSearchDoc>(s => s
            .Index(IndexName)
            .Size(size)
            .Query(qd => qd
                .Bool(b => b
                    .Should(
                        // Exact prefix on username (highest priority)
                        sh => sh.Prefix(p => p.Field("username").Value(q).Boost(3)),
                        // Prefix on display_name
                        sh => sh.Prefix(p => p.Field("display_name").Value(q).Boost(2)),
                        // Fuzzy match for typos
                        sh => sh.Fuzzy(f => f.Field("username").Value(q)),
                        sh => sh.Fuzzy(f => f.Field("display_name").Value(q))
                    )
                    .MinimumShouldMatch(1)
                )
            )
        );

        return response.Hits.Select(h => new UserDto(
            Guid.Parse(h.Source!.Id),
            "",
            h.Source.Username,
            h.Source.DisplayName,
            h.Source.AvatarUrl,
            false,
            DateTime.UtcNow
        )).ToList();
    }

    public async Task RemoveUserAsync(Guid userId)
    {
        await _client.DeleteAsync<UserSearchDoc>(userId.ToString(), d => d.Index(IndexName));
    }

    private record UserSearchDoc(string Id, string Username, string DisplayName, string? AvatarUrl);
}
