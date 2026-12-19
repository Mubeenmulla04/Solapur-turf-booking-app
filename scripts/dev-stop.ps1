$ErrorActionPreference = 'SilentlyContinue'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$StateDir = Join-Path $RepoRoot '.local-dev'

Write-Host '[dev-stop] Stopping Cloudflare tunnel, Spring Boot backend, and Mailpit...' -ForegroundColor Cyan

foreach ($name in @('tunnel', 'backend', 'mailpit')) {
    $pidFile = Join-Path $StateDir "$name.pid"
    if (Test-Path $pidFile) {
        $procId = [int](Get-Content $pidFile)
        if ($procId -gt 0) {
            $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
            if ($proc) {
                $null = & taskkill /PID $procId /T /F 2>$null
                if ($LASTEXITCODE -ne 0) {
                    Stop-Process -Id $procId -Force
                }
                Write-Host " Stopped $name (PID $procId)"
            }
        }
        Remove-Item $pidFile -Force
    }
}

$tunnelUrlFile = Join-Path $StateDir 'tunnel-url.txt'
if (Test-Path $tunnelUrlFile) {
    Remove-Item $tunnelUrlFile -Force
}

Write-Host '[dev-stop] PostgreSQL database volumes and historical data were NOT modified.' -ForegroundColor Green
