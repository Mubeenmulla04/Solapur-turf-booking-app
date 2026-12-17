param(
    [string]$ApiUrl,
    [string]$RazorpayKeyId,
    [switch]$Release,
    [switch]$AllowLocal
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$StateDir = Join-Path $RepoRoot '.local-dev'
$FlutterDir = Join-Path $RepoRoot 'solapur_turf_app'

if (-not $ApiUrl) {
    $urlFile = Join-Path $StateDir 'tunnel-url.txt'
    if (Test-Path $urlFile) {
        $ApiUrl = (Get-Content $urlFile -Raw).Trim()
    } elseif ($AllowLocal) {
        $ApiUrl = 'http://10.0.2.2:8080/api'
    } else {
        throw 'No active Cloudflare Quick Tunnel URL found in .local-dev/tunnel-url.txt. Run .\scripts\dev-start.ps1 first or pass -ApiUrl.'
    }
}

$trimmed = $ApiUrl.TrimEnd('/')
if (-not $trimmed.EndsWith('/api')) {
    $trimmed = "$trimmed/api"
}

if (-not $RazorpayKeyId) {
    $EnvFile = Join-Path $RepoRoot 'deploy\.env'
    if (Test-Path $EnvFile) {
        $line = Get-Content $EnvFile | Where-Object { $_ -match '^\s*RAZORPAY_KEY_ID=' } | Select-Object -First 1
        if ($line) { $RazorpayKeyId = $line.Split('=', 2)[1].Trim() }
    }
}
if (-not $RazorpayKeyId) {
    $RazorpayKeyId = 'rzp_test_1DP5mmOlF5G5ag'
}
if ($RazorpayKeyId.StartsWith('rzp_live_')) {
    throw 'Refusing to embed live Razorpay key into demo APK.'
}

$modeFlag = if ($Release) { '--release' } else { '--debug' }
$modeName = if ($Release) { 'release' } else { 'debug' }
$enableLogging = if ($Release) { 'false' } else { 'true' }

Write-Host "[build-demo-apk] Building Android $modeName APK with API_BASE_URL=$trimmed ..." -ForegroundColor Cyan
Push-Location $FlutterDir
try {
    & flutter build apk $modeFlag `
        --dart-define="API_BASE_URL=$trimmed" `
        --dart-define="RAZORPAY_KEY_ID=$RazorpayKeyId" `
        --dart-define="ENABLE_LOGGING=$enableLogging"
    if ($LASTEXITCODE -ne 0) {
        throw 'Flutter APK build failed.'
    }
} finally {
    Pop-Location
}

$ApkPath = Join-Path $FlutterDir "build\app\outputs\flutter-apk\app-$modeName.apk"
if (-not (Test-Path $ApkPath)) {
    throw "Expected APK not found at $ApkPath"
}

$fileInfo = Get-Item $ApkPath
$hash = (Get-FileHash -Path $ApkPath -Algorithm SHA256).Hash
$sizeMb = [Math]::Round($fileInfo.Length / 1MB, 2)

Write-Host ''
Write-Host '======================================================================' -ForegroundColor Green
Write-Host ' Demo APK Built Successfully' -ForegroundColor Green
Write-Host '======================================================================' -ForegroundColor Green
Write-Host " File     : $ApkPath"
Write-Host " Size     : ${sizeMb} MB"
Write-Host " SHA-256  : $hash"
Write-Host " Endpoint : $trimmed"
Write-Host " Install  : adb install -r `"$ApkPath`""
Write-Host '======================================================================' -ForegroundColor Green
