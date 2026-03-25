param(
    [Parameter(Mandatory)][string] $Server,
    [string] $User      = "root",
    [string] $KeyFile   = "",
    [string] $RemoteDir = "/opt/messenger",
    [switch] $UpdateOnly
)

$ErrorActionPreference = "Stop"
$ScriptRoot = $PSScriptRoot
$StartTime  = Get-Date

function Info ($m) { Write-Host "  $m"     -ForegroundColor Cyan  }
function Ok   ($m) { Write-Host "  OK $m"  -ForegroundColor Green }
function Warn ($m) { Write-Host "  !! $m"  -ForegroundColor Yellow}
function Fail ($m) { Write-Host "  ERR $m" -ForegroundColor Red; exit 1 }
function Step ($n, $m) { Write-Host "`n[$n] $m" -ForegroundColor White }

Write-Host ""
Write-Host "== Messenger Deploy ==" -ForegroundColor Cyan
Write-Host "   Server : $User@$Server"
Write-Host "   Dir    : $RemoteDir"
Write-Host "   Mode   : $(if ($UpdateOnly) { 'Update only' } else { 'Full deploy' })"
Write-Host ""

$SshOpts = @("-o","StrictHostKeyChecking=no","-o","ConnectTimeout=20","-o","BatchMode=yes")
if ($KeyFile -ne "") { $SshOpts += @("-i", $KeyFile) }
$Target = "$User@$Server"

function Run-Ssh([string]$Cmd) {
    $out = & ssh @SshOpts $Target $Cmd 2>$null
    if ($LASTEXITCODE -ne 0) { Fail "SSH failed (code $LASTEXITCODE)" }
    return $out
}

function Run-Ssh-Silent([string]$Cmd) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "SilentlyContinue"
    $out = & ssh @SshOpts $Target $Cmd 2>$null
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0) { Fail "SSH failed (code $code)" }
    return $out
}

function Run-Scp([string]$Local, [string]$Remote, [switch]$Recurse) {
    if ($Recurse) { & scp @SshOpts -r $Local "${Target}:${Remote}" 2>$null }
    else          { & scp @SshOpts    $Local "${Target}:${Remote}" 2>$null }
    if ($LASTEXITCODE -ne 0) { Fail "SCP failed: $Local -> $Remote" }
}

# STEP 1 - Check tools
Step "1/5" "Checking tools"
foreach ($tool in @("node","npm","ssh","scp")) {
    if (Get-Command $tool -ErrorAction SilentlyContinue) { Ok $tool }
    else { Fail "$tool not found" }
}
Run-Ssh "echo connected" | Out-Null
Ok "SSH connection OK"
$dockerVer = Run-Ssh "docker --version"
Ok "Docker: $dockerVer"

# STEP 2 - Build React client (only this stays on Windows)
Step "2/5" "Building React client"
$ClientDir = Join-Path $ScriptRoot "client"
Push-Location $ClientDir
    $ErrorActionPreference = "SilentlyContinue"
    cmd /c "npm install --silent"
    cmd /c "npm run build"
    $ErrorActionPreference = "Stop"
    if (-not (Test-Path "dist\index.html")) { Pop-Location; Fail "React build failed - dist/index.html not found" }
Pop-Location
Ok "React built -> client/dist/"

# STEP 3 - Copy ALL source files to server (Docker will build .NET there)
Step "3/5" "Copying files to server"
Run-Ssh "sudo mkdir -p $RemoteDir && sudo chown ${User}:${User} $RemoteDir && mkdir -p $RemoteDir/logs $RemoteDir/backups $RemoteDir/scripts"

Info "Copying server source..."
Run-Scp "$ScriptRoot\server" "$RemoteDir/" -Recurse
Ok "Server source copied"

    Info "Copying web client source..."
    Run-Ssh "mkdir -p $RemoteDir/client"
    Run-Scp "$ClientDir\src"               "$RemoteDir/client/" -Recurse
    Run-Scp "$ClientDir\package.json"      "$RemoteDir/client/"
    Run-Scp "$ClientDir\index.html"        "$RemoteDir/client/"
    Run-Scp "$ClientDir\vite.config.ts"    "$RemoteDir/client/"
    Run-Scp "$ClientDir\tsconfig.json"     "$RemoteDir/client/"
    Run-Scp "$ClientDir\tsconfig.node.json" "$RemoteDir/client/"
    Run-Scp "$ClientDir\tailwind.config.js" "$RemoteDir/client/"
    Run-Scp "$ClientDir\postcss.config.js"  "$RemoteDir/client/"
    Run-Scp "$ClientDir\Dockerfile"        "$RemoteDir/client/"
    Run-Scp "$ClientDir\nginx.conf"        "$RemoteDir/client/"
    Ok "Web client copied"
Ok "Web client copied"

Info "Copying docker-compose and scripts..."
Run-Scp "$ScriptRoot\docker-compose.yml" "$RemoteDir/"
Run-Scp "$ScriptRoot\server\scripts"     "$RemoteDir/" -Recurse
Run-Ssh "chmod +x $RemoteDir/scripts/*.sh 2>/dev/null || true"
Ok "Configs copied"

$HasCfg = Run-Ssh "test -f $RemoteDir/server/src/Messenger.API/appsettings.Production.json && echo yes || echo no"
if ($HasCfg.Trim() -eq "no") {
    $CfgSrc = Join-Path $ScriptRoot "server\src\Messenger.API\appsettings.Production.json"
    if (Test-Path $CfgSrc) {
        Run-Scp $CfgSrc "$RemoteDir/server/src/Messenger.API/"
        Warn "Fill in secrets: $RemoteDir/server/src/Messenger.API/appsettings.Production.json"
    }
} else {
    Ok "appsettings.Production.json exists - skipping"
}

# STEP 4 - Build and start Docker on server
Step "4/5" "Building and starting Docker on server"
Info "Docker will build .NET API on the server..."

if ($UpdateOnly) {
    Run-Ssh-Silent "cd $RemoteDir && docker compose up -d --build --no-deps api web"
} else {
    Run-Ssh-Silent "cd $RemoteDir && docker compose up -d --build"
}
Ok "Docker containers started"

# STEP 5 - Health check
Step "5/5" "Health check"
Info "Waiting for API..."
$Ready = $false
for ($i = 1; $i -le 8; $i++) {
    Start-Sleep -Seconds 15
    $h = Run-Ssh "curl -sf http://localhost:8080/health 2>/dev/null || echo ''"
    if ($h -match "healthy") { $Ready = $true; break }
    Info "  Attempt $i/8..."
}

if ($Ready) { Ok "API is up: $h" }
else {
    Warn "API not responding yet. Logs:"
    Write-Host (Run-Ssh "cd $RemoteDir && docker compose logs api --tail=40") -ForegroundColor Gray
}

$web = Run-Ssh "curl -sf -o /dev/null -w '%{http_code}' http://localhost:80 2>/dev/null || echo 000"
if ($web.Trim() -eq "200") { Ok "Web: HTTP 200" } else { Warn "Web: HTTP $($web.Trim())" }

$Secs = [int]((Get-Date) - $StartTime).TotalSeconds
Write-Host ""
Write-Host "== Done in ${Secs}s ==" -ForegroundColor Green
Write-Host "   Web     : http://$Server"
Write-Host "   Swagger : http://$Server`:8080/swagger"
Write-Host ""
