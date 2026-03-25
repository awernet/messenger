using Messenger.Infrastructure.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using System.Security.Claims;

namespace Messenger.API.Controllers;

[ApiController]
[Route("api/push")]
[Authorize]
public class PushController : ControllerBase
{
    private readonly IRedisService _redis;

    public PushController(IRedisService redis) => _redis = redis;

    private Guid Me => Guid.Parse(
        User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpPost("token")]
    public async Task<IActionResult> RegisterToken([FromBody] RegisterTokenRequest req)
    {
        if (string.IsNullOrEmpty(req.Token))
            return BadRequest(new { success = false, error = "Token required" });
        await _redis.SetAsync($"push:{Me}", req.Token, TimeSpan.FromDays(30));
        return Ok(new { success = true });
    }

    [HttpDelete("token")]
    public async Task<IActionResult> RemoveToken()
    {
        await _redis.DeleteAsync($"push:{Me}");
        return Ok(new { success = true });
    }

    [HttpPost("background")]
    public async Task<IActionResult> SetBackground([FromBody] BackgroundRequest req)
    {
        if (req.IsBackground)
        {
            await _redis.SetAsync($"push_bg:{Me}", "1", TimeSpan.FromHours(8));
            // Clear rate limits so first message after backgrounding triggers push
            var keys = await _redis.GetKeysAsync($"push_sent:{Me}:*");
            foreach (var key in keys)
                await _redis.DeleteAsync(key);
        }
        else
        {
            await _redis.DeleteAsync($"push_bg:{Me}");
        }
        return Ok(new { success = true });
    }
}

public record RegisterTokenRequest(string Token);
public record BackgroundRequest(bool IsBackground);
