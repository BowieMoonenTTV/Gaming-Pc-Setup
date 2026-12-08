# Gaming PC Setup

A standalone Windows setup and repair utility with hardware inventory, driver review, app installs, and privacy controls.

**[Download the Windows batch](https://github.com/BowieMoonenTTV/Gaming-Pc-Setup/blob/f9bc1417a6d0cc03ce7405e1ccb953b1a2a8221f/gaming-pc-setup-universal.bat)**

## Quick start

1. On the download page, click **Download raw file** to save `gaming-pc-setup-universal.bat`.
2. Open the batch on a Windows 10 or 11 PC and approve the Windows administrator prompt.
3. Choose **Hardware scan only** and click **Start setup**. Click **Open report** when the scan finishes.

App installation modes use WinGet, which is part of [Windows App Installer](https://learn.microsoft.com/en-us/windows/package-manager/winget/).

## Run modes

| Mode | What it does |
| --- | --- |
| **Hardware scan only** | Lists Windows-reported PC specs, RAM speeds, peripherals, game controllers, and installed drivers. |
| **Driver review** | Finds matching drivers through Windows Update. Use **Review drivers** to select packages to install. The list filters out firmware entries it can identify. |
| **Repair Windows** | Runs DISM with local repair sources, then runs System File Checker. |
| **Privacy and debloat** | Applies optional Windows privacy controls and the selected **Windows tweaks**. Use **Preview changes** first and **Undo settings** to restore registry values from the latest backup. |
| **VLC, 7-Zip and HWiNFO** | Installs or updates those three utilities. **Hardware scan + VLC** runs the inventory and adds VLC. |
| **Full PC setup** | Runs the hardware inventory, checks Windows Update, runs a Defender quick scan, applies privacy settings, removes optional inbox apps, and installs or updates Steam, Epic Games Launcher, OBS Studio, VLC, 7-Zip, HWiNFO, Speccy, and Malwarebytes. |

## Reports and temperatures

Setup saves `report.txt` in a `gaming-pc-*` folder under `%TEMP%`. Registry changes also produce an `undo-privacy.reg` backup. Windows Update, Defender updates, and WinGet downloads use their normal online services.

To see live temperatures, start CSV logging in HWiNFO’s sensor window, then select that file with **Connect HWiNFO log**.

## Verify the download

Run this from the folder where you saved the batch.

```powershell
Get-FileHash .\gaming-pc-setup-universal.bat -Algorithm SHA256
```

Expected SHA-256

`c8c6a2648819695a22b5ceab10a7f3790298adb7450284205c2d703ee7553577`
