# ============================================================
#  电池/插电 双模式性能拉满脚本
#  作用：1) Windows 电源模式设为「最佳性能」(AC + 电池都生效)
#        2) 处理器最大/最小状态 AC、DC 全部拉满
#        3) 关闭电池节能节流
#        4) 只读检查 NVIDIA / Armoury Crate 状态
#  用法：右键 -> 使用 PowerShell 运行（需管理员）
#  还原：Windows 设置 -> 系统 -> 电源和电池 -> 电源模式 改回「平衡」
# ============================================================
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = 'Continue'

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}
$isAdmin = Test-Admin
if (-not $isAdmin) {
    Write-Host '[!] 当前不是管理员，部分设置会失败。' -ForegroundColor Yellow
    Write-Host '    请右键此脚本 -> 以管理员身份运行' -ForegroundColor Yellow
    Write-Host ''
}

Write-Host '========== 修改前状态 ==========' -ForegroundColor Cyan
powercfg /getactivescheme
Write-Host ''

# ---------- 1. Windows 电源模式 = 最佳性能 ----------
Write-Host '---------- [1/4] 电源模式 -> 最佳性能 ----------' -ForegroundColor Yellow
$base = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
$BEST = 'ded574b5-45a0-4f42-8737-46345c09c238'   # 最佳性能
try {
    Set-ItemProperty -Path $base -Name 'ActiveOverlayAcPowerScheme' -Value $BEST -Type String -ErrorAction Stop
    Set-ItemProperty -Path $base -Name 'ActiveOverlayDcPowerScheme' -Value $BEST -Type String -ErrorAction Stop
    Write-Host '  [OK] 插电 / 电池 均设为「最佳性能」' -ForegroundColor Green
} catch {
    Write-Host "  [X] 失败（需要管理员）: $($_.Exception.Message)" -ForegroundColor Red
}

# ---------- 2. 处理器状态拉满 ----------
Write-Host ''
Write-Host '---------- [2/4] 处理器状态拉满 ----------' -ForegroundColor Yellow
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMAX 100
powercfg /setdcvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMAX 100
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN 100
powercfg /setdcvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN 100
powercfg /setactive SCHEME_CURRENT
Write-Host '  [OK] 最大/最小处理器状态 100% (AC + DC)' -ForegroundColor Green

# ---------- 3. 关闭节能节流 ----------
Write-Host ''
Write-Host '---------- [3/4] 关闭电池节能节流 ----------' -ForegroundColor Yellow
powercfg /setdcvalueindex SCHEME_CURRENT SUB_ENERGYSAVER ESBATTTHRESHOLD 0 2>$null
powercfg /setacvalueindex SCHEME_CURRENT SUB_ENERGYSAVER ESBATTTHRESHOLD 0 2>$null
Write-Host '  [OK] 电池阈值节流已关闭（若该项不存在则跳过）' -ForegroundColor Green

# ---------- 4. 检查现状 ----------
Write-Host ''
Write-Host '---------- [4/4] 当前状态检查 ----------' -ForegroundColor Yellow
Write-Host ''
Write-Host '当前电源方案:' -ForegroundColor Cyan
powercfg /getactivescheme

Write-Host ''
Write-Host '处理器最大状态 (AC/DC):' -ForegroundColor Cyan
$out = powercfg /query SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMAX
$out | Select-String -Pattern '当前交流|当前直流' | ForEach-Object { Write-Host "  $_" }

Write-Host ''
Write-Host 'NVIDIA 独显:' -ForegroundColor Cyan
$smi = nvidia-smi --query-gpu=name,power.limit,power.max_limit,clocks.max.graphics --format=csv,noheader 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "  $smi"
} else {
    Write-Host '  [!] 读不到独显（可能已被关闭）' -ForegroundColor Yellow
}

Write-Host ''
Write-Host 'Armoury Crate GPU 模式:' -ForegroundColor Cyan
$g = Get-ItemProperty 'HKLM:\SOFTWARE\ASUS\Armoury Crate Service\GPUMode' -ErrorAction SilentlyContinue
if ($g) {
    if ($g.IsEcoMode -eq 1) { Write-Host '  Eco 模式 (纯核显)  <-- 离电打游戏会变核显' -ForegroundColor Red }
    elseif ($g.IsOptimized -eq 1) { Write-Host '  优化模式 (Optimus 混合)  <-- 建议改独显直连' -ForegroundColor Yellow }
    else { Write-Host '  独显直连 (Ultimate)' -ForegroundColor Green }
}

Write-Host ''
Write-Host '==========================================' -ForegroundColor Cyan
Write-Host ' 提示：NVIDIA 控制面板的「电源管理模式」和' -ForegroundColor DarkGray
Write-Host ' Armoury Crate 的「iGPU 模式」无法用脚本改，' -ForegroundColor DarkGray
Write-Host ' 需手动设置为「最高性能优先」/「关闭」' -ForegroundColor DarkGray
Write-Host '==========================================' -ForegroundColor Cyan
Write-Host ''
Read-Host '按回车退出'
