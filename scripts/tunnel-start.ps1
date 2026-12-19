param(
    [int]$Port = 8080,
    [switch]$Quiet
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$StateDir = Join-Path $RepoRoot '.local-dev'
New-Item -ItemType Directory -Force -Path $StateDir | Out-Null

$ExtraPath = Join-Path $env:LOCALAPPDATA 'Programs\solapur-turf-tools'
if ((Test-Path $ExtraPath) -and ($env:PATH -notlike "*$ExtraPath*")) {
    $env:PATH = "$ExtraPath;$env:PATH"
}

if (-not (Get-Command cloudflared -ErrorAction SilentlyContinue)) {
    throw 'cloudflared is not installed. Run: winget install --id Cloudflare.cloudflared'
}

$HealthUrl = "http://127.0.0.1:${Port}/api/health"
try {
    $health = Invoke-RestMethod -Uri $HealthUrl -TimeoutSec 4 -ErrorAction Stop
    if ($health.status -ne 'UP' -and -not $health.success -and $health.data.status -ne 'UP') {
        throw "Unexpected health response from $HealthUrl"
    }
} catch {
    throw "Backend is not healthy at $HealthUrl. Start backend first via .\scripts\dev-start.ps1."
}

$tunnelPidFile = Join-Path $StateDir 'tunnel.pid'
if (Test-Path $tunnelPidFile) {
    $oldPid = [int](Get-Content $tunnelPidFile -ErrorAction SilentlyContinue)
    if ($oldPid -and (Get-Process -Id $oldPid -ErrorAction SilentlyContinue)) {
        Stop-Process -Id $oldPid -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 1
    }
}

$cfOut = Join-Path $StateDir 'cloudflared.log'
$cfErr = Join-Path $StateDir 'cloudflared.err.log'
Remove-Item $cfOut, $cfErr -Force -ErrorAction SilentlyContinue

if (-not $Quiet) {
    Write-Host "[tunnel-start] Launching Cloudflare Quick Tunnel for http://127.0.0.1:${Port}..." -ForegroundColor Cyan
}

$proc = Start-Process -FilePath 'cloudflared' `
    -ArgumentList 'tunnel', '--no-autoupdate', '--url', "http://127.0.0.1:${Port}" `
    -RedirectStandardOutput $cfOut -RedirectStandardError $cfErr `
    -WindowStyle Hidden -PassThru
$proc.Id | Set-Content $tunnelPidFile

$TunnelUrl = $null
for ($i = 0; $i -lt 30; $i++) {
    if ($proc.HasExited) {
        $null = $proc.WaitForExit(1000)
        $errTail = (Get-Content $cfErr -Tail 25 -ErrorAction SilentlyContinue) -join "`n"
        if ($errTail) { Write-Host $errTail -ForegroundColor Yellow }
        Remove-Item $tunnelPidFile -Force -ErrorAction SilentlyContinue
        if ($errTail -match '429|Tunnelstore request failed') {
            throw "Cloudflare Quick Tunnel provisioning is temporarily rate-limited (HTTP 429). Wait a few minutes and run '.\scripts\tunnel-start.ps1', or use '.\scripts\dev-start.ps1 -NoTunnel' for local testing (run '.\scripts\dev-stop.ps1' to stop running local services)."
        }
        throw "cloudflared exited unexpectedly with code $($proc.ExitCode)."
    }
    $combined = ''
    if (Test-Path $cfOut) { $combined += (Get-Content $cfOut -Raw -ErrorAction SilentlyContinue) }
    if (Test-Path $cfErr) { $combined += (Get-Content $cfErr -Raw -ErrorAction SilentlyContinue) }
    if ($combined -match '(https://[a-zA-Z0-9-]+\.trycloudflare\.com)') {
        $TunnelUrl = $matches[1]
        break
    }
    Start-Sleep -Seconds 1
}

if (-not $TunnelUrl) {
    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
    Get-Content $cfErr -Tail 25 -ErrorAction SilentlyContinue
    throw 'Could not detect https://*.trycloudflare.com URL from cloudflared output within 30s.'
}

# Wait until cloudflared finishes registering an edge connection before querying DNS
$tunnelHost = ([Uri]$TunnelUrl).Host
for ($r = 0; $r -lt 12; $r++) {
    $errText = if (Test-Path $cfErr) { Get-Content $cfErr -Raw -ErrorAction SilentlyContinue } else { '' }
    if ($errText -match 'Registered tunnel connection') {
        $dnsOk = Resolve-DnsName -Name $tunnelHost -Server 1.1.1.1 -Type A -ErrorAction SilentlyContinue
        if ($dnsOk) { break }
    }
    Start-Sleep -Seconds 1
}
& ipconfig /flushdns 2>$null | Out-Null

# Verify remote HTTPS endpoint reaches local backend cleanly
$remoteVerified = $false
$edgeIp = $null
for ($j = 0; $j -lt 15; $j++) {
    try {
        $remoteResp = Invoke-RestMethod -Uri "${TunnelUrl}/api/health" -TimeoutSec 5 -ErrorAction Stop
        if ($remoteResp.status -eq 'UP' -or $remoteResp.success -eq $true -or $remoteResp.data.status -eq 'UP') {
            $remoteVerified = $true
            break
        }
    } catch {
        # Fallback check via 1.1.1.1 authoritative Cloudflare DNS if local ISP resolver is slow to propagate
        $cfRec = Resolve-DnsName -Name $tunnelHost -Server 1.1.1.1 -Type A -ErrorAction SilentlyContinue |
            Where-Object { $_.QueryType -eq 'A' } | Select-Object -First 1
        if ($cfRec) {
            $edgeIp = $cfRec.IPAddress
            if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
                $cfOutBody = & curl.exe -sS --max-time 6 --resolve "${tunnelHost}:443:${edgeIp}" "${TunnelUrl}/api/health" 2>$null
                if ($LASTEXITCODE -eq 0 -and ($cfOutBody -match '"status"\s*:\s*"UP"')) {
                    $remoteVerified = $true
                    break
                }
            }
        }
        & ipconfig /flushdns 2>$null | Out-Null
    }
    Start-Sleep -Seconds 2
}

$TunnelUrl | Set-Content (Join-Path $StateDir 'tunnel-url.txt') -NoNewline
$configJson = @{
    tunnelUrl = $TunnelUrl
    apiBaseUrl = "${TunnelUrl}/api"
    webhookUrl = "${TunnelUrl}/api/payments/webhook"
    verifiedRemoteHealth = $remoteVerified
    pid = $proc.Id
    startedAt = (Get-Date).ToString('o')
} | ConvertTo-Json -Depth 3
$configJson | Set-Content (Join-Path $StateDir 'demo-config.json')

if (-not $Quiet) {
    Write-Host "[tunnel-start] Quick Tunnel URL: $TunnelUrl (Remote Health Verified: $remoteVerified)" -ForegroundColor Green
    Write-Host "[tunnel-start] Saved to .local-dev/tunnel-url.txt & .local-dev/demo-config.json"
}
