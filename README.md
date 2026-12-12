# Windows 11 Bluetooth LE Audio · Intel SST 驱动指南

**[简体中文](#chinese) · [English](#english)**　|　[下载脚本 / Download ZIP](https://github.com/IoriAkatsuki/win11-intel-sst-le-audio-unlock/archive/refs/heads/main.zip)

Missing the **Use LE Audio when available** switch? [Read the English guide](#english) to check your laptop’s Intel SST driver and enable Bluetooth LE Audio.

<a id="chinese"></a>

## 简体中文 · 在 Windows 11 笔记本上开启蓝牙 LE 音频

[下载全部脚本（ZIP）](https://github.com/IoriAkatsuki/win11-intel-sst-le-audio-unlock/archive/refs/heads/main.zip) · [查看脚本源码](./scripts/) · [Microsoft Update Catalog](https://www.catalog.update.microsoft.com/)

这是 B 站和 YouTube 教程的配套工具。以 **ROG SCAR 16（2023）与 Sony WF-1000XM5** 为例，演示如何检查 Intel Smart Sound Technology（智音技术，简称 SST）驱动，并在 Windows 11 中开启 LE 音频。

**先按 `Win + I`，进入「蓝牙和其他设备 → 设备」。**

- **已有「在可用时使用 LE 音频」开关**：直接开启，重连耳机，按第 4 节试听。
- **缺少这个开关，或开启后出现静音、掉线**：从第 1 节开始，先确认电脑和耳机的支持情况。

LE Audio 需要 Windows 11 22H2 或更新版本、支持 LE Audio 的电脑硬件、配套驱动和兼容耳机。蓝牙版本号只是一条线索，具体支持情况以设备厂商的规格说明为准。

### 1. 查看本机配置

下载 ZIP 并全部解压。在包含 `README.md` 和 `scripts` 的文件夹中打开 PowerShell 7，运行只读检测：

```powershell
.\scripts\check_le_audio.ps1
```

脚本会列出系统版本、蓝牙控制器、SST 音频组件、音频代理设备和 Windows 的 LE 音频相关设置。字段留空时，可以在设备管理器里查看对应设备的属性。

### 2. 按硬件 ID 选择驱动

1. 打开 **设备管理器 → 声音、视频和游戏控制器**，找到名称中带有 **Intel Smart Sound Technology for Bluetooth LE Audio** 或相应中文名称的设备。
2. 右键打开 **属性 → 详细信息 → 硬件 ID**，复制完整的一行。若缺少对应设备，先向笔记本厂商确认该型号的 LE Audio 支持情况。
3. 优先查看笔记本厂商支持页和 Windows 更新。使用 [微软更新目录](https://www.catalog.update.microsoft.com/) 时，粘贴本机硬件 ID 搜索，打开结果详情，核对支持的硬件、Windows 版本和系统架构。
4. 下载匹配的 Intel SST 驱动包，将 CAB 解压到独立文件夹。找到直接包含 `IntcAudioBus.inf`、`IntcOED.inf`、`IntcBtLE.inf` 等组件的目录。

> **视频中的机型示例**：硬件 ID 末尾为 `DEV_AE33`，SST 从 `10.29.0.9677` 更新至 `10.29.0.12635`，示例 CAB 大小为 101.5 MB。请按本机硬件 ID 选包，版本号和文件大小仅供参考。仓库只提供脚本，驱动请从官方渠道获取。

### 3. 安装匹配的 SST 驱动包

以管理员身份打开 PowerShell，进入解压后的项目根目录。将示例路径 `C:\SST` 换成上一步找到的 INF 目录。

```powershell
.\scripts\install_sst.ps1 -ExtractedDir "C:\SST"
```

脚本调用 Windows 自带的 PnPUtil，处理指定目录顶层的全部 `.inf`，并将安装记录写入该目录的 `install_sst.log`。**视频里的 PnPUtil 命令与这条脚本命令二选一即可。**

安装完成后重启电脑。实际启用的驱动由 Windows 根据匹配度和驱动排名选择，以重启后的设备属性为准。

### 4. 开启 LE 音频并试听

1. 打开 **设置 → 蓝牙和其他设备 → 设备 → 在可用时使用 LE 音频**。
2. 按耳机厂商说明启用 LE Audio 模式，重新连接耳机。
3. 打开 **设置 → 系统 → 声音 → 输出**，选择耳机并播放音乐。
4. 保持耳机连接，再运行一次 `.\scripts\check_le_audio.ps1`。

| 检测结果 | 含义 |
| --- | --- |
| `Version`、`Problem` | 查看各 SST 组件的实际版本；问题码为 `0` 表示设备未报告故障。 |
| `LEAudioCapableAudioDriverDetected = 1` | Windows 已识别支持 LE 音频的驱动。 |
| `apxunit.inf` 相关设备 | 耳机连接后可查看音频代理设备的状态。 |

这些读数用于排查驱动与设备状态。默认输出设备名称只表示声音送往哪个设备；实际连接模式还可结合耳机厂商应用查看。

### 脚本索引

| 脚本 | 用途与参数 |
| --- | --- |
| [check_le_audio.ps1](./scripts/check_le_audio.ps1) | 只读查看系统、蓝牙和 SST 状态。 |
| [install_sst.ps1](./scripts/install_sst.ps1) | `-ExtractedDir` 指定已解压的 SST 驱动目录。 |
| [backup_sst.ps1](./scripts/backup_sst.ps1) | 导出已安装的 SST 驱动包，`-BackupDir` 指定目标目录。脚本按英文 PnPUtil 字段识别驱动，其他显示语言下可能漏项。 |
| [rollback_sst.ps1](./scripts/rollback_sst.ps1) | `-BackupDir` 指向直接含旧版 INF 的目录，调用 PnPUtil 重新提交这些驱动。生效版本由 Windows 选择。 |
| [upgrade_realtek_wuc.ps1](./scripts/upgrade_realtek_wuc.ps1) | 华硕 Realtek 外放排障：安装 `HDXSSTASUS.inf` 并设置 `ForceSST = 1`。 |
| [fix_realtek_volume.ps1](./scripts/fix_realtek_volume.ps1) | Realtek 外放音量排障：修改 `ForceSST`、重载声卡并重启 Windows 音频服务。 |

### Realtek 外放工具的适用范围

**仅在更新 SST 后出现笔记本内置扬声器音量异常时考虑这两个工具。** 外放正常时，完成第 4 节即可。两者均需管理员权限，默认路径来自示例机的 `F:` 盘，请显式指定本机目录。

- **驱动升级**：`upgrade_realtek_wuc.ps1` 面向匹配 `HDXSSTASUS.inf` 的华硕硬件。用 `-ExtractedDir` 指定包含该文件的目录，`-BackupDir` 指定导出目录。视频示例机使用 Realtek `6.0.9876.1`。
- **音量设置**：`fix_realtek_volume.ps1` 会导出设备注册表项，将 `ForceSST` 设为 `0`，并短暂中断音频。用 `-BackupDir` 指定导出目录；`-Restore` 将该值设为 `1`，配合 `-BackupFile` 可导入先前导出的注册表文件。

---

<a id="english"></a>

## English · Enable Bluetooth LE Audio on a Windows 11 laptop

[简体中文 ↑](#chinese) · [Download all six scripts (ZIP)](https://github.com/IoriAkatsuki/win11-intel-sst-le-audio-unlock/archive/refs/heads/main.zip) · [Browse the scripts](./scripts/) · [Microsoft Update Catalog](https://www.catalog.update.microsoft.com/)

**Earbuds paired, but the “Use LE Audio when available” switch is missing?** On our 2023 ROG SCAR 16 with Sony WF-1000XM5 earbuds, the Bluetooth driver was current while the Intel Smart Sound Technology (SST) audio driver was three years older. This guide shows how to check your own hardware, find a matching driver package, and enable Bluetooth LE Audio.

Press **Win + I** and open **Bluetooth & devices → Devices**.

- **Switch visible?** Turn it on, reconnect your earbuds, and go to step 4.
- **Switch missing, audio silent, or connection dropping?** Start with step 1.

You’ll need Windows 11 version 22H2 or later, a laptop with LE Audio support, compatible Bluetooth and audio drivers, and LE Audio headphones or earbuds. Check both manufacturers’ specifications. A Bluetooth version number alone tells you only part of the story.

### 1. Check your laptop

Download and extract the ZIP. Open PowerShell 7 in the folder that contains `README.md` and `scripts`, then run the read-only diagnostic:

```powershell
.\scripts\check_le_audio.ps1
```

It lists your Windows build, Bluetooth controller, SST components, audio proxy devices, and LE Audio settings. For any blank fields, open the device’s properties in Device Manager.

### 2. Find a driver for your hardware ID

1. In **Device Manager → Sound, video and game controllers**, look for **Intel Smart Sound Technology for Bluetooth LE Audio**. If the entry is missing, check your laptop manufacturer’s support page for your exact model.
2. Right-click that device and choose **Properties → Details → Hardware Ids**. Copy one complete line, including the `INTELAUDIO` prefix.
3. Start with your laptop manufacturer’s driver page and Windows Update. When using the [Microsoft Update Catalog](https://www.catalog.update.microsoft.com/), search for the full hardware ID. Open the driver details and match the supported hardware, Windows release, and architecture to your PC.
4. Download the matching SST package. Extract the CAB into a separate folder and locate the directory containing the INF files, including `IntcAudioBus.inf`, `IntcOED.inf`, and `IntcBtLE.inf`.

> **Example from the video:** Our device ID ended in `DEV_AE33`. We updated SST from `10.29.0.9677` to `10.29.0.12635` using a 101.5 MB CAB. These numbers describe one laptop. Use your own hardware ID to select a package. This repository provides scripts; get drivers from official sources.

### 3. Install the SST package

Open PowerShell **as administrator** and change to the extracted project folder. Replace `C:\SST` with the directory that directly contains your driver’s INF files.

```powershell
.\scripts\install_sst.ps1 -ExtractedDir "C:\SST"
```

The script calls Windows PnPUtil for every `.inf` file at the top level of that directory and writes `install_sst.log` there. **Choose either the command shown in the video or the script above. They perform the same installation.**

Restart Windows. Windows ranks matching drivers and chooses which version to use. Check the active version in Device Manager after the restart.

### 4. Turn on LE Audio and listen

1. Go to **Settings → Bluetooth & devices → Devices** and turn on **Use LE Audio when available**.
2. Enable LE Audio on your earbuds if your manufacturer requires it, then reconnect them.
3. In **Settings → System → Sound → Output**, select your earbuds and play some music.
4. With the earbuds connected, run `.\scripts\check_le_audio.ps1` again.

| Diagnostic field | What it tells you |
| --- | --- |
| `Version` and `Problem` | The active version of each SST component. Problem code `0` means Windows reports the device is working normally. |
| `LEAudioCapableAudioDriverDetected = 1` | Windows detected an LE Audio-capable audio driver. |
| Devices using `apxunit.inf` | Check the audio proxy devices while your earbuds are connected. |

The default output name identifies where sound is routed. To check the active Bluetooth mode, use your headset manufacturer’s app if it displays that information.

### Script reference

| Script | Purpose and parameters |
| --- | --- |
| [check_le_audio.ps1](./scripts/check_le_audio.ps1) | Read-only system, Bluetooth, and SST diagnostics. |
| [install_sst.ps1](./scripts/install_sst.ps1) | Install the extracted SST package from `-ExtractedDir`. |
| [backup_sst.ps1](./scripts/backup_sst.ps1) | Export installed SST packages to `-BackupDir`. This script reads English PnPUtil field names, so results may be incomplete in other display languages. |
| [rollback_sst.ps1](./scripts/rollback_sst.ps1) | Submit older drivers to PnPUtil. Point `-BackupDir` at the folder directly containing the old INF files. Windows selects the active driver. |
| [upgrade_realtek_wuc.ps1](./scripts/upgrade_realtek_wuc.ps1) | Install `HDXSSTASUS.inf` on matching ASUS hardware and set `ForceSST = 1`. |
| [fix_realtek_volume.ps1](./scripts/fix_realtek_volume.ps1) | Change `ForceSST`, reload the Realtek audio device, and restart Windows Audio. |

### Optional: built-in speaker volume issues

**Use these Realtek tools only if the laptop’s internal speakers develop a volume control issue after the SST update.** If the speakers work normally, you’re done at step 4. Both tools require administrator access and use example paths on drive `F:` by default. Supply your own paths explicitly.

- **Driver update:** `upgrade_realtek_wuc.ps1` targets ASUS hardware compatible with `HDXSSTASUS.inf`. Set `-ExtractedDir` to the folder containing that file and `-BackupDir` to the export directory. Our example used Realtek `6.0.9876.1`.
- **Volume control:** `fix_realtek_volume.ps1` exports the device registry key, sets `ForceSST` to `0`, and briefly interrupts audio. Set `-BackupDir` to the export directory. The `-Restore` switch sets the value to `1`; combine it with `-BackupFile` to import a previously exported registry file.

[简体中文 ↑](#chinese) · [Back to English ↑](#english)
