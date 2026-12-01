# Cirrus CS35L41 speaker amp watchdog
# Auto-repair on Code 10: disable then re-enable the device
$ErrorActionPreference = 'SilentlyContinue'
$id  = 'ACPI\CSC3551\1'
$log = 'E:\hermes_memes\audio_backup\cirrus_watchdog.log'

$dev = Get-PnpDevice -InstanceId $id
if (-not $dev) { exit 0 }

if ($dev.Status -ne 'OK') {
    $ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    "$ts detected status=$($dev.Status), repairing" | Out-File $log -Append -Encoding UTF8
    Disable-PnpDevice -InstanceId $id -Confirm:$false
    Start-Sleep -Seconds 3
    Enable-PnpDevice -InstanceId $id -Confirm:$false
    Start-Sleep -Seconds 2
    $after = Get-PnpDevice -InstanceId $id
    "$ts repaired status=$($after.Status)" | Out-File $log -Append -Encoding UTF8
}
