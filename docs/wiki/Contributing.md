# Contributing

PC Ready Kit is maintained by BowieMoonen. The GitHub repository is [BowieMoonenTTV/PC-Ready-Kit](https://github.com/BowieMoonenTTV/PC-Ready-Kit).

The repository has no `CONTRIBUTING` file, no code of conduct, no issue template, and no pull request template. This page describes the workflow the source and the CI job actually use.

## Change the program in src

Behavior lives in `src/`. The batch file is generated.

1. Edit the PowerShell or C# file that owns the behavior. The map is on [Building from source and CI](Building-from-Source-and-CI).
2. From the repository root, run `python tools/build.py`.
3. Run `python tools/build.py --check`. It must print "Standalone batch matches the source."
4. Commit both the source change and the regenerated batch file.

If you edit `gaming-pc-setup-universal.bat` by hand, `--check` fails with "Batch differs from source. Run python tools/build.py."

Keep `src/Launcher.bat` in CRLF. `.gitattributes` sets that. The generated batch file is marked `-text` so Git leaves its line endings alone. The builder writes CRLF and ASCII.

## Test

The README asks for the smoke test in an administrator Windows PowerShell session, in a disposable Windows VM:

```text
powershell.exe -NoProfile -File tests/Smoke.ps1
```

GitHub Actions runs that test on `windows-2025` for pushes and pull requests. See [Building from source and CI](Building-from-Source-and-CI).

The smoke test does not install real apps, drivers, or a live HWiNFO feed. Say so in the pull request when your change needs one of those.

## Pull requests

Open the pull request against `main`. Do not push release commits to `main` to publish a new download. On current `main`, a commit message that starts with `Publish Gaming PC Setup v0.1.0 preview` is one of the publish triggers, and it still requires the workflow's old repository name. Prefer not to use that message unless you intend a publish attempt.

The v0.1.0 release already exists. The publish job does not replace it.

Describe what the source does now. Do not document a switch, a button, or a report line that the source does not contain.

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) renames the generated file to `pc-ready-kit.bat` and adds `src/RestorePoint.ps1` to the builder. After that change, contributors regenerate `pc-ready-kit.bat` instead of `gaming-pc-setup-universal.bat`.

That pull request also removes the commit-message publish trigger. Publishing then requires a manual workflow run on `main` with the publish input turned on, and the repository name in the workflow is `BowieMoonenTTV/PC-Ready-Kit`.

That pull request adds an MIT `LICENSE` file. See [License](License). It does not add a contribution agreement.
