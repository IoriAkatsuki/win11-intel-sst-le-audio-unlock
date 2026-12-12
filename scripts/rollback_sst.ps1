<#
.SYNOPSIS
  Rolls back Intel SST drivers from a previously exported backup directory.
.PARAMETER BackupDir
  Path to the folder created by backup_sst.ps1.
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$BackupDir
)

$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error 'Please run this script as Administrator.'
    exit 1
}

$resolvedBackup = (Resolve-Path $BackupDir).Path
Write-Host "Restoring backed-up drivers from: $resolvedBackup" -ForegroundColor Yellow
pnputil /add-driver "$resolvedBackup\*.inf" /install
Write-Host "Exit code: $LASTEXITCODE. Please reboot your PC to complete the rollback." -ForegroundColor Green
