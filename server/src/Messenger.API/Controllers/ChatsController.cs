using Messenger.ChatService;
using Messenger.Shared.DTOs;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using System.Security.Claims;

namespace Messenger.API.Controllers;

[ApiController]
[Route("api/chats")]
[Authorize]
public class ChatsController(IChatService chatService) : ControllerBase
{
    private Guid Me => Guid.Parse(
        User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet]
    public async Task<IActionResult> GetMyChats()
    {
        var result = await chatService.GetUserChatsAsync(Me);
        return Ok(result);
    }

    [HttpPost("direct")]
    public async Task<IActionResult> CreateDirect([FromBody] CreateDirectChatRequest req)
    {
        var result = await chatService.CreateDirectChatAsync(Me, req.TargetUserId);
        return result.Success ? Ok(result) : BadRequest(result);
    }

    [HttpGet("{chatId:guid}/messages")]
    public async Task<IActionResult> GetMessages(
        Guid chatId,
        [FromQuery] int limit = 50,
        [FromQuery] DateTime? before = null)
    {
        var result = await chatService.GetMessagesAsync(chatId, Me, limit, before);
        return result.Success ? Ok(result) : Forbid();
    }

    [HttpPost("{chatId:guid}/messages/{messageId:guid}/read")]
    public async Task<IActionResult> MarkRead(Guid chatId, Guid messageId)
    {
        var result = await chatService.MarkReadAsync(chatId, messageId, Me);
        return result.Success ? Ok(result) : Forbid();
    }

    [HttpDelete("{chatId:guid}/messages")]
    public async Task<IActionResult> ClearHistory(Guid chatId)
    {
        if (!await chatService.IsMemberAsync(chatId, Me))
            return Forbid();
        await chatService.ClearHistoryAsync(chatId);
        return Ok(new { success = true });
    }

    [HttpDelete("{chatId:guid}")]
    public async Task<IActionResult> DeleteChat(Guid chatId)
    {
        if (!await chatService.IsMemberAsync(chatId, Me))
            return Forbid();
        await chatService.DeleteChatAsync(chatId, Me);
        return Ok(new { success = true });
    }
}
