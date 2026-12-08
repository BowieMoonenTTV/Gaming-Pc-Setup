@echo off
setlocal DisableDelayedExpansion
title Gaming PC Setup
set "GAMING_PC_SETUP_FILE=%~f0"
set "GAMING_PC_SETUP_DIR="
set "GAMING_PC_SETUP_MODE="
set "GAMING_PC_TWEAKS="
set "GAMING_PC_SELECTED_DRIVERS="
set "SETUP_POWERSHELL=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if /i "%~1"=="/console" goto console
"%SETUP_POWERSHELL%" -NoLogo -NoProfile -Sta -WindowStyle Hidden -Command "$text=Get-Content -LiteralPath $env:GAMING_PC_SETUP_FILE -Raw; $gui=($text -split '(?m)^:SETUP_GUI\r?$',2)[1] -split '(?m)^:WINDOW_SOURCE\r?$',2; & ([scriptblock]::Create($gui[0])) $gui[1]"
exit /b %ERRORLEVEL%
:console
"%SETUP_POWERSHELL%" -NoLogo -NoProfile -Command "$text=Get-Content -LiteralPath $env:GAMING_PC_SETUP_FILE -Raw; $engine=($text -split '(?m)^:SETUP_GUI\r?$',2)[0]; $parts=$engine -split '(?m)^:SETUP_ENGINE\r?$',2; & ([scriptblock]::Create($parts[1]))"
set "SETUP_RESULT=%ERRORLEVEL%"
echo(
pause
exit /b %SETUP_RESULT%
:SETUP_ENGINE
$ErrorActionPreference = 'Stop'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = [Security.Principal.WindowsPrincipal]::new($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning 'Right-click this batch and choose Run as administrator.'
    exit 1
}

$folder = $env:GAMING_PC_SETUP_DIR
if (-not $folder) {
    $folder = Join-Path $env:TEMP "gaming-pc-$(Get-Date -Format yyyyMMdd-HHmmss)-$PID"
    New-Item -Path $folder -ItemType Directory | Out-Null
}
$report = Join-Path $folder 'report.txt'
$undo = Join-Path $folder 'undo-privacy.reg'
$runMode = $env:GAMING_PC_SETUP_MODE
if ($runMode -notin @('hardware','hardware-vlc','utilities','drivers','install-drivers','repair','overview','preview','privacy')) { $runMode = 'full' }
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

function Install-Apps([string[]]$ids) {
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) { throw 'WinGet is unavailable. Install or update Windows App Installer.' }
    for ($index = 0; $index -lt $ids.Count; $index++) {
        $id = $ids[$index]
        Write-Host ">>> Installing or updating $id"
        try {
            winget.exe install --id $id --exact --source winget --silent --disable-interactivity --accept-source-agreements |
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
        }
    }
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
param([string]$windowSource)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
try {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Start-Process -FilePath $env:GAMING_PC_SETUP_FILE -Verb RunAs
        return
    }
    Add-Type -AssemblyName System.Drawing
    Add-Type -ReferencedAssemblies 'System.dll','System.Drawing.dll','System.Windows.Forms.dll' -TypeDefinition $windowSource
    [SetupWindow]::Run($env:GAMING_PC_SETUP_FILE, $env:SETUP_POWERSHELL)
} catch {
    [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Gaming PC Setup', 'OK', 'Error') | Out-Null
    exit 1
}
:WINDOW_SOURCE
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

public sealed class SetupWindow : Form
{
    private static readonly Color Background = Color.FromArgb(23, 22, 42);
    private static readonly Color Card = Color.FromArgb(38, 37, 64);
    private static readonly Color Indigo = Color.FromArgb(49, 44, 94);
    private static readonly Color Ink = Color.FromArgb(245, 246, 251);
    private static readonly Color Muted = Color.FromArgb(203, 203, 224);
    private static readonly Color Teal = Color.FromArgb(82, 222, 200);
    private static readonly Color Yellow = Color.FromArgb(248, 215, 77);

    private static readonly string[] RunModes = { "hardware", "full", "utilities", "hardware-vlc", "drivers", "repair", "privacy" };
    private static readonly string[] ModeNames = { "Hardware scan only", "Full PC setup", "VLC, 7-Zip and HWiNFO",
        "Hardware scan + VLC", "Driver review", "Repair Windows", "Privacy and debloat" };
    private static readonly string[] ModeDetails = {
        "Read device specs, controllers and installed drivers.",
        "Check updates, scan with Defender, apply selected preferences and install apps.",
        "Install or update three utilities through WinGet.",
        "Scan hardware and install or update VLC.",
        "Search Windows Update for matching drivers, then review the list.",
        "Run DISM using local sources, then check protected files with SFC.",
        "Apply privacy defaults and the Windows tweaks you selected."
    };
    private static readonly string[] TweakIds = { "extensions","hidden","dark","endtask","verbose","classic","copilot","gamemode","fullscreen","mouse" };
    private static readonly string[] TweakNames = { "Show file extensions","Show hidden files and folders","Use Windows dark mode",
        "Add End Task to the taskbar","Show detailed startup and shutdown messages","Try the classic right-click menu",
        "Disable Windows Copilot and remove the optional Store app","Disable Game Mode","Disable fullscreen optimizations preference",
        "Disable mouse acceleration" };
    private static readonly Regex Ansi = new Regex(@"\[[0-?]*[ -/]*[@-~]");
    private static readonly Regex ProgressLine = new Regex(
        @"^\[[#-]{10}\]\s+(\d{1,3})%\s+ETA\s+(\d{2}:\d{2}:\d{2})\s+(.*)$");

    private readonly string batchPath;
    private readonly string powershellPath;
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
    private readonly HashSet<string> tweaks = new HashSet<string>();
    private Process worker;
    private Process overview;
    private string overviewPath;
    private string runFolder;
    private string reportPath;
    private string driverPath;
    private string undoPath;
    private string undoDigest;
    private string sensorPath;
    private string runningMode;
    private int completed;
    private int closedStreams;
    private DateTime lastSensorRead;
    private DateTime lastProgressAt;
    private DateTime? workerExitedAt;

    public static void Run(string batchPath, string powershellPath)
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new SetupWindow(batchPath, powershellPath));
    }

    internal SetupWindow(string batchPath, string powershellPath)
    {
        this.batchPath = batchPath;
        this.powershellPath = powershellPath;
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
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 70F));
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 30F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.Absolute, 34F));
        pcSpecs.Text = "Reading Windows hardware information...";
        pcSpecs.Dock = DockStyle.Fill;
        pcSpecs.AutoEllipsis = true;
        dashboard.Controls.Add(pcSpecs, 0, 0);
        dashboard.SetRowSpan(pcSpecs, 2);
        temperatures.Text = "Live temperatures unavailable";
        temperatures.ForeColor = Teal;
        temperatures.Dock = DockStyle.Fill;
        dashboard.Controls.Add(temperatures, 1, 0);
        var sensors = AddButton(new Button(), "Connect HWiNFO log", 152, delegate { ConnectSensors(); });
        dashboard.Controls.Add(sensors, 1, 1);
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
        mode.SelectedIndexChanged += delegate { modeDetail.Text = ModeDetails[mode.SelectedIndex]; };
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
        AddButton(start, "Start setup", 105, delegate { StartSetup(RunModes[mode.SelectedIndex], ""); });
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
        log.Text = "Choose a run mode and click Start setup.";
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

    private static string NewFolder()
    {
        var folder = Path.Combine(Path.GetTempPath(), "gaming-pc-" + DateTime.Now.ToString("yyyyMMdd-HHmmss") +
            "-" + Guid.NewGuid().ToString("N").Substring(0, 8));
        Directory.CreateDirectory(folder);
        return folder;
    }

    private ProcessStartInfo EngineStart(string name, string folder)
    {
        var info = new ProcessStartInfo(powershellPath) {
            UseShellExecute = false, CreateNoWindow = true,
            Arguments = "-NoLogo -NoProfile -Command \"$ErrorActionPreference='Stop'; $source=Get-Content -LiteralPath $env:GAMING_PC_SETUP_FILE -Raw; $engine=($source -split '(?m)^:SETUP_GUI\\r?$',2)[0]; $parts=$engine -split '(?m)^:SETUP_ENGINE\\r?$',2; & ([scriptblock]::Create($parts[1]))\""
        };
        info.EnvironmentVariables["GAMING_PC_SETUP_FILE"] = batchPath;
        info.EnvironmentVariables["GAMING_PC_SETUP_DIR"] = folder;
        info.EnvironmentVariables["GAMING_PC_SETUP_MODE"] = name;
        return info;
    }

    private void BeginOverview()
    {
        try
        {
            var directory = NewFolder();
            overviewPath = Path.Combine(directory, "overview.txt");
            overview = Process.Start(EngineStart("overview", directory));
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

        if (sensorPath == null || DateTime.UtcNow - lastSensorRead < TimeSpan.FromSeconds(2)) { return; }
        lastSensorRead = DateTime.UtcNow;
        try { temperatures.Text = SensorLog.Read(sensorPath); }
        catch (IOException) { temperatures.Text = "Sensor log is temporarily unavailable."; }
        catch (UnauthorizedAccessException) { temperatures.Text = "Could not read the sensor log."; }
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

    private void StartSetup(string selectedMode, string selectedDrivers)
    {
        if (worker != null) { return; }
        try
        {
            runFolder = NewFolder();
            reportPath = Path.Combine(runFolder, "report.txt");
            runningMode = selectedMode;
            log.Clear();
            mode.Enabled = start.Enabled = report.Enabled = review.Enabled = undo.Enabled = preview.Enabled = options.Enabled = false;
            start.Text = "Running...";
            closedStreams = 0;
            workerExitedAt = null;
            ShowProgress(0, "Starting Windows setup", "Estimating time");
            var info = EngineStart(selectedMode, runFolder);
            info.RedirectStandardOutput = true;
            info.RedirectStandardError = true;
            info.EnvironmentVariables["GAMING_PC_TWEAKS"] = string.Join(";", tweaks);
            info.EnvironmentVariables["GAMING_PC_SELECTED_DRIVERS"] = selectedDrivers;
            worker = new Process { StartInfo = info };
            worker.OutputDataReceived += ReceiveOutput;
            worker.ErrorDataReceived += ReceiveOutput;
            worker.Start();
            worker.BeginOutputReadLine();
            worker.BeginErrorReadLine();
        }
        catch (Exception ex)
        {
            if (worker != null) { worker.Dispose(); worker = null; }
            log.AppendText(ex.Message + Environment.NewLine);
            RestoreRunControls();
            ShowProgress(0, "Setup could not start", "ETA unavailable");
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
        start.Text = "Run again";
        mode.Enabled = start.Enabled = preview.Enabled = options.Enabled = true;
        report.Enabled = File.Exists(reportPath);
        review.Enabled = File.Exists(driverPath);
        undo.Enabled = File.Exists(undoPath);
    }

    private void UpdateSetup()
    {
        DrainOutput();
        track.Tick(DateTime.UtcNow - lastProgressAt >= TimeSpan.FromSeconds(2) && completed < 100);
        if (!worker.HasExited) { return; }
        if (!workerExitedAt.HasValue) { workerExitedAt = DateTime.UtcNow; }
        if (Volatile.Read(ref closedStreams) < 2 && DateTime.UtcNow - workerExitedAt.Value < TimeSpan.FromSeconds(2)) { return; }

        DrainOutput();
        var exitCode = worker.ExitCode;
        worker.Dispose();
        worker = null;
        track.Tick(false);
        if (runningMode == "drivers") { driverPath = Path.Combine(runFolder, "drivers.tsv"); }
        if (runningMode == "install-drivers") { driverPath = null; }
        var latestUndo = Path.Combine(runFolder, "undo-privacy.reg");
        if (File.Exists(latestUndo))
        {
            try { undoDigest = FileDigest(latestUndo); undoPath = latestUndo; }
            catch (IOException) { log.AppendText("The settings backup could not be read." + Environment.NewLine); }
        }
        RestoreRunControls();
        if (exitCode == 0) { ShowProgress(100, "Setup complete", "00:00:00 left"); }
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

    private static string FileDigest(string path)
    {
        using (var file = File.OpenRead(path))
        using (var sha = SHA256.Create())
        {
            return Convert.ToBase64String(sha.ComputeHash(file));
        }
    }

    private void UndoSettings()
    {
        try
        {
            if (FileDigest(undoPath) != undoDigest)
            {
                log.AppendText("The backup file changed after setup. Registry restore paused." + Environment.NewLine);
                return;
            }
            undo.Enabled = false;
            start.Enabled = preview.Enabled = review.Enabled = false;
            status.Text = "Restoring Windows settings";
            var restore = new Process {
                StartInfo = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "reg.exe"), "import \"" + undoPath + "\"") {
                    UseShellExecute = false, CreateNoWindow = true
                },
                EnableRaisingEvents = true
            };
            restore.Exited += delegate {
                var code = restore.ExitCode;
                restore.Dispose();
                if (IsDisposed || Disposing) { return; }
                BeginInvoke((Action)delegate {
                    if (code == 0) { undoPath = null; undoDigest = null; }
                    RestoreRunControls();
                    status.Text = code == 0 ? "Settings restored. Sign out to refresh Windows preferences." : "Settings restore failed.";
                });
            };
            restore.Start();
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
