# Building from source and CI

This page describes how the published repository builds `gaming-pc-setup-universal.bat`, and what GitHub Actions runs on `main`.

The commands below are the ones in the repository. This wiki was prepared on Linux and did not re-run the Windows smoke test. The last published result is the line in the [v0.1.0 release notes](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/tag/v0.1.0): Windows CI passed on Microsoft Windows Server 2025 Datacenter, build 26100, AMD64 GitHub-hosted VM.

## Source layout

The window and the engine are written as separate source files and then embedded in one batch file.

| Path | Role |
| --- | --- |
| `src/Launcher.bat` | Batch header. Starts the window, or `/console`. |
| `src/LaunchGui.ps1` | Loads the WinForms types and opens the window. |
| `src/EngineBootstrap.ps1` | Mode check, report folder, issue list, optional-app removal. |
| `src/HardwareInventory.ps1` | Hardware and device inventory. |
| `src/WindowsPreferences.ps1` | Privacy settings and tweaks. |
| `src/DriversAndRepair.ps1` | Driver search, driver install, DISM, System File Checker, undo. |
| `src/Apps.ps1` | WinGet installs and the picker catalog. |
| `src/RunModes.ps1` | Which steps each mode runs. |
| `src/Progress.ps1` | Progress lines, final report path, exit code. |
| `src/SetupWindow.cs` | The window. |
| `src/DisplaySupport.cs` | Progress bar and CSV temperature reader. |
| `src/HWiNFOFeed.cs` | HWiNFO shared memory. |
| `src/WorkerProcess.cs` | Elevation, report-folder permissions, batch hash check. |
| `tools/build.py` | Builds the batch file. |
| `tests/Smoke.ps1` | Windows smoke test. |
| `tests/WindowSmoke.cs` | Window and HWiNFO sample checks. |

`.gitattributes` marks `gaming-pc-setup-universal.bat` as `-text`, so Git does not rewrite its line endings. It marks `src/Launcher.bat` as `text eol=crlf`.

## Build

The README says to run Python 3 from the repository root.

```text
python tools/build.py
python tools/build.py --check
```

`python tools/build.py` writes `gaming-pc-setup-universal.bat`. The script reads the source as UTF-8, emits ASCII, and uses Windows CRLF line endings.

`python tools/build.py --check` compares that file with the source. If they differ, it exits with "Batch differs from source. Run python tools/build.py." If they match, it prints "Standalone batch matches the source."

Do not edit the batch file by hand. The next check will fail. Change `src/` and run the builder.

The batch file is the program. You do not need a separate compiler on the PC where you run it. Building the batch needs Python 3. The Windows test needs Windows PowerShell.

## Local Windows test

The README says to run this from an administrator Windows PowerShell session, in a disposable Windows VM, from the repository root:

```text
powershell.exe -NoProfile -File tests/Smoke.ps1
```

On current `main`, that test:

- Compiles the window source and checks a synthetic HWiNFO sample.
- Checks which modes require elevation.
- Checks that the Run button reads Run, then Run again, then Run after you change modes.
- Runs the packaged `overview`, `hardware`, and `preview` workers.
- Applies and undoes privacy settings on temporary registry keys. It does not change the real privacy policies. The test replaces the preference list with two sample values.
- Checks app selection order with an installer stub, so it does not install real apps. It rejects an id that is not in the catalog.

The test can also write a screenshot when a path is passed into the window check. The smoke script calls that check with an empty path. The sample wording in the published screenshot is produced by that helper. See [Home](Home).

## GitHub Actions on main

The workflow file is `.github/workflows/windows-smoke.yml`. Its name is "Windows smoke test".

It runs on every push, every pull request, and `workflow_dispatch`.

The manual input is `publish_preview`. The description is "Publish the v0.1.0 preview after the Windows smoke test passes". The default is false.

### Smoke job

- Runs on `windows-2025`.
- Timeout is 12 minutes.
- Checks out the repository with `actions/checkout` pinned to commit `d23441a48e516b6c34aea4fa41551a30e30af803`, and does not persist credentials.
- Runs `python tools/build.py --check`.
- Runs `tests/Smoke.ps1` and writes the first summary line as the `tested_on` output.

The workflow token for this job has `contents: read`.

### Preview release job

This job runs only when all of these are true:

- The smoke job succeeded.
- `github.repository` is `BowieMoonenTTV/Gaming-Pc-Setup`.
- The ref is `refs/heads/main`.
- Either this was a manual run with `publish_preview` set, or this was a push whose head commit message starts with `Publish Gaming PC Setup v0.1.0 preview`.

The repository was renamed to `BowieMoonenTTV/PC-Ready-Kit`. The workflow on `main` still requires the old repository name. With that condition, the publish job does not run for the current repository name.

When the job does run, it uses `ubuntu-latest`, a 5 minute timeout, and `contents: write`. It checks `SHA256SUMS.txt` from the repository root. If the v0.1.0 release already exists, it prints "The v0.1.0 preview already exists." and exits successfully. Otherwise it creates a prerelease titled "Gaming PC Setup v0.1.0 Preview", with notes from `docs/release-0.1.0.md` plus the Windows version line, and uploads `gaming-pc-setup-universal.bat`, `SHA256SUMS.txt`, and `docs/screenshot.png`.

The published release exists and is attached to commit `eab59cc12b31c772abace89a932cf142d73a9992`. Its notes include the Server 2025 line quoted above.

The checksum file on `main` lists `docs/screenshot.png`. The release asset is named `screenshot.png`. See [Installation and first run](Installation-and-First-Run).

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) changes the build and the workflow.

- `tools/build.py` writes `pc-ready-kit.bat`.
- The engine list adds `src/RestorePoint.ps1` before `RunModes.ps1`.
- `.gitattributes` marks `pc-ready-kit.bat` as `-text`.
- The window compile also references `Accessibility.dll` from the .NET runtime directory. That reference is what lets the progress bar compile its accessible value.
- The smoke test adds the opt-in app order, a check that NVDA is absent from automatic modes, restore-point skip and success cases with a stub, the console hardware default, the 16 point font, text size, high contrast, and accessible names.

The workflow adds a `checksums` job on `ubuntu-latest`. It copies `pc-ready-kit.bat` and `SHA256SUMS.txt` into a staging folder, copies `docs/screenshot.png` to `screenshot.png` in that folder, and runs `sha256sum --check`. The publish job uses the same staging layout.

The publish job no longer treats a commit message as a publish request. It runs only for a manual dispatch on `main` with `publish_preview` set. The repository check in that branch is `BowieMoonenTTV/PC-Ready-Kit`, which matches the renamed repository. The release title in that workflow is "PC Ready Kit v0.1.0 Preview". If v0.1.0 already exists, it still exits without replacing the release.

The checksum line for `pc-ready-kit.bat` on that branch is not the hash of the published v0.1.0 batch file.
