#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Reload the built-in laptop keyboard without rebooting.

.DESCRIPTION
    On some ASUS ROG laptops the internal keyboard stops responding after a
    display-mode change (MUX switch) or a resume from sleep. The device shows
    a healthy status in Device Manager but produces no input, because the
    embedded controller (EC) channel got stuck.

    This script disables and re-enables the PS/2 keyboard controller, which
    re-initializes the EC channel. Usually fixes the keyboard in a few seconds
    instead of a full restart.

    A USB keyboard is recommended while running this, in case the reload
    leaves the internal keyboard briefly unavailable.

.NOTES
    Tested on ASUS ROG Strix G634JZ (ACPI\ATK3001).
    If the reload does not help, do a hard EC reset:
        shut down, unplug the charger, hold the power button 40 seconds.
#>

$ErrorActionPreference = 'Continue'

Write-Host '=== ROG Fix Kit - reload internal keyboard ===' -ForegroundColor Cyan
Write-Host ''

# --- find the PS/2 / ACPI keyboard controller ----------------------
$candidates = @(
    'ACPI\ATK3001\4&22D4393D&0',
    'ACPI\ATK3001\1',
    'ACPI\PNP0303\4&22D4393D&0',
    'ACPI\PNP0303\0'
)

$target = $null
foreach ($id in $candidates) {
    $d = Get-PnpDevice -InstanceId $id -ErrorAction SilentlyContinue
    if ($d) { $target = $d; break }
}

if (-not $target) {
    # fall back to any device whose instance id looks like an ACPI keyboard
    $target = Get-PnpDevice -Class Keyboard -ErrorAction SilentlyContinue |
        Where-Object { $_.InstanceId -like 'ACPI\*' } |
        Select-Object -First 1
}

if (-not $target) {
    Write-Host '[X] No ACPI keyboard controller found.' -ForegroundColor Red
    Write-Host '    List keyboard devices with:  Get-PnpDevice -Class Keyboard' -ForegroundColor Yellow
    Read-Host 'Press Enter to exit'
    exit 1
}

Write-Host ("Target: {0}" -f $target.FriendlyName) -ForegroundColor Gray
Write-Host ("ID    : {0}" -f $target.InstanceId) -ForegroundColor Gray
Write-Host ("State : {0}" -f $target.Status) -ForegroundColor Gray
Write-Host ''

$id = $target.InstanceId

Write-Host '--- Disabling controller ---' -ForegroundColor Yellow
Disable-PnpDevice -InstanceId $id -Confirm:$false -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3

Write-Host '--- Re-enabling controller ---' -ForegroundColor Yellow
Enable-PnpDevice -InstanceId $id -Confirm:$false -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3

$after = Get-PnpDevice -InstanceId $id -ErrorAction SilentlyContinue
Write-Host ''
if ($after) {
    $color = if ($after.Status -eq 'OK') { 'Green' } else { 'Red' }
    Write-Host ("Final state: {0}" -f $after.Status) -ForegroundColor $color
}

Write-Host ''
Write-Host 'Try typing now. If the keyboard still does not respond:' -ForegroundColor Cyan
Write-Host '  1. Hold the power button for 40 seconds with the charger unplugged' -ForegroundColor Gray
Write-Host '  2. Plug the charger back in and boot up' -ForegroundColor Gray
Write-Host ''
Read-Host 'Press Enter to exit'
