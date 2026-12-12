<#
.SYNOPSIS
  Read-only diagnostic check for Windows 11 Bluetooth LE Audio + Intel SST readiness.
.DESCRIPTION
  Checks OS build, Bluetooth LMP version, Intel SST DEV_AE33 & driver versions,
  BthAvctpSvc Bats registry flags, and Audio Kernel-Mode Proxy Unit Device (apxunit.inf).
#>

$ErrorActionPreference = 'SilentlyContinue'

Write-Host '=== 1. System & Hardware ===' -ForegroundColor Cyan
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
[PSCustomObject]@{
    Manufacturer = $cs.Manufacturer
    Model        = $cs.Model
    OS           = $os.Caption
    Version      = $os.Version
    BuildNumber  = $os.BuildNumber
} | Format-List

Write-Host '=== 2. Bluetooth Controller & LMP Version ===' -ForegroundColor Cyan
$btTxt = (pnputil /enum-devices /class Bluetooth /connected /properties) -join "`n"
$btBlocks = $btTxt -split "(?:\r?\n){2,}"
$btMap = @{ 10='4.2'; 11='5.0'; 12='5.2'; 13='5.4'; 14='6.0' }
foreach ($b in $btBlocks) {
    if ($b -match '(?:Instance ID|实例 ID):\s*(USB\\VID_[^\r\n]+|PCI\\VEN_[^\r\n]+)') {
        $name = if ($b -match '(?:Device Description|设备描述):\s*(.+)') { $Matches[1].Trim() } else { '' }
        $stat = if ($b -match '(?:Status|状态):\s*(.+)') { $Matches[1].Trim() } else { '' }
        $inf  = if ($b -match '(?:Driver Name|驱动程序名称):\s*(.+)') { $Matches[1].Trim() } else { '' }
        $ver  = if ($b -match 'DEVPKEY_Device_DriverVersion[^:]*:\s*\r?\n\s+(.+)') { $Matches[1].Trim() } else { '' }
        $lmp  = if ($b -match '\{A92F26CA-EDA7-4B1D-9DB2-27B68AA5A2EB\}\[4\][^:]*:\s*\r?\n\s+0x[0-9A-Fa-f]+\s+\((\d+)\)') { [int]$Matches[1] } else { $null }
        $sub  = if ($b -match '\{A92F26CA-EDA7-4B1D-9DB2-27B68AA5A2EB\}\[5\][^:]*:\s*\r?\n\s+0x[0-9A-Fa-f]+\s+\((\d+)\)') { [int]$Matches[1] } else { $null }
        $btLabel = if ($null -ne $lmp -and $btMap.ContainsKey($lmp)) { "BT $($btMap[$lmp])" } else { 'Unknown' }
        [PSCustomObject]@{
            Name       = $name
            Status     = $stat
            DriverVer  = $ver
            Inf        = $inf
            LmpVersion = if ($null -ne $lmp) { "$lmp ($btLabel, Sub=$sub | requires >= 12)" } else { 'Check Device Manager -> Advanced' }
        } | Format-List
    }
}

Write-Host '=== 3. Intel Smart Sound Technology (SST) Stack ===' -ForegroundColor Cyan
$mediaTxt = (pnputil /enum-devices /class MEDIA /connected /properties) -join "`n"
$sysTxt   = (pnputil /enum-devices /class System /connected /properties) -join "`n"
$blocks   = ($mediaTxt + "`n`n" + $sysTxt) -split "(?:\r?\n){2,}"

$sstBlocks = $blocks | Where-Object {
    $_ -match '(?:Instance ID|实例 ID):\s*[^\r\n]*(VEN_8086&DEV_7A50|CTLR_DEV_|DEV_AE33|DEV_AE30|DEV_AE50)'
}
$sstRows = foreach ($b in $sstBlocks) {
    $name = if ($b -match '(?:Device Description|设备描述):\s*(.+)') { $Matches[1].Trim() } else { '' }
    $stat = if ($b -match '(?:Status|状态):\s*(.+)') { $Matches[1].Trim() } else { '' }
    $inf  = if ($b -match '(?:Driver Name|驱动程序名称):\s*(.+)') { $Matches[1].Trim() } else { '' }
    $ver  = if ($b -match 'DEVPKEY_Device_DriverVersion[^:]*:\s*\r?\n\s+(.+)') { $Matches[1].Trim() } else { '' }
    $prob = if ($b -match 'DEVPKEY_Device_ProblemCode[^:]*:\s*\r?\n\s+(.+)') { $Matches[1].Trim() } else { '' }
    [PSCustomObject]@{
        Name    = $name
        Status  = $stat
        Inf     = $inf
        Version = $ver
        Problem = $prob
    }
}
$sstRows | Format-Table -AutoSize

Write-Host '=== 4. Audio Kernel-Mode Proxy Unit Device (apxunit.inf) ===' -ForegroundColor Cyan
$apxBlocks = $blocks | Where-Object { $_ -match '(?:Instance ID|实例 ID):\s*[^\r\n]*(APXENUM|B2EA88A9)' }
if ($apxBlocks) {
    $apxRows = foreach ($b in $apxBlocks) {
        $name = if ($b -match '(?:Device Description|设备描述):\s*(.+)') { $Matches[1].Trim() } else { '' }
        $stat = if ($b -match '(?:Status|状态):\s*(.+)') { $Matches[1].Trim() } else { '' }
        $inf  = if ($b -match '(?:Driver Name|驱动程序名称):\s*(.+)') { $Matches[1].Trim() } else { '' }
        $id   = if ($b -match '(?:Instance ID|实例 ID):\s*(.+)') { $Matches[1].Trim() } else { '' }
        [PSCustomObject]@{
            Status     = $stat
            Driver     = $inf
            Name       = $name
            InstanceId = $id
        }
    }
    $apxRows | Format-Table -AutoSize
} else {
    Write-Host 'No active APXENUM proxy unit device (connect a LE Audio headset first).' -ForegroundColor Yellow
}

Write-Host '=== 5. BthAvctpSvc Bats Registry Flags ===' -ForegroundColor Cyan
$batsPath = 'HKLM:\SYSTEM\CurrentControlSet\Services\BthAvctpSvc\Parameters\Bats'
if (Test-Path $batsPath) {
    Get-ItemProperty -Path $batsPath | Select-Object `
        LEAudioCapableAudioDriverDetected,
        UserPrefersClassicAudio,
        SystemCurrentlyPrefersClassicAudio,
        LEAudioCapableAudioDriverConsecutiveTimeoutCount | Format-List
} else {
    Write-Host 'Bats registry key not found.' -ForegroundColor Yellow
}
