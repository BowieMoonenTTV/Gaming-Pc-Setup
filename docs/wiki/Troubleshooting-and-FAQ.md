# Troubleshooting and FAQ

Answers on this page come from the messages and branches in the v0.1.0 source. The window title in that preview is Gaming PC Setup.

Where a Windows dialog is not in the source, the page says the wording is unverified.

## The file will not start

Check the SHA-256 hash in [Installation and first run](Installation-and-First-Run). If the hash does not match, do not run the file.

The repository does not code-sign the batch file. Windows may show a SmartScreen or protected-PC prompt. The exact words and buttons of that prompt are not in the source. That dialog is unverified here.

If the window fails while it is compiling its interface, it shows a message box titled "Gaming PC Setup" with the exception text, and the batch exits with code 1.

## It asks for administrator approval, or it never asks

Opening the window does not ask. Hardware scan only, Driver review, Preview changes, and the summary at the top of the window do not ask.

Full PC setup, app installs, the utility installs, Hardware scan + VLC, Repair Windows, Privacy and debloat, an HWiNFO install, a driver install, and Undo settings do ask, unless you are already an administrator.

If you cancel the prompt, the status line is "Administrator approval canceled".

`/console` in this preview runs Full PC setup. It does not show the graphical prompt. If that console is not already elevated, it prints "Approve administrator access when starting this action. Console setup requires Run as administrator." and exits with code 1.

For Full PC setup, Privacy and debloat, Undo settings, and Choose apps, the approving account must be the account that opened the window. Otherwise the report says "This action applies to the account that opened Setup. Approve with that same account."

## The window will not close

If a run is still active, closing the window is cancelled. The status line is "Setup is still running. Keep this window open." Wait until Run no longer says Running....

## Where is the report?

The log prints `Report saved to` and the path. **Open report** opens that `report.txt` in Notepad. The button stays disabled until the file exists.

From the window, a read-only run uses a `gaming-pc-` folder in your temporary directory. An administrator action uses a `gaming-pc-` folder in `%SystemRoot%\Temp`. A `/console` run creates `%TEMP%\gaming-pc-<date>-<process id>\`.

Elevated runs also write `worker.log` in that folder. The window reads it while the run is active.

If the issue count is greater than zero, the engine exits with code 1. Each issue is in the report as "Needs attention -" plus the message. When the bar reached 100 percent, the status line is "Finished with issues. See the report." If it stopped earlier, the status line is "Setup stopped. See the log."

## WinGet failed

"WinGet is unavailable. Install or update Windows App Installer." means `winget.exe` was not found in the Desktop App Installer package.

"Choose one or more apps from the setup catalog." means the selection was empty or contained an id the picker does not list.

A line "WinGet exit code" plus a code means WinGet returned something other than 0, `0x8A15002B`, `0x8A150061`, or `0x8A15010D`. Those three codes are treated as already installed or no applicable update. The README says a package can be unavailable because of Windows version, architecture, or the publisher.

## Driver install did not finish

Run Driver review first. **Review drivers** stays disabled until `drivers.tsv` exists.

"Select at least one driver in Driver review first." means the selection was empty or the identity was not a Windows Update id and revision.

"A selected driver is no longer offered. Run Driver review again to refresh the list." means Windows Update no longer returns that driver.

"Review the driver terms in Windows Update." means the update license is not accepted. "Install this interactive package in Windows Update." means the package can ask for input. This program will not install either of those. Their row status is not "Ready for selection", and the review list will not keep them checked.

"Windows Update did not finish downloading this driver." "Restart Windows before installing more drivers." "Windows Update is busy. Try again when it finishes." These stop that driver. A failed result includes "Driver result", the result code, and the HRESULT.

If Windows asks for a restart after a successful driver, the report says to restart and to review the remaining drivers afterward. The other selected drivers wait.

The program skips firmware, BIOS, and UEFI packages on purpose.

## Privacy changes and undo

Preview changes does not write settings and does not create `undo-privacy.reg`.

Undo settings stays disabled until that file exists. If you edit the file, the window says "The backup file changed after setup. Registry restore paused." The engine says "The registry backup changed after setup."

After a successful undo, sign out and back in. The report says "Registry settings restored. Sign out to refresh Windows preferences."

Undo does not reinstall apps the cleanup removed. Install those again from the Microsoft Store. Undo does not uninstall Steam or the other WinGet apps. It does not undo DISM or System File Checker.

"Taskbar End Task needs Windows 11 version 23H2 or later." means the End Task tweak was selected and the build is below 22631. "Classic menu preference applies to Windows 11." means that tweak was selected and the build is below 22000.

"Some Windows preferences take effect after you sign out and back in." is normal after a privacy apply.

## Repair asked for a restart

DISM or System File Checker can exit with code 3010. The report then says "Windows requested a restart to complete repair." Any other non-zero code is "exit code" plus the code, and it points you at the command output in the report.

## HWiNFO shows no temperatures

"HWiNFO waiting for live data" means the shared-memory feed is not available yet.

"In HWiNFO Sensors Settings, enable Shared Memory Support." means the program opened HWiNFO, or found it already running, and is waiting for the feed.

"Open HWiNFO from Start and enable Shared Memory Support." means the WinGet install finished and the expected executable was not found under `Program Files\HWiNFO64`.

"HWiNFO connected" and "CPU/GPU temperatures unavailable" means the feed is readable and no preferred CPU or GPU temperature label matched.

"Could not open HWiNFO." is followed by the exception text.

For a CSV log, "Choose a sensor log on a local drive." means the path started with `\\`. "Sensor log paused. Start logging in HWiNFO." means the file is older than 20 seconds. "Sensor log unavailable" means the file is gone. "Could not read the sensor log." means access was denied.

The README says the free edition of HWiNFO limits shared memory by time. This program does not print a separate message for that limit.

The release notes say live HWiNFO still needs a test on a physical PC. A missing live reading on real hardware is unverified here. It is not, by itself, proof of a different code path.

## The hardware list looks wrong

The program reports what Windows returns. It does not read the motherboard BIOS for memory profiles. Check the DIMM label, the motherboard specifications, or the BIOS when the memory speed matters.

"No matching controller detected. Connect or turn on the controller and rescan." means a wireless controller may be off, or the name did not match. Virtual controllers can also appear. Use **Game Controllers** to test input.

"No nonzero Device Manager status codes on present devices." means Windows did not report a problem code. Code 22 means disabled. Code 28 means a driver is missing. Other codes are listed as numbers only.

The screenshot in the release uses sample text from the test helper. It is not a copy of a real report. A real report does not say "Example hardware scan" or "No device issues listed by Device Manager." Those two sentences exist only in `tests/WindowSmoke.cs`.

## The batch file changed

If the batch file on disk changes after you open the window, the next run from that window fails with "The batch changed after launch. Close Setup and reopen the downloaded batch." Close the window and open the file again. `/console` does not perform that hash check.

## What this program does not do

It does not create a restore point in v0.1.0. It does not turn System Protection on.

It does not disable startup programs. It only lists their names during Full PC setup.

It does not install Windows updates or driver packages by itself during the software-update search. Driver installs happen only after you check them in Review drivers.

It does not remove a Windows app for every account on the PC. Removal is `Remove-AppxPackage` for the current account.

It does not include Bitwarden, Tailscale, NVDA, or a Grok Bot button in v0.1.0.

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) adds these report lines when it tries to create a restore point:

- "Created a system restore point before changing this PC" plus the mode name, when Windows accepts the point.
- "No system restore point was created." Then one of: "Windows allows about one restore point every 24 hours." or "System Protection is off or System Restore is unavailable." or "Windows could not create a restore point." The run continues. Any warning text from Windows is added after that.

The message box title in that branch is "PC Ready Kit", not "Gaming PC Setup".

`/console` with no mode is a hardware scan. It does not open Windows Update or Notepad. `/console help` lists the modes. An unknown mode prints `Unknown console mode` and exits with code 1.

Report folders from that branch start with `pc-ready-kit-`.

A live restore point, with System Protection on, was stubbed in the smoke test. Creating one on a real PC is unverified here. The same is true of a live NVDA or Narrator pass, and of the 12 point layout at your display scale.
