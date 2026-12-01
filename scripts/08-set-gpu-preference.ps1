# Force specific executables to render on the discrete GPU (Windows 11)
#
# Why: On Optimus / hybrid-graphics laptops Windows may silently pick the
# integrated GPU for a game when running on battery, which tanks the frame
# rate (e.g. 15 FPS instead of 100+). Setting an explicit high-performance
# preference pins the app to the dGPU.
#
# Usage:
#   .\08-set-gpu-preference.ps1 -ExePath 'C:\Games\MyGame\game.exe'
#   .\08-set-gpu-preference.ps1 -ExePath 'C:\A\a.exe','C:\B\b.exe'
#   .\08-set-gpu-preference.ps1 -List          # show current preferences
#   .\08-set-gpu-preference.ps1 -Reset         # clear all preferences
#
# No administrator rights required - this writes to HKCU.

param(
    [string[]]$ExePath,
    [switch]$List,
    [switch]$Reset
)

$ErrorActionPreference = 'Stop'
$key = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'

if (-not (Test-Path $key)) {
    New-Item -Path $key -Force | Out-Null
    Write-Host 'Created UserGpuPreferences key.' -ForegroundColor Gray
}

function Show-Preferences {
    Write-Host '=== Current GPU preferences ===' -ForegroundColor Cyan
    $props = Get-ItemProperty -Path $key
    $names = $props.PSObject.Properties.Name | Where-Object { $_ -notlike 'PS*' }
    if (-not $names) {
        Write-Host '  (none)' -ForegroundColor DarkGray
        return
    }
    foreach ($n in $names) {
        $v = $props.$n
        $label = switch -Wildcard ($v) {
            '*GpuPreference=2*' { 'HIGH PERFORMANCE (dGPU)' }
            '*GpuPreference=1*' { 'POWER SAVING (iGPU)' }
            default             { 'AUTO' }
        }
        $color = if ($label -like 'HIGH*') { 'Green' } elseif ($label -like 'POWER*') { 'Yellow' } else { 'Gray' }
        Write-Host ("  [{0}] {1}" -f $label, $n) -ForegroundColor $color
    }
}

if ($List) {
    Show-Preferences
    exit 0
}

if ($Reset) {
    $props = Get-ItemProperty -Path $key
    $names = $props.PSObject.Properties.Name | Where-Object { $_ -notlike 'PS*' }
    foreach ($n in $names) { Remove-ItemProperty -Path $key -Name $n -ErrorAction SilentlyContinue }
    Write-Host ("[OK] Cleared {0} preference(s)" -f $names.Count) -ForegroundColor Green
    exit 0
}

if (-not $ExePath) {
    Write-Host 'Nothing to do. Usage examples:' -ForegroundColor Yellow
    Write-Host "  .\08-set-gpu-preference.ps1 -ExePath 'C:\Games\game.exe'" -ForegroundColor Gray
    Write-Host '  .\08-set-gpu-preference.ps1 -List' -ForegroundColor Gray
    exit 0
}

foreach ($p in $ExePath) {
    if (-not (Test-Path $p)) {
        Write-Host ("  [!] Not found, skipped: {0}" -f $p) -ForegroundColor Yellow
        continue
    }
    $full = (Resolve-Path $p).Path
    Set-ItemProperty -Path $key -Name $full -Value 'GpuPreference=2;' -Type String
    Write-Host ("  [OK] HIGH PERFORMANCE -> {0}" -f $full) -ForegroundColor Green
}

Write-Host ''
Show-Preferences
Write-Host ''
Write-Host 'Restart the application for the change to take effect.' -ForegroundColor Cyan
