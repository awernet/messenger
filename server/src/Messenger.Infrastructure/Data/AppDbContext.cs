using Microsoft.EntityFrameworkCore;

namespace Messenger.Infrastructure.Data;

// Entities

public class User
{
    public Guid   Id            { get; set; } = Guid.NewGuid();
    public string Email         { get; set; } = "";
    public string PasswordHash  { get; set; } = "";
    public string Username      { get; set; } = "";   // @handle
    public string DisplayName   { get; set; } = "";
    public string? AvatarUrl    { get; set; }
    public bool   EmailVerified { get; set; }
    public string? EmailVerificationToken { get; set; }
    public bool      IsActive     { get; set; } = true;
    public DateTime? LastSeenAt   { get; set; }
    public DateTime CreatedAt   { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt   { get; set; } = DateTime.UtcNow;

    public ICollection<ChatMember>    ChatMembers    { get; set; } = [];
    public ICollection<RefreshToken>  RefreshTokens  { get; set; } = [];
}

public class RefreshToken
{
    public Guid     Id        { get; set; } = Guid.NewGuid();
    public Guid     UserId    { get; set; }
    public string   Token     { get; set; } = "";
    public DateTime ExpiresAt { get; set; }
    public bool     IsRevoked { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public User     User      { get; set; } = null!;
}

public class Chat
{
    public Guid     Id        { get; set; } = Guid.NewGuid();
    public ChatType Type      { get; set; }
    public string?  Name      { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public ICollection<ChatMember> Members { get; set; } = [];
}

public enum ChatType { Direct, Group }

public class ChatMember
{
    public Guid     ChatId   { get; set; }
    public Guid     UserId   { get; set; }
    public DateTime JoinedAt { get; set; } = DateTime.UtcNow;
    public Chat     Chat     { get; set; } = null!;
    public User     User     { get; set; } = null!;
}

// DbContext

public class AppDbContext(DbContextOptions<AppDbContext> options) : DbContext(options)
{
    public DbSet<User>         Users         => Set<User>();
    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();
    public DbSet<Chat>         Chats         => Set<Chat>();
    public DbSet<ChatMember>   ChatMembers   => Set<ChatMember>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<User>(e =>
        {
            e.HasKey(u => u.Id);
            e.HasIndex(u => u.Email).IsUnique();
            e.HasIndex(u => u.Username).IsUnique();
            e.Property(u => u.Username).HasMaxLength(32);
            e.Property(u => u.Email).HasMaxLength(256);
            e.Property(u => u.DisplayName).HasMaxLength(128);
        });

        b.Entity<RefreshToken>(e =>
        {
            e.HasKey(r => r.Id);
            e.HasOne(r => r.User)
             .WithMany(u => u.RefreshTokens)
             .HasForeignKey(r => r.UserId)
             .OnDelete(DeleteBehavior.Cascade);
        });

        b.Entity<Chat>(e => e.HasKey(c => c.Id));

        b.Entity<ChatMember>(e =>
        {
            e.HasKey(cm => new { cm.ChatId, cm.UserId });
            e.HasOne(cm => cm.Chat).WithMany(c => c.Members).HasForeignKey(cm => cm.ChatId);
            e.HasOne(cm => cm.User).WithMany(u => u.ChatMembers).HasForeignKey(cm => cm.UserId);
        });
    }
}
