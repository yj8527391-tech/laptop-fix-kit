<div align="center">

# Laptop Fix Kit

**Windows 笔记本那些"玄学故障"的脚本化解决方案**

不挑品牌，只认病因。

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%2011-0078D6?logo=windows)](https://www.microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell)](https://learn.microsoft.com/powershell)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](https://github.com/yj8527391-tech/laptop-fix-kit/pulls)

*起因是被一台 ROG 的功放和显卡模式折腾到凌晨三点，后来发现联想戴尔微星都在犯同样的病。*

</div>

---

## 这些毛病你中过几个

| 症状 | 真正的原因 | 对应脚本 |
|:---|:---|:---:|
| 外放声音像**打电话**，又小又闷，一点低音都没有 | **Cirrus CS35L41 智能功放**挂了 Code 10 | `01` |
| 蓝牙耳机一放音乐就变**通话音质**，人声糊成一坨 | 系统偷偷切到 **HFP 通话端点** | `02` |
| 功放修好没两天**又坏**，周而复始 | Windows 省电把功放断电后**唤不醒** | `03` `04` |
| 插电 100 多帧，**拔电掉到 15 帧** | 拔电后系统**自动停用独显** | `05` `06` |
| 想知道游戏到底有没有在降频 | — | `07` |
| 明明有好显卡，游戏却跑在**核显**上 | Windows 图形首选项没设 | `08` |
| 切独显直连或睡眠唤醒后**键盘失灵** | 嵌入式控制器 EC 通道卡死 | `09` |

> 前四个问题在**联想拯救者、戴尔游匣、微星泰坦、惠普暗影精灵**上都有大量同款报告，根因完全一致。

---

## 快速开始

```powershell
git clone https://github.com/yj8527391-tech/laptop-fix-kit.git
cd laptop-fix-kit\scripts

# 外放像打电话 —— 先修好
powershell -ExecutionPolicy Bypass -File .\01-audio-cirrus-amp-fix.ps1

# 装个看门狗，以后自动修复不再复发（需管理员）
powershell -ExecutionPolicy Bypass -File .\04-install-watchdog-task.ps1
```

> 大部分脚本**需要管理员权限**。右键 PowerShell → 以管理员身份运行，或者看到 UAC 弹窗点"是"。

---

## 脚本清单

### 🔊 音频相关

**`01-audio-cirrus-amp-fix.ps1`** — 修外放像电话
对 `ACPI\CSC3551\1`（Cirrus CS35L41 功放）执行 Disable/Enable，强制重新初始化。10 秒见效，不用重启。

**`02-audio-bt-hfp-fix.ps1`** — 修蓝牙耳机通话音质
通过 Windows 未公开的 `IPolicyConfig::SetEndpointVisibility` 接口，把蓝牙耳机的 **HFP 通话播放端点**隐藏掉，只留 A2DP 立体声。这样任何应用抢麦克风都不会再把音质拽到 8kHz 电话模式。
*副作用：耳机麦克风可能失效。要还原就把脚本里的 `SetVisible($id, 0)` 改成 `1`。*

**`03-cirrus-watchdog.ps1`** — 功放看门狗
检测到功放异常就自动修一下。开机自启或定时跑，写完日志就退出，常驻内存几乎为零。

**`04-install-watchdog-task.ps1`** — 一键部署看门狗
把 `03` 注册成计划任务（开机 + 每天 8 点，SYSTEM 权限），顺便把 `EnhancedPowerManagementEnabled` 设成 `0`，从根上阻止 Windows 为省电关闭功放。

### ⚡ 性能相关

**`05-power-max.ps1`** — 电源拉满
Windows 电源模式锁"最佳性能"（插电和电池都生效）、处理器最大/最小状态 AC/DC 全 100%、关掉电池节能节流。同时只读检查 NVIDIA 和 Armoury Crate 当前状态。

**`06-battery-check.ps1`** — 拔电自检
拔了电源之后跑一下，看看独显还在不在、厂商控制中心有没有把 GPU 模式切成纯核显。这是"离电 15 帧"的元凶定位工具。

**`07-game-monitor.ps1`** — 游戏监控
每 2 秒记录一次 GPU 功耗/温度/占用/频率和 CPU 频率，输出 CSV。用 Excel 画个折线图，一眼看出有没有降频。
*健康参考：RTX 4080 Laptop 应该稳定在 150~175W，温度低于 87°C。*

**`08-set-gpu-preference.ps1`** — 钉死独显
给指定 exe 写入 `HKCU\Software\Microsoft\DirectX\UserGpuPreferences`，强制走高性能 GPU。支持批量、查看、清空。

```powershell
.\08-set-gpu-preference.ps1 -ExePath 'D:\Games\game.exe'
.\08-set-gpu-preference.ps1 -List
```

### ⌨️ 输入设备

**`09-reload-keyboard.ps1`** — 不重启救活键盘
切 MUX 或睡眠唤醒后内建键盘失灵（设备管理器显示正常但敲不出字）时，重新加载 PS/2 控制器，通常几秒就好，不用重启。

---

## 技术细节

### 为什么外放会变成"电话音"

Cirrus CS35L41 是颗智能功放（Smart Amp），负责驱动笔记本的扬声器。它正常工作时会做 DSP 处理：动态范围控制、扬声器保护、低频增强。

一旦它挂了（设备管理器里显示 `此设备无法启动 (代码 10)`），Windows 就退回到主板音频芯片直接硬推扬声器，没有 DSP、没有功放增益，声音又小又薄，听起来就跟电话听筒一样。

**为什么会挂**：Windows 电源管理会为了省电把空闲设备切到 D3 低功耗状态。这颗功放有时候进得去出不来，从此就起不来了。

**为什么修好了还会再犯**：因为 `EnhancedPowerManagementEnabled` 这个开关默认不存在，等于允许 Windows 随便关它。手动 Disable/Enable 只是这次叫醒了，下次照样睡死。

**根治**：写入 `EnhancedPowerManagementEnabled = 0` 禁止节能关闭 + 看门狗兜底。

### 为什么蓝牙耳机会突然变通话模式

Windows 给蓝牙耳机建了**两套播放端点**：

| 端点 | 协议 | 音质 | 麦克风 |
|:---|:---|:---|:---|
| 立体声 | A2DP | 44.1kHz 立体声 | 不可用 |
| 通话 | HFP/HSP | 8~16kHz 单声道 | 可用 |

问题是很多蓝牙芯片（尤其 Intel 的）把这两条端点**合并成同一个逻辑设备**，在声音设置里只显示一个"耳机"。你根本没法手选。

只要有任何程序碰了麦克风——微信、钉钉、Edge 网页、甚至游戏语音——系统就会自动切到 HFP 端点，音乐瞬间变电话音质，而且切回来还慢。

**解决**：用 `IPolicyConfig::SetEndpointVisibility` 直接把 HFP 播放端点隐藏。系统再也看不到它，就不会切过去了。

### 为什么拔电只剩 15 帧

主流游戏本的厂商控制中心默认是「优化模式 / Optimus」，官方描述写得很直白：

> **电池模式下，自动停用独立显卡以获得较长的电池寿命**

拔掉电源 → 独显被断电 → 游戏落到核显 → 15 帧。

解法是把 GPU 模式改成「独显直连 / Ultimate」，代价是续航明显变短。想要平衡就在需要时手动切回「优化」。

---

## 兼容性

主要在一台 **ASUS ROG Strix G634JZ**（i9-13980HX + RTX 4080 Laptop，Windows 11）上开发和验证。

但这些问题的**根因是通用的**：

| 脚本 | 适用范围 |
|:---|:---|
| `01` `03` `04` | 所有用 Cirrus CS35L41 功放的笔记本（ROG、拯救者、游匣、泰坦、暗影精灵等） |
| `02` | 所有 Windows 11 + 蓝牙耳机的组合 |
| `05` `06` | 所有 Windows 笔记本（NVIDIA 部分需装驱动） |
| `07` | 任何有 `nvidia-smi` 的 NVIDIA 显卡机器 |
| `08` | 所有 Windows 10/11 双显卡笔记本 |
| `09` | 自动搜索键盘控制器，不挑机型 |

脚本不写死设备路径。`09` 会自动搜索键盘控制器，`02` 会自动扫描所有 `formFactor=5` 的端点。

**你的机型能不能用**：跑一下 `01` 或 `02` 就知道了，它们只在自己找到目标设备时才动手，找不到就什么都不做。

---

## ⚠️ 免责声明

这些脚本会**修改系统设置和注册表**，请先看清楚再运行：

- `01` `03` `04` `09` 会操作 PnP 设备（禁用/启用）
- `02` 会改音频端点可见性
- `05` 会改电源方案
- `04` 会写注册表并注册 SYSTEM 权限的计划任务

**建议**：跑之前先建个系统还原点。出问题可以回滚。

```powershell
Checkpoint-Computer -Description "Before Laptop Fix Kit"
```

作者不对任何数据丢失、硬件损坏、保修失效负责。用不用你自己判断。

---

## 还想要什么功能

欢迎提 Issue。特别是：

- **你的机型 + 症状 + 脚本是否有效** —— 帮忙扩大兼容性列表
- 发现脚本在你机器上报错 —— 把报错贴上来
- 有更好的解法 —— 直接 PR

---

<div align="center">

### 如果这些脚本帮你少熬了一个晚上

**给个 ⭐ Star 吧，让更多被笔记本玄学折磨的人找到这里**

[![Star History Chart](https://api.star-history.com/svg?repos=yj8527391-tech/laptop-fix-kit&type=Date)](https://star-history.com/#yj8527391-tech/laptop-fix-kit&Date)

</div>
