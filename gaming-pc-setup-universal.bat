@echo off
setlocal DisableDelayedExpansion
title Gaming PC Setup
set "GAMING_PC_SETUP_FILE=%~f0"
set "GAMING_PC_SETUP_DIR="
set "GAMING_PC_SETUP_MODE="
set "GAMING_PC_STARTED_BY="
set "GAMING_PC_UNDO_PATH="
set "GAMING_PC_UNDO_DIGEST="
set "GAMING_PC_TWEAKS="
set "GAMING_PC_SELECTED_DRIVERS="
set "GAMING_PC_SELECTED_APPS="
set "SETUP_POWERSHELL=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if /i "%~1"=="/console" goto console
"%SETUP_POWERSHELL%" -NoLogo -NoProfile -Sta -WindowStyle Hidden -Command "$bytes=[IO.File]::ReadAllBytes($env:GAMING_PC_SETUP_FILE); $text=[Text.Encoding]::ASCII.GetString($bytes); $gui=($text -split '(?m)^:SETUP_GUI\r?$',2)[1] -split '(?m)^:WINDOW_SOURCE\r?$',2; $sha=[Security.Cryptography.SHA256]::Create(); & ([scriptblock]::Create($gui[0])) $gui[1] ([Convert]::ToBase64String($sha.ComputeHash($bytes)))"
exit /b %ERRORLEVEL%
:console
"%SETUP_POWERSHELL%" -NoLogo -NoProfile -Command "$text=Get-Content -LiteralPath $env:GAMING_PC_SETUP_FILE -Raw; $engine=($text -split '(?m)^:SETUP_GUI\r?$',2)[0]; $parts=$engine -split '(?m)^:SETUP_ENGINE\r?$',2; & ([scriptblock]::Create($parts[1]))"
set "SETUP_RESULT=%ERRORLEVEL%"
echo(
pause
exit /b %SETUP_RESULT%
:SETUP_ENGINE
$ErrorActionPreference = 'Stop'
$runMode = $env:GAMING_PC_SETUP_MODE
if (-not $runMode) { $runMode = 'full' }
if ($runMode -notin @('full','hardware','hardware-vlc','utilities','drivers','install-drivers','repair','overview','preview','privacy','hwinfo','undo','apps')) {
    throw 'Unknown setup action.'
}
if ($runMode -in @('full','hardware-vlc','utilities','install-drivers','repair','privacy','hwinfo','undo','apps')) {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Warning 'Approve administrator access when starting this action. Console setup requires Run as administrator.'
        exit 1
    }
    if ($runMode -in @('full','privacy','undo','apps') -and $env:GAMING_PC_STARTED_BY -and
        $env:GAMING_PC_STARTED_BY -ne $identity.User.Value) {
        throw 'This action applies to the account that opened Setup. Approve with that same account.'
    }
}

$folder = $env:GAMING_PC_SETUP_DIR
if (-not $folder) {
    $folder = Join-Path $env:TEMP "gaming-pc-$(Get-Date -Format yyyyMMdd-HHmmss)-$PID"
    New-Item -Path $folder -ItemType Directory | Out-Null
}
$report = Join-Path $folder 'report.txt'
$undo = Join-Path $folder 'undo-privacy.reg'
$selectedTweaks = @($env:GAMING_PC_TWEAKS -split ';' | Where-Object { $_ })
Set-Content -LiteralPath $report -Value "Gaming PC setup report - $runMode" -Encoding UTF8
$issues = [Collections.Generic.List[string]]::new()

function Report($value) {
    $value | Out-String -Width 220 | Add-Content -LiteralPath $report
}

function Record-Issue([string]$message) {
    $issues.Add($message)
    Write-Warning $message
    Report "Needs attention - $message"
}

$optionalApps = @(
    'Microsoft.BingNews'
    'Microsoft.BingWeather'
    'Microsoft.Getstarted'
    'Microsoft.MicrosoftSolitaireCollection'
    'Microsoft.WindowsFeedbackHub'
)

if ('copilot' -in $selectedTweaks) { $optionalApps += 'Microsoft.Copilot' }
function Remove-OptionalApps {
    $items = @(Get-AppxPackage | Where-Object { $_.Name -in $optionalApps -and -not $_.NonRemovable })
    if ($items.Count -eq 0) { Report 'No matching optional apps for this account.' }
    foreach ($item in $items) {
        try {
            Remove-AppxPackage -Package $item.PackageFullName
            if (Get-AppxPackage -Name $item.Name) { throw 'Still listed for this account.' }
            Report "Removed $($item.Name)."
        } catch {
            Record-Issue "$($item.Name) - $($_.Exception.Message)"
        }
    }
}

$deviceInventory = @{ Items = $null }

function Get-PresentDevices {
    if ($null -eq $deviceInventory.Items) {
        $deviceInventory.Items = @(Get-CimInstance Win32_PnPEntity -Filter 'Present = TRUE')
    }
    $deviceInventory.Items
}

function Invoke-InventoryChecks($checks) {
    foreach ($check in $checks) {
        Report "--- $($check.Name) ---"
        try { & ($check.Run) } catch { Record-Issue "$($check.Name) - $($_.Exception.Message)" }
    }
}

$platformChecks = @(
    @{ Name = 'Windows, PC and motherboard'; Seconds = 3; Run = {
        Report (Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber)
        Report (Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer,Model)
        Report (Get-CimInstance Win32_BaseBoard | Select-Object Manufacturer,Product,Version)
        Report (Get-CimInstance Win32_BIOS | Select-Object Manufacturer,SMBIOSBIOSVersion)
    } }
    @{ Name = 'CPU and memory'; Seconds = 3; Run = {
        Report (Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors)
        $pc = Get-CimInstance Win32_ComputerSystem
        Report ('Memory installed: {0:N1} GB' -f ($pc.TotalPhysicalMemory / 1GB))
        Report (Get-CimInstance Win32_PhysicalMemory | Select-Object DeviceLocator,Manufacturer,PartNumber,
            @{Name='SizeGiB'; Expression={[Math]::Round($_.Capacity / 1GB, 1)}},Speed,ConfiguredClockSpeed)
    } }
    @{ Name = 'Graphics and displays'; Seconds = 3; Run = {
        Report (Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,CurrentHorizontalResolution,CurrentVerticalResolution,CurrentRefreshRate)
        $names = foreach ($display in (Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue | Where-Object Active)) {
            $name = -join ($display.UserFriendlyName | Where-Object { $_ -gt 0 } | ForEach-Object { [char]$_ })
            if ($name.Trim()) { $name.Trim() }
        }
        Report 'Active display names'
        if ($names) {
            Report ($names | Sort-Object -Unique)
        } else {
            Report (Get-CimInstance Win32_DesktopMonitor | Select-Object Name,MonitorManufacturer)
        }
    } }
    @{ Name = 'Storage drives'; Seconds = 4; Run = {
        $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
        Report ('System drive: {0:N1} GB free of {1:N1} GB' -f ($disk.FreeSpace / 1GB), ($disk.Size / 1GB))
        $physical = @()
        if (Get-Command Get-PhysicalDisk -ErrorAction SilentlyContinue) {
            $physical = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
        }
        if ($physical.Count -gt 0) {
            Report ($physical | Select-Object FriendlyName,MediaType,BusType,HealthStatus,
                @{Name='SizeGiB'; Expression={[Math]::Round($_.Size / 1GB, 1)}})
        } else {
            Report (Get-CimInstance Win32_DiskDrive | Select-Object Model,InterfaceType,Status,
                @{Name='SizeGiB'; Expression={[Math]::Round($_.Size / 1GB, 1)}})
        }
    } }
    @{ Name = 'Network hardware'; Seconds = 2; Run = {
        Report (Get-CimInstance Win32_NetworkAdapter -Filter 'PhysicalAdapter = TRUE' |
            Sort-Object Name | Select-Object Name,Manufacturer,NetEnabled)
    } }
)

$deviceChecks = @(
    @{ Name = 'USB, Bluetooth, audio and other peripherals'; Seconds = 5; Run = {
        $classes = 'AudioEndpoint','Bluetooth','Camera','HIDClass','Image','Keyboard','Media','Mouse','Ports','PrintQueue','Printer','USB','USBDevice','WPD'
        $peripherals = @(Get-PresentDevices | Where-Object { $_.PNPClass -in $classes -and $_.Name })
        if ($peripherals.Count -eq 0) { Report 'No matching devices reported by Windows.' }
        Report ($peripherals | Sort-Object PNPClass,Name,Manufacturer,Status -Unique |
            Select-Object @{Name='Class'; Expression={$_.PNPClass}},Name,Manufacturer,Status)
    } }
    @{ Name = 'Game controllers, wheels and flight sticks'; Seconds = 2; Run = {
        $controllerNames = '\b(game\s?pad|game controller|gaming controller|flight stick|joystick|racing wheel|steering wheel|rudder|pedals?|hotas|throttle|xinput|xbox|dualsense|dualshock|nintendo switch|switch pro|8bitdo|steam controller|thrustmaster|fanatec|moza|logitech g(29|920|923))\b'
        $controllers = @(Get-PresentDevices | Where-Object {
            $_.PNPClass -in @('XboxComposite','XnaComposite') -or
            $_.CompatibleID -match '^HID_DEVICE_(SYSTEM_GAME|UP:0001_U:000[458])$' -or
            $_.Name -match $controllerNames
        })
        if ($controllers.Count -eq 0) {
            Report 'No matching controller detected. Connect or turn on the controller and rescan.'
        } else {
            Report ($controllers | Sort-Object PNPClass,Name,Manufacturer,Status -Unique |
                Select-Object @{Name='Class'; Expression={$_.PNPClass}},Name,Manufacturer,Status)
            Report 'The Windows list can include virtual controllers. Use Game Controllers to test input.'
        }
    } }
    @{ Name = 'Windows device status'; Seconds = 2; Run = {
        $problemDevices = @(Get-PresentDevices | Where-Object {
            $null -ne $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -ne 0
        })
        if ($problemDevices.Count -eq 0) {
            Report 'No nonzero Device Manager status codes on present devices.'
        } else {
            Report ($problemDevices | Sort-Object PNPClass,Name,ConfigManagerErrorCode -Unique |
                Select-Object @{Name='Class'; Expression={$_.PNPClass}},Name,Manufacturer,
                @{Name='Code'; Expression={$_.ConfigManagerErrorCode}})
            Report 'Code 22 means disabled. Code 28 means a driver is missing.'
        }
    } }
)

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

function Get-MatchingDriverUpdates {
    param($Session)
    $searcher = $Session.CreateUpdateSearcher()
    $result = $searcher.Search("IsInstalled=0 and IsHidden=0 and Type='Driver'")
    if ($result.ResultCode -ne 2) { throw "Windows Update driver search returned status $($result.ResultCode)." }
    foreach ($update in $result.Updates) {
        if ($update.DriverClass -and $update.DriverClass -notmatch 'firmware' -and
            $update.Title -notmatch '\b(BIOS|UEFI|firmware)\b') {
            $update
        }
    }
}

function Find-DriverUpdates {
    $session = New-Object -ComObject Microsoft.Update.Session
    $current = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue)
    $rows = foreach ($update in @(Get-MatchingDriverUpdates $session)) {
        $installed = $current | Where-Object { $_.HardWareID -eq $update.DriverHardwareID } | Select-Object -First 1
        $version = if ($installed) { $installed.DriverVersion } else { 'See installed driver inventory' }
        $date = if ($update.DriverVerDate) { ([datetime]$update.DriverVerDate).ToString('yyyy-MM-dd') } else { '' }
        $identity = '{0}:{1}' -f $update.Identity.UpdateID, $update.Identity.RevisionNumber
        $eligibility = if (-not $update.EulaAccepted) { 'Terms require review' } elseif ($update.InstallationBehavior.CanRequestUserInput) {
            'Installer interaction required'
        } else { 'Ready for selection' }
        $fields = $identity,$update.Title,$update.DriverProvider,$update.DriverClass,$version,$date,$eligibility
        ($fields | ForEach-Object { ([string]$_ -replace '[\t\r\n]', ' ') }) -join "`t"
        Report "$($update.Title) | $($update.DriverProvider) | $date | $eligibility"
    }
    Set-Content -LiteralPath (Join-Path $folder 'drivers.tsv') -Value @($rows) -Encoding UTF8
    if (-not $rows) { Report 'Windows Update did not offer any matching non-firmware drivers.' }
    Report 'Windows Update matches drivers to this PC. Check the PC or device maker for updates that it does not offer here.'
}

function Install-SelectedDrivers {
    $selected = @($env:GAMING_PC_SELECTED_DRIVERS -split ';' | Where-Object {
        $_ -match '^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}:[0-9]+$'
    } | Sort-Object -Unique)
    if ($selected.Count -eq 0) { throw 'Select at least one driver in Driver review first.' }
    $session = New-Object -ComObject Microsoft.Update.Session
    $available = @{}
    foreach ($update in @(Get-MatchingDriverUpdates $session)) {
        $available['{0}:{1}' -f $update.Identity.UpdateID,$update.Identity.RevisionNumber] = $update
    }

    $index = 0
    foreach ($identity in $selected) {
        $update = $available[$identity]
        if (-not $update) {
            Record-Issue 'A selected driver is no longer offered. Run Driver review again to refresh the list.'
        } else {
            Write-Host ">>> $($update.Title)"
            try {
                if (-not $update.EulaAccepted) { throw 'Review the driver terms in Windows Update.' }
                if ($update.InstallationBehavior.CanRequestUserInput) { throw 'Install this interactive package in Windows Update.' }
                $collection = New-Object -ComObject Microsoft.Update.UpdateColl
                $null = $collection.Add($update)
                if (-not $update.IsDownloaded) {
                    $downloader = $session.CreateUpdateDownloader()
                    $downloader.Updates = $collection
                    $downloaded = $downloader.Download()
                    if ($downloaded.GetUpdateResult(0).ResultCode -ne 2 -or -not $update.IsDownloaded) {
                        throw 'Windows Update did not finish downloading this driver.'
                    }
                }
                $installer = $session.CreateUpdateInstaller()
                $installer.AllowSourcePrompts = $false
                $installer.Updates = $collection
                if ($installer.RebootRequiredBeforeInstallation) { throw 'Restart Windows before installing more drivers.' }
                if ($installer.IsBusy) { throw 'Windows Update is busy. Try again when it finishes.' }
                $installed = $installer.Install()
                $item = $installed.GetUpdateResult(0)
                if ($item.ResultCode -ne 2) { throw "Driver result $($item.ResultCode), HRESULT $($item.HResult)." }
                Report "Installed $($update.Title)."
                if ($installed.RebootRequired) {
                    Report 'Restart Windows to finish the driver change. Review remaining drivers afterward.'
                    if ($index + 1 -lt $selected.Count) { Record-Issue 'Remaining drivers are waiting for a restart.' }
                    break
                }
            } catch {
                Record-Issue "$($update.Title) - $($_.Exception.Message)"
            }
        }
        $index++
        Show-WithinStepProgress (100 * $index / $selected.Count) 'Selected drivers'
    }
}

function Invoke-WindowsRepair {
    param([string]$Program, [string[]]$Arguments, [string]$Label)
    $file = Join-Path (Join-Path $env:SystemRoot 'System32') $Program
    $ErrorActionPreference = 'Continue'
    & $file @Arguments 2>&1 | ForEach-Object {
        $line = ([string]$_).Replace([string][char]0, '')
        Write-Host $line
        Add-Content -LiteralPath $report -Value $line
        if ($line -match '(\d{1,3}(?:\.\d+)?)\s*%') {
            $value = [double]::Parse($Matches[1],[Globalization.CultureInfo]::InvariantCulture)
            Show-WithinStepProgress $value $Label
        }
    }
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code -eq 3010) { Report 'Windows requested a restart to complete repair.' }
    elseif ($code -ne 0) { throw "$Program exit code $code. See the output in this report." }
}

function Save-DeviceOverview {
    $pc = Get-CimInstance Win32_ComputerSystem
    $cpu = @(Get-CimInstance Win32_Processor | Select-Object -ExpandProperty Name | Sort-Object -Unique) -join ' / '
    $gpu = @(Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name | Sort-Object -Unique) -join ' / '
    $board = @(Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Product | Sort-Object -Unique) -join ' / '
    $modules = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
    $clocks = @($modules | ForEach-Object { $_.ConfiguredClockSpeed } | Where-Object { $_ -gt 0 } | Sort-Object -Unique)
    $moduleSpeeds = @($modules | ForEach-Object { $_.Speed } | Where-Object { $_ -gt 0 } | Sort-Object -Unique)
    $configured = if ($clocks.Count) { 'Configured ' + ($clocks -join ' / ') } else { 'Configured speed unavailable' }
    $reported = if ($moduleSpeeds.Count) { 'module-reported ' + ($moduleSpeeds -join ' / ') } else { 'module speed unavailable' }
    Set-Content -LiteralPath (Join-Path $folder 'overview.txt') -Encoding UTF8 -Value @(
        "PC  $($pc.Manufacturer) $($pc.Model)   |   Board  $board"
        "CPU  $cpu"
        "GPU  $gpu"
        ('RAM  {0:N1} GB reported by Windows   |   {1}   |   {2}' -f ($pc.TotalPhysicalMemory/1GB),$configured,$reported)
    )
}

function Restore-RegistryBackup {
    $backup = [IO.File]::ReadAllBytes($env:GAMING_PC_UNDO_PATH)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $digest = [Convert]::ToBase64String($sha.ComputeHash($backup)) }
    finally { $sha.Dispose() }
    if ($digest -cne $env:GAMING_PC_UNDO_DIGEST) { throw 'The registry backup changed after setup.' }
    $copy = Join-Path $folder 'restore.reg'
    [IO.File]::WriteAllBytes($copy,$backup)
    $reg = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\reg.exe') -ArgumentList ('import "{0}"' -f $copy) -NoNewWindow -Wait -PassThru
    if ($reg.ExitCode -ne 0) { throw "Registry import returned $($reg.ExitCode)." }
    Report 'Registry settings restored. Sign out to refresh Windows preferences.'
}

function Install-Apps([string[]]$ids) {
    $installer = Get-AppxPackage -Name 'Microsoft.DesktopAppInstaller' -ErrorAction SilentlyContinue |
        Where-Object { $_.PackageFamilyName -eq 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' -and $_.InstallLocation } |
        Sort-Object Version -Descending | Select-Object -First 1
    $winget = if ($installer) { Join-Path $installer.InstallLocation 'winget.exe' }
    if (-not $winget -or -not (Test-Path -LiteralPath $winget -PathType Leaf)) {
        throw 'WinGet is unavailable. Install or update Windows App Installer.'
    }
    for ($index = 0; $index -lt $ids.Count; $index++) {
        $id = $ids[$index]
        $source = if ($id -eq '9PGW18NPBZV5') { 'msstore' } else { 'winget' }
        Write-Host ">>> Installing or updating $id"
        try {
            $ErrorActionPreference = 'Continue'
            & $winget install --id $id --exact --source $source --silent --disable-interactivity --accept-source-agreements --accept-package-agreements 2>&1 |
                ForEach-Object {
                    $line = [string]$_
                    Write-Host $line
                    if ($line -match '(\d{1,3}(?:\.\d+)?)\s*%') {
                        $value = [double]::Parse($Matches[1],[Globalization.CultureInfo]::InvariantCulture)
                        if ($value -le 100) {
                            Show-WithinStepProgress ((100 * $index + $value) / $ids.Count) $id
                        }
                    }
                }
            $code = $LASTEXITCODE
            if ($code -notin @(0, 0x8A15002B, 0x8A150061, 0x8A15010D)) { throw "WinGet exit code $code." }
            if ($code -eq 0) { Report "$id installed or updated." }
            else { Report "$id already installed or has no applicable update." }
        } catch {
            Record-Issue "$id - $($_.Exception.Message)"
        } finally {
            $ErrorActionPreference = 'Stop'
        }
    }
}

function Install-SelectedApps {
    $catalog = @(
        'Valve.Steam', 'EpicGames.EpicGamesLauncher', 'Discord.Discord',
        '9PGW18NPBZV5', 'PrismLauncher.PrismLauncher', 'NexusMods.Vortex',
        'OBSProject.OBSStudio', 'Mozilla.Firefox', 'Spotify.Spotify',
        'TheDocumentFoundation.LibreOffice', 'Notepad++.Notepad++',
        'VideoLAN.VLC', '7zip.7zip', 'REALiX.HWiNFO'
    )
    $requested = @($env:GAMING_PC_SELECTED_APPS -split ';' | Where-Object { $_ })
    if (-not $requested.Count -or @($requested | Where-Object { $_ -notin $catalog }).Count) {
        throw 'Choose one or more apps from the setup catalog.'
    }
    $selected = @($catalog | Where-Object { $_ -in $requested })
    Install-Apps $selected
}

$finalStep = @{ Name = 'Final report'; Seconds = 2; Run = {
    Report "Issues so far: $($issues.Count)"
    if (Test-Path -LiteralPath $undo) { Report "Registry undo file: $undo" }
} }

$windowsUpdateStep = @{ Name = 'Windows Update check'; Seconds = 60; Run = {
    $session = New-Object -ComObject Microsoft.Update.Session
    $result = $session.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Software'")
    foreach ($update in $result.Updates) { Report $update.Title }
    if ($result.ResultCode -ne 2) { throw "Update search status $($result.ResultCode)." }
    if ($result.Updates.Count -eq 0) { Report 'No software updates reported.' }
    Report 'Open Windows Update to review and install system updates.'
} }
$defenderStep = @{ Name = 'Defender signatures and quick scan'; Seconds = 210; Run = {
    try { Update-MpSignature } catch { Record-Issue "Defender signatures - $($_.Exception.Message)" }
    Start-MpScan -ScanType QuickScan
    Report (Get-MpComputerStatus | Select-Object AMRunningMode,AntivirusEnabled,RealTimeProtectionEnabled,AntivirusSignatureLastUpdated,QuickScanEndTime)
} }
$appInventory = @{ Name = 'Installed apps and startup'; Seconds = 10; Run = {
    $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    Report 'Desktop apps'
    Report (Get-ItemProperty -Path $paths -ErrorAction SilentlyContinue |
        Where-Object DisplayName | Select-Object DisplayName,Publisher,DisplayVersion | Sort-Object DisplayName -Unique)
    Report 'Store apps before cleanup'
    Report (Get-AppxPackage | Select-Object -ExpandProperty Name | Sort-Object -Unique)
    Report 'Startup entry names'
    Report (Get-CimInstance Win32_StartupCommand | Select-Object -ExpandProperty Name | Sort-Object -Unique)
} }
$driverInventory = @{ Name = 'Installed driver inventory'; Seconds = 12; Run = {
    Report (Get-CimInstance Win32_PnPSignedDriver |
        Where-Object DeviceName | Sort-Object DeviceClass,DeviceName -Unique |
        Select-Object DeviceClass,DeviceName,DriverProviderName,DriverVersion,DriverDate,IsSigned)
} }

switch ($runMode) {
    'overview' {
        Save-DeviceOverview
        exit 0
    }
    'full' {
        $steps = @(
            @{ Name = 'System hardware inventory'; Seconds = 15; Run = { Invoke-InventoryChecks $platformChecks } }
            @{ Name = 'Peripherals and device status'; Seconds = 9; Run = { Invoke-InventoryChecks $deviceChecks } }
            $windowsUpdateStep
            $defenderStep
            $appInventory
            @{ Name = 'Windows privacy and preferences'; Seconds = 7; Run = { Set-WindowsPrivacy } }
            @{ Name = 'Remove optional Windows apps'; Seconds = 15; Run = { Remove-OptionalApps } }
            @{ Name = 'Steam and Epic Games Launcher'; Seconds = 120; Run = {
                Install-Apps @('Valve.Steam','EpicGames.EpicGamesLauncher')
            } }
            @{ Name = 'OBS, VLC, 7-Zip, HWiNFO, Speccy and Malwarebytes'; Seconds = 240; Run = {
                Install-Apps @('OBSProject.OBSStudio','VideoLAN.VLC','7zip.7zip','REALiX.HWiNFO','Piriform.Speccy','Malwarebytes.Malwarebytes')
            } }
            $finalStep
        )
    }
    'hardware' {
        $steps = $platformChecks + $deviceChecks + @($driverInventory,$finalStep)
    }
    'hardware-vlc' {
        $steps = $platformChecks + $deviceChecks + @(
            @{ Name = 'VLC Media Player'; Seconds = 35; Run = { Install-Apps @('VideoLAN.VLC') } }
            $finalStep
        )
    }
    'utilities' {
        $steps = @(
            @{ Name = 'VLC, 7-Zip and HWiNFO'; Seconds = 100; Run = { Install-Apps @('VideoLAN.VLC','7zip.7zip','REALiX.HWiNFO') } }
            $finalStep
        )
    }
    'drivers' {
        $steps = @(
            $driverInventory
            @{ Name = 'Find matching drivers in Windows Update'; Seconds = 75; Run = { Find-DriverUpdates } }
            $finalStep
        )
    }
    'install-drivers' {
        $steps = @(
            @{ Name = 'Install selected matching drivers'; Seconds = 240; Run = { Install-SelectedDrivers } }
            $finalStep
        )
    }
    'repair' {
        $steps = @(
            @{ Name = 'Repair Windows component store'; Seconds = 360; Run = {
                Invoke-WindowsRepair 'dism.exe' @('/Online','/Cleanup-Image','/RestoreHealth','/LimitAccess') 'DISM'
            } }
            @{ Name = 'Check protected Windows files'; Seconds = 240; Run = {
                Invoke-WindowsRepair 'sfc.exe' @('/scannow') 'System File Checker'
            } }
            $finalStep
        )
    }
    'hwinfo' {
        $steps = @(
            @{ Name = 'Install or update HWiNFO'; Seconds = 60; Run = { Install-Apps @('REALiX.HWiNFO') } }
            $finalStep
        )
    }
    'apps' {
        $count = @($env:GAMING_PC_SELECTED_APPS -split ';' | Where-Object { $_ }).Count
        $steps = @(
            @{ Name = 'Install selected apps'; Seconds = 45 * $count; Run = { Install-SelectedApps } }
            $finalStep
        )
    }
    'undo' {
        $steps = @(
            @{ Name = 'Restore registry settings'; Seconds = 4; Run = { Restore-RegistryBackup } }
            $finalStep
        )
    }
    'preview' {
        $steps = @(
            @{ Name = 'Preview privacy and preferences'; Seconds = 6; Run = { Set-WindowsPrivacy -Preview } }
            $finalStep
        )
    }
    'privacy' {
        $steps = @(
            @{ Name = 'Windows privacy and preferences'; Seconds = 7; Run = { Set-WindowsPrivacy } }
            @{ Name = 'Remove optional Windows apps'; Seconds = 15; Run = { Remove-OptionalApps } }
            $finalStep
        )
    }
}

$budgetTotal = ($steps | ForEach-Object { $_.Seconds } | Measure-Object -Sum).Sum
$clock = [Diagnostics.Stopwatch]::StartNew()
$done = $budgetSpent = $currentSeconds = 0
$progressState = @{ Percent = -1; BeepAt = 10 }

function Show-SetupProgress([string]$message, [double]$fraction = 0) {
    $value = [int][Math]::Floor(100 * ($done + $fraction) / $steps.Count)
    if ($value -lt $progressState.Percent -or ($fraction -gt 0 -and $value -eq $progressState.Percent)) { return }
    $filled = [int][Math]::Floor($value / 10)
    $bar = ('#' * $filled) + ('-' * (10 - $filled))
    $expectedSpent = $budgetSpent + $fraction * $currentSeconds
    $pace = ($clock.Elapsed.TotalSeconds + 60) / ($expectedSpent + 60)
    $secondsLeft = [Math]::Ceiling([Math]::Max(0.0,($budgetTotal - $expectedSpent) * $pace))
    $eta = [TimeSpan]::FromSeconds($secondsLeft).ToString('hh\:mm\:ss')
    Write-Host ('[{0}] {1,3}%  ETA {2}  {3}' -f $bar,$value,$eta,$message) -ForegroundColor Cyan
    $progressState.Percent = $value
    while ($progressState.BeepAt -le $value) {
        try { [Console]::Beep(880, 75) } catch {}
        $progressState.BeepAt += 10
    }
}

function Show-WithinStepProgress([double]$percentage, [string]$title) {
    $fraction = [Math]::Min(0.99,[Math]::Max(0.0,$percentage / 100))
    if ($fraction -gt 0) { Show-SetupProgress $title $fraction }
}

Show-SetupProgress 'Starting'
foreach ($step in $steps) {
    $currentSeconds = $step.Seconds
    Write-Host ">>> $($step.Name)"
    Report "=== $($step.Name) ==="
    $before = $issues.Count
    try { & ($step.Run) } catch { Record-Issue $_.Exception.Message }
    $status = if ($issues.Count -gt $before) { 'needs attention' } else { 'finished' }
    $done++
    $budgetSpent += $step.Seconds
    Show-SetupProgress "$($step.Name) $status"
}
Write-Host "Report saved to $report"
Write-Host "Issues recorded $($issues.Count)"
if (-not $env:GAMING_PC_SETUP_DIR) {
    Start-Process 'ms-settings:windowsupdate' -ErrorAction Continue
    Start-Process notepad.exe -ArgumentList ('"{0}"' -f $report) -ErrorAction Continue
}
if ($issues.Count -gt 0) { exit 1 }
exit 0
:SETUP_GUI
param([string]$windowSource, [string]$bundleDigest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
try {
    Add-Type -AssemblyName System.Drawing
    Add-Type -ReferencedAssemblies 'System.dll','System.Core.dll','System.Drawing.dll','System.Windows.Forms.dll' -TypeDefinition $windowSource
    [SetupWindow]::Run($env:GAMING_PC_SETUP_FILE, $env:SETUP_POWERSHELL, $bundleDigest)
} catch {
    [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Gaming PC Setup', 'OK', 'Error') | Out-Null
    exit 1
}
:WINDOW_SOURCE
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;
using System.IO.MemoryMappedFiles;
using System.Security.Cryptography;
using System.Security.Principal;

public sealed class SetupWindow : Form
{
    private static readonly Color Background = Color.FromArgb(23, 22, 42);
    private static readonly Color Card = Color.FromArgb(38, 37, 64);
    private static readonly Color Indigo = Color.FromArgb(49, 44, 94);
    private static readonly Color Ink = Color.FromArgb(245, 246, 251);
    private static readonly Color Muted = Color.FromArgb(203, 203, 224);
    private static readonly Color Teal = Color.FromArgb(82, 222, 200);
    private static readonly Color Yellow = Color.FromArgb(248, 215, 77);

    private static readonly string[] RunModes = { "hardware", "full", "apps", "utilities", "hardware-vlc", "drivers", "repair", "privacy" };
    private static readonly string[] ModeNames = { "Hardware scan only", "Full PC setup", "Choose apps", "VLC, 7-Zip and HWiNFO",
        "Hardware scan + VLC", "Driver review", "Repair Windows", "Privacy and debloat" };
    private static readonly string[] ModeDetails = {
        "Read device specs, controllers and installed drivers.",
        "Check updates, scan with Defender, apply selected preferences and install apps.",
        "Pick gaming, streaming and productivity apps to install.",
        "Install or update three utilities through WinGet.",
        "Scan hardware and install or update VLC.",
        "Search Windows Update for matching drivers, then review the list.",
        "Run DISM using local sources, then check protected files with SFC.",
        "Apply privacy defaults and the Windows tweaks you selected."
    };
    private static readonly string[] TweakIds = { "extensions","hidden","dark","endtask","verbose","classic","copilot","gamemode","fullscreen","mouse" };
    private static readonly string[,] AppChoices = {
        { "Steam", "Game launcher", "Valve.Steam" },
        { "Epic Games Launcher", "Game launcher", "EpicGames.EpicGamesLauncher" },
        { "Discord", "Voice and chat", "Discord.Discord" },
        { "Minecraft Launcher", "Official launcher via Microsoft Store", "9PGW18NPBZV5" },
        { "Prism Launcher", "Minecraft Java modpacks and instances", "PrismLauncher.PrismLauncher" },
        { "Vortex", "Nexus Mods manager for supported games", "NexusMods.Vortex" },
        { "OBS Studio", "Recording and streaming", "OBSProject.OBSStudio" },
        { "Firefox", "Web browser", "Mozilla.Firefox" },
        { "Spotify", "Music and podcasts", "Spotify.Spotify" },
        { "LibreOffice", "Documents, spreadsheets and slides", "TheDocumentFoundation.LibreOffice" },
        { "Notepad++", "Plain text and configuration files", "Notepad++.Notepad++" },
        { "VLC", "Media player", "VideoLAN.VLC" },
        { "7-Zip", "Compressed files", "7zip.7zip" },
        { "HWiNFO", "Hardware monitoring", "REALiX.HWiNFO" }
    };
    private static readonly string[] TweakNames = { "Show file extensions","Show hidden files and folders","Use Windows dark mode",
        "Add End Task to the taskbar","Show detailed startup and shutdown messages","Try the classic right-click menu",
        "Disable Windows Copilot and remove the optional Store app","Disable Game Mode","Disable fullscreen optimizations preference",
        "Disable mouse acceleration" };
    private static readonly Regex Ansi = new Regex(@"\[[0-?]*[ -/]*[@-~]");
    private static readonly Regex ProgressLine = new Regex(
        @"^\[[#-]{10}\]\s+(\d{1,3})%\s+ETA\s+(\d{2}:\d{2}:\d{2})\s+(.*)$");

    private readonly string batchPath;
    private readonly string powershellPath;
    private readonly string bundleDigest;
    private readonly ProgressTrack track = new ProgressTrack(Teal, Indigo);
    private readonly ConcurrentQueue<string> output = new ConcurrentQueue<string>();
    private readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
    private readonly Label status = new Label();
    private readonly Label percent = new Label();
    private readonly Label eta = new Label();
    private readonly Label pcSpecs = new Label();
    private readonly Label temperatures = new Label();
    private readonly Label modeDetail = new Label();
    private readonly RichTextBox log = new RichTextBox();
    private readonly ComboBox mode = new ComboBox();
    private readonly Button start = new Button();
    private readonly Button report = new Button();
    private readonly Button review = new Button();
    private readonly Button undo = new Button();
    private readonly Button preview = new Button();
    private readonly Button options = new Button();
    private readonly Button sensors = new Button();
    private readonly Button csv = new Button();
    private readonly HashSet<string> tweaks = new HashSet<string>();
    private Process worker;
    private WorkerLog elevatedLog;
    private Process overview;
    private string overviewPath;
    private string runFolder;
    private string reportPath;
    private string driverPath;
    private string undoPath;
    private string undoDigest;
    private string sensorPath;
    private string sensorHelp = "HWiNFO waiting for live data";
    private string runningMode;
    private bool ranCurrentMode;
    private int completed;
    private int closedStreams;
    private DateTime lastSensorRead;
    private DateTime lastProgressAt;
    private DateTime? workerExitedAt;

    public static void Run(string batchPath, string powershellPath, string bundleDigest)
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new SetupWindow(batchPath, powershellPath, bundleDigest));
    }

    internal SetupWindow(string batchPath, string powershellPath, string bundleDigest)
    {
        this.batchPath = batchPath;
        this.powershellPath = powershellPath;
        this.bundleDigest = bundleDigest;
        Text = "Gaming PC Setup";
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(890, 624);
        MinimumSize = new Size(760, 580);
        AutoScaleMode = AutoScaleMode.Font;
        Font = new Font("Segoe UI", 9F);
        ForeColor = Ink;
        BackColor = Background;

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 6 };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 72F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 114F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 64F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 89F));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 56F));
        Controls.Add(layout);

        var header = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2, Margin = Padding.Empty,
            Padding = new Padding(19, 9, 19, 7), BackColor = Indigo
        };
        header.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        header.RowStyles.Add(new RowStyle(SizeType.Percent, 64F));
        header.RowStyles.Add(new RowStyle(SizeType.Percent, 36F));
        header.Controls.Add(new Label {
            Text = "Gaming PC Setup", Dock = DockStyle.Fill, Margin = Padding.Empty,
            ForeColor = Ink, Font = new Font(Font.FontFamily, 20F, FontStyle.Bold)
        }, 0, 0);
        header.Controls.Add(new Label {
            Text = "Hardware inventory, driver review and Windows repair",
            Dock = DockStyle.Fill, Margin = Padding.Empty, ForeColor = Muted
        }, 0, 1);
        layout.Controls.Add(header, 0, 0);

        var dashboard = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 2,
            Margin = new Padding(16, 10, 16, 3), Padding = new Padding(10, 5, 9, 3), BackColor = Card
        };
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 263F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.Absolute, 34F));
        pcSpecs.Text = "Reading Windows hardware information...";
        pcSpecs.Dock = DockStyle.Fill;
        pcSpecs.AutoEllipsis = true;
        dashboard.Controls.Add(pcSpecs, 0, 0);
        dashboard.SetRowSpan(pcSpecs, 2);
        temperatures.Text = sensorHelp;
        temperatures.ForeColor = Teal;
        temperatures.Dock = DockStyle.Fill;
        dashboard.Controls.Add(temperatures, 1, 0);
        var sensorButtons = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false, Margin = Padding.Empty };
        sensorButtons.Controls.Add(AddButton(sensors, "Install / connect HWiNFO", 163, ConnectMonitor));
        sensorButtons.Controls.Add(AddButton(csv, "Use CSV log", 89, ConnectSensors));
        dashboard.Controls.Add(sensorButtons, 1, 1);
        layout.Controls.Add(dashboard, 0, 1);

        var modePanel = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2,
            Padding = new Padding(16, 0, 16, 0), Margin = Padding.Empty
        };
        modePanel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        modePanel.RowStyles.Add(new RowStyle(SizeType.Absolute, 38F));
        modePanel.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        var actionRow = new FlowLayoutPanel {
            Dock = DockStyle.Fill, WrapContents = false, Margin = Padding.Empty,
            Padding = new Padding(0, 3, 0, 0)
        };
        actionRow.Controls.Add(new Label {
            Text = "Run mode", Size = new Size(73, 26), Margin = Padding.Empty,
            TextAlign = ContentAlignment.MiddleLeft
        });
        mode.Width = 203;
        mode.DropDownStyle = ComboBoxStyle.DropDownList;
        mode.BackColor = Card;
        mode.ForeColor = Ink;
        mode.AccessibleName = "Run mode";
        mode.Items.AddRange(ModeNames);
        mode.SelectedIndexChanged += delegate {
            if (mode.SelectedIndex < 0) { return; }
            modeDetail.Text = ModeDetails[mode.SelectedIndex];
            ranCurrentMode = false;
            UpdateRunLabel();
        };
        mode.SelectedIndex = 0;
        actionRow.Controls.Add(mode);
        actionRow.Controls.Add(AddButton(options, "Windows tweaks", 125, delegate { ChooseTweaks(); }));
        actionRow.Controls.Add(AddButton(preview, "Preview changes", 125, delegate { StartSetup("preview", ""); }));
        modePanel.Controls.Add(actionRow, 0, 0);
        modeDetail.Dock = DockStyle.Fill;
        modeDetail.ForeColor = Muted;
        modeDetail.AutoEllipsis = true;
        modePanel.Controls.Add(modeDetail, 0, 1);
        layout.Controls.Add(modePanel, 0, 2);

        var card = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 3,
            Margin = new Padding(16, 3, 16, 7), Padding = new Padding(9, 3, 9, 4), BackColor = Card
        };
        card.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 42F));
        card.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 58F));
        card.RowStyles.Add(new RowStyle(SizeType.Absolute, 24F));
        card.RowStyles.Add(new RowStyle(SizeType.Absolute, 18F));
        card.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        percent.Dock = DockStyle.Fill;
        percent.Font = new Font(Font.FontFamily, 14F, FontStyle.Bold);
        percent.ForeColor = Teal;
        eta.Dock = DockStyle.Fill;
        eta.ForeColor = Muted;
        eta.TextAlign = ContentAlignment.MiddleRight;
        status.Dock = DockStyle.Fill;
        status.TextAlign = ContentAlignment.MiddleLeft;
        status.AutoEllipsis = true;
        card.Controls.Add(percent, 0, 0);
        card.Controls.Add(eta, 1, 0);
        track.Dock = DockStyle.Fill;
        track.Margin = Padding.Empty;
        card.Controls.Add(track, 0, 1);
        card.SetColumnSpan(track, 2);
        card.Controls.Add(status, 0, 2);
        card.SetColumnSpan(status, 2);
        layout.Controls.Add(card, 0, 3);

        log.Dock = DockStyle.Fill;
        log.Margin = new Padding(16, 0, 16, 0);
        log.ReadOnly = true;
        log.DetectUrls = false;
        log.BorderStyle = BorderStyle.None;
        log.BackColor = Card;
        log.ForeColor = Ink;
        log.Font = new Font("Consolas", 10F);
        log.ScrollBars = RichTextBoxScrollBars.Vertical;
        log.AccessibleName = "Setup log";
        layout.Controls.Add(log, 0, 4);

        var buttons = new FlowLayoutPanel {
            Dock = DockStyle.Fill, WrapContents = false,
            Padding = new Padding(16, 7, 10, 6), Margin = Padding.Empty
        };
        AddButton(start, "Run", 105, RunSelectedMode);
        start.BackColor = Yellow;
        start.ForeColor = Background;
        AddButton(report, "Open report", 102, OpenReport).Enabled = false;
        AddButton(review, "Review drivers", 112, ReviewDrivers).Enabled = false;
        AddButton(undo, "Undo settings", 104, UndoSettings).Enabled = false;
        var updates = AddButton(new Button(), "Windows Update", 122, delegate { OpenCommand("ms-settings:windowsupdate", ""); });
        var controllers = AddButton(new Button(), "Game Controllers", 132, delegate {
            OpenCommand(Path.Combine(Environment.SystemDirectory, "control.exe"), "joy.cpl");
        });
        buttons.Controls.AddRange(new Control[] { start, report, review, undo, updates, controllers });
        layout.Controls.Add(buttons, 0, 5);

        timer.Interval = 150;
        timer.Tick += delegate {
            if (worker != null) { UpdateSetup(); }
            UpdateDashboard();
        };
        Shown += delegate { BeginOverview(); timer.Start(); };
        FormClosing += delegate(object sender, FormClosingEventArgs e) {
            if (worker != null && e.CloseReason == CloseReason.UserClosing)
            {
                e.Cancel = true;
                status.Text = "Setup is still running. Keep this window open.";
            }
        };
        log.Text = "Choose a run mode and click Run.";
        ShowProgress(0, "Waiting to start", "");
    }

    private Button AddButton(Button button, string label, int width, Action run)
    {
        button.Text = label;
        button.Size = new Size(width, 31);
        button.FlatStyle = FlatStyle.Flat;
        button.BackColor = Indigo;
        button.ForeColor = Ink;
        button.FlatAppearance.BorderColor = Color.FromArgb(105, 101, 155);
        button.Click += delegate { run(); };
        return button;
    }

    private void BeginOverview()
    {
        try
        {
            var directory = WorkerProcess.RunFolder(false);
            overviewPath = Path.Combine(directory, "overview.txt");
            var info = WorkerProcess.StartInfo(powershellPath, batchPath, bundleDigest, "overview", directory,
                new Dictionary<string, string>());
            overview = Process.Start(info);
            overview.BeginOutputReadLine();
            overview.BeginErrorReadLine();
        }
        catch (Exception ex) { pcSpecs.Text = "Hardware summary unavailable. " + ex.Message; }
    }

    private void UpdateDashboard()
    {
        if (overview != null && overview.HasExited)
        {
            overview.Dispose();
            overview = null;
            try { pcSpecs.Text = File.Exists(overviewPath) ? File.ReadAllText(overviewPath).Trim() : "Hardware summary unavailable. Try Hardware scan only."; }
            catch (IOException) { pcSpecs.Text = "Hardware summary unavailable."; }
        }

        if (DateTime.UtcNow - lastSensorRead < TimeSpan.FromSeconds(2)) { return; }
        lastSensorRead = DateTime.UtcNow;
        if (sensorPath == null)
        {
            temperatures.Text = HWiNFOFeed.Read() ?? sensorHelp;
            return;
        }
        try { temperatures.Text = SensorLog.Read(sensorPath); }
        catch (IOException) { temperatures.Text = "Sensor log is temporarily unavailable."; }
        catch (UnauthorizedAccessException) { temperatures.Text = "Could not read the sensor log."; }
    }

    private void ConnectMonitor()
    {
        try
        {
            if (HWiNFOFeed.Read() != null || HWiNFOFeed.OpenInstalledMonitor()) { WaitForMonitor(); }
            else { StartSetup("hwinfo", ""); }
        }
        catch (Exception ex) { log.AppendText("Could not open HWiNFO. " + ex.Message + Environment.NewLine); }
    }

    private void WaitForMonitor()
    {
        sensorPath = null;
        sensorHelp = "In HWiNFO Sensors Settings, enable Shared Memory Support.";
        lastSensorRead = DateTime.MinValue;
        UpdateDashboard();
    }

    private void ConnectSensors()
    {
        using (var picker = new OpenFileDialog { Title = "Choose an active HWiNFO sensor CSV log", Filter = "HWiNFO sensor log (*.csv)|*.csv" })
        {
            if (picker.ShowDialog(this) != DialogResult.OK) { return; }
            if (picker.FileName.StartsWith(@"\\")) {
                temperatures.Text = "Choose a sensor log on a local drive.";
                return;
            }
            sensorPath = picker.FileName;
            lastSensorRead = DateTime.MinValue;
            UpdateDashboard();
        }
    }

    private void StartSetup(string selectedMode, string selectedDrivers, string selectedApps = "")
    {
        if (worker != null) { return; }
        try
        {
            var elevated = WorkerProcess.RequiresElevation(selectedMode);
            runFolder = WorkerProcess.RunFolder(elevated);
            runningMode = selectedMode;
            log.Clear();
            mode.Enabled = start.Enabled = report.Enabled = review.Enabled = undo.Enabled =
                preview.Enabled = options.Enabled = sensors.Enabled = csv.Enabled = false;
            start.Text = "Running...";
            closedStreams = 0;
            workerExitedAt = null;
            var selection = new Dictionary<string, string> {
                { "GAMING_PC_TWEAKS", string.Join(";", tweaks) },
                { "GAMING_PC_SELECTED_DRIVERS", selectedDrivers },
                { "GAMING_PC_SELECTED_APPS", selectedApps },
                { "GAMING_PC_UNDO_PATH", selectedMode == "undo" ? undoPath : "" },
                { "GAMING_PC_UNDO_DIGEST", selectedMode == "undo" ? undoDigest : "" }
            };
            var info = WorkerProcess.StartInfo(powershellPath, batchPath, bundleDigest, selectedMode, runFolder, selection);
            ShowProgress(0, info.UseShellExecute ? "Awaiting administrator approval" : "Starting Windows setup", "Estimating time");
            worker = new Process { StartInfo = info };
            if (info.RedirectStandardOutput)
            {
                worker.OutputDataReceived += ReceiveOutput;
                worker.ErrorDataReceived += ReceiveOutput;
            }
            worker.Start();
            reportPath = Path.Combine(runFolder, "report.txt");
            if (elevated) { elevatedLog = new WorkerLog(runFolder); }
            if (info.RedirectStandardOutput)
            {
                worker.BeginOutputReadLine();
                worker.BeginErrorReadLine();
            }
        }
        catch (Exception ex)
        {
            if (worker != null) { worker.Dispose(); worker = null; }
            log.AppendText(ex.Message + Environment.NewLine);
            RestoreRunControls();
            var windowsError = ex as Win32Exception;
            var message = windowsError != null && windowsError.NativeErrorCode == 1223
                ? "Administrator approval canceled" : "Setup could not start";
            ShowProgress(0, message, "ETA unavailable");
        }
    }

    private void ReceiveOutput(object sender, DataReceivedEventArgs e)
    {
        if (!ReferenceEquals(sender, worker)) { return; }
        if (e.Data == null) { Interlocked.Increment(ref closedStreams); }
        else { output.Enqueue(e.Data); }
    }

    private void RestoreRunControls()
    {
        UpdateRunLabel();
        mode.Enabled = start.Enabled = preview.Enabled = options.Enabled = sensors.Enabled = csv.Enabled = true;
        report.Enabled = File.Exists(reportPath);
        review.Enabled = File.Exists(driverPath);
        undo.Enabled = File.Exists(undoPath);
    }

    private void UpdateRunLabel()
    {
        start.Text = worker != null ? "Running..." : ranCurrentMode ? "Run again" : "Run";
    }

    private void UpdateSetup()
    {
        var exited = worker.HasExited;
        if (elevatedLog != null) { elevatedLog.Read(output.Enqueue, exited); }
        DrainOutput();
        track.Tick(DateTime.UtcNow - lastProgressAt >= TimeSpan.FromSeconds(2) && completed < 100);
        if (!exited) { return; }
        if (!workerExitedAt.HasValue) { workerExitedAt = DateTime.UtcNow; }
        if (elevatedLog == null && Volatile.Read(ref closedStreams) < 2 &&
            DateTime.UtcNow - workerExitedAt.Value < TimeSpan.FromSeconds(2)) { return; }

        DrainOutput();
        var exitCode = worker.ExitCode;
        if (elevatedLog != null) { elevatedLog.Dispose(); elevatedLog = null; }
        worker.Dispose();
        worker = null;
        track.Tick(false);
        if (runningMode == RunModes[mode.SelectedIndex]) { ranCurrentMode = true; }
        if (runningMode == "drivers") { driverPath = Path.Combine(runFolder, "drivers.tsv"); }
        if (runningMode == "install-drivers") { driverPath = null; }
        var latestUndo = Path.Combine(runFolder, "undo-privacy.reg");
        if (File.Exists(latestUndo))
        {
            try { undoDigest = WorkerProcess.FileDigest(latestUndo); undoPath = latestUndo; }
            catch (IOException) { log.AppendText("The settings backup could not be read." + Environment.NewLine); }
        }
        if (exitCode == 0 && runningMode == "undo") { undoPath = null; undoDigest = null; }
        RestoreRunControls();
        if (exitCode == 0) {
            var message = runningMode == "undo" ? "Settings restored. Sign out to refresh Windows preferences." : "Setup complete";
            ShowProgress(100, message, "00:00:00 left");
            if (runningMode == "hwinfo")
            {
                try
                {
                    if (HWiNFOFeed.OpenInstalledMonitor()) { WaitForMonitor(); }
                    else { temperatures.Text = sensorHelp = "Open HWiNFO from Start and enable Shared Memory Support."; }
                }
                catch (Exception ex) { log.AppendText("Could not open HWiNFO. " + ex.Message + Environment.NewLine); }
            }
        }
        else if (completed == 100) { ShowProgress(100, "Finished with issues. See the report.", "00:00:00 left"); }
        else { ShowProgress(completed, "Setup stopped. See the log.", "ETA unavailable"); }
    }

    private void DrainOutput()
    {
        var text = new StringBuilder();
        string line;
        while (output.TryDequeue(out line))
        {
            line = Ansi.Replace(line, "");
            var match = ProgressLine.Match(line);
            if (match.Success)
            {
                int value;
                if (int.TryParse(match.Groups[1].Value, out value) && value >= completed && value <= 100)
                {
                    ShowProgress(value, match.Groups[3].Value, match.Groups[2].Value + " left");
                }
            }
            else if (line.StartsWith(">>> ", StringComparison.Ordinal))
            {
                status.Text = line.Substring(4);
                eta.Text = "Estimating time";
            }
            text.AppendLine(line);
        }
        if (text.Length == 0) { return; }
        log.AppendText(text.ToString());
        if (log.TextLength > 200000)
        {
            log.Select(0, log.TextLength - 150000);
            log.SelectedText = "";
        }
        log.Select(log.TextLength, 0);
        log.ScrollToCaret();
    }

    private void ShowProgress(int value, string message, string time)
    {
        completed = value;
        percent.Text = value + "%";
        eta.Text = time;
        status.Text = message;
        track.Percent = value;
        track.Tick(false);
        lastProgressAt = DateTime.UtcNow;
    }

    private Form Dialog(string title, Size size)
    {
        return new Form { Text = title, ClientSize = size, StartPosition = FormStartPosition.CenterParent,
            ShowInTaskbar = false, BackColor = Background, ForeColor = Ink, Font = Font };
    }

    private void RunSelectedMode()
    {
        var selectedMode = RunModes[mode.SelectedIndex];
        if (selectedMode == "apps")
        {
            ChooseApps();
            return;
        }
        StartSetup(selectedMode, "");
    }

    private void ChooseApps()
    {
        using (var form = Dialog("Choose apps", new Size(580, 430)))
        {
            var list = new ListView { Dock = DockStyle.Fill, View = View.Details, CheckBoxes = true,
                FullRowSelect = true, BackColor = Card, ForeColor = Ink, AccessibleName = "Optional apps" };
            list.Columns.Add("App", 223);
            list.Columns.Add("Use", 326);
            for (var index = 0; index < AppChoices.GetLength(0); index++)
            {
                var item = new ListViewItem(AppChoices[index, 0]) { Tag = AppChoices[index, 2] };
                item.SubItems.Add(AppChoices[index, 1]);
                list.Items.Add(item);
            }
            var help = new Label { Text = "Choose the apps you want to install or update.",
                Dock = DockStyle.Top, Height = 41, Padding = new Padding(12, 5, 12, 0), ForeColor = Muted };
            var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 48, Padding = new Padding(10, 5, 10, 0) };
            var install = AddButton(new Button(), "Install selected", 130, delegate { form.DialogResult = DialogResult.OK; });
            install.Enabled = false;
            list.ItemCheck += delegate(object sender, ItemCheckEventArgs e) {
                install.Enabled = list.CheckedItems.Count + (e.NewValue == CheckState.Checked ? 1 : 0)
                    - (e.CurrentValue == CheckState.Checked ? 1 : 0) > 0;
            };
            var cancel = AddButton(new Button(), "Cancel", 90, delegate { form.DialogResult = DialogResult.Cancel; });
            footer.Controls.Add(install);
            footer.Controls.Add(cancel);
            form.Controls.Add(list);
            form.Controls.Add(help);
            form.Controls.Add(footer);
            form.CancelButton = cancel;
            if (form.ShowDialog(this) != DialogResult.OK) { return; }
            var choices = new List<string>();
            foreach (ListViewItem item in list.CheckedItems) { choices.Add((string)item.Tag); }
            if (choices.Count > 0) { StartSetup("apps", "", string.Join(";", choices)); }
        }
    }

    private void ChooseTweaks()
    {
        using (var form = Dialog("Windows tweaks", new Size(455, 355)))
        {
            var list = new CheckedListBox { Dock = DockStyle.Fill, CheckOnClick = true, BackColor = Card,
                ForeColor = Ink, IntegralHeight = false, BorderStyle = BorderStyle.None };
            for (var index = 0; index < TweakIds.Length; index++) { list.Items.Add(TweakNames[index], tweaks.Contains(TweakIds[index])); }
            var help = new Label { Text = "These optional settings apply during Full PC setup or Privacy and debloat.",
                Dock = DockStyle.Top, Height = 42, Padding = new Padding(12, 5, 12, 0), ForeColor = Muted };
            var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 48, Padding = new Padding(10, 5, 10, 0) };
            var save = AddButton(new Button(), "Save selection", 123, delegate { form.DialogResult = DialogResult.OK; });
            footer.Controls.Add(save);
            form.Controls.Add(list);
            form.Controls.Add(help);
            form.Controls.Add(footer);
            form.AcceptButton = save;
            if (form.ShowDialog(this) != DialogResult.OK) { return; }
            tweaks.Clear();
            foreach (int index in list.CheckedIndices) { tweaks.Add(TweakIds[index]); }
        }
    }

    private void ReviewDrivers()
    {
        try
        {
            using (var form = Dialog("Review matching Windows drivers", new Size(825, 398)))
            {
                var list = new ListView { Dock = DockStyle.Fill, View = View.Details, CheckBoxes = true,
                    FullRowSelect = true, BackColor = Card, ForeColor = Ink, MultiSelect = false };
                list.Columns.Add("Driver offered by Windows Update", 250);
                list.Columns.Add("Provider", 103);
                list.Columns.Add("Class", 88);
                list.Columns.Add("Installed version", 105);
                list.Columns.Add("Driver date", 79);
                list.Columns.Add("Status", 174);
                foreach (var line in File.ReadAllLines(driverPath))
                {
                    var fields = line.Split('\t');
                    if (fields.Length != 7) { continue; }
                    var item = new ListViewItem(fields[1]) { Tag = fields[0] };
                    for (var i = 2; i < fields.Length; i++) { item.SubItems.Add(fields[i]); }
                    list.Items.Add(item);
                }
                var help = new Label {
                    Text = list.Items.Count == 0 ? "Windows Update did not offer matching drivers." :
                        "Select drivers to install. The list uses Windows Update's hardware matches.",
                    Dock = DockStyle.Top, Height = 42, Padding = new Padding(12, 5, 12, 0), ForeColor = Muted
                };
                var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 48, Padding = new Padding(10, 5, 10, 0) };
                var install = AddButton(new Button(), "Install selected", 130, delegate { form.DialogResult = DialogResult.OK; });
                install.Enabled = false;
                list.ItemCheck += delegate(object sender, ItemCheckEventArgs e) {
                    if (list.Items[e.Index].SubItems[5].Text != "Ready for selection") { e.NewValue = CheckState.Unchecked; }
                    install.Enabled = list.CheckedItems.Count + (e.NewValue == CheckState.Checked ? 1 : 0)
                        - (e.CurrentValue == CheckState.Checked ? 1 : 0) > 0;
                };
                footer.Controls.Add(install);
                form.Controls.Add(list);
                form.Controls.Add(help);
                form.Controls.Add(footer);
                if (form.ShowDialog(this) != DialogResult.OK) { return; }
                var choices = new List<string>();
                foreach (ListViewItem item in list.CheckedItems) { choices.Add((string)item.Tag); }
                if (choices.Count > 0) { StartSetup("install-drivers", string.Join(";", choices)); }
            }
        }
        catch (IOException ex) { log.AppendText(ex.Message + Environment.NewLine); }
    }

    private void UndoSettings()
    {
        try
        {
            if (WorkerProcess.FileDigest(undoPath) != undoDigest)
            {
                log.AppendText("The backup file changed after setup. Registry restore paused." + Environment.NewLine);
                return;
            }
            StartSetup("undo", "");
        }
        catch (Exception ex) { RestoreRunControls(); log.AppendText(ex.Message + Environment.NewLine); }
    }

    private void OpenReport()
    {
        OpenCommand(Path.Combine(Environment.SystemDirectory, "notepad.exe"), "\"" + reportPath + "\"");
    }

    private void OpenCommand(string file, string arguments)
    {
        try { Process.Start(new ProcessStartInfo(file, arguments) { UseShellExecute = true }); }
        catch (Exception ex) { log.AppendText(ex.Message + Environment.NewLine); }
    }
}

internal sealed class ProgressTrack : Control
{
    private readonly Color fill;
    private readonly Color empty;
    private int marker;
    private bool waiting;

    internal int Percent { get; set; }

    internal ProgressTrack(Color fill, Color empty)
    {
        this.fill = fill;
        this.empty = empty;
        AccessibleName = "Setup progress";
        DoubleBuffered = true;
    }

    internal void Tick(bool busy)
    {
        waiting = busy;
        if (busy) { marker = (marker + 1) % 10; }
        Invalidate();
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        if (ClientSize.Width < 30 || ClientSize.Height < 3) { return; }
        var width = (ClientSize.Width - 27) / 10F;
        using (var track = new SolidBrush(empty))
        using (var completed = new SolidBrush(fill))
        using (var pending = new SolidBrush(Color.FromArgb(74, fill)))
        {
            for (var cell = 0; cell < 10; cell++)
            {
                var rect = new RectangleF(cell * (width + 3), 1, width, ClientSize.Height - 2);
                e.Graphics.FillRectangle(track, rect);
                if (waiting && cell == marker) { e.Graphics.FillRectangle(pending, rect); }
                var portion = Math.Max(0, Math.Min(1, (Percent - cell * 10) / 10F));
                if (portion > 0) { e.Graphics.FillRectangle(completed, rect.X, rect.Y, rect.Width * portion, rect.Height); }
            }
        }
    }
}

internal static class SensorLog
{
    internal static string Read(string path)
    {
        if (!File.Exists(path)) { return "Sensor log unavailable"; }
        if (DateTime.UtcNow - File.GetLastWriteTimeUtc(path) > TimeSpan.FromSeconds(20))
        {
            return "Sensor log paused. Start logging in HWiNFO.";
        }

        using (var file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
        using (var input = new StreamReader(file))
        {
            var header = input.ReadLine();
            if (string.IsNullOrWhiteSpace(header)) { return "Waiting for HWiNFO sensor readings"; }
            var delimiter = Split(header, ';').Count > Split(header, ',').Count ? ';' : ',';
            var columns = Split(header, delimiter);
            if (file.Length > 262144)
            {
                file.Seek(-262144, SeekOrigin.End);
                input.DiscardBufferedData();
                input.ReadLine();
            }
            string line;
            List<string> latest = null;
            while ((line = input.ReadLine()) != null)
            {
                var row = Split(line, delimiter);
                if (row.Count == columns.Count) { latest = row; }
            }
            if (latest == null) { return "Waiting for HWiNFO sensor readings"; }

            string cpu = null;
            var gpus = new List<string>();
            for (var i = 0; i < columns.Count; i++)
            {
                var caption = columns[i].Trim();
                if (caption.IndexOf("[C]", StringComparison.OrdinalIgnoreCase) < 0 &&
                    caption.IndexOf("[\u00b0C]", StringComparison.OrdinalIgnoreCase) < 0) { continue; }
                double value;
                if (!double.TryParse(latest[i].Replace(',', '.'), NumberStyles.Float, CultureInfo.InvariantCulture, out value)
                    || double.IsNaN(value) || value < 0 || value > 160) { continue; }
                var display = value.ToString("0.0", CultureInfo.CurrentCulture) + " \u00b0C";
                if (Regex.IsMatch(caption, @"^CPU\s*(Package|\(Tctl/Tdie\)|Die( \(Average\))?)(\s|\[|$)", RegexOptions.IgnoreCase)
                    && cpu == null) { cpu = display; }
                if (Regex.IsMatch(caption, @"^GPU(?:\s+\d+)?\s+Temperature(\s|\[|$)", RegexOptions.IgnoreCase))
                {
                    gpus.Add(display);
                }
            }

            return "CPU  " + (cpu ?? "Unavailable") + Environment.NewLine +
                "GPU  " + (gpus.Count > 0 ? string.Join(" / ", gpus) : "Unavailable");
        }
    }

    private static List<string> Split(string line, char delimiter)
    {
        var fields = new List<string>();
        var field = new StringBuilder();
        var quoted = false;
        for (var index = 0; index < line.Length; index++)
        {
            var value = line[index];
            if (value == '"')
            {
                if (quoted && index + 1 < line.Length && line[index + 1] == '"') { field.Append('"'); index++; }
                else { quoted = !quoted; }
            }
            else if (value == delimiter && !quoted) { fields.Add(field.ToString()); field.Clear(); }
            else { field.Append(value); }
        }
        fields.Add(field.ToString());
        return fields;
    }
}

internal static class HWiNFOFeed
{
    private const int HeaderBytes = 44;
    private const int MaxBytes = 8 * 1024 * 1024;

    internal static string Read()
    {
        try
        {
            using (var section = MemoryMappedFile.OpenExisting(@"Global\HWiNFO_SENS_SM2", MemoryMappedFileRights.Read))
            using (var view = section.CreateViewAccessor(0, 0, MemoryMappedFileAccess.Read))
            {
                var length = (int)Math.Min(view.Capacity, MaxBytes);
                if (length < HeaderBytes) { return null; }
                var header = new byte[HeaderBytes];
                view.ReadArray(0, header, 0, header.Length);
                var end = DataEnd(header, length);
                if (end == 0) { return null; }
                var data = new byte[end];
                view.ReadArray(0, data, 0, data.Length);
                if (view.ReadInt64(12) != BitConverter.ToInt64(data, 12)) { return null; }
                return Parse(data, (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds);
            }
        }
        catch (IOException) { return null; }
        catch (UnauthorizedAccessException) { return null; }
        catch (PlatformNotSupportedException) { return null; }
    }

    // HWiNFO SM2 header and records. Layout reference:
    // https://github.com/Seraksab/Hwinfo.SharedMemory.Net
    private static int DataEnd(byte[] header, int available)
    {
        if (header.Length < HeaderBytes || BitConverter.ToUInt32(header, 0) != 0x53695748) { return 0; }
        var sensorOffset = BitConverter.ToUInt32(header, 20);
        var sensorStride = BitConverter.ToUInt32(header, 24);
        var sensorCount = BitConverter.ToUInt32(header, 28);
        var readingOffset = BitConverter.ToUInt32(header, 32);
        var readingStride = BitConverter.ToUInt32(header, 36);
        var readingCount = BitConverter.ToUInt32(header, 40);
        if (sensorOffset < HeaderBytes || readingOffset < HeaderBytes || sensorStride < 264 ||
            readingStride < 292 || sensorCount > 4096 || readingCount > 20000) { return 0; }
        var sensorEnd = (ulong)sensorOffset + (ulong)sensorStride * sensorCount;
        var readingEnd = (ulong)readingOffset + (ulong)readingStride * readingCount;
        var end = Math.Max(sensorEnd, readingEnd);
        return end <= (ulong)available ? (int)end : 0;
    }

    internal static string Parse(byte[] data, long now)
    {
        if (DataEnd(data, data.Length) == 0) { return null; }
        var updated = BitConverter.ToInt64(data, 12);
        if (updated < now - 90 || updated > now + 120) { return null; }
        var sensorOffset = BitConverter.ToUInt32(data, 20);
        var sensorStride = BitConverter.ToUInt32(data, 24);
        var sensorCount = BitConverter.ToUInt32(data, 28);
        var count = BitConverter.ToUInt32(data, 40);
        var stride = BitConverter.ToUInt32(data, 36);
        var offset = BitConverter.ToUInt32(data, 32);
        var cpu = "";
        var gpu = "";
        var cpuRank = 0;
        var gpuRank = 0;
        for (uint index = 0; index < count; index++)
        {
            var record = (int)(offset + index * stride);
            if (BitConverter.ToUInt32(data, record) != 1) { continue; }
            var sensor = BitConverter.ToUInt32(data, record + 4);
            if (sensor >= sensorCount) { continue; }
            var label = ReadText(data, record + 12, 128);
            var group = ReadText(data, (int)(sensorOffset + sensor * sensorStride) + 8, 128);
            var units = ReadText(data, record + 268, 16);
            var value = BitConverter.ToDouble(data, record + 284);
            var fahrenheit = units.EndsWith("F", StringComparison.OrdinalIgnoreCase);
            if (fahrenheit) { value = (value - 32) * 5 / 9; }
            if ((!fahrenheit && !units.EndsWith("C", StringComparison.OrdinalIgnoreCase)) ||
                double.IsNaN(value) || value < -60 || value > 150) { continue; }

            var rank = label == "CPU Package" || label == "CPU (Tctl/Tdie)" ? 3 :
                label == "CPU Die (average)" || label == "CPU (Tdie)" ? 2 :
                label == "CPU Temperature" && group.IndexOf("CPU", StringComparison.OrdinalIgnoreCase) >= 0 ? 1 : 0;
            if (rank > cpuRank)
            {
                cpuRank = rank;
                cpu = "CPU " + value.ToString("0.#") + " \u00b0C";
            }
            rank = label == "GPU Temperature" || label == "GPU Core Temperature" ? 2 :
                label == "GPU Hot Spot Temperature" ? 1 : 0;
            if (rank > gpuRank)
            {
                gpuRank = rank;
                gpu = (rank == 1 ? "GPU hotspot " : "GPU ") + value.ToString("0.#") + " \u00b0C";
            }
        }
        if (cpuRank == 0 && gpuRank == 0) { return "HWiNFO connected\nCPU/GPU temperatures unavailable"; }
        return "HWiNFO live\n" + (cpu + "   " + gpu).Trim();
    }

    private static string ReadText(byte[] data, int offset, int width)
    {
        var end = Array.IndexOf<byte>(data, 0, offset, width);
        return Encoding.Default.GetString(data, offset, end < 0 ? width : end - offset).Trim();
    }

    internal static bool OpenInstalledMonitor()
    {
        foreach (var name in new[] { "HWiNFO64", "HWiNFO_ARM64" })
        {
            foreach (var running in Process.GetProcessesByName(name))
            {
                using (running)
                {
                    if (running.SessionId == Process.GetCurrentProcess().SessionId) { return true; }
                }
            }
        }

        foreach (var root in new[] { Environment.SpecialFolder.ProgramFiles, Environment.SpecialFolder.ProgramFilesX86 })
        {
            foreach (var name in new[] { "HWiNFO64.exe", "HWiNFO_ARM64.exe" })
            {
                var path = Path.Combine(Environment.GetFolderPath(root), "HWiNFO64", name);
                if (!Path.IsPathRooted(path) || !File.Exists(path)) { continue; }
                using (Process.Start(new ProcessStartInfo(path) {
                    UseShellExecute = true, WorkingDirectory = Path.GetDirectoryName(path)
                })) { return true; }
            }
        }
        return false;
    }
}

internal static class WorkerProcess
{
    internal static bool RequiresElevation(string mode)
    {
        return mode != "overview" && mode != "hardware" && mode != "drivers" && mode != "preview";
    }

    internal static string FileDigest(string path)
    {
        using (var file = File.OpenRead(path))
        using (var sha = SHA256.Create())
        {
            return Convert.ToBase64String(sha.ComputeHash(file));
        }
    }

    internal static string RunFolder(bool elevated)
    {
        var root = elevated
            ? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "Temp")
            : Path.GetTempPath();
        var path = Path.Combine(root, "gaming-pc-" + Guid.NewGuid().ToString("N"));
        if (!elevated) { Directory.CreateDirectory(path); }
        return path;
    }

    // Elevated reports and the log live in a new folder whose ACL grants the
    // initiating desktop account read access. Only administrators can write it.
    private const string SecureFolder = @"
$folder = [IO.DirectoryInfo]::new($env:GAMING_PC_SETUP_DIR)
if ($folder.Exists -or ([IO.File]::GetAttributes($folder.Parent.FullName) -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Could not create a secure setup folder.'
}
$acl = [Security.AccessControl.DirectorySecurity]::new()
$acl.SetAccessRuleProtection($true,$false)
$owner = [Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')
$acl.SetOwner($owner)
foreach ($sid in @('S-1-5-18','S-1-5-32-544',$env:GAMING_PC_STARTED_BY)) {
    $rights = if ($sid -eq $env:GAMING_PC_STARTED_BY) { 'ReadAndExecute,Synchronize' } else { 'FullControl' }
    $rule = [Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid),$rights,'ContainerInherit,ObjectInherit','None','Allow')
    $acl.AddAccessRule($rule)
}
$folder.Create($acl)
$folder.Refresh()
$actual = $folder.GetAccessControl()
$rules = @($actual.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier]))
$expected = @($acl.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]))
if (($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
    $actual.GetOwner([Security.Principal.SecurityIdentifier]) -ne $owner -or
    -not $actual.AreAccessRulesProtected -or $rules.Count -ne $expected.Count) {
    throw 'Could not verify the setup folder permissions.'
}
foreach ($rule in $expected) {
    if (-not @($rules | Where-Object {
        $_.IdentityReference -eq $rule.IdentityReference -and
        $_.AccessControlType -eq $rule.AccessControlType -and
        $_.FileSystemRights -eq $rule.FileSystemRights -and
        $_.InheritanceFlags -eq $rule.InheritanceFlags -and
        $_.PropagationFlags -eq $rule.PropagationFlags -and -not $_.IsInherited
    }).Count) {
        throw 'Could not verify the setup folder permissions.'
    }
}
";

    internal static ProcessStartInfo StartInfo(string powershell, string batch, string digest,
        string mode, string directory, IDictionary<string, string> selection)
    {
        var elevated = RequiresElevation(mode);
        var requestUac = false;
        var sid = "";
        if (elevated)
        {
            using (var user = WindowsIdentity.GetCurrent())
            {
                sid = user.User.Value;
                requestUac = !new WindowsPrincipal(user).IsInRole(WindowsBuiltInRole.Administrator);
            }
        }

        var command = new StringBuilder("$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue';\n");
        SetVariable(command, "GAMING_PC_SETUP_FILE", batch);
        SetVariable(command, "GAMING_PC_SETUP_DIR", directory);
        SetVariable(command, "GAMING_PC_SETUP_MODE", mode);
        SetVariable(command, "GAMING_PC_STARTED_BY", sid);
        foreach (var item in selection) { SetVariable(command, item.Key, item.Value); }

        var engine = @"$bytes = [IO.File]::ReadAllBytes($env:GAMING_PC_SETUP_FILE)
$sha = [Security.Cryptography.SHA256]::Create()
if ([Convert]::ToBase64String($sha.ComputeHash($bytes)) -cne '" + digest + @"') {
    throw 'The batch changed after launch. Close Setup and reopen the downloaded batch.'
}
$source = [Text.Encoding]::ASCII.GetString($bytes)
$engine = ($source -split '(?m)^:SETUP_GUI\r?$',2)[0] -split '(?m)^:SETUP_ENGINE\r?$',2
& ([scriptblock]::Create($engine[1]))
";
        if (elevated)
        {
            command.AppendLine(SecureFolder);
            command.AppendLine("& {");
            command.AppendLine("$PSDefaultParameterValues['Out-File:Width'] = 220");
            command.AppendLine("try {");
            command.AppendLine(engine);
            command.AppendLine("} catch { Write-Error -ErrorAction Continue $_; exit 1 }");
            command.AppendLine("} *> (Join-Path $env:GAMING_PC_SETUP_DIR 'worker.log'); exit $LASTEXITCODE");
        }
        else
        {
            command.Append(engine);
        }

        return new ProcessStartInfo(powershell) {
            Arguments = "-NoLogo -NoProfile -NonInteractive -WindowStyle Hidden -EncodedCommand "
                + Convert.ToBase64String(Encoding.Unicode.GetBytes(command.ToString())),
            UseShellExecute = requestUac, Verb = requestUac ? "runas" : "",
            CreateNoWindow = !requestUac, WindowStyle = ProcessWindowStyle.Hidden,
            WorkingDirectory = Environment.SystemDirectory,
            RedirectStandardOutput = !requestUac, RedirectStandardError = !requestUac
        };
    }

    private static void SetVariable(StringBuilder command, string name, string value)
    {
        // Base64 is for quoting paths, including names with apostrophes and Unicode.
        command.Append("$env:").Append(name).Append(" = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('")
            .Append(Convert.ToBase64String(Encoding.UTF8.GetBytes(value ?? ""))).AppendLine("'))");
    }
}

internal sealed class WorkerLog : IDisposable
{
    private readonly string path;
    private readonly char[] buffer = new char[4096];
    private readonly StringBuilder line = new StringBuilder();
    private StreamReader reader;

    internal WorkerLog(string directory)
    {
        path = Path.Combine(directory, "worker.log");
    }

    internal void Read(Action<string> output, bool finished)
    {
        try
        {
            if (reader == null && File.Exists(path))
            {
                reader = new StreamReader(new FileStream(path, FileMode.Open, FileAccess.Read,
                    FileShare.ReadWrite | FileShare.Delete), Encoding.Unicode, true);
            }
            if (reader == null) { return; }

            for (var chunk = 0; finished || chunk < 32; chunk++)
            {
                var count = reader.Read(buffer, 0, buffer.Length);
                if (count == 0) { break; }
                for (var index = 0; index < count; index++)
                {
                    var character = buffer[index];
                    if (character == '\r' || character == '\n')
                    {
                        if (line.Length > 0) { output(line.ToString()); line.Clear(); }
                    }
                    else if (line.Length < 8192) { line.Append(character); }
                }
            }
            if (finished && line.Length > 0) { output(line.ToString()); line.Clear(); }
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    public void Dispose()
    {
        if (reader != null) { reader.Dispose(); }
    }
}
