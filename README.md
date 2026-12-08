# PC Ready Kit

Set up. Tune up. Game on.

by COGI Industries

Gaming PC setup and repair for Windows. A standalone utility for hardware inventory, driver review, app installs, privacy settings and repair.

[Download v0.1.0 Preview](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.1.0/gaming-pc-setup-universal.bat) · [Releases](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases) · [SHA-256 checksum](SHA256SUMS.txt)

![PC Ready Kit on the hardware scan screen with sample specifications and temperatures](docs/screenshot.png)

[Download v0.1.0 Preview](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.1.0/gaming-pc-setup-universal.bat) is the file to run. Do not use the raw file on `main`. That attachment is named `gaming-pc-setup-universal.bat`. This repository builds `pc-ready-kit.bat`, which is the name a later release will attach.

[SHA256SUMS.txt](SHA256SUMS.txt) in [BowieMoonenTTV/PC-Ready-Kit](https://github.com/BowieMoonenTTV/PC-Ready-Kit) lists `pc-ready-kit.bat` and `screenshot.png`. Put those two files next to the checksum file and run `sha256sum --check SHA256SUMS.txt`. On Windows, `Get-FileHash .\pc-ready-kit.bat -Algorithm SHA256` should match the `pc-ready-kit.bat` line. The checksum already attached to [v0.1.0](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/tag/v0.1.0) still lists `docs/screenshot.png`.

## Quick start

1. Use **Download v0.1.0 Preview** and open `gaming-pc-setup-universal.bat` on Windows 10 or Windows 11.
2. Choose **Hardware scan only** and click **Run**. Open the report to see device details, controllers and installed drivers.
3. Choose **Preview changes** to review the privacy and Windows preferences. Approve the Windows administrator prompt when you choose an install, repair, settings change or undo.

App installation uses [WinGet in Windows App Installer](https://learn.microsoft.com/en-us/windows/package-manager/winget/). Windows 10 needs version 1809 or later for WinGet. Availability depends on Windows version, architecture and the package publisher.

## Run modes

| Mode | What it does |
| --- | --- |
| **Hardware scan only** | Lists Windows-reported CPU, GPU, motherboard, RAM, peripherals, controllers and installed drivers. It does not change the PC. |
| **Choose apps** | Installs the apps you check. Nothing starts checked. Choices include Steam, Epic Games Launcher, Discord, Minecraft Launcher, Prism Launcher, Vortex, OBS Studio, Firefox, Spotify, LibreOffice, Notepad++, VLC, 7-Zip, HWiNFO, Speccy, Bitwarden, Tailscale and NVDA. The official Minecraft Launcher uses the Microsoft Store. NVDA is never installed unless you check it. |
| **Driver review** | Looks for matching drivers offered by Windows Update and lets you review the results before installing. Installing the drivers you select tries to create a restore point first. |
| **Repair Windows** | Runs DISM with local repair sources, then runs System File Checker. |
| **Privacy and debloat** | Applies Windows privacy settings and selected Windows tweaks, then removes eligible optional Windows apps. **Undo settings** restores registry values from the most recent backup. Reinstall removed apps through the Microsoft Store. |
| **VLC, 7-Zip and HWiNFO** | Installs or updates those utilities. **Hardware scan + VLC** scans first and installs VLC. |
| **Full PC setup** | Runs a hardware inventory and Defender quick scan, checks Windows Update, applies privacy settings, removes eligible optional Windows apps and installs the gaming and utility bundle, including Speccy. Bitwarden, Tailscale and NVDA are not part of this bundle. |

Before Full PC setup, Privacy and debloat, app installs, HWiNFO install, repair and driver installs, PC Ready Kit tries to create a System Restore point. If System Protection is off, or Windows has already created a restore point in about the last 24 hours, PC Ready Kit writes that in the report and continues. It does not turn System Protection on, and it does not change how often Windows allows a new point.

PC Ready Kit saves its reports locally. Read-only runs use your temporary folder. Administrator actions use a protected folder under `%SystemRoot%\Temp` with read access for the account that started PC Ready Kit. Windows Update, Defender updates and app installers use their normal online services when chosen. Windows diagnostic data limits vary by edition.

The setup report displays the memory speed reported by Windows. Check the DIMM label, motherboard specifications or BIOS to confirm supported XMP or EXPO profiles.

## Console mode

`pc-ready-kit.bat /console` runs a build from this repository in the terminal without the window. The v0.1.0 preview file is `gaming-pc-setup-universal.bat`. With no mode, `/console` on `pc-ready-kit.bat` runs **Hardware scan only**. That scan is read-only. It does not open Windows Update or Notepad.

```text
pc-ready-kit.bat /console
pc-ready-kit.bat /console hardware
pc-ready-kit.bat /console full
pc-ready-kit.bat /console help
```

`/console full` is the earlier console behavior: Full PC setup, then Windows Update settings and the report in Notepad. Other console modes print the report path and wait. Modes that change the PC still need administrator approval.

Mode names: `hardware`, `full`, `apps`, `utilities`, `hardware-vlc`, `drivers`, `install-drivers`, `repair`, `privacy`, `preview`, `overview`, `hwinfo`, `undo`.

Choose apps from the window when you can. A console app install reads `GAMING_PC_SELECTED_APPS` (package ids separated by semicolons). A console driver install reads `GAMING_PC_SELECTED_DRIVERS` after a driver review.

## Accessibility

The window uses Segoe UI at 12 point, with a larger layout so labels and buttons have room. **High contrast** follows Windows high contrast mode. The same button switches to black, white and yellow while Windows high contrast is off.

Buttons and the run-mode list have Alt-key shortcuts. Alt+M moves to the run mode, Alt+R runs it, and Alt+P previews changes. Every button, checkbox list and app list has an accessible name and a description. Tab order follows the screen: sensors, run mode, tweaks, preview, high contrast, progress, Run, the report and driver actions, then the log.

Status text and progress milestones are exposed to screen readers such as NVDA and Narrator. NVDA is only an optional app in Choose apps. PC Ready Kit never installs it on its own, in Full PC setup, or in any other mode.

## Live temperatures

**Install / connect HWiNFO** opens an installed copy or installs it through WinGet. Open HWiNFO Sensors Settings and enable **Shared Memory Support** if needed. PC Ready Kit reads the local sensor feed automatically when HWiNFO makes it available. **Use CSV log** connects an active sensor CSV file. Shared memory in the free edition of HWiNFO is time-limited. [HWiNFO licensing](https://www.hwinfo.com/licenses/)

## Recommended extras

PC Ready Kit does not install these.

- [Grok Bot](https://grok.com/bot/download) has no WinGet package. The **Grok Bot** button opens this download page in your browser.

## Build and test

The original PowerShell and WinForms source is in [src](src). Run Python 3 from the repository root.

```powershell
python tools/build.py
python tools/build.py --check
```

The builder embeds the source and preserves the standalone batch's Windows line endings. A batch built from this repository should match [SHA256SUMS.txt](SHA256SUMS.txt). That file uses the attachment names `pc-ready-kit.bat` and `screenshot.png`.

Run `powershell.exe -NoProfile -File tests/Smoke.ps1` from an administrator Windows PowerShell session in a disposable Windows VM. The smoke test checks the packaged app, read-only actions, and privacy apply and undo using temporary registry keys.

Publishing the preview is a manual GitHub Actions run of **Windows smoke test** with **Publish the v0.1.0 preview** turned on. A commit message cannot publish a release.

## Tested systems

The previous public batch completed a user-reported full setup on Windows 11 Pro build 26300 with a Ryzen 7 7800X3D and Radeon RX 9070 XT. See the preview release notes for the Windows VM smoke result. The screenshot uses sample readings.

Released under the MIT license. Copyright (c) 2026 BowieMoonen.
