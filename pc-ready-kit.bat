@echo off
setlocal DisableDelayedExpansion
title PC Ready Kit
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
if /i "%~2"=="help" goto consolehelp
if /i "%~2"=="/?" goto consolehelp
if /i "%~2"=="-h" goto consolehelp
if /i "%~2"=="--help" goto consolehelp
set "GAMING_PC_SETUP_MODE=hardware"
if not "%~2"=="" set "GAMING_PC_SETUP_MODE=%~2"
set "GAMING_PC_KNOWN="
if /i "%GAMING_PC_SETUP_MODE%"=="hardware" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="full" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="apps" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="utilities" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="hardware-vlc" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="drivers" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="install-drivers" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="repair" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="overview" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="preview" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="privacy" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="hwinfo" set "GAMING_PC_KNOWN=1"
if /i "%GAMING_PC_SETUP_MODE%"=="undo" set "GAMING_PC_KNOWN=1"
if not defined GAMING_PC_KNOWN goto consolebad
echo PC Ready Kit console mode: %GAMING_PC_SETUP_MODE%
echo Set up. Tune up. Game on.
echo by COGI Industries
echo Gaming PC setup and repair for Windows
"%SETUP_POWERSHELL%" -NoLogo -NoProfile -Command "$text=Get-Content -LiteralPath $env:GAMING_PC_SETUP_FILE -Raw; $engine=($text -split '(?m)^:SETUP_GUI\r?$',2)[0]; $parts=$engine -split '(?m)^:SETUP_ENGINE\r?$',2; & ([scriptblock]::Create($parts[1]))"
set "SETUP_RESULT=%ERRORLEVEL%"
echo(
pause
exit /b %SETUP_RESULT%
:consolebad
echo Unknown console mode: "%GAMING_PC_SETUP_MODE%"
echo Run: "%~nx0" /console help
echo(
pause
exit /b 1
:consolehelp
echo PC Ready Kit text mode.
echo Set up. Tune up. Game on.
echo by COGI Industries
echo Gaming PC setup and repair for Windows
echo.
echo Default: hardware
echo A hardware scan is read-only. It does not change Windows, and it does not open Windows Update or Notepad.
echo.
echo Usage:
echo   %~nx0 /console
echo   %~nx0 /console hardware
echo   %~nx0 /console full
echo   %~nx0 /console preview
echo   %~nx0 /console drivers
echo   %~nx0 /console repair
echo   %~nx0 /console privacy
echo   %~nx0 /console utilities
echo   %~nx0 /console hardware-vlc
echo   %~nx0 /console overview
echo   %~nx0 /console hwinfo
echo   %~nx0 /console apps
echo   %~nx0 /console undo
echo   %~nx0 /console install-drivers
echo.
echo /console full runs Full PC setup, then opens Windows Update settings and the report in Notepad.
echo Other console modes print the report path and wait.
echo Modes that change the PC need administrator approval.
echo Choose apps from the window when you can. Console app installs read GAMING_PC_SELECTED_APPS.
echo Console driver installs read GAMING_PC_SELECTED_DRIVERS.
echo(
pause
exit /b 0
:SETUP_ENGINE
$ErrorActionPreference = 'Stop'
$runMode = $env:GAMING_PC_SETUP_MODE
if (-not $runMode) { $runMode = 'hardware' }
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
    $folder = Join-Path $env:TEMP "pc-ready-kit-$(Get-Date -Format yyyyMMdd-HHmmss)-$PID"
    New-Item -Path $folder -ItemType Directory | Out-Null
}
$report = Join-Path $folder 'report.txt'
$undo = Join-Path $folder 'undo-privacy.reg'
$selectedTweaks = @($env:GAMING_PC_TWEAKS -split ';' | Where-Object { $_ })
Set-Content -LiteralPath $report -Value @(
    "PC Ready Kit report - $runMode"
    'Set up. Tune up. Game on.'
    'by COGI Industries'
    'Gaming PC setup and repair for Windows'
) -Encoding UTF8
$issues = [Collections.Generic.List[string]]::new()
$notes = [Collections.Generic.List[string]]::new()

function Report($value) {
    $value | Out-String -Width 220 | Add-Content -LiteralPath $report
}

function Record-Issue([string]$message) {
    $issues.Add($message)
    Write-Warning $message
    Report "Needs attention - $message"
}

function Add-Note([string]$message) {
    $notes.Add($message)
    Report "Note - $message"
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

function Get-PartRatedSpeed([string]$PartNumber) {
    if ([string]::IsNullOrWhiteSpace($PartNumber)) { return $null }
    $text = $PartNumber.Trim()
    $found = New-Object System.Collections.Generic.List[int]
    foreach ($match in [regex]::Matches($text, '[A-Za-z](2[4-9]\d{2}|[3-8]\d{3})(?!\d)')) {
        $speed = [int]$match.Groups[1].Value
        if ($speed % 100 -eq 0) { $found.Add($speed) }
    }
    foreach ($match in [regex]::Matches($text, '-(2[4-9]\d{2}|[3-8]\d{3})[A-Za-z]')) {
        $speed = [int]$match.Groups[1].Value
        if ($speed % 100 -eq 0) { $found.Add($speed) }
    }
    $unique = @($found | Sort-Object -Unique)
    if ($unique.Count -ne 1) { return $null }
    return $unique[0]
}

function Get-MemoryNotes($modules) {
    $items = @($modules | Where-Object { $_ })
    $notes = New-Object System.Collections.Generic.List[string]
    if ($items.Count -eq 1) {
        $notes.Add('One memory module is installed. Dual-channel mode needs two matching modules.')
    }
    $compared = @()
    foreach ($module in $items) {
        $rated = Get-PartRatedSpeed ([string]$module.PartNumber)
        $configured = 0
        if (-not [int]::TryParse([string]$module.ConfiguredClockSpeed, [ref]$configured)) { return @($notes) }
        if (-not $rated -or $configured -le 0) { return @($notes) }
        $compared += [pscustomobject]@{ Part = ([string]$module.PartNumber).Trim(); Rated = $rated; Configured = $configured }
    }
    $slow = @($compared | Where-Object { $_.Configured -lt $_.Rated })
    if ($slow.Count -gt 0) {
        $detail = ($slow | ForEach-Object { 'It is rated {0} and running at {1}.' -f $_.Rated, $_.Configured }) -join ' '
        $notes.Add('This memory is running slower than the part number. ' + $detail)
        $notes.Add('EXPO or XMP may be off in BIOS.')
    }
    return @($notes)
}

function Test-DefenderPassiveNote($status) {
    if ($null -eq $status) { return $null }
    $realtime = $false
    if ($null -ne $status.RealTimeProtectionEnabled) { $realtime = [bool]$status.RealTimeProtectionEnabled }
    if ([string]$status.AMRunningMode -eq 'Passive' -and -not $realtime) {
        return 'Defender is in passive mode, another antivirus such as Malwarebytes appears to be primary. Make sure its real-time protection is on.'
    }
    return $null
}

function Get-DriverReportLines($drivers) {
    $best = @{}
    foreach ($driver in @($drivers)) {
        $name = ([string]$driver.DeviceName).Trim()
        $version = ([string]$driver.DriverVersion).Trim()
        if (-not $name -or -not $version) { continue }
        if (-not $best.ContainsKey($name)) { $best[$name] = $driver }
    }
    $rows = @($best.Values | Sort-Object { ([string]$_.DeviceClass).Trim() }, { ([string]$_.DeviceName).Trim() })
    $unsigned = @($rows | Where-Object { $_.IsSigned -eq $false })
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('Driver summary')
    $lines.Add("Total drivers: $($rows.Count)")
    $lines.Add("Unsigned drivers: $($unsigned.Count)")
    if ($unsigned.Count -eq 0) { $lines.Add('Drivers with problems: none') }
    else {
        $lines.Add('Drivers with problems: unsigned')
        foreach ($item in $unsigned) { $lines.Add("- $(([string]$item.DeviceName).Trim()) is not signed") }
    }
    $groups = @(
        @{ Title = 'Graphics'; Class = 'DISPLAY'; Name = 'Graphics|Radeon|GeForce' }
        @{ Title = 'Chipset'; Class = 'SYSTEM'; Name = 'Chipset' }
        @{ Title = 'Network'; Class = 'NET'; Name = 'Ethernet|Wi-Fi|Wireless|Network Adapter' }
        @{ Title = 'Audio'; Class = 'MEDIA'; Name = 'Audio' }
    )
    foreach ($group in $groups) {
        $named = @($rows | Where-Object { ([string]$_.DeviceName) -match $group.Name } | Select-Object -First 1)
        $match = if ($named.Count -gt 0) { $named } else { @($rows | Where-Object { ([string]$_.DeviceClass) -eq $group.Class } | Select-Object -First 1) }
        if ($match.Count -eq 0) { $lines.Add("$($group.Title): not listed") }
        else {
            $item = $match[0]
            $date = ''
            if ($item.DriverDate) {
                try { $date = ([datetime]$item.DriverDate).ToString('M/d/yyyy') } catch { $date = [string]$item.DriverDate }
            }
            $lines.Add("$($group.Title): $(([string]$item.DeviceName).Trim()), version $(([string]$item.DriverVersion).Trim()), date $date")
        }
    }
    $lines.Add('A date of 6/20/2006 on a Microsoft driver is normal. Those are Windows built-in drivers.')
    $lines.Add('Driver list')
    foreach ($item in $rows) {
        $date = ''
        if ($item.DriverDate) {
            try { $date = ([datetime]$item.DriverDate).ToString('yyyy-MM-dd') } catch { $date = [string]$item.DriverDate }
        }
        $signed = if ($item.IsSigned -eq $false) { 'unsigned' } elseif ($item.IsSigned -eq $true) { 'signed' } else { 'sign status unknown' }
        $class = ([string]$item.DeviceClass).Trim()
        if (-not $class) { $class = 'no class' }
        $provider = ([string]$item.DriverProviderName).Trim()
        if (-not $provider) { $provider = 'no provider' }
        $lines.Add("$class | $(([string]$item.DeviceName).Trim()) | $provider | $(([string]$item.DriverVersion).Trim()) | $date | $signed")
    }
    return @($lines)
}

function Split-DriverInventory($drivers) {
    $rows = New-Object System.Collections.Generic.List[object]
    $bare = New-Object System.Collections.Generic.List[string]
    foreach ($driver in @($drivers)) {
        $name = ([string]$driver.DeviceName).Trim()
        if (-not $name) { continue }
        $class = ([string]$driver.DeviceClass).Trim()
        $provider = ([string]$driver.DriverProviderName).Trim()
        $version = ([string]$driver.DriverVersion).Trim()
        $date = if ($null -eq $driver.DriverDate) { '' } else { ([string]$driver.DriverDate).Trim() }
        $signed = if ($null -eq $driver.IsSigned) { '' } else { ([string]$driver.IsSigned).Trim() }
        if (-not $class -and -not $provider -and -not $version -and -not $date -and -not $signed) { $bare.Add($name) }
        else { $rows.Add($driver) }
    }
    [pscustomobject]@{
        Rows = @($rows)
        Bare = @($bare | Sort-Object -Unique)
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
        $memory = @(Get-CimInstance Win32_PhysicalMemory)
        Report ($memory | Select-Object DeviceLocator,Manufacturer,PartNumber,
            @{Name='SizeGiB'; Expression={[Math]::Round($_.Capacity / 1GB, 1)}},Speed,ConfiguredClockSpeed)
        foreach ($note in (Get-MemoryNotes $memory)) { Report $note }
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
    $configured = if ($clocks.Count) { 'Configured at ' + ($clocks -join ' and ') + '.' } else { 'Configured speed is unavailable.' }
    $reported = if ($moduleSpeeds.Count) { 'The module reports ' + ($moduleSpeeds -join ' and ') + '.' } else { 'The module speed is unavailable.' }
    $memoryNotes = @(Get-MemoryNotes $modules)
    $lines = @(
        "PC  $($pc.Manufacturer) $($pc.Model)"
        "Board  $board"
        "CPU  $cpu"
        "GPU  $gpu"
        ('RAM  {0:N1} GB reported by Windows.' -f ($pc.TotalPhysicalMemory/1GB))
        $configured
        $reported
    )
    if ($memoryNotes.Count -gt 0) { $lines += @('') + $memoryNotes }
    Set-Content -LiteralPath (Join-Path $folder 'overview.txt') -Encoding UTF8 -Value $lines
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

function Test-WinGetSuccess([int]$ExitCode, [string]$Output) {
    if ($ExitCode -in @(0, 0x8A15002B, 0x8A150061, 0x8A15010D)) { return $true }
    if ($Output -match 'No applicable upgrade found|does not apply to your system|No applicable update found') { return $true }
    return $false
}

function Install-OptionalSpeccy {
    if ($env:GAMING_PC_SPECCY -ne '1') { return }
    $url = 'https://download.ccleaner.com/spsetup.exe'
    Write-Host '>>> Optional Speccy download'
    Report 'Optional Speccy download requested.'
    if ($url -ne 'https://download.ccleaner.com/spsetup.exe') {
        Record-Issue 'Speccy download was blocked because the address is not the official Piriform source.'
        return
    }
    $dest = Join-Path $folder 'spsetup.exe'
    try {
        Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing
        if (-not (Test-Path -LiteralPath $dest)) { throw 'The installer file was not saved.' }
        $proc = Start-Process -FilePath $dest -Wait -PassThru
        if ($proc.ExitCode -ne 0) { throw "Speccy installer exit code $($proc.ExitCode)." }
        Report 'Speccy installer finished.'
    } catch {
        Record-Issue "Speccy was not downloaded. You may be offline. Official page: https://www.ccleaner.com/speccy/download/standard. $($_.Exception.Message)"
    }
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
            $lines = New-Object System.Collections.Generic.List[string]
            & $winget install --id $id --exact --source $source --silent --disable-interactivity --accept-source-agreements --accept-package-agreements 2>&1 |
                ForEach-Object {
                    $line = [string]$_
                    $lines.Add($line)
                    Write-Host $line
                    if ($line -match '(\d{1,3}(?:\.\d+)?)\s*%') {
                        $value = [double]::Parse($Matches[1],[Globalization.CultureInfo]::InvariantCulture)
                        if ($value -le 100) {
                            Show-WithinStepProgress ((100 * $index + $value) / $ids.Count) $id
                        }
                    }
                }
            $code = $LASTEXITCODE
            $logText = $lines -join "`n"
            if (-not (Test-WinGetSuccess $code $logText)) { throw "WinGet exit code $code." }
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
        'VideoLAN.VLC', '7zip.7zip', 'REALiX.HWiNFO', 'Malwarebytes.Malwarebytes',
        'Brave.Brave', 'Google.Chrome', 'GOG.Galaxy', 'Ubisoft.Connect',
        'ElectronicArts.EADesktop', 'Blizzard.BattleNet',
        'Bitwarden.Bitwarden', 'Tailscale.Tailscale', 'NVAccess.NVDA'
    )
    $requested = @($env:GAMING_PC_SELECTED_APPS -split ';' | Where-Object { $_ })
    if (-not $requested.Count -or @($requested | Where-Object { $_ -notin $catalog }).Count) {
        throw 'Choose one or more apps from the setup catalog.'
    }
    $selected = @($catalog | Where-Object { $_ -in $requested })
    Install-Apps $selected
}

function Test-CheckpointSupportsConfirm($command) {
    return $null -ne $command -and $null -ne $command.Parameters -and $command.Parameters.ContainsKey('Confirm')
}

function Get-RestorePointSkipReason([string]$detail) {
    $text = [string]$detail
    if ($text -match '1440|24 hours|already been created|frequency|once every') {
        return 'Windows allows about one restore point every 24 hours.'
    }
    if ($text -match 'disabled|not enabled|System Protection|protection is off|service is not|not running|80070422|80042302|unavailable|Confirm') {
        return 'System Protection is off for C: or System Restore is unavailable.'
    }
    return 'Windows could not create a restore point.'
}

function Invoke-CheckpointComputer([string]$Description, [string]$RestorePointType) {
    $command = Get-Command Checkpoint-Computer -ErrorAction Stop
    $warnings = $null
    if (Test-CheckpointSupportsConfirm $command) {
        Checkpoint-Computer -Description $Description -RestorePointType $RestorePointType -Confirm:$false `
            -WarningVariable warnings -WarningAction SilentlyContinue -ErrorAction Stop
    } else {
        Checkpoint-Computer -Description $Description -RestorePointType $RestorePointType `
            -WarningVariable warnings -WarningAction SilentlyContinue -ErrorAction Stop
    }
    return @($warnings | ForEach-Object { "$_" })
}

function New-SetupRestorePoint {
    $type = if ($runMode -eq 'install-drivers') { 'DEVICE_DRIVER_INSTALL' }
        elseif ($runMode -in @('apps','utilities','hardware-vlc','hwinfo')) { 'APPLICATION_INSTALL' }
        else { 'MODIFY_SETTINGS' }
    $description = "PC Ready Kit before $runMode"
    if ($description.Length -gt 64) { $description = $description.Substring(0, 64) }
    $created = $false
    $failure = ''
    $warnings = @()
    try {
        $warnings = @(Invoke-CheckpointComputer $description $type)
        $created = $true
    } catch {
        $failure = $_.Exception.Message
        $reason = Get-RestorePointSkipReason $failure
        if ($env:GAMING_PC_ENABLE_RESTORE -eq '1' -and $reason -match 'System Protection') {
            try {
                Enable-ComputerRestore -Drive ($env:SystemDrive + '\')
                Add-Note "System Protection was turned on for $($env:SystemDrive) because that option was checked."
                $warnings = @(Invoke-CheckpointComputer $description $type)
                $created = $true
                $failure = ''
            } catch {
                $failure = $_.Exception.Message
            }
        }
    }
    $detail = (@($warnings) + @($failure) | Where-Object { $_ }) -join ' '
    $detail = $detail.Trim()
    if ($created -and -not $detail) {
        $message = "Created a system restore point before changing this PC ($runMode)."
        Write-Host $message
        Report $message
        return
    }
    $reason = Get-RestorePointSkipReason $detail
    $message = "No system restore point was created. $reason Setup will continue."
    if ($detail) { $message = "$message $detail" }
    Write-Host $message
    Record-Issue $message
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
    else { Record-Issue "Windows Update reported $($result.Updates.Count) pending updates." }
    Report 'Open Windows Update to review and install system updates.'
} }
$defenderStep = @{ Name = 'Defender signatures and quick scan'; Seconds = 210; Run = {
    try { Update-MpSignature } catch { Record-Issue "Defender signatures - $($_.Exception.Message)" }
    Start-MpScan -ScanType QuickScan
    $defender = Get-MpComputerStatus
    Report ($defender | Select-Object AMRunningMode,AntivirusEnabled,RealTimeProtectionEnabled,AntivirusSignatureLastUpdated,QuickScanEndTime)
    $defenderNote = Test-DefenderPassiveNote $defender
    if ($defenderNote) { Add-Note $defenderNote }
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
    foreach ($line in (Get-DriverReportLines (Get-CimInstance Win32_PnPSignedDriver))) { Report $line }
} }

$restorePointStep = @{ Name = 'System restore point'; Seconds = 20; Run = { New-SetupRestorePoint } }

switch ($runMode) {
    'overview' {
        Save-DeviceOverview
        exit 0
    }
    'full' {
        $steps = @(
            $restorePointStep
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
            @{ Name = 'OBS, VLC, 7-Zip, HWiNFO and Malwarebytes'; Seconds = 240; Run = {
                Install-Apps @('OBSProject.OBSStudio','VideoLAN.VLC','7zip.7zip','REALiX.HWiNFO','Malwarebytes.Malwarebytes')
            } }
            $finalStep
        )
    }
    'hardware' {
        $steps = $platformChecks + $deviceChecks + @($driverInventory,$finalStep)
    }
    'hardware-vlc' {
        $steps = @($restorePointStep) + $platformChecks + $deviceChecks + @(
            @{ Name = 'VLC Media Player'; Seconds = 35; Run = { Install-Apps @('VideoLAN.VLC') } }
            $finalStep
        )
    }
    'utilities' {
        $steps = @(
            $restorePointStep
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
            $restorePointStep
            @{ Name = 'Install selected matching drivers'; Seconds = 240; Run = { Install-SelectedDrivers } }
            $finalStep
        )
    }
    'repair' {
        $steps = @(
            $restorePointStep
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
            $restorePointStep
            @{ Name = 'Install or update HWiNFO'; Seconds = 60; Run = { Install-Apps @('REALiX.HWiNFO') } }
            $finalStep
        )
    }
    'apps' {
        $ids = @($env:GAMING_PC_SELECTED_APPS -split ';' | Where-Object { $_ })
        $speccy = $env:GAMING_PC_SPECCY -eq '1'
        if ($ids.Count -eq 0 -and -not $speccy) {
            $steps = @(
                @{ Name = 'No apps selected'; Seconds = 1; Run = {
                    Report 'No apps selected. App install was skipped.'
                    Write-Host 'No apps selected. App install was skipped.'
                } }
                $finalStep
            )
        } else {
            $steps = @($restorePointStep)
            if ($ids.Count -gt 0) {
                $steps += @{ Name = 'Install selected apps'; Seconds = 45 * $ids.Count; Run = { Install-SelectedApps } }
            }
            $steps += $finalStep
        }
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
            $restorePointStep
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
if ($env:GAMING_PC_SPECCY -eq '1') {
    Write-Host '>>> Optional Speccy download'
    Report '=== Optional Speccy download ==='
    try { Install-OptionalSpeccy } catch { Record-Issue $_.Exception.Message }
}
$summary = New-Object System.Collections.Generic.List[string]
$summary.Add('PC Ready Kit summary')
$summary.Add('Set up. Tune up. Game on.')
$summary.Add('by COGI Industries')
$summary.Add('Gaming PC setup and repair for Windows')
$summary.Add('')
$summary.Add('Issues')
if ($issues.Count -eq 0) { $summary.Add('No issues recorded.') }
else { foreach ($item in $issues) { $summary.Add("- $item") } }
$summary.Add('')
$summary.Add('Notes')
if (-not $notes -or $notes.Count -eq 0) { $summary.Add('No notes.') }
else { foreach ($item in $notes) { $summary.Add("- $item") } }
$summary.Add('')
$summary.Add('Next steps')
$summary.Add('- Read the issues and notes above before the detailed sections.')
if (@($issues | Where-Object { $_ -match 'pending updates' }).Count -gt 0) {
    $summary.Add('- Open Windows Update and install the pending updates.')
}
if ($notes -and @($notes | Where-Object { $_ -match 'passive mode' }).Count -gt 0) {
    $summary.Add('- Confirm the other antivirus real-time protection is turned on.')
}
if (@($issues | Where-Object { $_ -match 'restore point' }).Count -gt 0) {
    $summary.Add('- A restore point was not created. Setup continued.')
}
$summary.Add('- The detailed sections follow this summary.')
$summary.Add('')
$summary.Add('Details')
$existing = @(Get-Content -LiteralPath $report -ErrorAction SilentlyContinue)
Set-Content -LiteralPath $report -Value (@($summary) + $existing) -Encoding UTF8
$stamp = Get-Date -Format 'yyyy-MM-dd HHmm'
$copyName = "PC Ready Kit report $stamp.txt"
$copyPath = $null
foreach ($dir in @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'))) {
    if ([string]::IsNullOrWhiteSpace($dir) -or -not (Test-Path -LiteralPath $dir)) { continue }
    try {
        $dest = Join-Path $dir $copyName
        Copy-Item -LiteralPath $report -Destination $dest -Force
        $copyPath = $dest
        break
    } catch {}
}
if ($copyPath) {
    Write-Host "REPORT_COPY $copyPath"
    Report "Report copy saved to $copyPath"
} else {
    Write-Host "REPORT_COPY $report"
    Record-Issue "The report could not be copied to Desktop or Documents. It remains at $report"
}
Write-Host "Report saved to $report"
Write-Host "Issues recorded $($issues.Count)"
# Console runs have no setup directory. Only a full setup opens Windows Update and Notepad.
# Other console modes, including the hardware-scan default, leave those windows alone.
if (-not $env:GAMING_PC_SETUP_DIR -and $runMode -eq 'full') {
    Start-Process 'ms-settings:windowsupdate' -ErrorAction Continue
    Start-Process notepad.exe -ArgumentList ('"{0}"' -f $report) -ErrorAction Continue
}
if ($issues.Count -gt 0) { exit 1 }
exit 0
:SETUP_GUI
param([string]$windowSource, [string]$bundleDigest)
$ErrorActionPreference = 'Stop'
# powershell.exe is not PerMonitorV2. Set DPI awareness before WinForms loads.
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class DpiStart {
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr value);
    [DllImport("shcore.dll")] static extern int SetProcessDpiAwareness(int awareness);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    public static void Enable() {
        try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return; } catch (Exception) {}
        try { if (SetProcessDpiAwareness(2) == 0) return; } catch (Exception) {}
        try { SetProcessDPIAware(); } catch (Exception) {}
    }
}
'@
[DpiStart]::Enable()
Add-Type -AssemblyName System.Windows.Forms
try {
    Add-Type -AssemblyName System.Drawing
    $refs = 'System.dll','System.Core.dll','System.Drawing.dll','System.Windows.Forms.dll',
        (Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'Accessibility.dll')
    Add-Type -ReferencedAssemblies $refs -TypeDefinition $windowSource
    [SetupWindow]::Run($env:GAMING_PC_SETUP_FILE, $env:SETUP_POWERSHELL, $bundleDigest)
} catch {
    $log = Join-Path $env:TEMP 'pc-ready-kit-error.log'
    try { Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + [Environment]::NewLine + ($_ | Out-String)) } catch {}
    [System.Windows.Forms.MessageBox]::Show('PC Ready Kit hit a problem and stopped. The details were saved in pc-ready-kit-error.log in your temporary folder.', 'PC Ready Kit', 'OK', 'Error') | Out-Null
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
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Microsoft.Win32;
using System.IO.MemoryMappedFiles;
using System.Security.Cryptography;
using System.Security.Principal;

public sealed class SetupWindow : Form
{
    private const string GrokBotDownload = "https://grok.com/bot/download";

    private Color background = Color.FromArgb(23, 22, 42);
    private Color card = Color.FromArgb(38, 37, 64);
    private Color indigo = Color.FromArgb(49, 44, 94);
    private Color ink = Color.FromArgb(245, 246, 251);
    private Color muted = Color.FromArgb(203, 203, 224);
    private Color teal = Color.FromArgb(82, 222, 200);
    private Color accent = Color.FromArgb(248, 215, 77);
    private Color accentInk = Color.FromArgb(23, 22, 42);
    private Color border = Color.FromArgb(105, 101, 155);

    private static readonly string[] RunModes = { "hardware", "full", "apps", "utilities", "hardware-vlc", "drivers", "repair", "privacy" };
    private static readonly string[] ModeNames = { "Hardware scan only", "Full PC setup", "Choose apps", "VLC, 7-Zip and HWiNFO",
        "Hardware scan + VLC", "Driver review", "Repair Windows", "Privacy and debloat" };
    private static readonly string[] ModeDetails = {
        "Read device specs, controllers and installed drivers. This does not change the PC.",
        "Creates a restore point when it can, then checks updates, scans with Defender, applies preferences and installs the gaming bundle. Speccy is not included.",
        "Check the list, then run. Only checked apps are installed. Nothing starts checked. If none are checked, app install is skipped.",
        "Creates a restore point when it can, then installs or updates VLC, 7-Zip and HWiNFO.",
        "Creates a restore point when it can, scans hardware, and installs or updates VLC.",
        "Searches Windows Update for matching drivers, then lets you review the list. This does not install drivers.",
        "Creates a restore point when it can, then runs DISM with local sources and checks protected files.",
        "Creates a restore point when it can, then applies privacy defaults, your selected tweaks and optional app removal."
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
        { "HWiNFO", "Hardware monitoring", "REALiX.HWiNFO" },
        { "Bitwarden", "Password manager", "Bitwarden.Bitwarden" },
        { "Tailscale", "Private network", "Tailscale.Tailscale" },
        { "NVDA", "Screen reader. Installs only if you check it", "NVAccess.NVDA" }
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
    private readonly ProgressTrack track;
    private readonly ConcurrentQueue<string> output = new ConcurrentQueue<string>();
    private readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
    private readonly LiveLabel status = new LiveLabel();
    private readonly LiveLabel percent = new LiveLabel();
    private readonly LiveLabel eta = new LiveLabel();
    private readonly LiveLabel pcSpecs = new LiveLabel();
    private readonly LiveLabel temperatures = new LiveLabel();
    private readonly LiveLabel modeDetail = new LiveLabel();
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
    private readonly Button contrast = new Button();
    private readonly Button grok = new Button();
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
    private readonly Panel appPicker = new Panel();
    private readonly CheckedListBox appList = new CheckedListBox();
    private readonly ComboBox appGroup = new ComboBox();
    private readonly ComboBox textSize = new ComboBox();
    private readonly Label titleLabel = new Label();
    private Panel scrollHost;
    private Panel leftHost;
    private Panel rightHost;
    private TableLayoutPanel columns;
    private TableLayoutPanel content;
    private TableLayoutPanel pickerLayout;
    private int appRowIndex;
    private float bodySize = 16F;
    private bool placing;
    private bool applyingFont;
    private bool pickerWanted;
    private Size forcedSize;
    private readonly CheckBox protectBox = new CheckBox();
    private readonly List<string> pickerIds = new List<string>();
    private readonly List<string> pickerGroups = new List<string>();
    private string userReportPath;
    private bool reportOffered;
    private string runningMode;
    private bool ranCurrentMode;
    private bool workerStarted;
    private bool overviewStarted;
    private bool contrastOn;
    private bool liveDashboard = true;
    private int announcedBucket = -1;
    private int completed;
    private int closedStreams;
    private DateTime lastSensorRead;
    private DateTime lastProgressAt;
    private DateTime? workerExitedAt;

    [DllImport("user32.dll")]
    private static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

    [DllImport("shcore.dll")]
    private static extern int SetProcessDpiAwareness(int awareness);

    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();

    internal static void EnableDpiAwareness()
    {
        // powershell.exe has no PerMonitorV2 manifest. This has to run before WinForms creates a window.
        try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) { return; } } catch (Exception) { }
        try { if (SetProcessDpiAwareness(2) == 0) { return; } } catch (Exception) { }
        try { SetProcessDPIAware(); } catch (Exception) { }
    }

    public static void Run(string batchPath, string powershellPath, string bundleDigest)
    {
        EnableDpiAwareness();
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
        Application.ThreadException += delegate(object sender, ThreadExceptionEventArgs args) {
            CrashLog.Write(args.Exception);
        };
        AppDomain.CurrentDomain.UnhandledException += delegate(object sender, UnhandledExceptionEventArgs args) {
            CrashLog.Write(args.ExceptionObject as Exception);
        };
        Application.Run(new SetupWindow(batchPath, powershellPath, bundleDigest));
    }

    internal SetupWindow(string batchPath, string powershellPath, string bundleDigest)
    {
        this.batchPath = batchPath;
        this.powershellPath = powershellPath;
        this.bundleDigest = bundleDigest;
        track = new ProgressTrack(teal, indigo);
        SuspendLayout();
        AutoScaleMode = AutoScaleMode.Dpi;
        Font = new Font("Segoe UI", bodySize);
        Text = "PC Ready Kit";
        AccessibleName = "PC Ready Kit";
        AccessibleDescription = "Set up. Tune up. Game on. by COGI Industries. Gaming PC setup and repair for Windows.";
        StartPosition = FormStartPosition.CenterScreen;
        MinimumSize = new Size(880, 640);
        ForeColor = ink;
        BackColor = background;
        scrollHost = new Panel { Dock = DockStyle.Fill, AutoScroll = false, Tag = "plain" };
        Controls.Add(scrollHost);
        columns = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 1, Tag = "plain", Margin = Padding.Empty
        };
        columns.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        columns.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 0F));
        columns.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        leftHost = new Panel { Dock = DockStyle.Fill, AutoScroll = true, Tag = "plain", Margin = Padding.Empty };
        rightHost = new Panel {
            Dock = DockStyle.Fill, Visible = false, AutoScroll = false, Tag = "plain",
            Margin = Padding.Empty, Padding = new Padding(8, 8, 12, 12)
        };
        columns.Controls.Add(leftHost, 0, 0);
        columns.Controls.Add(rightHost, 1, 0);
        scrollHost.Controls.Add(columns);
        content = new TableLayoutPanel {
            AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink,
            ColumnCount = 1, RowCount = 10, Tag = "plain", Margin = Padding.Empty, Dock = DockStyle.Top
        };
        content.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        for (var row = 0; row < 10; row++) { content.RowStyles.Add(new RowStyle(SizeType.AutoSize)); }
        appRowIndex = 5;
        leftHost.Controls.Add(content);
        scrollHost.Resize += delegate { PlaceContent(); };

        var header = new TableLayoutPanel {
            AutoSize = true, ColumnCount = 1, RowCount = 4, Margin = new Padding(12, 8, 12, 4),
            Padding = new Padding(8, 4, 8, 4), BackColor = indigo, Tag = "header", Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right
        };
        header.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        for (var h = 0; h < 4; h++) { header.RowStyles.Add(new RowStyle(SizeType.AutoSize)); }
        titleLabel.Text = "PC Ready Kit";
        titleLabel.AutoSize = true;
        titleLabel.Margin = new Padding(0, 0, 0, 2);
        titleLabel.Font = new Font(Font.FontFamily, bodySize + 10F, FontStyle.Bold);
        titleLabel.AccessibleName = "PC Ready Kit";
        header.Controls.Add(titleLabel, 0, 0);
        header.Controls.Add(WrapLabel("Set up. Tune up. Game on.", "muted"), 0, 1);
        header.Controls.Add(WrapLabel("by COGI Industries", "muted"), 0, 2);
        header.Controls.Add(WrapLabel("Gaming PC setup and repair for Windows", "muted"), 0, 3);
        content.Controls.Add(header, 0, 0);

        var dashboard = new TableLayoutPanel {
            AutoSize = true, ColumnCount = 1, RowCount = 2,
            Margin = new Padding(12, 8, 12, 4), Padding = new Padding(10, 6, 8, 6),
            BackColor = card, Tag = "card", Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right
        };
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        dashboard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        pcSpecs.AutoSize = true;
        pcSpecs.AutoEllipsis = false;
        pcSpecs.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        pcSpecs.AccessibleDescription = "CPU, graphics, motherboard and memory reported by Windows.";
        pcSpecs.SetText("Reading Windows hardware information...", "Reading Windows hardware information...", false);
        dashboard.Controls.Add(pcSpecs, 0, 0);
        var sensorRow = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, Margin = new Padding(0, 6, 0, 0), Tag = "card"
        };
        temperatures.Tag = "accent";
        temperatures.AutoSize = true;
        temperatures.AutoEllipsis = false;
        temperatures.Margin = new Padding(0, 6, 12, 0);
        temperatures.AccessibleDescription = "CPU and GPU temperatures when a sensor feed is connected.";
        temperatures.SetText(sensorHelp, sensorHelp, false);
        sensorRow.Controls.Add(temperatures);
        sensorRow.Controls.Add(AddButton(sensors, "Install / connect &HWiNFO", "Install or connect HWiNFO",
            "Installs HWiNFO if needed and reads its shared memory sensor feed.", ConnectMonitor));
        sensorRow.Controls.Add(AddButton(csv, "Use CS&V log", "Use CSV log",
            "Reads temperatures from an HWiNFO CSV log on a local drive.", ConnectSensors));
        sensors.TabIndex = 0;
        csv.TabIndex = 1;
        dashboard.Controls.Add(sensorRow, 0, 1);
        content.Controls.Add(dashboard, 0, 1);

        var actionRow = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, Margin = new Padding(12, 8, 12, 0),
            Padding = new Padding(0, 4, 0, 0)
        };
        var modeLabel = new Label {
            Text = "Run &mode", AutoSize = true,
            Margin = new Padding(0, 10, 8, 0), TextAlign = ContentAlignment.MiddleLeft,
            UseMnemonic = true, TabIndex = 2
        };
        actionRow.Controls.Add(modeLabel);
        mode.Width = 236;
        mode.Margin = new Padding(0, 6, 8, 0);
        mode.DropDownStyle = ComboBoxStyle.DropDownList;
        mode.BackColor = card;
        mode.ForeColor = ink;
        mode.AccessibleName = "Run mode";
        mode.TabIndex = 3;
        mode.Items.AddRange(ModeNames);
        actionRow.Controls.Add(mode);
        actionRow.Controls.Add(AddButton(options, "Windows &tweaks", "Windows tweaks",
            "Choose optional Windows tweaks for Full PC setup or Privacy and debloat.", delegate { ChooseTweaks(); }));
        options.TabIndex = 4;
        actionRow.Controls.Add(AddButton(preview, "&Preview changes", "Preview changes",
            "Shows privacy and Windows preference changes without applying them.", delegate { StartSetup("preview", ""); }));
        preview.TabIndex = 5;
        actionRow.Controls.Add(AddButton(contrast, "Hi&gh contrast", "High contrast",
            "Switches this window to high contrast black, white and yellow.", ToggleContrast));
        contrast.TabIndex = 6;
        content.Controls.Add(actionRow, 0, 2);
        textSize.DropDownStyle = ComboBoxStyle.DropDownList;
        textSize.AccessibleName = "Text size";
        textSize.AccessibleDescription = "Makes the window text larger. Standard is 16 point. The size follows the monitor DPI.";
        textSize.TabIndex = 7;
        textSize.Width = 180;
        textSize.Margin = new Padding(0, 4, 8, 0);
        textSize.Items.AddRange(new object[] { "Text 16", "Text 20", "Text 24" });
        textSize.SelectedIndex = 0;
        var sizeRow = new FlowLayoutPanel {
            AutoSize = true, WrapContents = false, Margin = new Padding(12, 2, 12, 0),
            Padding = Padding.Empty, Dock = DockStyle.Top
        };
        var sizeLabel = new Label {
            Text = "Text &size", AutoSize = true, Margin = new Padding(0, 8, 8, 0),
            UseMnemonic = true, AccessibleName = "Text size"
        };
        sizeRow.Controls.Add(sizeLabel);
        sizeRow.Controls.Add(textSize);
        content.Controls.Add(sizeRow, 0, 3);
        modeDetail.AutoSize = true;
        modeDetail.AutoEllipsis = false;
        modeDetail.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        modeDetail.Margin = new Padding(12, 4, 12, 4);
        modeDetail.Tag = "muted";
        modeDetail.MaximumSize = new Size(1160, 0);
        modeDetail.AccessibleDescription = "What the selected run mode does.";
        content.Controls.Add(modeDetail, 0, 4);

        BuildAppPicker();
        appPicker.Margin = new Padding(12, 4, 12, 4);
        appPicker.Visible = false;
        content.Controls.Add(appPicker, 0, 5);

        protectBox.Text = "Turn on System Protection for C: if it is off";
        protectBox.AutoSize = true;
        protectBox.Margin = new Padding(12, 4, 12, 4);
        protectBox.AccessibleName = "Turn on System Protection for drive C if it is off";
        protectBox.AccessibleDescription = "Unchecked. When checked, a setup that changes this PC may turn System Protection on for drive C before creating a restore point.";
        protectBox.TabIndex = 17;
        content.Controls.Add(protectBox, 0, 6);

        var progressCard = new TableLayoutPanel {
            AutoSize = true, ColumnCount = 2, RowCount = 3,
            Margin = new Padding(12, 4, 12, 4), Padding = new Padding(10, 4, 10, 4),
            BackColor = card, Tag = "card", Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right
        };
        progressCard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 42F));
        progressCard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 58F));
        progressCard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        progressCard.RowStyles.Add(new RowStyle(SizeType.Absolute, 22F));
        progressCard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        percent.AutoSize = true;
        percent.Font = new Font(Font.FontFamily, bodySize, FontStyle.Bold);
        percent.Tag = "accent";
        percent.AccessibleDescription = "Setup progress percent";
        eta.AutoSize = true;
        eta.Dock = DockStyle.Fill;
        eta.Tag = "muted";
        eta.TextAlign = ContentAlignment.MiddleRight;
        eta.AccessibleDescription = "Estimated time remaining";
        status.AutoSize = true;
        status.AutoEllipsis = false;
        status.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        status.MaximumSize = new Size(1160, 0);
        status.AccessibleRole = AccessibleRole.StatusBar;
        status.AccessibleDescription = "Current setup status. Screen readers are notified when this changes.";
        track.Dock = DockStyle.Fill;
        track.Height = 22;
        track.Margin = Padding.Empty;
        track.TabIndex = 8;
        progressCard.Controls.Add(percent, 0, 0);
        progressCard.Controls.Add(eta, 1, 0);
        progressCard.Controls.Add(track, 0, 1);
        progressCard.SetColumnSpan(track, 2);
        progressCard.Controls.Add(status, 0, 2);
        progressCard.SetColumnSpan(status, 2);
        content.Controls.Add(progressCard, 0, 7);

        var buttons = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, AutoScroll = false,
            Padding = new Padding(12, 4, 8, 4), Margin = new Padding(0, 4, 0, 4)
        };
        AddButton(start, "&Run", "Run", "Runs the selected mode.", RunSelectedMode);
        start.TabIndex = 9;
        AddButton(report, "&Open report", "Open report", "Opens the setup report in Notepad.", OpenReport).Enabled = false;
        report.TabIndex = 9;
        AddButton(review, "Review &drivers", "Review drivers",
            "Opens matching Windows Update drivers so you can choose which to install.", ReviewDrivers).Enabled = false;
        review.TabIndex = 10;
        AddButton(undo, "&Undo settings", "Undo settings",
            "Restores registry values from the most recent backup.", UndoSettings).Enabled = false;
        undo.TabIndex = 11;
        var updates = AddButton(new Button(), "&Windows Update", "Windows Update",
            "Opens Windows Update settings.", delegate { OpenCommand("ms-settings:windowsupdate", ""); });
        updates.TabIndex = 12;
        var controllers = AddButton(new Button(), "Game &Controllers", "Game Controllers",
            "Opens the Game Controllers control panel.", delegate {
                OpenCommand(Path.Combine(Environment.SystemDirectory, "control.exe"), "joy.cpl");
            });
        controllers.TabIndex = 13;
        AddButton(grok, "Gro&k Bot", "Grok Bot",
            "Opens " + GrokBotDownload + " in the browser. Setup does not install Grok Bot.", OpenGrokBot);
        grok.TabIndex = 14;
        buttons.Controls.AddRange(new Control[] { start, report, review, undo, updates, controllers, grok });
        content.Controls.Add(buttons, 0, 8);

        log.Height = 180;
        log.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        log.Margin = new Padding(12, 4, 12, 12);
        log.ReadOnly = true;
        log.DetectUrls = false;
        log.BorderStyle = BorderStyle.None;
        log.BackColor = card;
        log.ForeColor = ink;
        log.ScrollBars = RichTextBoxScrollBars.Vertical;
        log.AccessibleName = "Setup log";
        log.AccessibleDescription = "Setup output. Move here to read lines written during a run.";
        log.TabIndex = 18;
        log.TabStop = true;
        content.Controls.Add(log, 0, 9);

        mode.SelectedIndexChanged += delegate {
            if (mode.SelectedIndex < 0) { return; }
            var detail = ModeDetails[mode.SelectedIndex];
            modeDetail.SetText(detail, detail, true);
            mode.AccessibleDescription = detail;
            start.AccessibleDescription = "Runs " + ModeNames[mode.SelectedIndex] + ". " + detail;
            ranCurrentMode = false;
            UpdateRunLabel();
            ShowAppPicker(RunModes[mode.SelectedIndex] == "apps" && !workerStarted);
        };
        mode.SelectedIndex = 0;

        timer.Interval = 150;
        timer.Tick += delegate { OnTimer(); };
        Shown += delegate {
            ApplyTextSize();
            if (liveDashboard) { BeginOverview(); }
            if (!IsDisposed) { timer.Start(); }
        };
        FormClosing += delegate(object sender, FormClosingEventArgs e) {
            if (workerStarted && worker != null && e.CloseReason == CloseReason.UserClosing)
            {
                e.Cancel = true;
                status.SetText("Setup is still running. Keep this window open.",
                    "Setup is still running. Keep this window open.", true);
            }
        };
        FormClosed += delegate { SystemEvents.UserPreferenceChanged -= SystemPreferenceChanged; };
        SystemEvents.UserPreferenceChanged += SystemPreferenceChanged;
        log.Text = "Choose a run mode and click Run.";
        ShowProgress(0, "Waiting to start", "");
        ResumeLayout(true);
        ApplyTheme();
        var screen = Screen.PrimaryScreen;
        if (screen != null) { Bounds = screen.WorkingArea; }
        else { ClientSize = new Size(1024, 768); }
        ApplyTextSize();
    }

    internal void UseLayoutSize(int width, int height)
    {
        forcedSize = new Size(Math.Max(1, width), Math.Max(1, height));
        PlaceContent();
    }

    internal void UseWindowSize()
    {
        forcedSize = Size.Empty;
        if (scrollHost != null) { scrollHost.Dock = DockStyle.Fill; }
        PlaceContent();
    }

    private int CurrentDpi()
    {
        try
        {
            var dpi = DeviceDpi;
            if (dpi >= 96) { return dpi; }
        }
        catch (Exception) { }
        return 96;
    }

    private float ScaledPoints(float points)
    {
        return points * CurrentDpi() / 96F;
    }

    protected override void OnDpiChanged(DpiChangedEventArgs e)
    {
        base.OnDpiChanged(e);
        ApplyTextSize();
    }

    private void PlaceContent()
    {
        if (placing || content == null || scrollHost == null || columns == null) { return; }
        placing = true;
        try { PlaceContentCore(); }
        finally { placing = false; }
    }

    private void PlaceContentCore()
    {
        var width = forcedSize.Width > 0 ? forcedSize.Width : Math.Max(1, scrollHost.ClientSize.Width);
        var height = forcedSize.Height > 0 ? forcedSize.Height : Math.Max(1, scrollHost.ClientSize.Height);
        if (forcedSize.Width > 0)
        {
            scrollHost.Dock = DockStyle.None;
            scrollHost.Location = Point.Empty;
            scrollHost.Size = forcedSize;
            width = scrollHost.ClientSize.Width > 0 ? scrollHost.ClientSize.Width : forcedSize.Width;
            height = scrollHost.ClientSize.Height > 0 ? scrollHost.ClientSize.Height : forcedSize.Height;
        }
        var wide = width >= 1600 && pickerWanted;
        var leftPx = wide ? (int)Math.Round(width * 0.45) : width;
        if (wide)
        {
            rightHost.Visible = true;
            if (appPicker.Parent != rightHost) { appPicker.Parent = rightHost; }
            appPicker.Visible = true;
            columns.ColumnStyles[0].SizeType = SizeType.Absolute;
            columns.ColumnStyles[0].Width = leftPx;
            columns.ColumnStyles[1].SizeType = SizeType.Absolute;
            columns.ColumnStyles[1].Width = Math.Max(0, width - leftPx);
            if (appRowIndex >= 0 && appRowIndex < content.RowStyles.Count)
            {
                content.RowStyles[appRowIndex].SizeType = SizeType.Absolute;
                content.RowStyles[appRowIndex].Height = 0F;
            }
        }
        else
        {
            rightHost.Visible = false;
            if (appPicker.Parent != content) { content.Controls.Add(appPicker, 0, appRowIndex); }
            appPicker.Visible = pickerWanted;
            columns.ColumnStyles[0].SizeType = SizeType.Absolute;
            columns.ColumnStyles[0].Width = width;
            columns.ColumnStyles[1].SizeType = SizeType.Absolute;
            columns.ColumnStyles[1].Width = 0F;
            if (appRowIndex >= 0 && appRowIndex < content.RowStyles.Count)
            {
                content.RowStyles[appRowIndex].SizeType = pickerWanted ? SizeType.AutoSize : SizeType.Absolute;
                content.RowStyles[appRowIndex].Height = 0F;
            }
        }
        columns.PerformLayout();
        var leftWidth = leftHost.ClientSize.Width;
        if (leftWidth < 80) { leftWidth = wide ? Math.Max(480, (int)(width * 0.45) - 8) : Math.Max(320, width - 8); }
        content.MinimumSize = new Size(leftWidth, 0);
        content.MaximumSize = new Size(leftWidth, 0);
        content.Width = leftWidth;
        var textWidth = Math.Max(200, leftWidth - 36);
        pcSpecs.MaximumSize = new Size(textWidth, 0);
        modeDetail.MaximumSize = new Size(textWidth, 0);
        status.MaximumSize = new Size(textWidth, 0);
        temperatures.MaximumSize = new Size(Math.Max(160, textWidth - 40), 0);
        var header = content.GetControlFromPosition(0, 0);
        if (header != null)
        {
            foreach (Control child in header.Controls) { child.MaximumSize = new Size(textWidth, 0); }
        }
        ResizeAppList(wide, width, height);
        content.PerformLayout();
        FitFlows(scrollHost);
        content.PerformLayout();
        leftHost.AutoScroll = true;
        leftHost.AutoScrollMinSize = new Size(0, content.Bottom + 12);
        scrollHost.PerformLayout();
        rightHost.BackColor = background;
        leftHost.BackColor = background;
        scrollHost.BackColor = background;
    }

    private void FitFlows(Control parent)
    {
        foreach (Control child in parent.Controls)
        {
            var flow = child as FlowLayoutPanel;
            if (flow != null && flow.Visible)
            {
                var bottom = flow.Padding.Vertical;
                foreach (Control item in flow.Controls)
                {
                    if (!item.Visible) { continue; }
                    var edge = item.Bottom + item.Margin.Bottom;
                    if (edge > bottom) { bottom = edge; }
                }
                if (bottom > flow.Height) { flow.MinimumSize = new Size(0, bottom); }
            }
            if (child.HasChildren) { FitFlows(child); }
        }
    }

    private Label WrapLabel(string text, string tag)
    {
        return new Label {
            Text = text, AutoSize = true, AutoEllipsis = false,
            MaximumSize = new Size(1160, 0), Tag = tag, AccessibleName = text, Margin = new Padding(0, 1, 0, 1)
        };
    }

    private void ApplyTextSize()
    {
        if (applyingFont) { return; }
        applyingFont = true;
        try
        {
            var selected = textSize.SelectedItem as string;
            var size = 16F;
            if (selected == "Text 20") { size = 20F; }
            else if (selected == "Text 24") { size = 24F; }
            bodySize = size;
            var dpi = CurrentDpi();
            var scaled = ScaledPoints(size);
            AutoScaleMode = AutoScaleMode.Dpi;
            AutoScaleDimensions = new SizeF(dpi, dpi);
            Font = new Font("Segoe UI", scaled);
            titleLabel.Font = new Font(Font.FontFamily, ScaledPoints(size + 10F), FontStyle.Bold);
            percent.Font = new Font(Font.FontFamily, scaled, FontStyle.Bold);
            log.Font = new Font("Consolas", Math.Max(ScaledPoints(12F), ScaledPoints(size - 2F)));
            PlaceContent();
            SaveAppSelection();
        }
        finally { applyingFont = false; }
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            SystemEvents.UserPreferenceChanged -= SystemPreferenceChanged;
            timer.Stop();
            ReleaseProcess(ref worker, ref workerStarted, false);
            ReleaseProcess(ref overview, ref overviewStarted, false);
            timer.Dispose();
        }
        base.Dispose(disposing);
    }

    private void OnTimer()
    {
        try
        {
            if (workerStarted) { UpdateSetup(); }
            UpdateDashboard();
        }
        catch (InvalidOperationException)
        {
            timer.Stop();
            workerStarted = false;
            overviewStarted = false;
            ShowProgress(completed, "PC Ready Kit lost track of a Windows process. See the log.", "ETA unavailable");
            log.AppendText("A Windows process was already closed." + Environment.NewLine);
        }
    }

    private static bool TryReadProcess(Process process, out bool exited, out int exitCode)
    {
        exited = false;
        exitCode = 0;
        if (process == null) { return false; }
        try
        {
            exited = process.HasExited;
            if (exited) { exitCode = process.ExitCode; }
            return true;
        }
        catch (InvalidOperationException) { return false; }
        catch (Win32Exception) { return false; }
    }

    private void ReleaseProcess(ref Process process, ref bool started, bool restartTimer)
    {
        timer.Stop();
        var current = process;
        process = null;
        started = false;
        if (current != null)
        {
            try { current.Dispose(); }
            catch (InvalidOperationException) { }
            catch (Win32Exception) { }
        }
        if (restartTimer && !IsDisposed) { timer.Start(); }
    }

    private void SystemPreferenceChanged(object sender, UserPreferenceChangedEventArgs e)
    {
        if (e.Category != UserPreferenceCategory.Accessibility && e.Category != UserPreferenceCategory.Color) { return; }
        if (IsDisposed || !IsHandleCreated) { return; }
        try { BeginInvoke(new Action(ApplyTheme)); }
        catch (InvalidOperationException) { }
    }

    private bool ContrastActive()
    {
        return contrastOn || SystemInformation.HighContrast;
    }

    private void ApplyTheme()
    {
        var system = SystemInformation.HighContrast;
        var on = ContrastActive();
        if (system)
        {
            background = SystemColors.Window;
            card = SystemColors.Window;
            indigo = SystemColors.Control;
            ink = SystemColors.WindowText;
            muted = SystemColors.WindowText;
            teal = SystemColors.Highlight;
            accent = SystemColors.Highlight;
            accentInk = SystemColors.HighlightText;
            border = SystemColors.WindowFrame;
        }
        else if (on)
        {
            background = Color.Black;
            card = Color.Black;
            indigo = Color.Black;
            ink = Color.White;
            muted = Color.White;
            teal = Color.Yellow;
            accent = Color.Yellow;
            accentInk = Color.Black;
            border = Color.White;
        }
        else
        {
            background = Color.FromArgb(23, 22, 42);
            card = Color.FromArgb(38, 37, 64);
            indigo = Color.FromArgb(49, 44, 94);
            ink = Color.FromArgb(245, 246, 251);
            muted = Color.FromArgb(203, 203, 224);
            teal = Color.FromArgb(82, 222, 200);
            accent = Color.FromArgb(248, 215, 77);
            accentInk = Color.FromArgb(23, 22, 42);
            border = Color.FromArgb(105, 101, 155);
        }
        BackColor = background;
        ForeColor = ink;
        ApplyToChildren(this);
        track.BackColor = card;
        track.SetColors(teal, on ? border : indigo);
        UpdateContrastLabel();
        Invalidate(true);
    }

    private void ApplyToChildren(Control parent)
    {
        foreach (Control child in parent.Controls)
        {
            var tag = child.Tag as string;
            if (child is Button) { PaintButton((Button)child); }
            else if (child is ComboBox || child is RichTextBox)
            {
                child.BackColor = card;
                child.ForeColor = ink;
            }
            else if (child is CheckBox)
            {
                child.ForeColor = ink;
                child.BackColor = Color.Transparent;
            }
            else if (child is Label)
            {
                child.BackColor = Color.Transparent;
                if (tag == "accent") { child.ForeColor = teal; }
                else if (tag == "muted") { child.ForeColor = muted; }
                else { child.ForeColor = ink; }
            }
            else if (child is TableLayoutPanel || child is FlowLayoutPanel)
            {
                if (tag == "header") { child.BackColor = ContrastActive() ? background : indigo; }
                else if (tag == "card") { child.BackColor = card; }
                else { child.BackColor = background; }
            }
            ApplyToChildren(child);
        }
    }

    private void PaintButton(Button button)
    {
        var emphasize = ReferenceEquals(button, start);
        var contrastTheme = ContrastActive();
        button.FlatStyle = FlatStyle.Flat;
        button.UseVisualStyleBackColor = false;
        if (emphasize)
        {
            button.BackColor = accent;
            button.ForeColor = accentInk;
        }
        else if (contrastTheme && SystemInformation.HighContrast)
        {
            button.BackColor = SystemColors.Control;
            button.ForeColor = SystemColors.ControlText;
        }
        else if (contrastTheme)
        {
            button.BackColor = Color.Black;
            button.ForeColor = Color.White;
        }
        else
        {
            button.BackColor = indigo;
            button.ForeColor = ink;
        }
        button.FlatAppearance.BorderColor = border;
        button.FlatAppearance.BorderSize = contrastTheme ? 2 : 1;
    }

    private void UpdateContrastLabel()
    {
        if (contrastOn && !SystemInformation.HighContrast)
        {
            contrast.Text = "&Standard colors";
            contrast.AccessibleName = "Standard colors";
            contrast.AccessibleDescription = "Switches this window back to the standard colors.";
        }
        else
        {
            contrast.Text = "Hi&gh contrast";
            contrast.AccessibleName = "High contrast";
            contrast.AccessibleDescription = SystemInformation.HighContrast
                ? "Windows high contrast is on. This window uses those system colors."
                : "Switches this window to high contrast black, white and yellow.";
        }
    }

    private void ToggleContrast()
    {
        if (SystemInformation.HighContrast)
        {
            contrastOn = false;
            ApplyTheme();
            status.SetText("Windows high contrast is on. This window is using those colors.",
                "Windows high contrast is on. This window is using those colors.", true);
            return;
        }
        contrastOn = !contrastOn;
        ApplyTheme();
        var message = contrastOn ? "High contrast colors on." : "Standard colors on.";
        status.SetText(message, message, true);
    }

    private Button AddButton(Button button, string label, string accessibleName, string description, Action run)
    {
        button.Text = label;
        button.AccessibleName = accessibleName;
        button.AccessibleDescription = description;
        button.AccessibleRole = AccessibleRole.PushButton;
        button.AutoSize = true;
        button.AutoSizeMode = AutoSizeMode.GrowAndShrink;
        button.MinimumSize = new Size(0, 36);
        button.Padding = new Padding(10, 4, 10, 4);
        button.Margin = new Padding(0, 4, 8, 4);
        button.UseMnemonic = true;
        button.Click += delegate { run(); };
        PaintButton(button);
        return button;
    }

    private void BuildAppPicker()
    {
        string[][] options = {
            new[] { "Browsers", "Firefox", "Mozilla.Firefox" },
            new[] { "Browsers", "Brave", "Brave.Brave" },
            new[] { "Browsers", "Chrome", "Google.Chrome" },
            new[] { "Chat", "Discord", "Discord.Discord" },
            new[] { "Game launchers", "Steam", "Valve.Steam" },
            new[] { "Game launchers", "Epic Games", "EpicGames.EpicGamesLauncher" },
            new[] { "Game launchers", "GOG Galaxy", "GOG.Galaxy" },
            new[] { "Game launchers", "Ubisoft Connect", "Ubisoft.Connect" },
            new[] { "Game launchers", "EA app", "ElectronicArts.EADesktop" },
            new[] { "Game launchers", "Battle.net", "Blizzard.BattleNet" },
            new[] { "Media and tools", "OBS Studio", "OBSProject.OBSStudio" },
            new[] { "Media and tools", "VLC", "VideoLAN.VLC" },
            new[] { "Media and tools", "7-Zip", "7zip.7zip" },
            new[] { "Media and tools", "HWiNFO", "REALiX.HWiNFO" },
            new[] { "Media and tools", "Malwarebytes", "Malwarebytes.Malwarebytes" },
            new[] { "Optional", "Speccy (Piriform) for a detailed hardware view", "speccy" },
            new[] { "Optional", "Bitwarden", "Bitwarden.Bitwarden" },
            new[] { "Optional", "Tailscale", "Tailscale.Tailscale" },
            new[] { "Optional", "NVDA", "NVAccess.NVDA" }
        };
        appPicker.BackColor = card;
        appPicker.AutoScroll = false;
        appPicker.Padding = new Padding(4);
        appList.Dock = DockStyle.Fill;
        appList.CheckOnClick = true;
        appList.IntegralHeight = true;
        appList.HorizontalScrollbar = false;
        appList.BackColor = card;
        appList.ForeColor = ink;
        appList.AccessibleName = "Choose apps";
        appList.AccessibleDescription = "All apps start unchecked. Space checks the focused app. Run installs only the checked apps.";
        appList.TabIndex = 20;
        var seen = new List<string>();
        for (var i = 0; i < options.Length; i++)
        {
            if (!seen.Contains(options[i][0])) { seen.Add(options[i][0]); }
            appList.Items.Add(options[i][0] + ": " + options[i][1]);
            pickerGroups.Add(options[i][0]);
            pickerIds.Add(options[i][2]);
        }
        appGroup.DropDownStyle = ComboBoxStyle.DropDownList;
        appGroup.AccessibleName = "Select all in";
        appGroup.AccessibleDescription = "Choose a group. The button next to this checks every app in that group. The list below already shows the group name on each app.";
        appGroup.TabIndex = 21;
        appGroup.Width = 180;
        foreach (var name in seen) { appGroup.Items.Add(name); }
        if (appGroup.Items.Count > 0) { appGroup.SelectedIndex = 0; }
        var tools = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, Margin = Padding.Empty, Dock = DockStyle.Top
        };
        var selectLabel = new Label {
            Text = "Select all in", AutoSize = true, Margin = new Padding(0, 10, 6, 0),
            AccessibleName = "Select all in"
        };
        var selectGroup = AddButton(new Button(), "Select &these", "Select all in the chosen group",
            "Checks every app in the group named in Select all in.", SelectAppGroup);
        selectGroup.TabIndex = 22;
        var clear = AddButton(new Button(), "Clear &all", "Clear all",
            "Unchecks every app.", ClearApps);
        clear.TabIndex = 23;
        tools.Controls.Add(selectLabel);
        tools.Controls.Add(appGroup);
        tools.Controls.Add(selectGroup);
        tools.Controls.Add(clear);
        var help = new Label {
            Text = "Choose apps. Nothing is checked until you check it.",
            AutoSize = true, AutoEllipsis = false, Dock = DockStyle.Top,
            MaximumSize = new Size(1600, 0), ForeColor = muted, Tag = "muted"
        };
        pickerLayout = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 3, Margin = Padding.Empty, Tag = "card"
        };
        pickerLayout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        pickerLayout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        pickerLayout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        pickerLayout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        pickerLayout.Controls.Add(tools, 0, 0);
        pickerLayout.Controls.Add(help, 0, 1);
        pickerLayout.Controls.Add(appList, 0, 2);
        appPicker.Controls.Add(pickerLayout);
        LoadAppSelection();
        textSize.SelectedIndexChanged += delegate { ApplyTextSize(); };
        appList.ItemCheck += delegate {
            if (IsHandleCreated) { BeginInvoke(new Action(SaveAppSelection)); }
        };
    }

    private int ItemHeight()
    {
        if (appList.IsHandleCreated && appList.Items.Count > 0)
        {
            try { return Math.Max(1, appList.GetItemHeight(0)); }
            catch (Exception) { }
        }
        return Math.Max(1, Font.Height + 6);
    }

    private void ResizeAppList(bool wide, int hostWidth, int hostHeight)
    {
        if (pickerLayout == null || appList.Items.Count == 0) { return; }
        var row = ItemHeight();
        var full = row * appList.Items.Count + 4;
        appPicker.MinimumSize = new Size(0, Math.Min(hostHeight > 0 ? hostHeight - 8 : full + 80, full + 80));
        appList.IntegralHeight = true;
        appList.HorizontalScrollbar = false;
        var help = pickerLayout.GetControlFromPosition(0, 1);
        if (help != null) { help.MaximumSize = new Size(Math.Max(200, hostWidth / 2), 0); }
        if (wide)
        {
            appPicker.Dock = DockStyle.Fill;
            appPicker.AutoSize = false;
            appPicker.Margin = Padding.Empty;
            pickerLayout.Dock = DockStyle.Fill;
            pickerLayout.AutoSize = false;
            appList.Dock = DockStyle.Fill;
            pickerLayout.RowStyles[2].SizeType = SizeType.Percent;
            pickerLayout.RowStyles[2].Height = 100F;
            appList.MinimumSize = new Size(0, full);
            rightHost.PerformLayout();
        }
        else
        {
            appPicker.Dock = DockStyle.None;
            appPicker.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            appPicker.AutoSize = true;
            appPicker.AutoSizeMode = AutoSizeMode.GrowAndShrink;
            appPicker.Margin = new Padding(12, 4, 12, 4);
            pickerLayout.Dock = DockStyle.Top;
            pickerLayout.AutoSize = true;
            pickerLayout.AutoSizeMode = AutoSizeMode.GrowAndShrink;
            appList.Dock = DockStyle.Top;
            appList.Height = full;
            appList.MinimumSize = new Size(0, full);
            pickerLayout.RowStyles[2].SizeType = SizeType.Absolute;
            pickerLayout.RowStyles[2].Height = full;
        }
    }

    private void ShowAppPicker(bool show)
    {
        pickerWanted = show;
        appPicker.Visible = show;
        PlaceContent();
    }

    private void SelectAppGroup()
    {
        var group = appGroup.SelectedItem as string;
        if (group == null) { return; }
        for (var i = 0; i < pickerGroups.Count; i++)
        {
            if (pickerGroups[i] == group) { appList.SetItemChecked(i, true); }
        }
        SaveAppSelection();
    }

    private void ClearApps()
    {
        for (var i = 0; i < appList.Items.Count; i++) { appList.SetItemChecked(i, false); }
        SaveAppSelection();
    }

    private string SelectionFolder()
    {
        var root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "PC Ready Kit");
        Directory.CreateDirectory(root);
        return Path.Combine(root, "apps.json");
    }

    private void SaveAppSelection()
    {
        try
        {
            var builder = new StringBuilder();
            builder.Append("{\"apps\":[");
            var first = true;
            for (var i = 0; i < appList.Items.Count; i++)
            {
                if (!appList.GetItemChecked(i) || pickerIds[i] == "speccy") { continue; }
                if (!first) { builder.Append(','); }
                first = false;
                builder.Append('"').Append(pickerIds[i]).Append('"');
            }
            builder.Append("],\"speccy\":").Append(SpeccyChecked() ? "true" : "false");
            builder.Append(",\"protect\":").Append(protectBox.Checked ? "true" : "false");
            builder.Append(",\"size\":").Append(((int)bodySize).ToString()).Append('}');
            File.WriteAllText(SelectionFolder(), builder.ToString());
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    private void LoadAppSelection()
    {
        try
        {
            var path = SelectionFolder();
            if (!File.Exists(path)) { return; }
            var json = File.ReadAllText(path);
            for (var i = 0; i < pickerIds.Count; i++)
            {
                if (pickerIds[i] == "speccy")
                {
                    appList.SetItemChecked(i, json.IndexOf("\"speccy\":true", StringComparison.Ordinal) >= 0);
                }
                else
                {
                    appList.SetItemChecked(i, json.IndexOf("\"" + pickerIds[i] + "\"", StringComparison.Ordinal) >= 0);
                }
            }
            protectBox.Checked = json.IndexOf("\"protect\":true", StringComparison.Ordinal) >= 0;
            if (json.IndexOf("\"size\":24", StringComparison.Ordinal) >= 0) { textSize.SelectedIndex = 2; bodySize = 24F; }
            else if (json.IndexOf("\"size\":20", StringComparison.Ordinal) >= 0) { textSize.SelectedIndex = 1; bodySize = 20F; }
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    private bool SpeccyChecked()
    {
        for (var i = 0; i < pickerIds.Count; i++)
        {
            if (pickerIds[i] == "speccy" && appList.GetItemChecked(i)) { return true; }
        }
        return false;
    }

    internal string SelectedWingetIds()
    {
        var ids = new List<string>();
        for (var i = 0; i < pickerIds.Count; i++)
        {
            if (pickerIds[i] != "speccy" && appList.GetItemChecked(i)) { ids.Add(pickerIds[i]); }
        }
        return string.Join(";", ids.ToArray());
    }

    private void BeginOverview()
    {
        Process started = null;
        try
        {
            var directory = WorkerProcess.RunFolder(false);
            overviewPath = Path.Combine(directory, "overview.txt");
            var info = WorkerProcess.StartInfo(powershellPath, batchPath, bundleDigest, "overview", directory,
                new Dictionary<string, string>());
            started = new Process { StartInfo = info };
            if (!started.Start()) { throw new InvalidOperationException("Windows did not start the hardware summary."); }
            overview = started;
            overviewStarted = true;
            started = null;
            overview.BeginOutputReadLine();
            overview.BeginErrorReadLine();
        }
        catch (Exception ex)
        {
            overviewStarted = false;
            if (overview != null) { ReleaseProcess(ref overview, ref overviewStarted, false); }
            if (started != null)
            {
                try { started.Dispose(); }
                catch (InvalidOperationException) { }
            }
            pcSpecs.SetText("Hardware summary unavailable. " + ex.Message,
                "Hardware summary unavailable. " + ex.Message, true);
        }
    }

    private void UpdateDashboard()
    {
        if (overviewStarted && overview != null)
        {
            bool overviewExited;
            int ignored;
            if (!TryReadProcess(overview, out overviewExited, out ignored))
            {
                ReleaseProcess(ref overview, ref overviewStarted, true);
            }
            else if (overviewExited)
            {
                ReleaseProcess(ref overview, ref overviewStarted, true);
                try
                {
                    var text = File.Exists(overviewPath)
                        ? File.ReadAllText(overviewPath).Trim()
                        : "Hardware summary unavailable. Try Hardware scan only.";
                    pcSpecs.SetText(text, text, true);
                }
                catch (IOException)
                {
                    pcSpecs.SetText("Hardware summary unavailable.", "Hardware summary unavailable.", true);
                }
            }
        }

        if (DateTime.UtcNow - lastSensorRead < TimeSpan.FromSeconds(2)) { return; }
        lastSensorRead = DateTime.UtcNow;
        string reading;
        if (sensorPath == null) { reading = HWiNFOFeed.Read() ?? sensorHelp; }
        else
        {
            try { reading = SensorLog.Read(sensorPath); }
            catch (IOException) { reading = "Sensor log is temporarily unavailable."; }
            catch (UnauthorizedAccessException) { reading = "Could not read the sensor log."; }
        }
        temperatures.SetText(reading, reading, false);
    }

    private void ConnectMonitor()
    {
        try
        {
            if (HWiNFOFeed.Read() != null || HWiNFOFeed.OpenInstalledMonitor()) { WaitForMonitor(); }
            else { StartSetup("hwinfo", ""); }
        }
        catch (Exception ex)
        {
            log.AppendText("Could not open HWiNFO. " + ex.Message + Environment.NewLine);
            status.SetText("Could not open HWiNFO. " + ex.Message, "Could not open HWiNFO. " + ex.Message, true);
        }
    }

    private void WaitForMonitor()
    {
        sensorPath = null;
        sensorHelp = "In HWiNFO Sensors Settings,\r\nenable Shared Memory Support.";
        lastSensorRead = DateTime.MinValue;
        UpdateDashboard();
    }

    private void ConnectSensors()
    {
        using (var picker = new OpenFileDialog { Title = "Choose an active HWiNFO sensor CSV log", Filter = "HWiNFO sensor log (*.csv)|*.csv" })
        {
            if (picker.ShowDialog(this) != DialogResult.OK) { return; }
            if (picker.FileName.StartsWith(@"\\")) {
                temperatures.SetText("Choose a sensor log on a local drive.", "Choose a sensor log on a local drive.", true);
                return;
            }
            sensorPath = picker.FileName;
            lastSensorRead = DateTime.MinValue;
            UpdateDashboard();
            temperatures.Announce();
        }
    }

    private void OpenGrokBot()
    {
        OpenCommand(GrokBotDownload, "");
    }

    private void StartSetup(string selectedMode, string selectedDrivers, string selectedApps = "")
    {
        if (workerStarted) { return; }
        Process started = null;
        try
        {
            var elevated = WorkerProcess.RequiresElevation(selectedMode);
            runFolder = WorkerProcess.RunFolder(elevated);
            runningMode = selectedMode;
            log.Clear();
            ShowAppPicker(false);
            mode.Enabled = start.Enabled = report.Enabled = review.Enabled = undo.Enabled =
                preview.Enabled = options.Enabled = sensors.Enabled = csv.Enabled = false;
            start.Text = "Running...";
            start.AccessibleName = "Running";
            announcedBucket = -1;
            closedStreams = 0;
            workerExitedAt = null;
            reportOffered = false;
            var selection = new Dictionary<string, string> {
                { "GAMING_PC_TWEAKS", string.Join(";", tweaks) },
                { "GAMING_PC_SELECTED_DRIVERS", selectedDrivers },
                { "GAMING_PC_SELECTED_APPS", selectedApps },
                { "GAMING_PC_UNDO_PATH", selectedMode == "undo" ? undoPath : "" },
                { "GAMING_PC_UNDO_DIGEST", selectedMode == "undo" ? undoDigest : "" },
                { "GAMING_PC_SPECCY", SpeccyChecked() ? "1" : "" },
                { "GAMING_PC_ENABLE_RESTORE", protectBox.Checked ? "1" : "" }
            };
            var info = WorkerProcess.StartInfo(powershellPath, batchPath, bundleDigest, selectedMode, runFolder, selection);
            ShowProgress(0, info.UseShellExecute ? "Awaiting administrator approval" : "Starting PC Ready Kit", "Estimating time");
            started = new Process { StartInfo = info };
            if (info.RedirectStandardOutput)
            {
                started.OutputDataReceived += ReceiveOutput;
                started.ErrorDataReceived += ReceiveOutput;
            }
            if (!started.Start()) { throw new InvalidOperationException("Windows did not start the setup process."); }
            worker = started;
            workerStarted = true;
            started = null;
            reportPath = Path.Combine(runFolder, "report.txt");
            if (elevated) { elevatedLog = new WorkerLog(runFolder); }
            if (info.RedirectStandardOutput)
            {
                worker.BeginOutputReadLine();
                worker.BeginErrorReadLine();
            }
            if (!IsDisposed) { timer.Start(); }
        }
        catch (Exception ex)
        {
            workerStarted = false;
            if (worker != null) { ReleaseProcess(ref worker, ref workerStarted, false); }
            if (started != null)
            {
                try { started.Dispose(); }
                catch (InvalidOperationException) { }
                catch (Win32Exception) { }
            }
            log.AppendText(ex.Message + Environment.NewLine);
            RestoreRunControls();
            var windowsError = ex as Win32Exception;
            var message = windowsError != null && windowsError.NativeErrorCode == 1223
                ? "Administrator approval was canceled. Nothing was changed."
                : "PC Ready Kit could not start. Nothing was changed.";
            ShowProgress(0, message, "ETA unavailable");
            ShowAppPicker(selectedMode == "apps");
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
        if (workerStarted)
        {
            start.Text = "Running...";
            start.AccessibleName = "Running";
        }
        else if (ranCurrentMode)
        {
            start.Text = "Run &again";
            start.AccessibleName = "Run again";
        }
        else
        {
            start.Text = "&Run";
            start.AccessibleName = "Run";
        }
    }

    private void UpdateSetup()
    {
        if (!workerStarted || worker == null) { return; }
        bool exited;
        int exitCode;
        if (!TryReadProcess(worker, out exited, out exitCode))
        {
            if (elevatedLog != null) { elevatedLog.Dispose(); elevatedLog = null; }
            ReleaseProcess(ref worker, ref workerStarted, true);
            RestoreRunControls();
            var lost = completed >= 100
                ? "Setup finished. The setup process was already closed."
                : "PC Ready Kit lost track of the setup process. See the log.";
            ShowProgress(completed, lost, completed >= 100 ? "00:00:00 left" : "ETA unavailable");
            log.AppendText("The setup process was already closed." + Environment.NewLine);
            OfferReport();
            return;
        }
        if (elevatedLog != null) { elevatedLog.Read(output.Enqueue, exited); }
        DrainOutput();
        track.Tick(DateTime.UtcNow - lastProgressAt >= TimeSpan.FromSeconds(2) && completed < 100);
        if (!exited) { return; }
        if (!workerExitedAt.HasValue) { workerExitedAt = DateTime.UtcNow; }
        if (elevatedLog == null && Volatile.Read(ref closedStreams) < 2 &&
            DateTime.UtcNow - workerExitedAt.Value < TimeSpan.FromSeconds(2)) { return; }

        DrainOutput();
        if (elevatedLog != null) { elevatedLog.Dispose(); elevatedLog = null; }
        ReleaseProcess(ref worker, ref workerStarted, true);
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
        OfferReport();
        ShowAppPicker(runningMode == "apps" && !workerStarted);
        if (exitCode == 0) {
            var message = runningMode == "undo" ? "Settings restored. Sign out to refresh Windows preferences." : "Setup complete";
            ShowProgress(100, message, "00:00:00 left");
            if (runningMode == "hwinfo")
            {
                try
                {
                    if (HWiNFOFeed.OpenInstalledMonitor()) { WaitForMonitor(); }
                    else
                    {
                        sensorHelp = "Open HWiNFO from Start and enable Shared Memory Support.";
                        temperatures.SetText(sensorHelp, sensorHelp, true);
                    }
                }
                catch (Exception ex)
                {
                    log.AppendText("Could not open HWiNFO. " + ex.Message + Environment.NewLine);
                    status.SetText("Could not open HWiNFO. " + ex.Message, "Could not open HWiNFO. " + ex.Message, true);
                }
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
            else if (line.StartsWith("REPORT_COPY ", StringComparison.Ordinal))
            {
                userReportPath = line.Substring("REPORT_COPY ".Length).Trim();
                status.SetText("Report saved to " + userReportPath, "Report saved to " + userReportPath, true);
            }
            else if (line.StartsWith(">>> ", StringComparison.Ordinal))
            {
                var step = line.Substring(4);
                status.SetText(step, step, true);
                eta.SetText("Estimating time", "Estimated time remaining, estimating", false);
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
        percent.SetText(value + "%", value + " percent", false);
        var timeName = string.IsNullOrEmpty(time) ? "Estimated time remaining" : "Estimated time remaining " + time;
        eta.SetText(time, timeName, false);
        status.SetText(message, message, true);
        track.Percent = value;
        track.AccessibleName = "Setup progress " + value + " percent. " + message;
        if (value >= 10 && value / 10 != announcedBucket)
        {
            track.Announce();
            announcedBucket = value / 10;
        }
        track.Tick(false);
        lastProgressAt = DateTime.UtcNow;
    }

    private Form Dialog(string title, Size size)
    {
        return new Form {
            Text = title, ClientSize = size, StartPosition = FormStartPosition.CenterParent,
            ShowInTaskbar = false, BackColor = background, ForeColor = ink, Font = Font,
            AccessibleName = title
        };
    }

    private void RunSelectedMode()
    {
        var selectedMode = RunModes[mode.SelectedIndex];
        if (selectedMode == "apps")
        {
            SaveAppSelection();
            var ids = SelectedWingetIds();
            if (ids.Length == 0 && !SpeccyChecked())
            {
                ShowAppPicker(false);
                log.AppendText("No apps selected. App install was skipped." + Environment.NewLine);
                ShowProgress(0, "No apps selected. App install was skipped.", "");
                return;
            }
            StartSetup("apps", "", ids);
            return;
        }
        StartSetup(selectedMode, "");
    }

    private void ChooseApps()
    {
        using (var form = Dialog("Choose apps", new Size(700, 520)))
        {
            var list = new ListView { Dock = DockStyle.Fill, View = View.Details, CheckBoxes = true,
                FullRowSelect = true, BackColor = card, ForeColor = ink, AccessibleName = "Optional apps",
                AccessibleDescription = "Check an app to install or update it. Every app starts unchecked. NVDA is never installed unless you check it here.",
                TabIndex = 0 };
            list.Columns.Add("App", 220);
            list.Columns.Add("Use", 440);
            for (var index = 0; index < AppChoices.GetLength(0); index++)
            {
                var item = new ListViewItem(AppChoices[index, 0]) { Tag = AppChoices[index, 2] };
                item.SubItems.Add(AppChoices[index, 1]);
                item.ToolTipText = AppChoices[index, 1];
                list.Items.Add(item);
            }
            list.ShowItemToolTips = true;
            var help = new Label { Text = "Choose the apps you want to install or update. Nothing is checked yet.",
                Dock = DockStyle.Top, Height = 56, Padding = new Padding(12, 8, 12, 0), ForeColor = muted };
            var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 72, Padding = new Padding(10, 8, 10, 4) };
            var install = AddButton(new Button(), "&Install selected", "Install selected",
                "Installs the checked apps. This asks for administrator approval.", delegate { form.DialogResult = DialogResult.OK; });
            install.Enabled = false;
            install.TabIndex = 1;
            list.ItemCheck += delegate(object sender, ItemCheckEventArgs e) {
                install.Enabled = list.CheckedItems.Count + (e.NewValue == CheckState.Checked ? 1 : 0)
                    - (e.CurrentValue == CheckState.Checked ? 1 : 0) > 0;
            };
            var cancel = AddButton(new Button(), "&Cancel", "Cancel", "Closes this list without installing.",
                delegate { form.DialogResult = DialogResult.Cancel; });
            cancel.TabIndex = 2;
            footer.Controls.Add(install);
            footer.Controls.Add(cancel);
            form.Controls.Add(list);
            form.Controls.Add(help);
            form.Controls.Add(footer);
            form.CancelButton = cancel;
            form.AccessibleDescription = "Optional apps. Every app starts unchecked.";
            if (form.ShowDialog(this) != DialogResult.OK) { return; }
            var choices = new List<string>();
            foreach (ListViewItem item in list.CheckedItems) { choices.Add((string)item.Tag); }
            if (choices.Count > 0) { StartSetup("apps", "", string.Join(";", choices)); }
        }
    }

    private void ChooseTweaks()
    {
        using (var form = Dialog("Windows tweaks", new Size(560, 460)))
        {
            var list = new CheckedListBox { Dock = DockStyle.Fill, CheckOnClick = true, BackColor = card,
                ForeColor = ink, IntegralHeight = false, BorderStyle = BorderStyle.None, TabIndex = 0,
                AccessibleName = "Windows tweaks",
                AccessibleDescription = "Check a tweak to include it. Space toggles the focused item. Choices apply during Full PC setup or Privacy and debloat." };
            for (var index = 0; index < TweakIds.Length; index++) { list.Items.Add(TweakNames[index], tweaks.Contains(TweakIds[index])); }
            var help = new Label { Text = "These optional settings apply during Full PC setup or Privacy and debloat.",
                Dock = DockStyle.Top, Height = 56, Padding = new Padding(12, 8, 12, 0), ForeColor = muted };
            var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 72, Padding = new Padding(10, 8, 10, 4) };
            var save = AddButton(new Button(), "&Save selection", "Save selection",
                "Saves the checked tweaks for the next Full PC setup or Privacy and debloat run.",
                delegate { form.DialogResult = DialogResult.OK; });
            save.TabIndex = 1;
            footer.Controls.Add(save);
            form.Controls.Add(list);
            form.Controls.Add(help);
            form.Controls.Add(footer);
            form.AcceptButton = save;
            form.AccessibleDescription = "Optional Windows tweaks.";
            if (form.ShowDialog(this) != DialogResult.OK) { return; }
            tweaks.Clear();
            foreach (int index in list.CheckedIndices) { tweaks.Add(TweakIds[index]); }
        }
    }

    private void ReviewDrivers()
    {
        try
        {
            using (var form = Dialog("Review matching Windows drivers", new Size(860, 480)))
            {
                var list = new ListView { Dock = DockStyle.Fill, View = View.Details, CheckBoxes = true,
                    FullRowSelect = true, BackColor = card, ForeColor = ink, MultiSelect = false, TabIndex = 0,
                    AccessibleName = "Matching drivers",
                    AccessibleDescription = "Check a driver marked Ready for selection. Space toggles the focused row." };
                list.Columns.Add("Driver offered by Windows Update", 280);
                list.Columns.Add("Provider", 120);
                list.Columns.Add("Class", 100);
                list.Columns.Add("Installed version", 120);
                list.Columns.Add("Driver date", 100);
                list.Columns.Add("Status", 180);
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
                    Dock = DockStyle.Top, Height = 56, Padding = new Padding(12, 8, 12, 0), ForeColor = muted
                };
                var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 72, Padding = new Padding(10, 8, 10, 4) };
                var install = AddButton(new Button(), "&Install selected", "Install selected",
                    "Installs the checked drivers. This asks for administrator approval and tries to create a restore point.",
                    delegate { form.DialogResult = DialogResult.OK; });
                install.Enabled = false;
                install.TabIndex = 1;
                list.ItemCheck += delegate(object sender, ItemCheckEventArgs e) {
                    if (list.Items[e.Index].SubItems[5].Text != "Ready for selection") { e.NewValue = CheckState.Unchecked; }
                    install.Enabled = list.CheckedItems.Count + (e.NewValue == CheckState.Checked ? 1 : 0)
                        - (e.CurrentValue == CheckState.Checked ? 1 : 0) > 0;
                };
                var cancel = AddButton(new Button(), "&Cancel", "Cancel", "Closes this list without installing drivers.",
                    delegate { form.DialogResult = DialogResult.Cancel; });
                cancel.TabIndex = 2;
                footer.Controls.Add(install);
                footer.Controls.Add(cancel);
                form.Controls.Add(list);
                form.Controls.Add(help);
                form.Controls.Add(footer);
                form.CancelButton = cancel;
                form.AccessibleDescription = "Drivers offered by Windows Update.";
                if (form.ShowDialog(this) != DialogResult.OK) { return; }
                var choices = new List<string>();
                foreach (ListViewItem item in list.CheckedItems) { choices.Add((string)item.Tag); }
                if (choices.Count > 0) { StartSetup("install-drivers", string.Join(";", choices)); }
            }
        }
        catch (IOException ex)
        {
            log.AppendText(ex.Message + Environment.NewLine);
            status.SetText(ex.Message, ex.Message, true);
        }
    }

    private void UndoSettings()
    {
        try
        {
            if (WorkerProcess.FileDigest(undoPath) != undoDigest)
            {
                log.AppendText("The backup file changed after setup. Registry restore paused." + Environment.NewLine);
                status.SetText("The backup file changed after setup. Registry restore paused.",
                    "The backup file changed after setup. Registry restore paused.", true);
                return;
            }
            StartSetup("undo", "");
        }
        catch (Exception ex)
        {
            RestoreRunControls();
            log.AppendText(ex.Message + Environment.NewLine);
            status.SetText(ex.Message, ex.Message, true);
        }
    }

    private void OfferReport()
    {
        if (reportOffered || string.IsNullOrEmpty(userReportPath)) { return; }
        reportOffered = true;
        reportPath = userReportPath;
        report.Enabled = File.Exists(userReportPath);
        status.SetText("Report saved to " + userReportPath, "Report saved to " + userReportPath, true);
        var answer = MessageBox.Show(this,
            "The report was saved to " + userReportPath + ". Open it now?",
            "PC Ready Kit", MessageBoxButtons.YesNo, MessageBoxIcon.Information);
        if (answer == DialogResult.Yes) { OpenReport(); }
    }

    private void OpenReport()
    {
        OpenCommand(Path.Combine(Environment.SystemDirectory, "notepad.exe"), "\"" + reportPath + "\"");
    }

    private void OpenCommand(string file, string arguments)
    {
        try { Process.Start(new ProcessStartInfo(file, arguments) { UseShellExecute = true }); }
        catch (Exception ex)
        {
            log.AppendText(ex.Message + Environment.NewLine);
            status.SetText(ex.Message, ex.Message, true);
        }
    }
}

internal static class CrashLog
{
    internal static void Write(Exception ex)
    {
        var detail = ex == null ? "Unknown error" : ex.ToString();
        try
        {
            var path = Path.Combine(Path.GetTempPath(), "pc-ready-kit-error.log");
            File.AppendAllText(path, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + Environment.NewLine + detail + Environment.NewLine);
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
        try
        {
            MessageBox.Show(
                "PC Ready Kit hit a problem and stopped. The details were saved in pc-ready-kit-error.log in your temporary folder.",
                "PC Ready Kit", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
        catch (InvalidOperationException) { }
    }
}

internal sealed class LiveLabel : Label
{
    internal void SetText(string message, string accessibleName, bool announce)
    {
        if (message == null) { message = ""; }
        if (accessibleName == null) { accessibleName = message; }
        var changed = Text != message || AccessibleName != accessibleName;
        Text = message;
        AccessibleName = accessibleName;
        if (announce && changed && IsHandleCreated)
        {
            AccessibilityNotifyClients(AccessibleEvents.NameChange, -1);
        }
    }

    internal void Announce()
    {
        if (!IsHandleCreated) { return; }
        AccessibilityNotifyClients(AccessibleEvents.NameChange, -1);
    }
}

internal sealed class ProgressTrack : Control
{
    private Color fill;
    private Color empty;
    private int marker;
    private bool waiting;

    internal int Percent { get; set; }

    internal ProgressTrack(Color fill, Color empty)
    {
        this.fill = fill;
        this.empty = empty;
        AccessibleName = "Setup progress";
        AccessibleDescription = "Shows how far the current run has gone.";
        AccessibleRole = AccessibleRole.ProgressBar;
        TabStop = true;
        DoubleBuffered = true;
    }

    internal void SetColors(Color fill, Color empty)
    {
        this.fill = fill;
        this.empty = empty;
        Invalidate();
    }

    internal void Announce()
    {
        if (!IsHandleCreated) { return; }
        AccessibilityNotifyClients(AccessibleEvents.ValueChange, -1);
        AccessibilityNotifyClients(AccessibleEvents.NameChange, -1);
    }

    internal void Tick(bool busy)
    {
        waiting = busy;
        if (busy) { marker = (marker + 1) % 10; }
        Invalidate();
    }

    protected override AccessibleObject CreateAccessibilityInstance()
    {
        return new ProgressAccessibility(this);
    }

    private sealed class ProgressAccessibility : ControlAccessibleObject
    {
        private readonly ProgressTrack track;

        internal ProgressAccessibility(ProgressTrack track) : base(track)
        {
            this.track = track;
        }

        public override AccessibleRole Role
        {
            get { return AccessibleRole.ProgressBar; }
        }

        public override string Value
        {
            get { return track.Percent.ToString(CultureInfo.InvariantCulture) + " percent"; }
            set { }
        }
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
        var path = Path.Combine(root, "pc-ready-kit-" + Guid.NewGuid().ToString("N"));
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
