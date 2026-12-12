<#
.SYNOPSIS
    Safely toggle ForceSST = 0 on Realtek(R) Audio after backing up its registry key,
    leaving Intel SST (10.29.0.12635) and Bluetooth LE Audio completely untouched.
.PARAMETER BackupDir
    Directory where the full Realtek driver registry key backup (.reg) is saved.
.PARAMETER Restore
    Revert to ForceSST = 1 (or import -BackupFile if specified) and reload Realtek(R) Audio.
.PARAMETER BackupFile
    Optional .reg file path produced by an earlier run to import during -Restore.
#>
[CmdletBinding()]
param(
    [string]$BackupDir = "F:\Code\LE_Audio\.cache\reg_backup",
    [switch]$Restore,
    [string]$BackupFile = ""
)

$ErrorActionPreference = "Stop"

# 1. Verify Administrator privileges
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[ERROR] Administrator privileges are required to update Realtek registry & reload PnP node." -ForegroundColor Red
    Write-Host "Run this exact command in PowerShell:" -ForegroundColor Yellow
    Write-Host '  sudo pwsh -ExecutionPolicy Bypass -File "F:\Code\LE_Audio\scripts\fix_realtek_volume.ps1"' -ForegroundColor Cyan
    exit 1
}

# 2. Locate active Realtek(R) Audio endpoint under INTELAUDIO
$rtkDev = Get-PnpDevice | Where-Object {
    $_.InstanceId -like 'INTELAUDIO\FUNC_01&VEN_10EC*' -and $_.Status -eq 'OK'
} | Select-Object -First 1

if (-not $rtkDev) {
    Write-Host "[ERROR] Active INTELAUDIO Realtek device not found." -ForegroundColor Red
    exit 1
}

$enumPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($rtkDev.InstanceId)"
$driverSubkey = (Get-ItemProperty -Path $enumPath -Name 'Driver' -ErrorAction Stop).Driver
$regClassWin32 = "HKLM\SYSTEM\CurrentControlSet\Control\Class\$driverSubkey"
$regClassPs = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\$driverSubkey"
$settingsPs = Join-Path $regClassPs "Settings"

if (-not (Test-Path $settingsPs)) {
    Write-Host "[ERROR] Realtek Settings registry key not found at: $settingsPs" -ForegroundColor Red
    exit 1
}

Write-Host "[INFO] Realtek Device : $($rtkDev.FriendlyName) ($($rtkDev.InstanceId))" -ForegroundColor Cyan
Write-Host "[INFO] Driver Key     : $regClassWin32" -ForegroundColor Cyan

function Reload-RealtekAndAudio {
    Write-Host "[STEP] Reloading ONLY Realtek(R) Audio PnP node (Intel SST & LE Audio untouched)..." -ForegroundColor Yellow
    Disable-PnpDevice -InstanceId $rtkDev.InstanceId -Confirm:$false
    Start-Sleep -Seconds 2
    Enable-PnpDevice -InstanceId $rtkDev.InstanceId -Confirm:$false
    Start-Sleep -Seconds 2

    Write-Host "[STEP] Restarting Windows Audio services..." -ForegroundColor Yellow
    Restart-Service -Name 'Audiosrv' -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
}

if ($Restore) {
    if ($BackupFile -and (Test-Path $BackupFile)) {
        Write-Host "[RESTORE] Importing registry backup: $BackupFile" -ForegroundColor Yellow
        & reg.exe import "$BackupFile"
        if ($LASTEXITCODE -ne 0) {
            throw "reg.exe import failed with exit code $LASTEXITCODE"
        }
    } else {
        Write-Host "[RESTORE] Setting ForceSST = 1 (DWORD) in $settingsPs" -ForegroundColor Yellow
        Set-ItemProperty -Path $settingsPs -Name 'ForceSST' -Value 1 -Type DWord
    }
    Reload-RealtekAndAudio
    $curVal = (Get-ItemProperty -Path $settingsPs -Name 'ForceSST' -ErrorAction SilentlyContinue).ForceSST
    Write-Host "[DONE] ForceSST restored to: $curVal" -ForegroundColor Green
    exit 0
}

# 3. Export full Realtek driver registry key before making any changes
New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$regBackupPath = Join-Path $BackupDir "realtek_driver_backup_$stamp.reg"

Write-Host "[BACKUP] Exporting $regClassWin32 -> $regBackupPath" -ForegroundColor Yellow
& reg.exe export "$regClassWin32" "$regBackupPath" /y | Out-Null
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $regBackupPath) -or ((Get-Item $regBackupPath).Length -le 0)) {
    Write-Host "[ABORT] Registry backup failed or produced an empty file. Zero changes made." -ForegroundColor Red
    exit 1
}
Write-Host "[BACKUP] Verified backup size: $((Get-Item $regBackupPath).Length) bytes" -ForegroundColor Green

# 4. Set ForceSST = 0 (DWORD)
$beforeVal = (Get-ItemProperty -Path $settingsPs -Name 'ForceSST' -ErrorAction SilentlyContinue).ForceSST
Write-Host "[PATCH] ForceSST: $beforeVal -> 0 (DWORD) at $settingsPs" -ForegroundColor Cyan
Set-ItemProperty -Path $settingsPs -Name 'ForceSST' -Value 0 -Type DWord

# 5. Reload Realtek PnP device & Audiosrv
Reload-RealtekAndAudio

# 6. Read-only post-check summary
$afterVal = (Get-ItemProperty -Path $settingsPs -Name 'ForceSST' -ErrorAction SilentlyContinue).ForceSST
$rtkAfter = Get-PnpDevice -InstanceId $rtkDev.InstanceId -ErrorAction SilentlyContinue
$leAfter  = Get-PnpDevice | Where-Object { $_.InstanceId -like '*DEV_AE33*' } | Select-Object -First 1

Write-Host "`n=== Post-Apply Summary ===" -ForegroundColor Green
Write-Host "  ForceSST Value          : $afterVal"
Write-Host "  Realtek(R) Audio Status : $($rtkAfter.Status)"
Write-Host "  Intel SST LE Audio      : $($leAfter.Status) ($($leAfter.FriendlyName))"
Write-Host "  Registry Backup File    : $regBackupPath"
Write-Host "`nRollback command (if needed):" -ForegroundColor Yellow
Write-Host "  sudo pwsh -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Restore -BackupFile `"$regBackupPath`"" -ForegroundColor Cyan
Write-Host "`nNow test dragging the speaker volume slider (0 -> 50 -> 100). If RTKVHD64.sys still holds the old SST path in memory, please reboot once and re-test." -ForegroundColor Gray
