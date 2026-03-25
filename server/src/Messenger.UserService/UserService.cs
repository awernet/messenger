using Messenger.Infrastructure.Data;
using Messenger.Infrastructure.Services;
using Messenger.Shared.DTOs;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Messenger.UserService;

public interface IUserService
{
    Task<UserDto?> GetByIdAsync(Guid id);
    Task<UserDto?> GetByUsernameAsync(string username);
    Task<PagedResult<UserDto>> SearchAsync(string query, int page, int pageSize);
    Task<List<UserDto>> GetAllAsync();
    Task IndexUserAsync(UserDto user);
    Task<ApiResponse<UserDto>> UpdateProfileAsync(Guid userId, UpdateProfileRequest req);
    Task<bool> SetOnlineAsync(Guid userId, bool isOnline);
}

public record UpdateProfileRequest(string DisplayName, string? AvatarUrl);

public class UserService : IUserService
{
    private readonly AppDbContext   _db;
    private readonly IRedisService  _redis;
    private readonly ISearchService _search;

    public UserService(AppDbContext db, IRedisService redis, ISearchService search)
    {
        _db     = db;
        _redis  = redis;
        _search = search;
    }

    public async Task<UserDto?> GetByIdAsync(Guid id)
    {
        var user = await _db.Users.FindAsync(id);
        if (user is null) return null;
        return await EnrichWithOnlineAsync(user);
    }

    public async Task<UserDto?> GetByUsernameAsync(string username)
    {
        var u    = username.ToLower().TrimStart('@');
        var user = await _db.Users.FirstOrDefaultAsync(x => x.Username == u);
        if (user is null) return null;
        return await EnrichWithOnlineAsync(user);
    }

    public async Task<List<UserDto>> GetAllAsync()
    {
        var users = await _db.Users.ToListAsync();
        return users.Select(u => MapToDto(u, false)).ToList();
    }

    public async Task IndexUserAsync(UserDto user)
    {
        await _search.IndexUserAsync(user);
    }

    public async Task<PagedResult<UserDto>> SearchAsync(string query, int page, int pageSize)
    {
        var results = await _search.SearchUsersAsync(query, pageSize * page);
        var paged   = results.Skip((page - 1) * pageSize).Take(pageSize).ToList();
        return new PagedResult<UserDto>(paged, results.Count, page, pageSize);
    }

    public async Task<ApiResponse<UserDto>> UpdateProfileAsync(Guid userId, UpdateProfileRequest req)
    {
        var user = await _db.Users.FindAsync(userId);
        if (user is null) return new(false, null, "User not found");

        user.DisplayName = req.DisplayName;
        user.AvatarUrl   = req.AvatarUrl;
        user.UpdatedAt   = DateTime.UtcNow;

        await _db.SaveChangesAsync();
        await _search.IndexUserAsync(MapToDto(user, false));

        return new(true, await EnrichWithOnlineAsync(user), null);
    }

    public async Task<bool> SetOnlineAsync(Guid userId, bool isOnline)
    {
        if (isOnline)
        {
            await _redis.SetAsync($"online:{userId}", true, TimeSpan.FromMinutes(5));
        }
        else
        {
            await _redis.DeleteAsync($"online:{userId}");
            // Save last seen to DB
            var user = await _db.Users.FindAsync(userId);
            if (user is not null)
            {
                user.LastSeenAt = DateTime.UtcNow;
                await _db.SaveChangesAsync();
            }
        }
        return true;
    }

    private async Task<UserDto> EnrichWithOnlineAsync(User user)
    {
        var online = await _redis.ExistsAsync($"online:{user.Id}");
        return MapToDto(user, online);
    }

    private static UserDto MapToDto(User u, bool online) =>
        new(u.Id, u.Email, u.Username, u.DisplayName, u.AvatarUrl, online, u.CreatedAt, u.LastSeenAt);
}

public static class UserServiceExtensions
{
    public static IServiceCollection AddUserServices(this IServiceCollection services)
    {
        services.AddScoped<IUserService, UserService>();
        return services;
    }
}
