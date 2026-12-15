param(
    [string]$SourceDb = 'turf_booking_db',
    [string]$DbHost = 'localhost',
    [int]$DbPort = 5432,
    [string]$DbUser = 'postgres',
    [string]$DbPassword = 'root'
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$BackupDir = Join-Path $RepoRoot '.local-dev\backups'
New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null

foreach ($p in @('C:\Program Files\PostgreSQL\17\bin', 'C:\Program Files\PostgreSQL\16\bin')) {
    if ((Test-Path $p) -and ($env:PATH -notlike "*$p*")) {
        $env:PATH = "$p;$env:PATH"
    }
}

$env:PGPASSWORD = $DbPassword
$ts = Get-Date -Format 'yyyyMMdd_HHmmss'
$DumpFile = Join-Path $BackupDir "${SourceDb}_${ts}.dump"
$TempVerifyDb = 'turf_backup_verify_db'

Write-Host "[backup-restore] Taking custom-format pg_dump of '$SourceDb' -> $DumpFile" -ForegroundColor Cyan
& pg_dump -h $DbHost -p $DbPort -U $DbUser -F c -f $DumpFile $SourceDb
if ($LASTEXITCODE -ne 0) { throw 'pg_dump failed.' }

$hash = (Get-FileHash -Path $DumpFile -Algorithm SHA256).Hash
"$hash  $(Split-Path $DumpFile -Leaf)" | Set-Content "$DumpFile.sha256"

Write-Host "[backup-restore] Recreating isolated verification database '$TempVerifyDb'..." -ForegroundColor Cyan
& psql -h $DbHost -p $DbPort -U $DbUser -d postgres -c "DROP DATABASE IF EXISTS $TempVerifyDb WITH (FORCE);" | Out-Null
& psql -h $DbHost -p $DbPort -U $DbUser -d postgres -c "CREATE DATABASE $TempVerifyDb;" | Out-Null

try {
    Write-Host "[backup-restore] Restoring dump with pg_restore..." -ForegroundColor Cyan
    & pg_restore -h $DbHost -p $DbPort -U $DbUser -d $TempVerifyDb --no-owner --no-privileges $DumpFile
    if ($LASTEXITCODE -ne 0) { throw 'pg_restore failed.' }

    $tables = @('users', 'turf_owners', 'turf_listings', 'bookings', 'transactions', 'refunds', 'settlements')
    Write-Host '[backup-restore] Verifying row count parity between source and restored DB:' -ForegroundColor Green
    foreach ($t in $tables) {
        $srcCount = (& psql -h $DbHost -p $DbPort -U $DbUser -d $SourceDb -tAc "SELECT count(*) FROM $t").Trim()
        $dstCount = (& psql -h $DbHost -p $DbPort -U $DbUser -d $TempVerifyDb -tAc "SELECT count(*) FROM $t").Trim()
        if ($srcCount -ne $dstCount) {
            throw "Row mismatch on table ${t}: source=$srcCount vs restored=$dstCount"
        }
        Write-Host ("  {0,-18} source={1,-6} restored={2}" -f $t, $srcCount, $dstCount)
    }
    Write-Host "[backup-restore] Backup + Restore verification PASSED (SHA-256: $hash)." -ForegroundColor Green
} finally {
    & psql -h $DbHost -p $DbPort -U $DbUser -d postgres -c "DROP DATABASE IF EXISTS $TempVerifyDb WITH (FORCE);" | Out-Null
}
