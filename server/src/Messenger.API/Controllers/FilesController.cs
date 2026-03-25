using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Messenger.API.Controllers;

[ApiController]
[Route("api/files")]
[Authorize]
public class FilesController : ControllerBase
{
    private readonly IWebHostEnvironment _env;
    private readonly IConfiguration      _cfg;

    private static readonly string[] AllowedImageTypes =
        ["image/jpeg", "image/png", "image/gif", "image/webp"];

    private static readonly string[] AllowedFileTypes =
        ["application/pdf", "application/zip",
         "application/msword",
         "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
         "application/vnd.ms-excel",
         "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
         "text/plain", "audio/mpeg", "audio/ogg", "audio/wav",
         "audio/aac", "audio/mp4", "audio/webm"];

    private const long MaxFileSize = 10 * 1024 * 1024;

    public FilesController(IWebHostEnvironment env, IConfiguration cfg)
    {
        _env = env;
        _cfg = cfg;
    }

    [HttpPost("upload")]
    public async Task<IActionResult> Upload(IFormFile file)
    {
        if (file is null || file.Length == 0)
            return BadRequest(new { success = false, error = "No file provided" });

        if (file.Length > MaxFileSize)
            return BadRequest(new { success = false, error = "File too large (max 10 MB)" });

        var ct = file.ContentType.ToLower();
        var isImage = AllowedImageTypes.Contains(ct);
        var isFile  = AllowedFileTypes.Contains(ct);

        if (!isImage && !isFile)
            return BadRequest(new { success = false, error = "File type not allowed" });

        var uploadsDir = Path.Combine(_env.ContentRootPath, "uploads");
        Directory.CreateDirectory(uploadsDir);

        var ext      = Path.GetExtension(file.FileName).ToLower();
        var fileName = $"{Guid.NewGuid()}{ext}";
        var filePath = Path.Combine(uploadsDir, fileName);

        using (var stream = System.IO.File.Create(filePath))
            await file.CopyToAsync(stream);

        var baseUrl = _cfg["App:BaseUrl"] ?? "";
        var url     = $"{baseUrl}/uploads/{fileName}";

        return Ok(new { success = true, url, fileName, isImage, fileType = ct, originalName = file.FileName, size = file.Length });
    }

    [HttpPost("upload-voice")]
    public async Task<IActionResult> UploadVoice(IFormFile file)
    {
        if (file is null || file.Length == 0)
            return BadRequest(new { success = false, error = "No file" });

        if (file.Length > MaxFileSize)
            return BadRequest(new { success = false, error = "File too large" });

        var uploadsDir = Path.Combine(_env.ContentRootPath, "uploads");
        Directory.CreateDirectory(uploadsDir);

        var fileName = $"voice_{Guid.NewGuid()}.m4a";
        var filePath = Path.Combine(uploadsDir, fileName);

        using (var stream = System.IO.File.Create(filePath))
            await file.CopyToAsync(stream);

        var baseUrl = _cfg["App:BaseUrl"] ?? "";
        var url     = $"{baseUrl}/uploads/{fileName}";

        return Ok(new { success = true, url, fileName });
    }
}
