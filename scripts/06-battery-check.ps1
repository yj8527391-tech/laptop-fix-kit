[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host '=========================================' -ForegroundColor Cyan
Write-Host '  电池 / 显卡状态自检' -ForegroundColor Cyan
Write-Host '=========================================' -ForegroundColor Cyan

# 1. 供电状态
$batt = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
if ($batt) {
    $ac = switch ($batt.BatteryStatus) {
        1 { '放电中 (电池供电!)' }
        2 { '已接通电源 (AC)' }
        default { "状态码 $($batt.BatteryStatus)" }
    }
    Write-Host "供电状态 : $ac"
    Write-Host "剩余电量 : $($batt.EstimatedChargeRemaining)%"
} else {
    Write-Host '供电状态 : 未检测到电池' -ForegroundColor Yellow
}

# 2. 电源计划
Write-Host ''
Write-Host '当前电源计划:' -ForegroundColor Yellow
powercfg /getactivescheme

# 3. GPU 是否还活着
Write-Host ''
Write-Host 'NVIDIA 独显状态:' -ForegroundColor Yellow
$smi = nvidia-smi --query-gpu=name,pstate,power.draw,power.limit,temperature.gpu,utilization.gpu,clocks.current.graphics --format=csv 2>&1
if ($LASTEXITCODE -ne 0 -or $smi -match 'not found|error') {
    Write-Host '  [X] 读不到独显 —— 独显已被系统关闭！这就是 15 帧的原因' -ForegroundColor Red
    Write-Host "  $smi"
} else {
    Write-Host $smi
    Write-Host ''
    Write-Host '  [i] 如果 power.limit 远低于 175W，说明功耗被限制了' -ForegroundColor DarkGray
}

# 4. 显示输出挂在谁身上
Write-Host ''
Write-Host '屏幕输出 GPU:' -ForegroundColor Yellow
Get-CimInstance Win32_VideoController | ForEach-Object {
    Write-Host ("  {0,-32} {1}x{2} @ {3}Hz" -f $_.Name, $_.CurrentHorizontalResolution, $_.CurrentVerticalResolution, $_.CurrentRefreshRate)
}

# 5. Armoury Crate GPU 模式
Write-Host ''
Write-Host 'Armoury Crate GPU 模式:' -ForegroundColor Yellow
$gpumode = Get-ItemProperty 'HKLM:\SOFTWARE\ASUS\Armoury Crate Service\GPUMode' -ErrorAction SilentlyContinue
if ($gpumode) {
    $mode = if ($gpumode.IsEcoMode -eq 1) { 'Eco 模式 (纯核显!)' }
            elseif ($gpumode.IsOptimized -eq 1) { '优化模式 (Optimus 混合)' }
            else { '独显直连 (Ultimate)' }
    Write-Host "  $mode"
}

Write-Host ''
Write-Host '=========================================' -ForegroundColor Cyan
