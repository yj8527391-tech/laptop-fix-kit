$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

'=== 机器型号 ==='
Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model | Format-List
Get-CimInstance Win32_BaseBoard | Select-Object Manufacturer, Product | Format-List

'=== 音频相关 PnP 设备 (Intel SST / Realtek) ==='
Get-PnpDevice | Where-Object { $_.InstanceId -like 'INTELAUDIO*' -or $_.InstanceId -like 'ACPI\CSC*' } |
    Select-Object Status, FriendlyName | Format-Table -AutoSize

$id = 'ACPI\CSC3551\1'

'=== 尝试重启 Cirrus 功放驱动 ==='
try {
    Disable-PnpDevice -InstanceId $id -Confirm:$false -ErrorAction Stop
    '  disabled OK'
} catch { "  disable FAIL: $($_.Exception.Message)" }

Start-Sleep -Seconds 3

try {
    Enable-PnpDevice -InstanceId $id -Confirm:$false -ErrorAction Stop
    '  enabled OK'
} catch { "  enable FAIL: $($_.Exception.Message)" }

Start-Sleep -Seconds 5

'=== 复查 ==='
Get-PnpDevice -InstanceId $id | Select-Object Status, FriendlyName | Format-Table -AutoSize
Get-PnpDeviceProperty -InstanceId $id -KeyName 'DEVPKEY_Device_ProblemCode' -ErrorAction SilentlyContinue |
    Select-Object KeyName, Data | Format-Table -AutoSize
