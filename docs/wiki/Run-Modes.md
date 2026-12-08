# Run modes

This page describes Gaming PC Setup as published in v0.1.0. The mode names below are the labels in that window. The internal names are what the program passes to the engine.

The window opens on **Hardware scan only**.

## Modes in the list

| Window label | Internal name | What the published preview does |
| --- | --- | --- |
| Hardware scan only | `hardware` | Reads device specs, controllers, and installed drivers. Does not change the PC. No administrator prompt. |
| Full PC setup | `full` | Hardware inventory, a Windows Update software search, a Defender signature update and quick scan, an installed-app and startup list, privacy settings, optional Windows tweaks you selected, removal of eligible optional apps, then a fixed app bundle. Asks for administrator approval. |
| Choose apps | `apps` | Opens the app picker. Installs the apps you check. Asks for administrator approval after you confirm. |
| VLC, 7-Zip and HWiNFO | `utilities` | Installs or updates those three programs through WinGet. Asks for administrator approval. |
| Hardware scan + VLC | `hardware-vlc` | Runs the hardware inventory, then installs or updates VLC. Asks for administrator approval. |
| Driver review | `drivers` | Lists installed drivers, then searches Windows Update for matching drivers. Does not install them. No administrator prompt. |
| Repair Windows | `repair` | Runs DISM with local sources, then System File Checker. Asks for administrator approval. |
| Privacy and debloat | `privacy` | Applies privacy defaults and the Windows tweaks you selected, then removes eligible optional Windows apps for this account. Asks for administrator approval. |

The detail line under the list changes with the selection. For the published preview those lines are:

- Hardware scan only: "Read device specs, controllers and installed drivers."
- Full PC setup: "Check updates, scan with Defender, apply selected preferences and install apps."
- Choose apps: "Pick gaming, streaming and productivity apps to install."
- VLC, 7-Zip and HWiNFO: "Install or update three utilities through WinGet."
- Hardware scan + VLC: "Scan hardware and install or update VLC."
- Driver review: "Search Windows Update for matching drivers, then review the list."
- Repair Windows: "Run DISM using local sources, then check protected files with SFC."
- Privacy and debloat: "Apply privacy defaults and the Windows tweaks you selected."

## Buttons that start other actions

These are not items in the run-mode list. Each one starts its own internal mode.

| Button | Internal name | What it does |
| --- | --- | --- |
| Run | the selected mode | Starts the mode in the list. For Choose apps, Run opens the picker instead of installing immediately. |
| Preview changes | `preview` | Lists privacy and tweak changes. Does not write them. No administrator prompt. |
| Windows tweaks | none | Saves which optional tweaks to include. It does not apply them. They apply during Full PC setup or Privacy and debloat. |
| Install / connect HWiNFO | `hwinfo` only if install is required | Opens an installed HWiNFO, or installs it through WinGet. Install asks for administrator approval. |
| Use CSV log | none | Asks you to pick a local HWiNFO CSV file. |
| Open report | none | Opens `report.txt` in Notepad. Disabled until a report file exists. |
| Review drivers | `install-drivers` after you confirm | Shows `drivers.tsv` from the last driver review. Installing the checked rows asks for administrator approval. |
| Undo settings | `undo` | Restores registry values from the latest backup. Asks for administrator approval. Disabled until a backup exists. |
| Windows Update | none | Opens Windows Update settings (`ms-settings:windowsupdate`). |
| Game Controllers | none | Opens `joy.cpl` through `control.exe`. |

During a run the Run button reads **Running...** and the other action buttons are disabled. When that mode finishes, Run reads **Run again**. If you change the mode, it reads **Run** again. You cannot close the window while a run is active. The status line then reads "Setup is still running. Keep this window open."

## Full PC setup, step by step

Full PC setup runs these steps, in this order:

1. System hardware inventory
2. Peripherals and device status
3. Windows Update check. This searches for software updates. It does not install them. The report says "Open Windows Update to review and install system updates."
4. Defender signatures and quick scan. It tries `Update-MpSignature`, then runs `Start-MpScan -ScanType QuickScan`. A signature-update failure is recorded. The quick scan still runs.
5. Installed apps and startup. This lists desktop apps, Store app names, and startup entry names. It does not disable startup entries.
6. Windows privacy and preferences. See [Privacy controls](Privacy-Controls).
7. Remove optional Windows apps. The names are `Microsoft.BingNews`, `Microsoft.BingWeather`, `Microsoft.Getstarted`, `Microsoft.MicrosoftSolitaireCollection`, and `Microsoft.WindowsFeedbackHub`. If you selected the Copilot tweak, it also includes `Microsoft.Copilot`. Removal uses `Remove-AppxPackage` for the current account. Packages marked non-removable are skipped. This does not remove provisioned packages for new accounts.
8. Steam and Epic Games Launcher, through WinGet.
9. OBS Studio, VLC, 7-Zip, HWiNFO, and Malwarebytes, through WinGet. Speccy is not in this step.
10. Final report. The report includes the issue count and the registry undo path when that file exists.

## Repair Windows

Repair runs:

1. `dism.exe /Online /Cleanup-Image /RestoreHealth /LimitAccess`
2. `sfc.exe /scannow`

`/LimitAccess` tells DISM to use local repair sources. Exit code 3010 is reported as "Windows requested a restart to complete repair." Any other non-zero exit code is recorded as a failure.

## Progress lines

The engine prints lines in this shape:

```text
[######----]  60%  ETA 00:12:00  message
```

The bar is ten characters. The ETA comes from the planned seconds on each step and the time already used. It is an estimate. At each new 10 percent mark the engine calls `Console.Beep` at 880 Hz for 75 milliseconds. Whether you hear that beep from the window was not verified for this wiki.

When the run finishes, the engine prints the report path and the issue count. If any issue was recorded, the process exits with code 1. Otherwise it exits with code 0.

The window shows the percent, the ETA, and the message. The log keeps the newest text. If the log passes 200,000 characters, it drops the oldest text down to 150,000 characters.

## The /console switch

The published batch file has one command-line switch: `/console`. The comparison is case-insensitive. Any other first argument is ignored, and the window opens.

`/console` does not take a mode in this preview. It does not set a setup folder. The engine treats a missing mode as `full`. So `/console` runs Full PC setup.

When that console run finishes, because no setup folder was set, the engine opens Windows Update settings and opens the report in Notepad.

There is no `/console help` in the published file. Extra words after `/console` are ignored.

The console path does not hash the batch file before it runs. The window does. If the batch file changes after the window launches, the worker stops with "The batch changed after launch. Close Setup and reopen the downloaded batch."

## Environment variables the engine reads

The window sets these. They are not command-line switches in v0.1.0.

| Variable | Role |
| --- | --- |
| `GAMING_PC_SETUP_FILE` | Full path of the batch file. |
| `GAMING_PC_SETUP_DIR` | Report folder. Empty for `/console`, which makes the engine create one. |
| `GAMING_PC_SETUP_MODE` | Internal mode name. Empty means `full` in this preview. |
| `GAMING_PC_STARTED_BY` | Account id of the person who opened the window. |
| `GAMING_PC_TWEAKS` | Optional tweak ids, separated by semicolons. |
| `GAMING_PC_SELECTED_DRIVERS` | Driver identities from the review list, separated by semicolons. |
| `GAMING_PC_SELECTED_APPS` | WinGet ids from the picker, separated by semicolons. |
| `GAMING_PC_UNDO_PATH` | Backup file used by Undo settings. |
| `GAMING_PC_UNDO_DIGEST` | SHA-256 of that backup, encoded as Base64. |

An unknown mode throws "Unknown setup action." The known modes are `full`, `hardware`, `hardware-vlc`, `utilities`, `drivers`, `install-drivers`, `repair`, `overview`, `preview`, `privacy`, `hwinfo`, `undo`, and `apps`.

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) changes console behavior and the default when the mode is missing.

A missing mode becomes `hardware`, not `full`. The console command sets that default itself.

```text
pc-ready-kit.bat /console
pc-ready-kit.bat /console hardware
pc-ready-kit.bat /console full
pc-ready-kit.bat /console help
```

`/console` with no mode runs Hardware scan only. That scan does not open Windows Update or Notepad.

`/console help`, `/console /?`, `/console -h`, and `/console --help` print the mode list and exit. They do not change the PC.

An unknown mode prints `Unknown console mode` and `Run: <file> /console help`, then exits with code 1.

The help text also lists `preview`, `drivers`, `repair`, `privacy`, `utilities`, `hardware-vlc`, `overview`, `hwinfo`, `apps`, `undo`, and `install-drivers`.

Only `/console full` opens Windows Update settings and the report in Notepad. Other console modes print the report path and wait for a key.

Console help says app installs read `GAMING_PC_SELECTED_APPS` and driver installs read `GAMING_PC_SELECTED_DRIVERS`. The console command still does not prompt you to pick apps or drivers. The window does that.

Before Full PC setup, Privacy and debloat, app installs, the utilities install, Hardware scan + VLC, HWiNFO install, Repair Windows, and selected driver installs, the engine calls `Checkpoint-Computer`. Hardware scan, driver review, preview, undo, and the opening summary do not.

The restore-point description is `PC Ready Kit before <mode>`, cut at 64 characters. The type is `DEVICE_DRIVER_INSTALL` for driver installs, `APPLICATION_INSTALL` for app installs, utilities, Hardware scan + VLC, and HWiNFO install, and `MODIFY_SETTINGS` otherwise. `-Confirm:$false` is set so the call does not wait for a prompt.

If System Protection is off, or Windows refuses because a point was created in about the last 24 hours, the report says no point was created and the run continues. The code looks for phrases such as `1440`, `24 hours`, `already been created`, `disabled`, `System Protection`, `80070422`, and `80042302`. It does not turn System Protection on. It does not change the 24-hour limit. Undo is still the registry backup, not System Restore.

The mode detail lines in that pull request also say when a mode creates a restore point, and they say that Hardware scan only and Driver review do not change the PC.
