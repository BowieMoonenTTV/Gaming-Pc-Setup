# Gaming PC Setup

A standalone Windows utility for hardware inventory, driver review, app installs, privacy settings and repair.

[Download the Windows batch](https://raw.githubusercontent.com/BowieMoonenTTV/Gaming-Pc-Setup/main/gaming-pc-setup-universal.bat) · [Releases](https://github.com/BowieMoonenTTV/Gaming-Pc-Setup/releases) · [SHA-256 checksum](SHA256SUMS.txt)

![Gaming PC Setup on the hardware scan screen with sample specifications and temperatures](docs/screenshot.png)

## Quick start

1. Save `gaming-pc-setup-universal.bat` and open it on Windows 10 or Windows 11.
2. Choose **Hardware scan only** and click **Run**. Open the report to see device details, controllers and installed drivers.
3. Choose **Preview changes** to review the privacy and Windows preferences. Approve the Windows administrator prompt when you choose an install, repair, settings change or undo.

App installation uses [WinGet in Windows App Installer](https://learn.microsoft.com/en-us/windows/package-manager/winget/). Windows 10 needs version 1809 or later for WinGet. Availability depends on Windows version, architecture and the package publisher.

## Run modes

| Mode | What it does |
| --- | --- |
| **Hardware scan only** | Lists Windows-reported CPU, GPU, motherboard, RAM, peripherals, controllers and installed drivers. |
| **Choose apps** | Installs the apps you check. Choices include Steam, Epic Games Launcher, Discord, Minecraft Launcher, Prism Launcher, Vortex, OBS Studio, Firefox, Spotify, LibreOffice, Notepad++, VLC, 7-Zip and HWiNFO. The official Minecraft Launcher uses the Microsoft Store. |
| **Driver review** | Looks for matching drivers offered by Windows Update and lets you review the results before installing. |
| **Repair Windows** | Runs DISM with local repair sources, then runs System File Checker. |
| **Privacy and debloat** | Applies Windows privacy settings and selected Windows tweaks, then removes eligible optional Windows apps. **Undo settings** restores registry values from the most recent backup. Reinstall removed apps through the Microsoft Store. |
| **VLC, 7-Zip and HWiNFO** | Installs or updates those utilities. **Hardware scan + VLC** scans first and installs VLC. |
| **Full PC setup** | Runs a hardware inventory and Defender quick scan, checks Windows Update, applies privacy settings, removes eligible optional Windows apps and installs the existing gaming and utility bundle. |

Setup saves its reports locally. Read-only runs use your temporary folder. Administrator actions use a protected folder under `%SystemRoot%\Temp` with read access for the account that started Setup. Windows Update, Defender updates and app installers use their normal online services when chosen. Windows diagnostic data limits vary by edition.

The setup report displays the memory speed reported by Windows. Check the DIMM label, motherboard specifications or BIOS to confirm supported XMP or EXPO profiles.

## Live temperatures

**Install / connect HWiNFO** opens an installed copy or installs it through WinGet. Open HWiNFO Sensors Settings and enable **Shared Memory Support** if needed. Setup reads the local sensor feed automatically when HWiNFO makes it available. **Use CSV log** connects an active sensor CSV file. Shared memory in the free edition of HWiNFO is time-limited. [HWiNFO licensing](https://www.hwinfo.com/licenses/)

## Build and test

The original PowerShell and WinForms source is in [src](src). Run Python 3 from the repository root.

```powershell
python tools/build.py
python tools/build.py --check
```

The builder embeds the source and preserves the standalone batch's Windows line endings. Verify a downloaded copy with `Get-FileHash .\gaming-pc-setup-universal.bat -Algorithm SHA256` and compare it with [SHA256SUMS.txt](SHA256SUMS.txt).

Run `powershell.exe -NoProfile -File tests/Smoke.ps1` from an administrator Windows PowerShell session in a disposable Windows VM. The smoke test checks the packaged app, read-only actions, and privacy apply and undo using temporary registry keys.

## Tested systems

The previous public batch completed a user-reported full setup on Windows 11 Pro build 26300 with a Ryzen 7 7800X3D and Radeon RX 9070 XT. See the preview release notes for the Windows VM smoke result. The screenshot uses sample readings.
