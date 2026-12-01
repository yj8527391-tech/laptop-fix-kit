# 游戏性能实时监控 —— 打游戏时用 PowerShell 运行
# 记录 GPU 功耗/温度/占用/频率 + CPU 频率，每 2 秒一条，写到同目录 CSV
# 按 Ctrl+C 停止

$ErrorActionPreference = 'Continue'
$out = Join-Path $PSScriptRoot ("gpu_log_" + (Get-Date -Format 'yyyyMMdd_HHmmss') + ".csv")

"time,gpu_util%,gpu_power_W,gpu_temp_C,gpu_clock_MHz,mem_clock_MHz,vram_used_MB,cpu_clock_MHz" | Out-File $out -Encoding utf8

Write-Host "监控中... 数据写入: $out" -ForegroundColor Cyan
Write-Host "打游戏时看这几个数: GPU功耗要接近175W, 温度<87°C 才算正常发挥" -ForegroundColor Yellow
Write-Host ""

try {
    while ($true) {
        $g = (nvidia-smi --query-gpu=utilization.gpu,power.draw,temperature.gpu,clocks.current.graphics,clocks.current.memory,memory.used --format=csv,noheader,nounits 2>$null) -join ''
        if ($g) {
            $c = (Get-CimInstance Win32_Processor).CurrentClockSpeed
            $line = "$(Get-Date -Format 'HH:mm:ss'),$g,$c"
            $line | Out-File $out -Append -Encoding utf8
            Write-Host $line
        }
        Start-Sleep -Seconds 2
    }
}
finally {
    Write-Host ""
    Write-Host "已停止，日志: $out" -ForegroundColor Green
}
