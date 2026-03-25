using Messenger.Shared.DTOs;
using Messenger.UserService;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using System.Security.Claims;

namespace Messenger.API.Controllers;

[ApiController]
[Route("api/users")]
[Authorize]
public class UsersController(IUserService userService) : ControllerBase
{
    private Guid CurrentUserId =>
        Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)
                   ?? User.FindFirstValue("sub")!);

    [HttpGet("me")]
    public async Task<IActionResult> Me()
    {
        var user = await userService.GetByIdAsync(CurrentUserId);
        return user is null ? NotFound() : Ok(new ApiResponse<UserDto>(true, user, null));
    }

    [HttpGet("{id:guid}")]
    public async Task<IActionResult> GetById(Guid id)
    {
        var user = await userService.GetByIdAsync(id);
        return user is null ? NotFound() : Ok(new ApiResponse<UserDto>(true, user, null));
    }

    [HttpGet("@{username}")]
    public async Task<IActionResult> GetByUsername(string username)
    {
        var user = await userService.GetByUsernameAsync(username);
        return user is null ? NotFound() : Ok(new ApiResponse<UserDto>(true, user, null));
    }

    [HttpGet("search")]
    public async Task<IActionResult> Search([FromQuery] string q, [FromQuery] int page = 1, [FromQuery] int pageSize = 20)
    {
        if (string.IsNullOrWhiteSpace(q) || q.Length < 2)
            return BadRequest("Query must be at least 2 characters");

        var result = await userService.SearchAsync(q, page, Math.Min(pageSize, 50));
        return Ok(new ApiResponse<PagedResult<UserDto>>(true, result, null));
    }

    [HttpPut("me")]
    public async Task<IActionResult> UpdateProfile([FromBody] UpdateProfileRequest req)
    {
        var result = await userService.UpdateProfileAsync(CurrentUserId, req);
        return result.Success ? Ok(result) : BadRequest(result);
    }

    [HttpPost("reindex")]
    [AllowAnonymous]
    public async Task<IActionResult> Reindex()
    {
        var users = await userService.GetAllAsync();
        foreach (var user in users)
            await userService.IndexUserAsync(user);
        return Ok(new { success = true, count = users.Count });
    }
}