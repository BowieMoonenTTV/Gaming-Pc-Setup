# Privacy controls

This page describes the privacy defaults and the optional Windows tweaks in Gaming PC Setup v0.1.0. The registry paths and values are the ones in `src/WindowsPreferences.ps1`.

Two actions write these settings: **Full PC setup** and **Privacy and debloat**. Both also remove eligible optional Windows apps. Both ask for administrator approval.

**Preview changes** prints the same list and writes nothing. It does not create an undo file.

**Windows tweaks** only remembers your optional choices. It does not apply them. The choices start empty each time you open the window. The help text says they apply during Full PC setup or Privacy and debloat.

Some policies depend on the Windows edition and build. Preview says that. The README says Windows diagnostic data limits vary by edition.

## What always runs

These settings are not checkboxes. Full PC setup and Privacy and debloat always include them.

Diagnostic data uses `0` on Enterprise, Education, and IoTEnterprise editions. Other editions use `1`. If the current value is already `0`, the program leaves it and says the setting is already configured. It does not raise a `0` to `1`.

| Label in the report | Registry path | Value name | Value written |
| --- | --- | --- | --- |
| Windows diagnostic data level | `HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `AllowTelemetry` | `0` or `1`, by edition |
| Windows diagnostic data preference | `HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection` | `AllowTelemetry` | `0` or `1`, by edition |
| Feedback prompts | `HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection` | `DoNotShowFeedbackNotifications` | `1` |
| Advertising ID | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo` | `Enabled` | `0` |
| Advertising ID policy | `HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo` | `DisabledByGroupPolicy` | `1` |
| Personalized offers | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy` | `TailoredExperiencesWithDiagnosticDataEnabled` | `0` |
| Tailored diagnostic experiences | `HKCU:\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableTailoredExperiencesWithDiagnosticData` | `1` |
| Windows third-party Spotlight suggestions | `HKCU:\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableThirdPartySuggestions` | `1` |
| Windows Spotlight on Settings | `HKCU:\SOFTWARE\Policies\Microsoft\Windows\CloudContent` | `DisableWindowsSpotlightOnSettings` | `1` |
| Windows lock screen suggestions | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `RotatingLockScreenOverlayEnabled` | `0` |
| Suggested apps | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SilentInstalledAppsEnabled` | `0` |
| Tips and notification suggestions | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-338389Enabled` | `0` |
| Start suggestions | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-338388Enabled` | `0` |
| Settings suggestions | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-338393Enabled` | `0` |
| Welcome suggestions | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager` | `SubscribedContent-310093Enabled` | `0` |
| Search box suggestions | `HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer` | `DisableSearchBoxSuggestions` | `1` |
| Peer update sharing | `HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization` | `DODownloadMode` | `0` |

`HKLM` is `HKEY_LOCAL_MACHINE`. `HKCU` is `HKEY_CURRENT_USER`.

Values are DWORD numbers except where a later tweak says the value is text.

## Optional tweaks

Open **Windows tweaks** and check the items you want. Choose **Save selection**. Each item below is included only when its id is selected.

| Checkbox | Id | What it writes |
| --- | --- | --- |
| Show file extensions | `extensions` | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced` value `HideFileExt` set to `0`. |
| Show hidden files and folders | `hidden` | The same Advanced key, value `Hidden` set to `1`. |
| Use Windows dark mode | `dark` | `HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize`. `AppsUseLightTheme` and `SystemUsesLightTheme` set to `0`. |
| Add End Task to the taskbar | `endtask` | On build 22631 or later, `TaskbarEndTask` set to `1` under `Explorer\Advanced\TaskbarDeveloperSettings`. On older builds the report says "Taskbar End Task needs Windows 11 version 23H2 or later." Nothing is written in that case. |
| Show detailed startup and shutdown messages | `verbose` | `HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System` value `VerboseStatus` set to `1`. |
| Try the classic right-click menu | `classic` | On build 22000 or later, the default value of `HKCU:\SOFTWARE\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32` is set to an empty string. On older builds the report says "Classic menu preference applies to Windows 11." |
| Disable Windows Copilot and remove the optional Store app | `copilot` | `HKCU:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot` value `TurnOffWindowsCopilot` set to `1`. Also adds `Microsoft.Copilot` to the optional-app removal list. |
| Disable Game Mode | `gamemode` | `HKCU:\SOFTWARE\Microsoft\GameBar`. `AutoGameModeEnabled` and `AllowAutoGameMode` set to `0`. This turns Game Mode off. |
| Disable fullscreen optimizations preference | `fullscreen` | `HKCU:\System\GameConfigStore`. `GameDVR_FSEBehaviorMode` set to `2`. `GameDVR_HonorUserFSEBehaviorMode` set to `1`. The report says "Fullscreen behavior can vary by Windows build and game." |
| Disable mouse acceleration | `mouse` | `HKCU:\Control Panel\Mouse`. `MouseSpeed`, `MouseThreshold1`, and `MouseThreshold2` set to the text `0`. |

## Optional apps that can be removed

Privacy and debloat, and Full PC setup, remove these for the current account when they are installed and not marked non-removable:

- `Microsoft.BingNews`
- `Microsoft.BingWeather`
- `Microsoft.Getstarted` (the preview text calls this Tips)
- `Microsoft.MicrosoftSolitaireCollection`
- `Microsoft.WindowsFeedbackHub`

`Microsoft.Copilot` is added only when the Copilot tweak is selected. Preview says "The optional Microsoft Copilot Store app is also targeted for the current account."

The program uses `Remove-AppxPackage`. It does not call the command that removes a provisioned package for new accounts. If nothing matches, the report says "No matching optional apps for this account."

Reinstall a removed app from the Microsoft Store. Undo settings does not put these apps back.

## How apply works

For each setting, the program reads the current value.

- If the value already equals the target, it says the setting is already configured.
- If `AllowTelemetry` is already `0`, it says that too, even when the target for this edition is `1`.
- If the existing value has a different registry type than the one it expects, it records "Unexpected registry type" and skips that setting.
- Otherwise it adds the old value to the undo file and writes the new value.

The undo file is `undo-privacy.reg` in the report folder. It is a registry file that begins with "Windows Registry Editor Version 5.00". A value that did not exist is stored so import deletes it. A new key is created when the path is missing.

After a write, the program reads the value back. If it does not match, it records "Registry readback did not match."

When at least one value was written, the report says "Some Windows preferences take effect after you sign out and back in." When nothing needed a change, it says "Registry preferences already match the selection" and it does not create an undo file.

## How to undo

**Undo settings** is enabled after a run that left `undo-privacy.reg` in place.

The window hashes that file. If the file changed, it says "The backup file changed after setup. Registry restore paused." and it does not start the restore.

The restore checks the hash again. If it differs, it throws "The registry backup changed after setup." If it matches, it imports the file with `reg.exe import`. A non-zero import code is reported. Success says "Registry settings restored. Sign out to refresh Windows preferences." The window then disables Undo settings.

Undo does not reverse app removal. It does not change files that DISM or System File Checker repaired. It does not uninstall WinGet apps.

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) does not change the registry values, the tweak list, or the optional-app names.

Before Privacy and debloat, and before Full PC setup, it tries to create a system restore point. If Windows cannot create one, the report says so and the privacy changes still run. Undo remains the registry backup. The smoke test for undo does not depend on System Restore.

The tweak list in that branch has an accessible name and says that Space toggles the focused item. See [Accessibility](Accessibility).
