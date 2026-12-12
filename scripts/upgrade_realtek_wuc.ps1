<#
.SYNOPSIS
    Back up current Realtek(R) Audio + extension INFs & registry, restore ForceSST = 1,
    and install official Microsoft Update Catalog Realtek 6.0.9876.1 (HDXSSTASUS.inf).
.PARAMETER ExtractedDir
    Path containing unpacked HDXSSTASUS.inf (Realtek 6.0.9876.1).
.PARAMETER BackupDir
    Destination folder for pnputil driver export & registry backup (.reg).
.PARAMETER Rollback
    Restore backed-up 6.0.9590.1 Realtek INFs and registry settings from -BackupDir.
#>
[CmdletBinding()]
param(
    [string]$ExtractedDir = "F:\Code\LE_Audio\.cache\Realtek_6.0.9876.1\extracted",
    [string]$BackupDir    = "F:\Code\LE_Audio\.cache\Realtek_Backup_6.0.9590.1",
    [switch]$Rollback
)

$ErrorActionPreference = "Stop"

# 1. Verify Administrator privileges
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[ERROR] Administrator privileges are required." -ForegroundColor Red
    Write-Host "Run this exact command in PowerShell:" -ForegroundColor Yellow
    Write-Host "  sudo pwsh -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -ForegroundColor Cyan
    exit 1
}

# 2. Locate active Realtek(R) Audio device
$rtkDev = Get-PnpDevice | Where-Object {
    $_.InstanceId -like 'INTELAUDIO\FUNC_01&VEN_10EC*' -and $_.Status -eq 'OK'
} | Select-Object -First 1

if (-not $rtkDev) {
    Write-Host "[ERROR] Active INTELAUDIO Realtek device not found." -ForegroundColor Red
    exit 1
}

function Get-RealtekDriverReg {
    param([string]$InstanceId)
    $enumPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$InstanceId"
    $drvSub = (Get-ItemProperty -Path $enumPath -Name 'Driver' -ErrorAction Stop).Driver
    return [PSCustomObject]@{
        Win32Key   = "HKLM\SYSTEM\CurrentControlSet\Control\Class\$drvSub"
        PsKey      = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\$drvSub"
        SettingsPs = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\$drvSub\Settings"
    }
}

if ($Rollback) {
    if (-not (Test-Path $BackupDir)) {
        Write-Host "[ERROR] Backup directory not found: $BackupDir" -ForegroundColor Red
        exit 1
    }
    Write-Host "[ROLLBACK] Restoring backed-up Realtek INF packages from $BackupDir ..." -ForegroundColor Yellow
    & pnputil.exe /add-driver "$BackupDir\*.inf" /install
    Write-Host "[ROLLBACK] pnputil exit code: $LASTEXITCODE" -ForegroundColor Cyan

    $regFiles = Get-ChildItem -Path $BackupDir -Filter 'realtek_reg_*.reg' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
    if ($regFiles) {
        Write-Host "[ROLLBACK] Importing registry backup: $($regFiles[0].FullName)" -ForegroundColor Yellow
        & reg.exe import "$($regFiles[0].FullName)"
    }
    Write-Host "[DONE] Rollback finished. Please REBOOT Windows to complete restoration." -ForegroundColor Green
    exit 0
}

# 3. Validate extracted target INF before touching anything
$targetInf = Join-Path $ExtractedDir "HDXSSTASUS.inf"
if (-not (Test-Path $targetInf)) {
    Write-Host "[ERROR] Target INF not found: $targetInf" -ForegroundColor Red
    exit 1
}

# 4. Full DriverStore & Registry backup FIRST
New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null

$curInf  = (Get-PnpDeviceProperty -InstanceId $rtkDev.InstanceId -KeyName 'DEVPKEY_Device_DriverInfPath' -ErrorAction Stop).Data
$curVer  = (Get-PnpDeviceProperty -InstanceId $rtkDev.InstanceId -KeyName 'DEVPKEY_Device_DriverVersion' -ErrorAction Stop).Data
$extInfs = (Get-PnpDeviceProperty -InstanceId $rtkDev.InstanceId -KeyName 'DEVPKEY_Device_DriverExtendedInfs' -ErrorAction SilentlyContinue).Data

$allInfs = @($curInf)
if ($extInfs) { $allInfs += $extInfs }
$allInfs = $allInfs | Where-Object { $_ -and $_ -like 'oem*.inf' } | Select-Object -Unique

Write-Host "[INFO] Current Realtek : $curVer ($curInf)" -ForegroundColor Cyan
Write-Host "[INFO] Backing up INFs : $($allInfs -join ', ')" -ForegroundColor Cyan

foreach ($inf in $allInfs) {
    & pnputil.exe /export-driver $inf "$BackupDir" | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ABORT] Failed exporting $inf (exit $LASTEXITCODE). Zero changes applied." -ForegroundColor Red
        exit 1
    }
}

$exportedCount = (Get-ChildItem -Path $BackupDir -Filter '*.inf' -Recurse).Count
if ($exportedCount -le 0) {
    Write-Host "[ABORT] Backup directory has 0 INF files. Zero changes applied." -ForegroundColor Red
    exit 1
}

$regInfo = Get-RealtekDriverReg -InstanceId $rtkDev.InstanceId
$regBackup = Join-Path $BackupDir ("realtek_reg_{0}_{1}.reg" -f $curVer, (Get-Date -Format "yyyyMMdd_HHmmss"))
& reg.exe export "$($regInfo.Win32Key)" "$regBackup" /y | Out-Null
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $regBackup) -or ((Get-Item $regBackup).Length -le 0)) {
    Write-Host "[ABORT] Registry export failed. Zero changes applied." -ForegroundColor Red
    exit 1
}
Write-Host "[BACKUP] Verified $exportedCount INFs + registry backup -> $BackupDir" -ForegroundColor Green

# 5. Restore ForceSST = 1 before driver upgrade
$beforeForce = (Get-ItemProperty -Path $regInfo.SettingsPs -Name 'ForceSST' -ErrorAction SilentlyContinue).ForceSST
Write-Host "[STEP] Restoring ForceSST: $beforeForce -> 1 (hardware Intel SST offload)" -ForegroundColor Yellow
Set-ItemProperty -Path $regInfo.SettingsPs -Name 'ForceSST' -Value 1 -Type DWord

# 6. Install Microsoft Update Catalog Realtek 6.0.9876.1 (HDXSSTASUS.inf)
Write-Host "[INSTALL] Installing $targetInf via pnputil..." -ForegroundColor Yellow
& pnputil.exe /add-driver "$targetInf" /install
$pnpExit = $LASTEXITCODE
Write-Host "[INSTALL] pnputil exit code: $pnpExit (0=OK, 3010=Reboot needed, 259=Already up-to-date)" -ForegroundColor Cyan
if ($pnpExit -notin @(0, 259, 3010)) {
    Write-Host "[ERROR] Unexpected pnputil exit code: $pnpExit" -ForegroundColor Red
    exit $pnpExit
}

# 7. Re-verify ForceSST = 1 on active Realtek class key (in case PnP created a new subkey)
$rtkAfter = Get-PnpDevice | Where-Object { $_.InstanceId -like 'INTELAUDIO\FUNC_01&VEN_10EC*' -and $_.Status -eq 'OK' } | Select-Object -First 1
if ($rtkAfter) {
    $regAfter = Get-RealtekDriverReg -InstanceId $rtkAfter.InstanceId
    $afterForce = (Get-ItemProperty -Path $regAfter.SettingsPs -Name 'ForceSST' -ErrorAction SilentlyContinue).ForceSST
    if ($afterForce -ne 1) {
        Set-ItemProperty -Path $regAfter.SettingsPs -Name 'ForceSST' -Value 1 -Type DWord
        $afterForce = (Get-ItemProperty -Path $regAfter.SettingsPs -Name 'ForceSST' -ErrorAction SilentlyContinue).ForceSST
    }
    $newInf = (Get-PnpDeviceProperty -InstanceId $rtkAfter.InstanceId -KeyName 'DEVPKEY_Device_DriverInfPath' -ErrorAction SilentlyContinue).Data
    $newVer = (Get-PnpDeviceProperty -InstanceId $rtkAfter.InstanceId -KeyName 'DEVPKEY_Device_DriverVersion' -ErrorAction SilentlyContinue).Data
} else {
    $afterForce = "(device pending reboot)"
    $newInf = "pending"
    $newVer = "pending"
}

$leAfter = Get-PnpDevice | Where-Object { $_.InstanceId -like '*DEV_AE33*' } | Select-Object -First 1

Write-Host "`n=== Upgrade Summary ===" -ForegroundColor Green
Write-Host "  Realtek Driver      : $newVer ($newInf)"
Write-Host "  ForceSST            : $afterForce"
Write-Host "  Intel SST LE Audio  : $($leAfter.Status) ($($leAfter.FriendlyName))"
Write-Host "  Backup Location     : $BackupDir"
Write-Host "`nRollback command (if needed):" -ForegroundColor Yellow
Write-Host "  sudo pwsh -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Rollback -BackupDir `"$BackupDir`"" -ForegroundColor Cyan
Write-Host "`n[NEXT] Please REBOOT Windows now so RTKVHD64.sys 6.0.9876.1 + IntcOED 10.29.0.12635 initialize cleanly together!" -ForegroundColor Yellow
