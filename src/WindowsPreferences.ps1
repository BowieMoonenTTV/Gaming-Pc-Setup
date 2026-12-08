function New-Preference($Label, $Path, $Name, $Value) {
    @{ Label=$Label; Path=$Path; Name=$Name; Value=$Value; Kind=$(if ($Value -is [string]) { 'String' } else { 'DWord' }) }
}

function Get-WindowsPreferences {
    $windows = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $level = if ($windows.EditionID -match '^(Enterprise|Education|IoTEnterprise)') { 0 } else { 1 }
    $build = [int]$windows.CurrentBuild
    $data = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
    $cloud = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'
    $content = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    $explorer = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    $personalize = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    $mouse = 'HKCU:\Control Panel\Mouse'
    New-Preference 'Windows diagnostic data level' $data AllowTelemetry $level
    New-Preference 'Windows diagnostic data preference' 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' AllowTelemetry $level
    New-Preference 'Feedback prompts' $data DoNotShowFeedbackNotifications 1
    New-Preference 'Advertising ID' 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo' Enabled 0
    New-Preference 'Advertising ID policy' 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' DisabledByGroupPolicy 1
    New-Preference 'Personalized offers' 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy' TailoredExperiencesWithDiagnosticDataEnabled 0
    New-Preference 'Tailored diagnostic experiences' $cloud DisableTailoredExperiencesWithDiagnosticData 1
    New-Preference 'Windows third-party Spotlight suggestions' $cloud DisableThirdPartySuggestions 1
    New-Preference 'Windows Spotlight on Settings' $cloud DisableWindowsSpotlightOnSettings 1
    New-Preference 'Windows lock screen suggestions' $content RotatingLockScreenOverlayEnabled 0
    New-Preference 'Suggested apps' $content SilentInstalledAppsEnabled 0
    New-Preference 'Tips and notification suggestions' $content SubscribedContent-338389Enabled 0
    New-Preference 'Start suggestions' $content SubscribedContent-338388Enabled 0
    New-Preference 'Settings suggestions' $content SubscribedContent-338393Enabled 0
    New-Preference 'Welcome suggestions' $content SubscribedContent-310093Enabled 0
    New-Preference 'Search box suggestions' 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer' DisableSearchBoxSuggestions 1
    New-Preference 'Peer update sharing' 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' DODownloadMode 0

    if ('extensions' -in $selectedTweaks) { New-Preference 'Show file extensions' $explorer HideFileExt 0 }
    if ('hidden' -in $selectedTweaks) { New-Preference 'Show hidden files' $explorer Hidden 1 }
    if ('dark' -in $selectedTweaks) {
        New-Preference 'Dark mode for apps' $personalize AppsUseLightTheme 0
        New-Preference 'Dark mode for Windows' $personalize SystemUsesLightTheme 0
    }
    if ('endtask' -in $selectedTweaks) {
        if ($build -ge 22631) {
            New-Preference 'Taskbar End Task' "$explorer\TaskbarDeveloperSettings" TaskbarEndTask 1
        } else { Report 'Taskbar End Task needs Windows 11 version 23H2 or later.' }
    }
    if ('verbose' -in $selectedTweaks) {
        New-Preference 'Verbose startup and shutdown' 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' VerboseStatus 1
    }
    if ('classic' -in $selectedTweaks) {
        if ($build -ge 22000) {
            New-Preference 'Classic right-click menu preference' 'HKCU:\SOFTWARE\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' '' ''
        } else { Report 'Classic menu preference applies to Windows 11.' }
    }
    if ('copilot' -in $selectedTweaks) {
        New-Preference 'Legacy Windows Copilot policy' 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' TurnOffWindowsCopilot 1
    }
    if ('gamemode' -in $selectedTweaks) {
        $gameBar = 'HKCU:\SOFTWARE\Microsoft\GameBar'
        New-Preference 'Game Mode' $gameBar AutoGameModeEnabled 0
        New-Preference 'Automatic Game Mode' $gameBar AllowAutoGameMode 0
    }
    if ('fullscreen' -in $selectedTweaks) {
        $gameConfig = 'HKCU:\System\GameConfigStore'
        New-Preference 'Fullscreen optimization preference' $gameConfig GameDVR_FSEBehaviorMode 2
        New-Preference 'Honor fullscreen preference' $gameConfig GameDVR_HonorUserFSEBehaviorMode 1
        Report 'Fullscreen behavior can vary by Windows build and game.'
    }
    if ('mouse' -in $selectedTweaks) {
        New-Preference 'Mouse acceleration' $mouse MouseSpeed '0'
        New-Preference 'Mouse acceleration threshold 1' $mouse MouseThreshold1 '0'
        New-Preference 'Mouse acceleration threshold 2' $mouse MouseThreshold2 '0'
    }
}

function Set-WindowsPrivacy([switch]$Preview) {
    $backup = @('Windows Registry Editor Version 5.00', '')
    $pending = foreach ($setting in (Get-WindowsPreferences)) {
        $key = Get-Item -LiteralPath $setting.Path -ErrorAction SilentlyContinue
        $old = if ($key) { $key.GetValue($setting.Name) }
        if ($null -ne $old) {
            if ($key.GetValueKind($setting.Name) -ne $setting.Kind) {
                Record-Issue "Unexpected registry type for $($setting.Label)."
                continue
            }
            if ($old -eq $setting.Value -or ($setting.Name -eq 'AllowTelemetry' -and $old -eq 0)) {
                Report "$($setting.Label) already configured."
                continue
            }
        }
        $root = $setting.Path.Replace('HKLM:', 'HKEY_LOCAL_MACHINE').Replace('HKCU:', 'HKEY_CURRENT_USER')
        $valueName = if ($setting.Name) { '"{0}"' -f $setting.Name } else { '@' }
        $previous = if ($null -eq $old) { "$valueName=-" }
            elseif ($setting.Kind -eq 'DWord') { '{0}=dword:{1:x8}' -f $valueName,[int]$old }
            else {
                $hex = ([Text.Encoding]::Unicode.GetBytes(([string]$old + [char]0)) |
                    ForEach-Object { $_.ToString('x2') }) -join ','
                "$valueName=hex(1):$hex"
            }
        $backup += "[$root]", $previous, ''
        if ($Preview) {
            $before = if ($null -eq $old) { '(default)' } else { $old }
            Report ('{0}  {1} -> {2}' -f $setting.Label,$before,$setting.Value)
        }
        $setting
    }
    if ($Preview) {
        Report 'Preview only. Some policies depend on the Windows edition and build.'
        Report 'Full setup can remove News, Weather, Tips, Solitaire, and Feedback Hub if installed.'
        if ('copilot' -in $selectedTweaks) { Report 'The optional Microsoft Copilot Store app is also targeted for the current account.' }
        return
    }

    if (-not $pending) { Report 'Registry preferences already match the selection.'; return }
    Set-Content -LiteralPath $undo -Value $backup -Encoding Unicode
    foreach ($setting in $pending) {
        try {
            if (-not (Test-Path -LiteralPath $setting.Path)) {
                New-Item -Path $setting.Path -Force | Out-Null
            }
            if ($setting.Name) {
                New-ItemProperty -LiteralPath $setting.Path -Name $setting.Name -Value $setting.Value -PropertyType $setting.Kind -Force | Out-Null
            } else {
                (Get-Item -LiteralPath $setting.Path).SetValue('', $setting.Value, [Microsoft.Win32.RegistryValueKind]::String)
            }
            if ((Get-Item -LiteralPath $setting.Path).GetValue($setting.Name) -ne $setting.Value) {
                throw 'Registry readback did not match.'
            }
            Report "Applied $($setting.Label)."
        } catch {
            Record-Issue "$($setting.Label) - $($_.Exception.Message)"
        }
    }
    Report 'Some Windows preferences take effect after you sign out and back in.'
}
