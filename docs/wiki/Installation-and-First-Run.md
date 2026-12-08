# Installation and first run

This page describes the published [v0.1.0 preview](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/tag/v0.1.0). The file name is `gaming-pc-setup-universal.bat`. The window title is Gaming PC Setup.

There is no installer. You download one batch file and open it.

## Download

Download the release attachment. Do not run a copy from an unknown page.

[Download gaming-pc-setup-universal.bat from the v0.1.0 release](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.1.0/gaming-pc-setup-universal.bat)

[Download SHA256SUMS.txt from the same release](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.1.0/SHA256SUMS.txt)

The release also includes [screenshot.png](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.1.0/screenshot.png). That picture uses sample readings. It is not required to run the program.

The README on `main` also links to the batch file in the repository. The v0.1.0 release was built from the current `main` commit. The batch hash below matches both the release asset and `SHA256SUMS.txt` on `main`. After `main` changes, those two copies can differ. Use the release asset.

## Verify the SHA-256 checksum

The published checksum file contains these two lines:

```text
364efa7f1cc1cc9127d7b6867efb6a764f439c3e39684de98cd28ca5759697ee  gaming-pc-setup-universal.bat
7ddf7e52e6fca88422173ec290c2f1b0678d151014b0a03247cdd3242031f01f  docs/screenshot.png
```

GitHub reports the same SHA-256 digest on the release asset `gaming-pc-setup-universal.bat`.

### Check the batch file in PowerShell

Save the batch file. In PowerShell, from the folder that contains it, run:

```powershell
Get-FileHash .\gaming-pc-setup-universal.bat -Algorithm SHA256
```

The hash must be:

`364efa7f1cc1cc9127d7b6867efb6a764f439c3e39684de98cd28ca5759697ee`

If it is different, do not run the file.

### Check with the checksum file

Put `SHA256SUMS.txt` in the same folder as `gaming-pc-setup-universal.bat`. The first line checks that file.

The second line expects the screenshot at `docs/screenshot.png`, relative to the checksum file. The release attachment is named `screenshot.png`, not `docs/screenshot.png`. A check of the published checksum file looks for a `docs` folder. That path does not match the release attachment name.

To check the screenshot itself, run:

```powershell
Get-FileHash .\screenshot.png -Algorithm SHA256
```

The hash must be:

`7ddf7e52e6fca88422173ec290c2f1b0678d151014b0a03247cdd3242031f01f`

That is the same hash as `docs/screenshot.png` in the repository. Only the path written in the published checksum file is different.

## First run

1. Save `gaming-pc-setup-universal.bat` on Windows 10 or Windows 11.
2. Open the batch file. The window title is Gaming PC Setup.
3. Leave the run mode on **Hardware scan only** and choose **Run**.
4. Choose **Open report** after the scan. The report lists device details, controllers, and installed drivers.
5. Choose **Preview changes** when you want to read the privacy and Windows preference list. Preview does not write those settings.

The window starts a hardware summary as soon as it opens. That summary does not need administrator approval. See [Hardware detection](Hardware-Detection-and-Speccy-HWiNFO).

## Run as administrator

Opening the window does not ask for administrator approval.

The program asks when you start an action that changes the PC. The window starts that action with the Windows `runas` verb. Windows shows its approval prompt. If you cancel, the status line is "Administrator approval canceled".

These actions start without that prompt:

- The opening hardware summary (`overview`)
- Hardware scan only (`hardware`)
- Driver review (`drivers`)
- Preview changes (`preview`)

These actions ask for approval when the current account is not already an administrator:

- Full PC setup
- Choose apps, after you confirm the list
- VLC, 7-Zip and HWiNFO
- Hardware scan + VLC
- Repair Windows
- Privacy and debloat
- Install / connect HWiNFO, when HWiNFO must be installed
- Review drivers, after you choose drivers to install
- Undo settings

For Full PC setup, Privacy and debloat, Undo settings, and Choose apps, the account that approves the prompt must be the same account that opened the window. If it is not, the report records: "This action applies to the account that opened Setup. Approve with that same account."

Console use is different. The published `/console` switch runs Full PC setup. The engine then prints: "Approve administrator access when starting this action. Console setup requires Run as administrator." If the console is not already elevated, it exits with code 1. It does not show the graphical approval prompt. See [Run modes](Run-Modes).

## Where files are saved

Read-only runs from the window use a new folder under your temporary directory. The folder name starts with `gaming-pc-` and then a random id.

Administrator actions use a new folder under `%SystemRoot%\Temp`. The elevated process creates that folder. Administrators own it. SYSTEM and Administrators have full control. The account that started the window gets read and execute. The program refuses to use the folder if the parent is a reparse point, or if those permissions do not match.

A console run does not set a folder first. The engine then creates `%TEMP%\gaming-pc-<date>-<process id>\`.

The report file is `report.txt` in that folder. Other files, when a run creates them, are `overview.txt`, `drivers.tsv`, `undo-privacy.reg`, and `worker.log`.

## Windows SmartScreen

The repository does not sign the batch file. `tools/build.py` and the GitHub Actions workflow have no code-signing step.

Windows can warn before it opens an unrecognized file. The exact SmartScreen wording and button labels are not in this source code. That dialog text is unverified here. Check the SHA-256 hash before you use any option in that prompt that continues the launch.

## What the program does not do on first run

The first window does not install apps, change privacy settings, remove Windows apps, install drivers, or repair Windows. Those start only after you choose them.

It does read hardware information for the summary at the top of the window. That read uses Windows management classes on the local PC.

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) builds `pc-ready-kit.bat`. Its checksum file lists these names:

```text
d93aded96101a5f62ea80874e919ce4ccaf5602a1ffb2e6020177fb14abc5245  pc-ready-kit.bat
7ddf7e52e6fca88422173ec290c2f1b0678d151014b0a03247cdd3242031f01f  screenshot.png
```

That first hash is for the batch file on the pull request branch. It is not the hash of the v0.1.0 download.

The pull request stages the screenshot as `screenshot.png` before `sha256sum --check`, so the checksum path matches a release attachment name. The published v0.1.0 checksum file is left as it is. The workflow exits when v0.1.0 already exists, so this pull request does not replace that release.

Report folders created by that branch start with `pc-ready-kit-` instead of `gaming-pc-`.
