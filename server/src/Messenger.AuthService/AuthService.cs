using Messenger.Infrastructure.Data;
using Messenger.Infrastructure.Services;
using Messenger.Shared.DTOs;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.IdentityModel.Tokens;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;

namespace Messenger.AuthService;

public interface IAuthService
{
    Task<ApiResponse<AuthResponse>> RegisterAsync(RegisterRequest req);
    Task<ApiResponse<AuthResponse>> LoginAsync(LoginRequest req);
    Task<ApiResponse<AuthResponse>> RefreshAsync(string refreshToken);
    Task<ApiResponse> LogoutAsync(string refreshToken);
    Task<ApiResponse> VerifyEmailAsync(string token);
    Task<ApiResponse> ResendVerificationAsync(string email);
}

public class AuthService : IAuthService
{
    private readonly AppDbContext    _db;
    private readonly IRedisService   _redis;
    private readonly IConfiguration  _cfg;
    private readonly ISearchService  _search;
    private readonly IEmailService   _email;

    public AuthService(AppDbContext db, IRedisService redis,
                       IConfiguration cfg, ISearchService search, IEmailService email)
    {
        _db     = db;
        _redis  = redis;
        _cfg    = cfg;
        _search = search;
        _email  = email;
    }

    // ── Register ──────────────────────────────────────────
    public async Task<ApiResponse<AuthResponse>> RegisterAsync(RegisterRequest req)
    {
        if (await _db.Users.AnyAsync(u => u.Email == req.Email.ToLower()))
            return Fail<AuthResponse>("Email already in use");

        var username = req.Username.ToLower().TrimStart('@');
        if (!IsValidUsername(username))
            return Fail<AuthResponse>("Username must be 5-32 chars, letters/digits/underscores only");

        if (await _db.Users.AnyAsync(u => u.Username == username))
            return Fail<AuthResponse>("Username already taken");

        var user = new User
        {
            Email         = req.Email.ToLower(),
            PasswordHash  = BCrypt.Net.BCrypt.HashPassword(req.Password),
            Username      = username,
            DisplayName   = req.DisplayName,
            EmailVerified = false,
            EmailVerificationToken = GenerateToken()
        };

        _db.Users.Add(user);
        await _db.SaveChangesAsync();

        await _search.IndexUserAsync(MapToDto(user));

        // Письмо со своего SMTP — fire and forget
        _ = _email.SendVerificationEmailAsync(user.Email, user.DisplayName, user.EmailVerificationToken!);

        var tokens = await CreateTokensAsync(user);
        return Ok(new AuthResponse(tokens.AccessToken, tokens.RefreshToken, MapToDto(user)));
    }

    // ── Login ─────────────────────────────────────────────
    public async Task<ApiResponse<AuthResponse>> LoginAsync(LoginRequest req)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Email == req.Email.ToLower());

        if (user is null || !BCrypt.Net.BCrypt.Verify(req.Password, user.PasswordHash))
            return Fail<AuthResponse>("Invalid email or password");

        if (!user.IsActive)
            return Fail<AuthResponse>("Account is disabled");

        var tokens = await CreateTokensAsync(user);
        return Ok(new AuthResponse(tokens.AccessToken, tokens.RefreshToken, MapToDto(user)));
    }

    // ── Refresh ───────────────────────────────────────────
    public async Task<ApiResponse<AuthResponse>> RefreshAsync(string refreshToken)
    {
        var stored = await _db.RefreshTokens
            .Include(r => r.User)
            .FirstOrDefaultAsync(r => r.Token == refreshToken && !r.IsRevoked);

        if (stored is null || stored.ExpiresAt < DateTime.UtcNow)
            return Fail<AuthResponse>("Invalid or expired refresh token");

        stored.IsRevoked = true;
        await _db.SaveChangesAsync();

        var tokens = await CreateTokensAsync(stored.User);
        return Ok(new AuthResponse(tokens.AccessToken, tokens.RefreshToken, MapToDto(stored.User)));
    }

    // ── Logout ────────────────────────────────────────────
    public async Task<ApiResponse> LogoutAsync(string refreshToken)
    {
        var stored = await _db.RefreshTokens.FirstOrDefaultAsync(r => r.Token == refreshToken);
        if (stored is not null)
        {
            stored.IsRevoked = true;
            await _db.SaveChangesAsync();
        }
        return Ok();
    }

    // ── Email verify ──────────────────────────────────────
    public async Task<ApiResponse> VerifyEmailAsync(string token)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.EmailVerificationToken == token);
        if (user is null) return Fail("Invalid verification token");

        user.EmailVerified          = true;
        user.EmailVerificationToken = null;
        await _db.SaveChangesAsync();

        // Приветственное письмо после подтверждения
        _ = _email.SendWelcomeEmailAsync(user.Email, user.DisplayName, user.Username);

        return Ok();
    }

    public async Task<ApiResponse> ResendVerificationAsync(string email)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Email == email.ToLower());
        if (user is null) return Ok(); // не раскрываем существование аккаунта

        user.EmailVerificationToken = GenerateToken();
        await _db.SaveChangesAsync();
        _ = _email.SendVerificationEmailAsync(user.Email, user.DisplayName, user.EmailVerificationToken!);
        return Ok();
    }

    // ── Helpers ───────────────────────────────────────────
    private async Task<(string AccessToken, string RefreshToken)> CreateTokensAsync(User user)
    {
        var access  = GenerateJwt(user);
        var refresh = GenerateToken();
        var expDays = int.Parse(_cfg["Jwt:RefreshTokenExpiryDays"] ?? "30");

        _db.RefreshTokens.Add(new RefreshToken
        {
            UserId    = user.Id,
            Token     = refresh,
            ExpiresAt = DateTime.UtcNow.AddDays(expDays)
        });
        await _db.SaveChangesAsync();

        await _redis.SetAsync($"online:{user.Id}", true, TimeSpan.FromMinutes(30));
        return (access, refresh);
    }

    private string GenerateJwt(User user)
    {
        var key     = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(_cfg["Jwt:Key"]!));
        var creds   = new SigningCredentials(key, SecurityAlgorithms.HmacSha256);
        var expMins = int.Parse(_cfg["Jwt:AccessTokenExpiryMinutes"] ?? "15");

        var claims = new[]
        {
            new Claim(JwtRegisteredClaimNames.Sub,   user.Id.ToString()),
            new Claim(JwtRegisteredClaimNames.Email, user.Email),
            new Claim("username", user.Username),
            new Claim(JwtRegisteredClaimNames.Jti,   Guid.NewGuid().ToString())
        };

        var token = new JwtSecurityToken(
            issuer:   _cfg["Jwt:Issuer"],
            audience: _cfg["Jwt:Audience"],
            claims:   claims,
            expires:  DateTime.UtcNow.AddMinutes(expMins),
            signingCredentials: creds
        );
        return new JwtSecurityTokenHandler().WriteToken(token);
    }

    private static string GenerateToken() =>
        Convert.ToBase64String(RandomNumberGenerator.GetBytes(64))
               .Replace("+", "-").Replace("/", "_").Replace("=", "");

    private static bool IsValidUsername(string u) =>
        u.Length >= 5 && u.Length <= 32 &&
        System.Text.RegularExpressions.Regex.IsMatch(u, @"^[a-z0-9_]+$");

    private static UserDto MapToDto(User u) =>
        new(u.Id, u.Email, u.Username, u.DisplayName, u.AvatarUrl, false, u.CreatedAt);

    private static ApiResponse<T> Ok<T>(T data) => new(true, data, null);
    private static ApiResponse    Ok()           => new(true, null);
    private static ApiResponse<T> Fail<T>(string err) => new(false, default, err);
    private static ApiResponse    Fail(string err)     => new(false, err);
}

// ── DI Extension ─────────────────────────────────────────
public static class AuthServiceExtensions
{
    public static IServiceCollection AddAuthServices(
        this IServiceCollection services, IConfiguration cfg)
    {
        services.AddScoped<IAuthService, AuthService>();
        services.AddScoped<IEmailService, EmailService>();
        return services;
    }
}
