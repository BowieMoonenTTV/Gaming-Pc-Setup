# PC Ready Kit

![PC Ready Kit icon: pixel-art gaming PC with a green check mark](../../assets/icon-256.png)

PC Ready Kit is a Windows tool for gaming PC setup and repair. The project tagline is "Set up. Tune up. Game on." The descriptive line is "Gaming PC setup and repair for Windows."

The creator is BowieMoonen. The GitHub repository is [BowieMoonenTTV/PC-Ready-Kit](https://github.com/BowieMoonenTTV/PC-Ready-Kit). It was formerly named Gaming-Pc-Setup.

## What you can download today

The latest release is [PC Ready Kit v0.2.0](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/tag/v0.2.0).

[Download pc-ready-kit.bat](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.2.0/pc-ready-kit.bat)

That file is the current program. Its window title is **PC Ready Kit**. The tagline is "Set up. Tune up. Game on."

The older preview, [Gaming PC Setup v0.1.0 Preview](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/tag/v0.1.0), is superseded by v0.2.0. Its file name is `gaming-pc-setup-universal.bat`.

BIOS keys and memory-speed notes are on [RAM speed and BIOS keys](RAM-speed-and-BIOS-keys).

## Who it is for

It is for someone setting up or repairing a Windows 10 or Windows 11 PC. The work it can do includes a hardware inventory, a driver review, app installs, privacy settings, and Windows file repair.

App installs use WinGet from Windows App Installer. The README says Windows 10 needs version 1809 or later for WinGet. The program itself checks that `winget.exe` is installed. It does not check the Windows build number before it calls WinGet.

## What the preview does

You open one window and pick a run mode. Read-only actions start without an administrator prompt. Actions that change the PC ask for administrator approval at that moment.

The preview can:

- List CPU, GPU, motherboard, memory, storage, network adapters, peripherals, game controllers, and installed drivers, as Windows reports them.
- Install apps you check. Every app starts unchecked.
- Search Windows Update for matching drivers, then install only the ones you select.
- Apply privacy settings and optional Windows tweaks, and remove a short list of optional Windows apps for the current account.
- Run DISM with local repair sources, then System File Checker.
- Read CPU and GPU temperatures from HWiNFO when that program exposes them.

Full PC setup installs a fixed bundle that includes Malwarebytes and does not include Speccy. Speccy is an optional download. See [App picker](App-Picker).

Setup writes a local report. It does not upload that report.

![Gaming PC Setup v0.1.0 window. The title is Gaming PC Setup. The subtitle is Hardware inventory, driver review and Windows repair. Run mode is Hardware scan only. Buttons read Install / connect HWiNFO, Use CSV log, Windows tweaks, Preview changes, Run, Open report, Review drivers, Undo settings, Windows Update, and Game Controllers. The specification lines, temperatures, 100 percent bar, and log text in this picture are sample values from the screenshot helper. They are not a live PC and not the wording of a real hardware report.](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.1.0/screenshot.png)

The picture above is the preview screenshot. The README says it uses sample readings. The helper in `tests/WindowSmoke.cs` writes the sample PC name, the sample temperatures, and the sample log text. A real scan uses the wording in [Hardware detection](Hardware-Detection-and-Speccy-HWiNFO).

## Pages

- [Installation and first run](Installation-and-First-Run)
- [Run modes](Run-Modes)
- [App picker](App-Picker)
- [Hardware detection, Speccy, and HWiNFO](Hardware-Detection-and-Speccy-HWiNFO)
- [Drivers and updates](Drivers-and-Updates)
- [Privacy controls](Privacy-Controls)
- [Accessibility](Accessibility)
- [Troubleshooting and FAQ](Troubleshooting-and-FAQ)
- [Building from source and CI](Building-from-Source-and-CI)
- [Release checklist](Release-Checklist)
- [Contributing](Contributing)
- [License](License)

## Coming in the next release (PR #1)

Pull request #1 changes the window title to **PC Ready Kit**. The window then shows three lines:

- Set up. Tune up. Game on.
- by COGI Industries
- Gaming PC setup and repair for Windows

The same three lines are written at the top of the report and printed in console mode. The built file in that branch is `pc-ready-kit.bat`. The v0.1.0 download stays `gaming-pc-setup-universal.bat`. That pull request does not republish v0.1.0. The publish job exits if the v0.1.0 release already exists.

That pull request also adds opt-in Bitwarden, Tailscale, and NVDA, puts Speccy in the picker, adds a Grok Bot link, tries to create a restore point before changes, uses a 16 point font, a text size control, and a high contrast control, adds screen-reader names and Alt-key shortcuts, documents `/console`, fixes the release checksum file layout, and adds an MIT `LICENSE`. Each of those is described on the page it belongs to, under the same heading.
