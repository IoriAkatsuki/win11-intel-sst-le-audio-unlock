<#
.SYNOPSIS
  Exports all installed Intel Smart Sound Technology (SST) OEM driver packages as a rollback backup.
.PARAMETER BackupDir
  Destination folder for exported OEM driver packages.
#>
param(
    [string]$BackupDir = "$PSScriptRoot\..\backup_intel_sst_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
)

$ErrorActionPreference = 'Stop'
$resolvedBackup = [System.IO.Path]::GetFullPath($BackupDir)
New-Item -ItemType Directory -Force -Path $resolvedBackup | Out-Null

Write-Host "Scanning installed Intel SST driver packages..." -ForegroundColor Cyan
$enumOut = pnputil /enum-drivers
$blocks = ($enumOut -join "`n") -split "`r?`n`r?`n"

$targets = foreach ($b in $blocks) {
    if ($b -match 'intcaudiobus|intcoed|intcbtle|intcbtau|intcusb|intcsdwbus|intcdmic|intcsst') {
        $pub = if ($b -match 'Published Name:\s*(\S+)') { $Matches[1] } else { $null }
        $orig = if ($b -match 'Original Name:\s*(\S+)') { $Matches[1] } else { $null }
        $ver = if ($b -match 'Driver Version:\s*(.+)') { $Matches[1].Trim() } else { '' }
        if ($pub) {
            [PSCustomObject]@{ PublishedName = $pub; OriginalName = $orig; Version = $ver }
        }
    }
}

if (-not $targets) {
    Write-Warning 'No Intel SST OEM driver packages found.'
    exit 1
}

$targets | Format-Table -AutoSize

foreach ($t in $targets) {
    Write-Host "Exporting $($t.PublishedName) ($($t.OriginalName))..." -ForegroundColor Green
    pnputil /export-driver $t.PublishedName "$resolvedBackup" | Out-Host
}

Write-Host "`nBackup complete: $resolvedBackup" -ForegroundColor Green
Write-Host "Rollback command (run as Administrator if needed):" -ForegroundColor Yellow
Write-Host "  pnputil /add-driver `"$resolvedBackup\*.inf`" /install" -ForegroundColor White
