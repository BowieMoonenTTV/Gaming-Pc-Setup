# App picker

This page lists every app the source installs, with the WinGet id from the source. Package names are the ids the program passes to `winget.exe`. It does not invent a different id at install time.

Choose apps starts with every box unchecked. Nothing is installed until you check at least one app and choose **Install selected**. Cancel closes the picker and installs nothing.

## How an install runs

The program finds `winget.exe` inside the installed `Microsoft.DesktopAppInstaller` package. If that file is missing, it stops with "WinGet is unavailable. Install or update Windows App Installer."

For each selected id it runs:

```text
winget install --id <id> --exact --source <source> --silent --disable-interactivity --accept-source-agreements --accept-package-agreements
```

The source is `msstore` for `9PGW18NPBZV5`. Every other id uses `winget`.

Exit code 0 is reported as "installed or updated." These exit codes are reported as "already installed or has no applicable update":

- `0x8A15002B`
- `0x8A150061`
- `0x8A15010D`

Any other exit code is recorded as "WinGet exit code" plus the code. One failed app does not stop the rest of the list.

The picker only accepts ids that are in its catalog. Any other id throws "Choose one or more apps from the setup catalog." Selected ids are installed in catalog order, not in the order you checked them.

The README says availability depends on Windows version, architecture, and the package publisher.

## Apps in the v0.1.0 picker

| App | What the window says it is for | WinGet id |
| --- | --- | --- |
| Steam | Game launcher | `Valve.Steam` |
| Epic Games Launcher | Game launcher | `EpicGames.EpicGamesLauncher` |
| Discord | Voice and chat | `Discord.Discord` |
| Minecraft Launcher | Official launcher via Microsoft Store | `9PGW18NPBZV5` |
| Prism Launcher | Minecraft Java modpacks and instances | `PrismLauncher.PrismLauncher` |
| Vortex | Nexus Mods manager for supported games | `NexusMods.Vortex` |
| OBS Studio | Recording and streaming | `OBSProject.OBSStudio` |
| Firefox | Web browser | `Mozilla.Firefox` |
| Spotify | Music and podcasts | `Spotify.Spotify` |
| LibreOffice | Documents, spreadsheets and slides | `TheDocumentFoundation.LibreOffice` |
| Notepad++ | Plain text and configuration files | `Notepad++.Notepad++` |
| VLC | Media player | `VideoLAN.VLC` |
| 7-Zip | Compressed files | `7zip.7zip` |
| HWiNFO | Hardware monitoring | `REALiX.HWiNFO` |

The list accessible name is "Optional apps."

## Apps Full PC setup installs that are not in the picker

Full PC setup does not open the picker. It installs this fixed list:

| Step | WinGet id |
| --- | --- |
| Steam and Epic Games Launcher | `Valve.Steam` |
| Steam and Epic Games Launcher | `EpicGames.EpicGamesLauncher` |
| OBS, VLC, 7-Zip, HWiNFO, Speccy and Malwarebytes | `OBSProject.OBSStudio` |
| OBS, VLC, 7-Zip, HWiNFO, Speccy and Malwarebytes | `VideoLAN.VLC` |
| OBS, VLC, 7-Zip, HWiNFO, Speccy and Malwarebytes | `7zip.7zip` |
| OBS, VLC, 7-Zip, HWiNFO, Speccy and Malwarebytes | `REALiX.HWiNFO` |
| OBS, VLC, 7-Zip, HWiNFO, Speccy and Malwarebytes | `Piriform.Speccy` |
| OBS, VLC, 7-Zip, HWiNFO, Speccy and Malwarebytes | `Malwarebytes.Malwarebytes` |

Speccy (`Piriform.Speccy`) and Malwarebytes (`Malwarebytes.Malwarebytes`) are in that bundle. They are not in the v0.1.0 picker, so Choose apps cannot select them.

Other modes install a smaller set:

- VLC, 7-Zip and HWiNFO installs `VideoLAN.VLC`, `7zip.7zip`, and `REALiX.HWiNFO`.
- Hardware scan + VLC installs `VideoLAN.VLC`.
- Install / connect HWiNFO installs `REALiX.HWiNFO` only when it cannot open an installed copy.

The program does not launch Speccy or Malwarebytes after install. It does try to open HWiNFO. See [Hardware detection](Hardware-Detection-and-Speccy-HWiNFO).

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) adds four rows to the picker. They still start unchecked.

| App | What the window says it is for | WinGet id |
| --- | --- | --- |
| Speccy | Hardware specifications | `Piriform.Speccy` |
| Bitwarden | Password manager | `Bitwarden.Bitwarden` |
| Tailscale | Private network | `Tailscale.Tailscale` |
| NVDA | Screen reader. Installs only if you check it | `NVAccess.NVDA` |

The picker help text in that branch says "Nothing is checked yet." The list description says NVDA is never installed unless you check it there.

NVDA is not in Full PC setup or in any other automatic install. The smoke test fails the build if `NVAccess.NVDA` appears in `src/RunModes.ps1`. Speccy stays in the Full PC setup bundle.

Bitwarden and Tailscale are picker-only. They are not in the Full PC setup bundle.

Malwarebytes stays in the Full PC setup bundle and stays out of the picker.

### Grok Bot

That pull request adds a **Grok Bot** button. The accessible description says it opens `https://grok.com/bot/download` in the browser and that setup does not install Grok Bot. There is no WinGet id for it in the source. The button calls the same open-command path as the other external links. It is not an install.
