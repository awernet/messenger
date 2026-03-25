param(
    [string] $Mode = "release"
)

$ErrorActionPreference = "Stop"
$ScriptRoot = $PSScriptRoot
$StartTime  = Get-Date
$MobileDir  = Join-Path $ScriptRoot "mobile"
$DistDir    = Join-Path $ScriptRoot "dist"

function Info ($m) { Write-Host "  $m"     -ForegroundColor Cyan  }
function Ok   ($m) { Write-Host "  OK $m"  -ForegroundColor Green }
function Fail ($m) { Write-Host "  ERR $m" -ForegroundColor Red; exit 1 }
function Step ($n, $m) { Write-Host "`n[$n] $m" -ForegroundColor White }

Write-Host ""
Write-Host "== Messenger Android Build ==" -ForegroundColor Cyan
Write-Host "   Mode : $Mode"
Write-Host "   Dir  : $MobileDir"
Write-Host ""

# STEP 1 - Check Flutter
Step "1/4" "Checking Flutter"

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Fail "Flutter not found. Install from https://docs.flutter.dev/get-started/install/windows/mobile"
}
$flutterVer = flutter --version 2>&1 | Select-Object -First 1
Ok "Flutter: $flutterVer"

if (-not (Test-Path $MobileDir)) { Fail "mobile/ folder not found" }

# STEP 2 - Get packages
Step "2/4" "Getting packages"
Push-Location $MobileDir
    Info "flutter pub get..."
    $prev = $ErrorActionPreference; $ErrorActionPreference = "SilentlyContinue"
    flutter pub get 2>&1 | Out-Null
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0) { Pop-Location; Fail "flutter pub get failed" }
Pop-Location
Ok "Packages ready"

# STEP 3 - Build APK
Step "3/4" "Building $Mode APK"
Info "This takes 3-10 min on first run (Gradle download)..."

Push-Location $MobileDir
    $prev = $ErrorActionPreference; $ErrorActionPreference = "SilentlyContinue"
    if ($Mode -eq "release") {
        flutter build apk --release --no-tree-shake-icons 2>&1
    } else {
        flutter build apk --debug 2>&1
    }
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if ($code -ne 0) { Pop-Location; Fail "flutter build apk failed (code $code)" }
Pop-Location
Ok "Build complete"

# STEP 4 - Copy APK to dist/
Step "4/4" "Copying APK"

if (-not (Test-Path $DistDir)) { New-Item -Path $DistDir -ItemType Directory -Force | Out-Null }

if ($Mode -eq "release") {
    $src  = Join-Path $MobileDir "build\app\outputs\flutter-apk\app-release.apk"
    $dest = Join-Path $DistDir   "messenger-release.apk"
} else {
    $src  = Join-Path $MobileDir "build\app\outputs\flutter-apk\app-debug.apk"
    $dest = Join-Path $DistDir   "messenger-debug.apk"
}

if (-not (Test-Path $src)) { Fail "APK not found at: $src" }
Copy-Item $src $dest -Force
$size = [math]::Round((Get-Item $dest).Length / 1MB, 1)
Ok "APK: dist\$(Split-Path $dest -Leaf) ($size MB)"

$Secs = [int]((Get-Date) - $StartTime).TotalSeconds
Write-Host ""
Write-Host "== Done in ${Secs}s ==" -ForegroundColor Green
Write-Host "   APK: dist\$(Split-Path $dest -Leaf)"
Write-Host ""
Write-Host "   Install via USB:"
Write-Host "   adb install dist\$(Split-Path $dest -Leaf)"
Write-Host ""
Write-Host "   Or transfer APK to phone and install manually."
Write-Host ""
