using Microsoft.AspNetCore.Mvc;

namespace Messenger.API.Controllers;

[ApiController]
[Route("api/version")]
public class VersionController : ControllerBase
{
    private readonly IConfiguration _cfg;

    public VersionController(IConfiguration cfg)
    {
        _cfg = cfg;
    }

    [HttpGet]
    public IActionResult GetVersion()
    {
        var version  = _cfg["App:Version"]  ?? "1.0.0";
        var apkUrl   = _cfg["App:ApkUrl"]   ?? "";
        var notes    = _cfg["App:ReleaseNotes"] ?? "";

        return Ok(new
        {
            success = true,
            data    = new
            {
                version,
                apkUrl,
                releaseNotes = notes,
                required     = false   // force update flag
            }
        });
    }
}
