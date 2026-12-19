param(
    [switch]$Rebuild,
    [switch]$NoTunnel
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$StateDir = Join-Path $RepoRoot '.local-dev'
New-Item -ItemType Directory -Force -Path $StateDir | Out-Null

# Ensure locally installed zero-cost tools and PostgreSQL 17 CLI are in PATH
$ExtraPaths = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\solapur-turf-tools'),
    'C:\Program Files\PostgreSQL\17\bin',
    'C:\Program Files\PostgreSQL\16\bin'
)
foreach ($p in $ExtraPaths) {
    if ((Test-Path $p) -and ($env:PATH -notlike "*$p*")) {
        $env:PATH = "$p;$env:PATH"
    }
}

function Write-Step([string]$msg) {
    Write-Host "[dev-start] $msg" -ForegroundColor Cyan
}

function Load-DotEnv([string]$envPath) {
    if (-not (Test-Path $envPath)) { return }
    Get-Content $envPath | ForEach-Object {
        $line = $_.Trim()
        if (-not $line -or $line.StartsWith('#')) { return }
        $idx = $line.IndexOf('=')
        if ($idx -gt 0) {
            $k = $line.Substring(0, $idx).Trim()
            $v = $line.Substring($idx + 1).Trim()
            [Environment]::SetEnvironmentVariable($k, $v, 'Process')
        }
    }
}

Write-Step 'Checking required software...'
foreach ($cmd in @('java', 'psql', 'mailpit')) {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
        throw "Required command '$cmd' not found on PATH."
    }
}
if (-not $NoTunnel -and -not (Get-Command cloudflared -ErrorAction SilentlyContinue)) {
    throw "cloudflared not found. Install via: winget install --id Cloudflare.cloudflared"
}

$EnvFile = Join-Path $RepoRoot 'deploy\.env'
$EnvExample = Join-Path $RepoRoot 'deploy\.env.example'
if (-not (Test-Path $EnvFile)) {
    Copy-Item $EnvExample $EnvFile
    Write-Step "Created deploy/.env from deploy/.env.example (synthetic dev defaults)."
}
Load-DotEnv $EnvFile

# Guard against live Razorpay or Production Cashfree keys in local dev
if ($env:RAZORPAY_KEY_ID -and $env:RAZORPAY_KEY_ID.StartsWith('rzp_live_')) {
    throw 'Refusing to start dev environment with live Razorpay credentials (rzp_live_*).'
}
if ($env:CASHFREE_ENVIRONMENT -and ($env:CASHFREE_ENVIRONMENT.ToUpper() -eq 'PRODUCTION' -or $env:CASHFREE_ENVIRONMENT.ToUpper() -eq 'PROD')) {
    throw 'Refusing to start dev environment with Cashfree PRODUCTION credentials.'
}

# Start Windows PostgreSQL service if installed and stopped
$pgSvc = Get-Service -Name 'postgresql-x64-*' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($pgSvc -and $pgSvc.Status -ne 'Running') {
    Write-Step "Starting Windows service $($pgSvc.Name)..."
    Start-Service $pgSvc.Name
}

$DbHost = if ($env:PGHOST) { $env:PGHOST } else { 'localhost' }
$DbPort = if ($env:POSTGRES_PORT) { $env:POSTGRES_PORT } else { '5432' }
$DbUser = if ($env:DB_USERNAME) { $env:DB_USERNAME } else { 'postgres' }
$DbPass = if ($env:DB_PASSWORD) { $env:DB_PASSWORD } else { 'root' }
$DbName = if ($env:POSTGRES_DB) { $env:POSTGRES_DB } else { 'turf_dev_db' }
$env:PGPASSWORD = $DbPass

Write-Step "Verifying PostgreSQL readiness on ${DbHost}:${DbPort}..."
$ready = $false
for ($i = 0; $i -lt 15; $i++) {
    & psql -h $DbHost -p $DbPort -U $DbUser -d postgres -c 'SELECT 1;' 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $ready = $true; break }
    Start-Sleep -Seconds 1
}
if (-not $ready) {
    throw "PostgreSQL is not reachable at ${DbHost}:${DbPort}."
}

$exists = ((& psql -h $DbHost -p $DbPort -U $DbUser -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='$DbName'") | Out-String).Trim()
if ($exists -ne '1') {
    Write-Step "Creating local development database '$DbName'..."
    & psql -h $DbHost -p $DbPort -U $DbUser -d postgres -c "CREATE DATABASE $DbName;" | Out-Null
}

# Start Mailpit bound strictly to loopback (SMTP 1025, UI 8025)
$mailpitPidFile = Join-Path $StateDir 'mailpit.pid'
$mailpitRunning = $false
if (Test-Path $mailpitPidFile) {
    $mpPid = [int](Get-Content $mailpitPidFile -ErrorAction SilentlyContinue)
    if ($mpPid -and (Get-Process -Id $mpPid -ErrorAction SilentlyContinue)) {
        $mailpitRunning = $true
    }
}
if (-not $mailpitRunning) {
    Write-Step 'Starting Mailpit on 127.0.0.1:1025 (SMTP) and 127.0.0.1:8025 (Web UI)...'
    $mpOut = Join-Path $StateDir 'mailpit.log'
    $mpErr = Join-Path $StateDir 'mailpit.err.log'
    $mpProc = Start-Process -FilePath 'mailpit' `
        -ArgumentList '--smtp', '127.0.0.1:1025', '--listen', '127.0.0.1:8025' `
        -RedirectStandardOutput $mpOut -RedirectStandardError $mpErr `
        -WindowStyle Hidden -PassThru
    $mpProc.Id | Set-Content $mailpitPidFile
}

# Build Spring Boot JAR if missing or -Rebuild specified
$BackendDir = Join-Path $RepoRoot 'backend-springboot'
$JarPath = Join-Path $BackendDir 'target\solapur-turf-backend-0.0.1-SNAPSHOT.jar'
if ($Rebuild -or -not (Test-Path $JarPath)) {
    Write-Step 'Packaging Spring Boot JAR (skipTests; run mvn verify separately)...'
    Push-Location $BackendDir
    try {
        & .\mvnw.cmd -B -q -DskipTests package
        if ($LASTEXITCODE -ne 0) { throw 'Maven package failed.' }
    } finally {
        Pop-Location
    }
}

# Start Spring Boot backend
$backendPidFile = Join-Path $StateDir 'backend.pid'
if (Test-Path $backendPidFile) {
    $oldPid = [int](Get-Content $backendPidFile -ErrorAction SilentlyContinue)
    if ($oldPid -and (Get-Process -Id $oldPid -ErrorAction SilentlyContinue)) {
        Write-Step "Stopping existing backend PID $oldPid..."
        Stop-Process -Id $oldPid -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
}

$env:SPRING_PROFILES_ACTIVE = 'dev'
$env:DB_URL = "jdbc:postgresql://${DbHost}:${DbPort}/${DbName}"
$env:DB_USERNAME = $DbUser
$env:DB_PASSWORD = $DbPass
$env:FLYWAY_ENABLED = 'true'
$env:DDL_AUTO = 'validate'
$env:SEED_DEMO_DATA = 'true'
$env:APP_SEED_DEMO_DATA = 'true'
$env:TEST_ENDPOINTS_ENABLED = 'false'
$env:CLOUDFLARE_TUNNEL_ACTIVE = if ($NoTunnel) { 'false' } else { 'true' }
$env:UPLOAD_DIR = Join-Path $BackendDir 'uploads'
$env:BACKUP_LOCAL_DIR = Join-Path $StateDir 'backups'
New-Item -ItemType Directory -Force -Path $env:UPLOAD_DIR, $env:BACKUP_LOCAL_DIR | Out-Null

$beLog = Join-Path $StateDir 'backend.log'
$beErr = Join-Path $StateDir 'backend.err.log'
Write-Step 'Starting Spring Boot backend (profile=dev, Flyway enabled)...'
$beProc = Start-Process -FilePath 'java' `
    -ArgumentList '-jar', "`"$JarPath`"" `
    -WorkingDirectory $BackendDir `
    -RedirectStandardOutput $beLog -RedirectStandardError $beErr `
    -WindowStyle Hidden -PassThru
$beProc.Id | Set-Content $backendPidFile

$ServerPort = if ($env:SERVER_PORT) { $env:SERVER_PORT } else { '8080' }
$HealthUrl = "http://127.0.0.1:${ServerPort}/api/health"
Write-Step "Waiting for backend health at $HealthUrl ..."
$beHealthy = $false
for ($i = 0; $i -lt 60; $i++) {
    if ($beProc.HasExited) {
        Write-Host '--- backend.err.log ---' -ForegroundColor Red
        Get-Content $beErr -Tail 40 -ErrorAction SilentlyContinue
        Get-Content $beLog -Tail 40 -ErrorAction SilentlyContinue
        throw "Backend exited prematurely with code $($beProc.ExitCode)."
    }
    try {
        $resp = Invoke-RestMethod -Uri $HealthUrl -TimeoutSec 2 -ErrorAction Stop
        if ($resp.status -eq 'UP' -or $resp.data.status -eq 'UP' -or $resp.success -eq $true) {
            $beHealthy = $true
            break
        }
    } catch { }
    Start-Sleep -Seconds 2
}
if (-not $beHealthy) {
    Get-Content $beLog -Tail 40 -ErrorAction SilentlyContinue
    throw "Backend did not become healthy at $HealthUrl within 120s."
}
$listenPid = (Get-NetTCPConnection -LocalPort ([int]$ServerPort) -State Listen -ErrorAction SilentlyContinue |
    Select-Object -First 1 -ExpandProperty OwningProcess)
if ($listenPid -and $listenPid -gt 0) {
    $listenPid | Set-Content $backendPidFile
}
Write-Step 'Backend is UP and healthy!'

$TunnelUrl = ''
if (-not $NoTunnel) {
    & (Join-Path $PSScriptRoot 'tunnel-start.ps1') -Port $ServerPort -Quiet
    $urlFile = Join-Path $StateDir 'tunnel-url.txt'
    if (Test-Path $urlFile) {
        $TunnelUrl = (Get-Content $urlFile -Raw).Trim()
    }
}

Write-Host ''
Write-Host '======================================================================' -ForegroundColor Green
Write-Host ' Solapur Turf Booking App - Local & Remote Demo Stack READY' -ForegroundColor Green
Write-Host '======================================================================' -ForegroundColor Green
Write-Host " Local Backend API : http://127.0.0.1:${ServerPort}/api"
Write-Host " Swagger / OpenAPI : http://127.0.0.1:${ServerPort}/swagger-ui/index.html"
Write-Host ' Mailpit Web UI    : http://127.0.0.1:8025'
Write-Host " PostgreSQL DB     : ${DbHost}:${DbPort}/${DbName} (loopback only)"
if ($TunnelUrl) {
    Write-Host " Cloudflare HTTPS  : $TunnelUrl" -ForegroundColor Yellow
    Write-Host " Demo API Base URL : ${TunnelUrl}/api" -ForegroundColor Yellow
    Write-Host " Razorpay Webhook  : ${TunnelUrl}/api/payments/webhook" -ForegroundColor Yellow
    Write-Host ''
    Write-Host ' Build Demo APK    : .\scripts\build-demo-apk.ps1'
}
Write-Host ' Stop Stack Safely : .\scripts\dev-stop.ps1'
Write-Host '======================================================================' -ForegroundColor Green
