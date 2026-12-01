#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Installs a scheduled task that auto-repairs the Cirrus CS35L41 speaker amp.

.DESCRIPTION
    The CS35L41 amp on many ASUS ROG laptops randomly dies with Code 10
    (CM_PROB_FAILED_START) after Windows power management puts it to sleep
    and fails to wake it up. The symptom is that the built-in speakers sound
    like a telephone - thin, quiet, no bass.

    This script registers a scheduled task that checks the amp state at
    startup and daily, and re-initializes it (disable/enable) if it is broken.

    Task name : CirrusAmpWatchdog
    Triggers  : At startup + daily at 08:00
    Account   : SYSTEM (highest privileges)
    Log       : %ProgramData%\RogFixKit\cirrus_watchdog.log

.NOTES
    Run this once. After that the system heals itself.
    To remove:  Unregister-ScheduledTask -TaskName CirrusAmpWatchdog
#>

$ErrorActionPreference = 'Stop'

$taskName   = 'CirrusAmpWatchdog'
$logDir     = Join-Path $env:ProgramData 'RogFixKit'
$logFile    = Join-Path $logDir 'cirrus_watchdog.log'
$watchdog   = Join-Path $PSScriptRoot '03-cirrus-watchdog.ps1'

Write-Host '=== ROG Fix Kit - install Cirrus amp watchdog ===' -ForegroundColor Cyan

# --- sanity checks -------------------------------------------------
if (-not (Test-Path $watchdog)) {
    Write-Host "[X] Watchdog script not found: $watchdog" -ForegroundColor Red
    Write-Host '    Make sure 03-cirrus-watchdog.ps1 sits next to this script.' -ForegroundColor Yellow
    exit 1
}

$dev = Get-PnpDevice -InstanceId 'ACPI\CSC3551\1' -ErrorAction SilentlyContinue
if (-not $dev) {
    Write-Host '[!] Cirrus amp device ACPI\CSC3551\1 not found on this machine.' -ForegroundColor Yellow
    Write-Host '    This kit targets laptops with the Cirrus CS35L41 smart amp.' -ForegroundColor Yellow
    Write-Host '    Continuing anyway - the task will simply do nothing.' -ForegroundColor DarkGray
} else {
    Write-Host ("[i] Found amp: {0} ({1})" -f $dev.FriendlyName, $dev.Status) -ForegroundColor Gray
}

# --- create log directory ------------------------------------------
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

# --- 1. disable Windows power-off of the amp -----------------------
Write-Host ''
Write-Host '--- [1/3] Disable power-saving shutdown of the amp ---' -ForegroundColor Yellow
$devParams = 'HKLM:\SYSTEM\CurrentControlSet\Enum\ACPI\CSC3551\1\Device Parameters'
if (Test-Path $devParams) {
    try {
        New-ItemProperty -Path $devParams -Name 'EnhancedPowerManagementEnabled' `
            -Value 0 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        Write-Host '  [OK] EnhancedPowerManagementEnabled = 0' -ForegroundColor Green
    } catch {
        Write-Host "  [!] Failed: $($_.Exception.Message)" -ForegroundColor Yellow
    }
} else {
    Write-Host '  [!] Device Parameters key not found, skipping' -ForegroundColor Yellow
}

# --- 2. register the scheduled task --------------------------------
Write-Host ''
Write-Host '--- [2/3] Register scheduled task ---' -ForegroundColor Yellow
try {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue

    $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f $watchdog)
    $triggerStartup = New-ScheduledTaskTrigger -AtStartup
    $triggerDaily   = New-ScheduledTaskTrigger -Daily -At '08:00'
    $principal      = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $settings       = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries `
        -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 5)

    Register-ScheduledTask -TaskName $taskName -Action $action `
        -Trigger @($triggerStartup, $triggerDaily) -Principal $principal `
        -Settings $settings -Force | Out-Null

    $t = Get-ScheduledTask -TaskName $taskName
    Write-Host ("  [OK] Task registered, state = {0}" -f $t.State) -ForegroundColor Green
} catch {
    Write-Host "  [X] Failed: $($_.Exception.Message)" -ForegroundColor Red
}

# --- 3. run once to verify -----------------------------------------
Write-Host ''
Write-Host '--- [3/3] Test run ---' -ForegroundColor Yellow
try {
    Start-ScheduledTask -TaskName $taskName
    Start-Sleep -Seconds 8
    $info = Get-ScheduledTaskInfo -TaskName $taskName
    if ($info.LastTaskResult -eq 0) {
        Write-Host '  [OK] Test run succeeded (result 0)' -ForegroundColor Green
    } else {
        Write-Host ("  [!] Test run returned {0}" -f $info.LastTaskResult) -ForegroundColor Yellow
    }
} catch {
    Write-Host "  [!] Could not start task: $($_.Exception.Message)" -ForegroundColor Yellow
}

$after = Get-PnpDevice -InstanceId 'ACPI\CSC3551\1' -ErrorAction SilentlyContinue
if ($after) {
    $color = if ($after.Status -eq 'OK') { 'Green' } else { 'Red' }
    Write-Host ''
    Write-Host ("Amp status now: {0}" -f $after.Status) -ForegroundColor $color
}

Write-Host ''
Write-Host 'Done. The amp will be repaired automatically whenever it breaks.' -ForegroundColor Cyan
