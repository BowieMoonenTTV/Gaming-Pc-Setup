# Release checklist

This page lists the checks the repository actually runs before it will publish. It does not add release steps that are not in the workflow.

The only release the workflow knows how to create is the v0.1.0 preview. That release already exists: [Gaming PC Setup v0.1.0 Preview](https://github.com/BowieMoonenTTV/PC-Ready-Kit/releases/tag/v0.1.0). The workflow exits without changing a release that already exists. There is no later version number in the workflow.

## What v0.1.0 contains

The published assets are:

- `gaming-pc-setup-universal.bat`
- `SHA256SUMS.txt`
- `screenshot.png`

The batch asset digest published by GitHub is:

`364efa7f1cc1cc9127d7b6867efb6a764f439c3e39684de98cd28ca5759697ee`

That matches the first line of `SHA256SUMS.txt` on `main` and in the release.

The screenshot hash is:

`7ddf7e52e6fca88422173ec290c2f1b0678d151014b0a03247cdd3242031f01f`

The checksum file on the release still names that image `docs/screenshot.png`. The asset file name is `screenshot.png`. Both names are the same bytes. See [Installation and first run](Installation-and-First-Run).

The release is marked as a prerelease. The title is "Gaming PC Setup v0.1.0 Preview". The notes start from `docs/release-0.1.0.md` and add one line from the smoke test. The published line says Windows CI passed on Microsoft Windows Server 2025 Datacenter, build 26100, AMD64 GitHub-hosted VM.

The notes also say a previous public batch completed a user-reported full setup on Windows 11 Pro build 26300 with a Ryzen 7 7800X3D and a Radeon RX 9070 XT. That sentence is in the repository text. This wiki did not repeat that run. Treat it as a reported result, not as a new test.

The notes say preview hardware coverage is limited to the Windows CI VM and synthetic sensor samples, and that live HWiNFO, vendor app installers, and driver updates need additional physical PC testing.

## Checklist the current workflow enforces

Use this list for the workflow on `main`. A box here means the workflow contains that check. It does not mean this wiki ran it again.

- The workflow runs `python tools/build.py --check`, so `gaming-pc-setup-universal.bat` matches `src/`.
- The workflow runs `tests/Smoke.ps1` on `windows-2025` with a 12 minute timeout.
- A publish attempt runs `sha256sum --check SHA256SUMS.txt` from the repository root. On `main`, that file lists `gaming-pc-setup-universal.bat` and `docs/screenshot.png`.
- Publish runs only from `main`.
- Publish runs only when the workflow's repository name is `BowieMoonenTTV/Gaming-Pc-Setup`. The repository is now `BowieMoonenTTV/PC-Ready-Kit`, so this condition fails on current `main`.
- Publish runs from a manual dispatch with **Publish the v0.1.0 preview after the Windows smoke test passes** turned on, or from a push whose commit message starts with `Publish Gaming PC Setup v0.1.0 preview`.
- If the v0.1.0 release already exists, the job prints "The v0.1.0 preview already exists." and stops. It does not upload a replacement.
- The created release is a prerelease. The target is the workflow commit. The assets are the batch file, `SHA256SUMS.txt`, and `docs/screenshot.png`.

The smoke job has read-only contents permission. The publish job requests write permission so it can create the release.

## What the workflow does not check

These items are absent from the workflow. Do not treat them as done.

- It does not code-sign the batch file.
- It does not test SmartScreen. The dialog text is unverified.
- It does not install real WinGet apps. The app test stubs the installer.
- It does not install a real driver or run DISM and System File Checker against a disposable PC. Those commands are in the product. They are not in the smoke test's assertions.
- It does not connect to live HWiNFO shared memory. It decodes a sample buffer.
- It does not create a system restore point. v0.1.0 has no restore-point call.
- It does not run NVDA or Narrator.

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) changes the checklist as follows. It still publishes only v0.1.0, and it still stops when that release exists. It does not publish a new version.

- The artifact name in source control is `pc-ready-kit.bat`.
- `SHA256SUMS.txt` on that branch lists `pc-ready-kit.bat` and `screenshot.png`.
- A checksum job copies the screenshot to `screenshot.png` and runs `sha256sum --check` in that folder. The publish job does the same check before it uploads.
- The batch hash on that branch is `d93aded96101a5f62ea80874e919ce4ccaf5602a1ffb2e6020177fb14abc5245`. That is not the v0.1.0 download.
- The repository condition is `BowieMoonenTTV/PC-Ready-Kit`.
- A commit message can no longer publish. Only a manual run on `main`, with the publish input turned on, can start the publish job.
- The release title string in the workflow is "PC Ready Kit v0.1.0 Preview".
- The smoke test adds opt-in app order, the NVDA opt-in check, stubbed restore-point results, the console hardware default, the 16 point font, text size, high contrast, and accessible names.

The pull request does not add a code-signing step. It does not add a live NVDA test, a live restore point, or a live driver install. Its own description says those still need a hands-on Windows PC.
