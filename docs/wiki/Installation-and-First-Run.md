# Installation and first run

The current download is [PC Ready Kit v0.2.0](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/tag/v0.2.0). The file name is `pc-ready-kit.bat`. The window title is PC Ready Kit.

There is no installer. You download one batch file and open it. Installing apps, changing settings, repairing Windows, or installing drivers needs administrator approval. A hardware scan does not.

The older preview, [Gaming PC Setup v0.1.0](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/tag/v0.1.0), is superseded by v0.2.0.

## Download

Download the release attachment. Do not run a copy from an unknown page.

[Download pc-ready-kit.bat from the v0.2.0 release](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.2.0/pc-ready-kit.bat)

[Download SHA256SUMS.txt from the same release](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.2.0/SHA256SUMS.txt)

The release also includes [pc-ready-kit.ico](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/download/v0.2.0/pc-ready-kit.ico). You do not need that file to run the program. The batch file already contains the icon.

## Verify the SHA-256 checksum

The first line of the published checksum file is:

```text
1a9f3f40712ba607f3322110c02d8fd786d08291330fcd0968232084317dc568  pc-ready-kit.bat
```

### Check the batch file in PowerShell

Save the batch file. In PowerShell, from the folder that contains it, run:

```powershell
Get-FileHash .\pc-ready-kit.bat -Algorithm SHA256
```

The hash must be:

`1a9f3f40712ba607f3322110c02d8fd786d08291330fcd0968232084317dc568`

If it is different, do not run the file.

### Check with the checksum file

Put `SHA256SUMS.txt` in the same folder as `pc-ready-kit.bat`. The first line checks the program file.

The second line names `screenshot.png`. That sample picture is not attached to v0.2.0. A full check of the checksum file fails on that second line until the picture is in the same folder. The program check is the first line, and `Get-FileHash` above.

## First run

1. Save `pc-ready-kit.bat` on Windows 10 or Windows 11.
2. Open the batch file. The window title is PC Ready Kit.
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
