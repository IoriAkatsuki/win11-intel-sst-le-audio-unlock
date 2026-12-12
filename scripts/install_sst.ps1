<#
.SYNOPSIS
  Installs the complete extracted Intel SST driver bundle via pnputil as Administrator.
.PARAMETER ExtractedDir
  Path to the folder containing extracted Intel SST *.inf files (including IntcAudioBus.inf, IntcOED.inf, IntcBtLE.inf, etc.).
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$ExtractedDir
)

$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error 'Please run this script in an Administrator terminal (e.g. sudo pwsh -ExecutionPolicy Bypass -File ...).'
    exit 1
}

$resolvedDir = (Resolve-Path $ExtractedDir).Path
$infs = Get-ChildItem -Path $resolvedDir -Filter '*.inf'
if (-not $infs) {
    Write-Error "No .inf files found inside: $resolvedDir"
    exit 1
}

$required = @('IntcAudioBus.inf', 'IntcOED.inf', 'IntcBtLE.inf')
foreach ($req in $required) {
    if (-not ($infs.Name -contains $req)) {
        Write-Warning "Expected $req not found in $resolvedDir. Make sure you downloaded the full ~100MB Intel SST package, not a partial sub-package."
    }
}

$logPath = Join-Path $resolvedDir 'install_sst.log'
Start-Transcript -Path $logPath -Force | Out-Null

try {
    Write-Host "Installing complete Intel SST bundle from: $resolvedDir" -ForegroundColor Cyan
    pnputil /add-driver "$resolvedDir\*.inf" /install
    $code = $LASTEXITCODE
    Write-Host "pnputil exit code: $code" -ForegroundColor Cyan
    if ($code -eq 0 -or $code -eq 3010 -or $code -eq 259) {
        Write-Host "`nDriver installation completed (note: exit code 259 = dependent sub-packages already matched/staged; 3010 = reboot required)." -ForegroundColor Green
        Write-Host "IMPORTANT: Please REBOOT your PC now so the updated Intel SST DSP firmware takes effect." -ForegroundColor Yellow
    } else {
        Write-Warning "Unexpected pnputil exit code: $code. Check $logPath for details."
    }
}
finally {
    Stop-Transcript | Out-Null
}
