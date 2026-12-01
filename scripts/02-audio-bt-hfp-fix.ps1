# ============================================================
#  蓝牙耳机"通话模式"修复脚本
#  作用：隐藏蓝牙耳机的 HFP(Hands-Free) 播放端点，
#        让系统只保留 A2DP 立体声，避免自动切到电话音质。
#  用法：右键 -> 使用 PowerShell 运行（普通权限即可）
#  还原：把下面 SetVisible 的第二个参数 0 改成 1 再跑一遍
# ============================================================

$ErrorActionPreference = 'Continue'

$cs = @'
using System;
using System.Runtime.InteropServices;

public static class PolicyCfg
{
    [ComImport, Guid("870af99c-171d-4f9e-af0d-e63df40c2bc9")]
    private class CPolicyConfigClient { }

    [ComImport, Guid("f8679f50-850a-41cf-9c72-430f290290c8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IPolicyConfig
    {
        int GetMixFormat([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, out IntPtr ppFormat);
        int GetDeviceFormat([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, int bDefault, out IntPtr ppFormat);
        int ResetDeviceFormat([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName);
        int SetDeviceFormat([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, IntPtr pEndpointFormat, IntPtr MixFormat);
        int GetProcessingPeriod([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, int bDefault, out long pmftDefaultPeriod, out long pmftMinimumPeriod);
        int SetProcessingPeriod([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, ref long pmftPeriod);
        int GetShareMode([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, out IntPtr pMode);
        int SetShareMode([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, IntPtr mode);
        int GetPropertyValue([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, IntPtr key, out IntPtr value);
        int SetPropertyValue([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, IntPtr key, IntPtr value);
        int SetDefaultEndpoint([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, int role);
        int SetEndpointVisibility([MarshalAs(UnmanagedType.LPWStr)] string pszDeviceName, int bVisible);
    }

    public static int SetDefault(string deviceId, int role)
    {
        var pc = (IPolicyConfig)(new CPolicyConfigClient());
        return pc.SetDefaultEndpoint(deviceId, role);
    }

    public static int SetVisible(string deviceId, int visible)
    {
        var pc = (IPolicyConfig)(new CPolicyConfigClient());
        return pc.SetEndpointVisibility(deviceId, visible);
    }
}
'@

Add-Type -TypeDefinition $cs -Language CSharp

# --- 从注册表自动找出所有 formFactor=5（Headset/通话）的播放端点 ---
$base = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Render'
$hidden = 0

Get-ChildItem $base | ForEach-Object {
    $props = Get-ItemProperty (Join-Path $_.PSPath 'Properties') -ErrorAction SilentlyContinue
    $ff = $props.'{1da5d803-d492-4edd-8c23-e0c0ffee7f0e},0'
    $form = $props.'{b3f8fa53-0004-438e-9003-51a46e139bfc},6'
    if ($ff -eq 5) {
        $id = '{0.0.0.00000000}.' + $_.PSChildName
        $hr = [PolicyCfg]::SetVisible($id, 0)
        Write-Host ("隐藏 {0} [{1}] hr={2}" -f $_.PSChildName.Substring(0, 8), $form, $hr) -ForegroundColor Green
        $hidden++
    }
}

Write-Host ""
if ($hidden -eq 0) {
    Write-Host "没有找到 HFP 通话播放端点（可能已经处理过）" -ForegroundColor Yellow
} else {
    Write-Host ("完成，共隐藏 {0} 个通话端点。重新连接耳机后生效。" -f $hidden) -ForegroundColor Cyan
    Write-Host "如果耳机打语音时没声音，把本脚本里的 0 改成 1 再跑一次即可还原。" -ForegroundColor Gray
}
