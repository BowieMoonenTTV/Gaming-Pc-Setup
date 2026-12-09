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
        foreach ($line in (Get-LiveRamBiosLines)) { Report $line }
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

# RAM speed and BIOS helper. Key wording is verified from the vendor page named on each guide.
# Unverified boot-menu keys are marked "commonly" and are not stated as fact.

function Get-MemoryChannelName($module) {
    $text = (([string]$module.BankLabel) + ' ' + ([string]$module.DeviceLocator)).ToUpperInvariant()
    if ($text -match 'CHANNEL\s*([A-H])') { return $Matches[1] }
    if ($text -match 'DIMM[\s_]*([A-H])') { return $Matches[1] }
    if ($text -match '\b([A-H])\d\b') { return $Matches[1] }
    return $null
}

function Get-BiosKeyGuide([string]$BoardMaker, [string]$BoardProduct, [string]$SystemMaker, [string]$SystemModel) {
    $board = ([string]$BoardMaker + ' ' + [string]$BoardProduct).ToUpperInvariant()
    $system = ([string]$SystemMaker + ' ' + [string]$SystemModel).ToUpperInvariant()
    $blob = $board + ' ' + $system
    $brand = 'Fallback'
    if ($blob -match 'SURFACE') { $brand = 'Microsoft' }
    elseif ($board -match 'ASUS') { $brand = 'ASUS' }
    elseif ($board -match 'MICRO-STAR|\bMSI\b') { $brand = 'MSI' }
    elseif ($board -match 'GIGABYTE|AORUS') { $brand = 'Gigabyte' }
    elseif ($board -match 'ASROCK') { $brand = 'ASRock' }
    elseif ($board -match 'BIOSTAR') { $brand = 'Biostar' }
    elseif ($board -match '\bEVGA\b') { $brand = 'EVGA' }
    elseif ($board -match '\bNZXT\b') { $brand = 'NZXT' }
    elseif ($system -match 'DELL|ALIENWARE') { $brand = 'Dell' }
    elseif ($system -match 'HEWLETT|\bHP\b|\bOMEN\b|COMPAQ') { $brand = 'HP' }
    elseif ($system -match 'LENOVO|LEGION') { $brand = 'Lenovo' }
    elseif ($system -match '\bACER\b|PREDATOR') { $brand = 'Acer' }
    elseif ($system -match 'CYBERPOWER|IBUYPOWER') { $brand = 'Prebuilt' }
    $guides = @{
        ASUS = @{
            Bios = 'Delete or F2'
            BiosHow = 'Restart, then tap Delete or F2 over and over as soon as the screen turns on.'
            Boot = 'Esc on an ASUS notebook. Inside an ASUS BIOS, F8 opens the boot menu.'
            BootCommon = $false
            Steps = 'In ASUS BIOS, open Ai Tweaker. Set Ai Overclock Tuner to DOCP, EXPO, or XMP when that choice is shown. Press F10 to save.'
            Source = 'https://www.asus.com/support/faq/1044236/'
            BootSource = 'https://www.asus.com/us/support/faq/1013017/'
        }
        MSI = @{
            Bios = 'Delete'
            BiosHow = 'Restart, then tap Delete over and over as soon as the screen turns on.'
            Boot = 'F11'
            BootCommon = $false
            Steps = 'In MSI BIOS, open the OC menu. Turn on A-XMP or EXPO. Press F10 to save.'
            Source = 'https://us.msi.com/support/technical_details/MB_BIOS_Entry'
            BootSource = 'https://www.msi.com/support/technical_details/MB_Boot_OS_Entry'
        }
        Gigabyte = @{
            Bios = 'Delete'
            BiosHow = 'Restart, then tap Delete over and over as soon as the screen turns on.'
            Boot = 'F12 on a Gigabyte notebook. On a Gigabyte motherboard the startup screen names the boot menu key. It is commonly F12.'
            BootCommon = $true
            Steps = 'In Gigabyte BIOS, open Tweaker and set Extreme Memory Profile (XMP) or EXPO. Press F10 to save.'
            Source = 'https://www.gigabyte.com/Support/Consumer/FAQ/81'
            BootSource = 'https://download.gigabyte.com/FileList/Manual/mb_manual_intel800-bios_e_v2.pdf'
        }
        ASRock = @{
            Bios = 'F2 or Delete'
            BiosHow = 'Restart, then tap F2 or Delete over and over as soon as the screen turns on.'
            Boot = 'F11'
            BootCommon = $false
            Steps = 'In ASRock BIOS, press F6 for Advanced mode, open OC Tweaker, and set the DRAM profile. Press F10 to save.'
            Source = 'https://www.asrock.com/support/qa/TSDQA-45.pdf'
            BootSource = 'https://www.asrock.com/support/qa/TSDQA-45.pdf'
        }
        Biostar = @{
            Bios = 'Delete'
            BiosHow = 'Restart, then tap Delete over and over as soon as the screen turns on.'
            Boot = 'F9'
            BootCommon = $false
            Steps = 'In Biostar BIOS, open the memory or OC page and enable the XMP or EXPO profile if it is listed. Save and exit.'
            Source = 'https://www.biostar.com.tw/app/en/support/faq_content.php?S_ID=468'
            BootSource = 'https://www.biostar.com.tw/app/en/support/faq_content.php?S_ID=468'
        }
        EVGA = @{
            Bios = 'Delete'
            BiosHow = 'Restart, then tap Delete over and over as soon as the screen turns on. Do not hold the key down.'
            Boot = 'Not listed in the EVGA guide we checked. Read the first screen.'
            BootCommon = $true
            Steps = 'In EVGA BIOS, open the Memory page and enable the XMP or EXPO profile if it is listed. Save and exit.'
            Source = 'https://www.evga.com/support/faq/FAQdetails.aspx?faqid=59608'
            BootSource = 'https://www.evga.com/support/faq/FAQdetails.aspx?faqid=59608'
        }
        NZXT = @{
            Bios = 'F2 or Delete'
            BiosHow = 'Restart, then tap F2 or Delete over and over as soon as the NZXT screen turns on.'
            Boot = 'Not listed in the NZXT guide we checked. Read the first screen.'
            BootCommon = $true
            Steps = 'In NZXT BIOS, open the memory or OC page and enable EXPO or XMP if it is listed. Save and exit.'
            Source = 'https://support.nzxt.com/hc/en-us/articles/11652846587803-Updating-your-NZXT-Motherboard-BIOS'
            BootSource = 'https://support.nzxt.com/hc/en-us/articles/11652846587803-Updating-your-NZXT-Motherboard-BIOS'
        }
        Dell = @{
            Bios = 'F2'
            BiosHow = 'Restart, then tap F2 over and over as soon as the Dell logo turns on. Tap. Do not hold the key.'
            Boot = 'F12'
            BootCommon = $false
            Steps = 'Dell BIOS does not use the enthusiast EXPO menu. If a memory profile is offered, it is under the performance or memory settings. Save and exit.'
            Source = 'https://www.dell.com/support/kbdoc/en-us/000126121/access-uefi-bios-system-setup-from-windows-on-your-dell-system'
            BootSource = 'https://www.dell.com/support/kbdoc/en-us/000126121/access-uefi-bios-system-setup-from-windows-on-your-dell-system'
        }
        HP = @{
            Bios = 'Esc, then F10'
            BiosHow = 'Restart, then tap Esc over and over until the Startup Menu opens. Then press F10 for BIOS setup.'
            Boot = 'Esc, then F9'
            BootCommon = $false
            Steps = 'HP BIOS does not use the enthusiast EXPO menu. If a memory profile is offered, look under advanced system settings. Save and exit.'
            Source = 'https://support.hp.com/us-en/document/ish_3900499-3190557-16'
            BootSource = 'https://h10032.www1.hp.com/ctg/Manual/c01738687.pdf'
        }
        Lenovo = @{
            Bios = 'F2 on IdeaPad, or F1 on ThinkPad and ThinkCentre'
            BiosHow = 'Restart, then tap F2 over and over on an IdeaPad, or F1 on a ThinkPad, ThinkCentre, or ThinkStation, as soon as the screen turns on. Some IdeaPad models also have a Novo button.'
            Boot = 'F12'
            BootCommon = $false
            Steps = 'Lenovo BIOS does not use the enthusiast EXPO menu. If a memory profile is offered, it is under configuration. Save and exit.'
            Source = 'https://support.lenovo.com/us/en/solutions/ht500216'
            BootSource = 'https://support.lenovo.com/us/en/solutions/ht117672'
        }
        Acer = @{
            Bios = 'F2 on a notebook, Delete on a desktop'
            BiosHow = 'Restart, then tap F2 on a notebook, or Delete on a desktop, over and over as soon as the screen turns on.'
            Boot = 'Commonly F12. The Acer article we checked does not name the boot menu key.'
            BootCommon = $true
            Steps = 'In Acer BIOS, look for a memory profile if the board offers one. Press F10 to save. Press F9 for defaults if you need to undo a change.'
            Source = 'https://community.acer.com/en/kb/articles/86-how-to-enter-the-bios-setup'
            BootSource = 'https://community.acer.com/en/kb/articles/86-how-to-enter-the-bios-setup'
        }
        Microsoft = @{
            Bios = 'Volume up and power'
            BiosHow = 'Shut the Surface down. Hold the volume-up button, press and release power, and keep holding volume up until the UEFI screen appears.'
            Boot = 'Surface has no function-key boot menu. Use the UEFI boot settings, or hold volume up and press power.'
            BootCommon = $false
            Steps = 'Surface UEFI does not offer EXPO or XMP. Memory speed is fixed by the device.'
            Source = 'https://support.microsoft.com/en-us/surface/how-to-use-surface-uefi'
            BootSource = 'https://support.microsoft.com/en-us/surface/how-to-use-surface-uefi'
        }
        Prebuilt = @{
            Bios = 'Use the motherboard brand'
            BiosHow = 'CyberPowerPC and iBUYPOWER use the motherboard maker BIOS. The board name was not recognized, so the key is commonly Delete.'
            Boot = 'Commonly F11 or F12. Check the first screen.'
            BootCommon = $true
            Steps = 'Find the motherboard brand on the board or in this report, then follow that brand. EXPO and XMP live in that BIOS, not in a CyberPowerPC or iBUYPOWER menu.'
            Source = 'https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys'
            BootSource = 'https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys'
        }
        Fallback = @{
            Bios = 'Commonly Delete'
            BiosHow = 'The BIOS key for this brand was not verified. It is commonly Delete. Restart, then tap Delete over and over as soon as the screen turns on. The first screen often prints the real key.'
            Boot = 'Commonly F8, F11, or F12. Read the first screen.'
            BootCommon = $true
            Steps = 'If the BIOS offers EXPO or XMP, turn on that memory profile and save. If you do not see it, leave the memory on automatic.'
            Source = 'https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys'
            BootSource = 'https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys'
        }
    }
    $guide = $guides[$brand]
    [pscustomobject]@{
        Brand = $brand
        BiosKey = $guide.Bios
        BiosHow = $guide.BiosHow
        BootKey = $guide.Boot
        BootCommon = [bool]$guide.BootCommon
        Steps = $guide.Steps
        Source = $guide.Source
        BootSource = $guide.BootSource
    }
}

function Get-RamBiosLines($BoardMaker, $BoardModel, $BiosVendor, $BiosVersion, $Firmware, $CpuName, $Modules, $SystemMaker, $SystemModel) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('RAM speed and BIOS')
    $firmware = if ($Firmware) { [string]$Firmware } else { 'Unknown' }
    $lines.Add('Boot type: ' + $firmware)
    $boardName = (([string]$BoardMaker).Trim() + ' ' + ([string]$BoardModel).Trim()).Trim()
    if (-not $boardName) { $boardName = 'not reported' }
    $lines.Add('Motherboard: ' + $boardName)
    $biosName = (([string]$BiosVendor).Trim() + ' ' + ([string]$BiosVersion).Trim()).Trim()
    if (-not $biosName) { $biosName = 'not reported' }
    $lines.Add('BIOS: ' + $biosName)
    $items = @($Modules | Where-Object { $_ })
    $channels = New-Object System.Collections.Generic.List[string]
    $slowRated = 0
    $slowRunning = 0
    foreach ($module in $items) {
        $slot = ([string]$module.DeviceLocator).Trim()
        if (-not $slot) { $slot = 'slot not named' }
        $part = ([string]$module.PartNumber).Trim()
        if (-not $part) { $part = 'part number not reported' }
        $gb = 0.0
        $capacity = 0L
        if ([long]::TryParse([string]$module.Capacity, [ref]$capacity) -and $capacity -gt 0) { $gb = [Math]::Round($capacity / 1GB, 1) }
        $rated = 0
        $running = 0
        [void][int]::TryParse([string]$module.Speed, [ref]$rated)
        [void][int]::TryParse([string]$module.ConfiguredClockSpeed, [ref]$running)
        $ratedText = if ($rated -gt 0) { [string]$rated } else { 'not reported' }
        $runningText = if ($running -gt 0) { [string]$running } else { 'not reported' }
        $sizeText = if ($gb -gt 0) { ('{0:N1} GB' -f $gb) } else { 'size not reported' }
        $lines.Add("Stick $slot, part $part, $sizeText, rated $ratedText, running $runningText.")
        if ($rated -gt 0 -and $running -gt 0 -and $running -lt $rated -and $slowRated -eq 0) {
            $slowRated = $rated
            $slowRunning = $running
        }
        $channel = Get-MemoryChannelName $module
        if ($channel -and -not $channels.Contains($channel)) { $channels.Add($channel) }
    }
    $channelText = if ($channels.Count -gt 0) { [string]$channels.Count } else { 'not reported' }
    $lines.Add("Memory modules: $($items.Count). Channels seen: $channelText.")
    if ($items.Count -eq 1) {
        $lines.Add('One memory module is installed. Add a matching stick for dual channel.')
    } elseif ($channels.Count -eq 1) {
        $lines.Add('These modules are in one channel. Add a matching stick for dual channel.')
    }
    if ($slowRated -gt 0) {
        $lines.Add("Your RAM is rated $slowRated but running at $slowRunning. Turning on EXPO (AMD) or XMP (Intel) in the BIOS usually fixes this.")
    }
    $guide = Get-BiosKeyGuide $BoardMaker $BoardModel $SystemMaker $SystemModel
    $lines.Add('BIOS key: ' + $guide.BiosHow)
    if ($guide.BootCommon) { $lines.Add('Boot menu: ' + $guide.BootKey) }
    else { $lines.Add('Boot menu key: ' + $guide.BootKey) }
    $lines.Add($guide.Steps)
    $lines.Add('The first restart after you turn on EXPO or XMP can take a minute while the memory trains. Leave the PC on. If it does not start, turn it off, clear CMOS or load BIOS defaults, and it will boot at a safe speed.')
    $lines.Add('Source: ' + $guide.Source)
    return @($lines)
}

function Get-LiveRamBiosLines {
    $board = $null
    $bios = $null
    $pc = $null
    try { $board = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue | Select-Object -First 1 } catch {}
    try { $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1 } catch {}
    try { $pc = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1 } catch {}
    $cpu = ''
    try { $cpu = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) -join ' / ' } catch {}
    $modules = @()
    try { $modules = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue) } catch {}
    $firmware = 'Unknown'
    try {
        $kind = [int](Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name PEFirmwareType -ErrorAction Stop).PEFirmwareType
        if ($kind -eq 2) { $firmware = 'UEFI' }
        elseif ($kind -eq 1) { $firmware = 'Legacy BIOS' }
    } catch {}
    Get-RamBiosLines $board.Manufacturer $board.Product $bios.Manufacturer $bios.SMBIOSBIOSVersion $firmware $cpu $modules $pc.Manufacturer $pc.Model
}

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
    try {
        $helper = @(Get-LiveRamBiosLines)
        Set-Content -LiteralPath (Join-Path $folder 'bios-helper.txt') -Encoding UTF8 -Value $helper
    } catch {
        Set-Content -LiteralPath (Join-Path $folder 'bios-helper.txt') -Encoding UTF8 -Value @('RAM speed and BIOS', 'The BIOS helper could not read this PC.')
    }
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
using System.Drawing;
using System.IO;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Microsoft.Win32;
using System.IO.MemoryMappedFiles;
using System.Security.Cryptography;
using System.Security.Principal;

internal static class AppIcon
{
    internal const string Base64 =
        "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"
        + "d3eZO3QzeW8BFcPllTN0Oj1MVlBe2GTq+msYjUeQ95Cti5itM0gxHfTu3WRnHFWofbTwJjz8qvNwCXCNfghMIHpMagMYQ20U11VG"
        + "CzX96y3X3X3j6d3D3dkvjVaPlrVjy5d2bHTVdwze0GaLKF8miWQ0/Xsm2tjxTAmso9uI95RLy9Rln3L7EjudLjYrcNUQ21tA3Zic"
        + "LnU1AlejGiRR70AVyXNUJPb8g4TpldQCO5N2ThQodo81hKEXj2ZCnSlmDrYPO5bvvvaCv27OPTi6vORc+F7XWKZrDkmtiI/ajNbX"
        + "2DBp1SwxIpMSkvzJ+ulSqgEbq5coc0/v4I1sr53DqKc/HFDtrJB/201sfOmrQaGuRF0dgE8VMYKvSvA+rJFAi+QJB0RxRvEWvAno"
        + "rkLT61XxqBEoDGVPGV1lmP3JY5evueVI/dnhyrWudKAwk+fcWRz6zCfe/enbOqsOWwuSzhlPaxCJPbv0jCQiaiY6S6ysCLHrSqp7"
        + "/4ajb3ojtQjSncOZDmZqgelvexmZ6VBfPIeZmsNXQ+rhFt52GW+eDw2KTjfa1E+4OGANLgNXGOpeRt3LcB2LzwTfJinUCL4w+JmM"
        + "an+HxTc+Z3jdtx/d+qv+maNVWYN6chHuyA6dvP/PP/fd5tMrFFtgKhrZ0pJEBoo26xaSNpFfx9cJdITQVFSPrK+y+9AJjr75tVy+"
        + "77PY2lFePcfM825l54//FHUVthrhRDDDDXwkpuMTj+BHjqwqmxTYeJ8VfNdQz+XIoZlwXVcGmCtDzAikDoHic8FNG3R5lqU7bual"
        + "r3r5kx/sn75lXNaB3lrL7b3DF7/wd1951uhDT9FdUbIBGCe4icyDSVQ4+mLLrjW2qtv9ioZUFT+0cfkUfuU0K3/3KW74kdegwIWv"
        + "P8aV3/kNcl8h6im3LmGzHFePsVP7wu9ubhMDsDG9Ak5AC0O1L2fx1bfyA//qrk/l2O377/3Y68/8jwexa2PMKLS9XM/glrvse/0L"
        + "+Y7b//n9f9J/6hXVyIVfsoaXTR04+Y2HH5vafe8TM71LSr4Dpgpgl1J+yipZIjYJcjQuTgawjHujElySXizjOq7NjQecfO8fhe+r"
        + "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"
        + "HDLp+NrZRf7yzpfKv7z2qVvvXD25w/6C8Gs32NptmR44fK+41YBbBdzgIvQXxIPzzhyAIYaeo+aXmF3rqrk5Tv4VM63TWqVg06WS"
        + "UV+1vlWIsE2i+xX7rd3hq6y/k/bPUYAaHdQa/7/0KNen52RNCxUBlmeTP89F5Ii2/P77/jQTmfG+l/8loLztnnew8kd86MoPIU5p"
        + "mwZUCBrY3DyFNA0SY+2z6QZN00XGjXBMHM41vPrR13B25xw0DSJC4xxN1+KauO9629A0DS7+bLsJ3aSLUQi7V9NOUJTbq4FbQZmc"
        + "PcWD927T0OJD4P3v+xVe3Dvk3rd8HS4I13/ixzl89mlLo1Uzt5arHt/MwDX45SF+sNx/mzlHg2dYHoLvSRuTnLygdk29c2wO8UhJ"
        + "MdUK+9X3Sdtwh2r+nULJWdNKrlb4QkG87T3Iouc3uxv88Wv/8R1f19zLf3jku9775OLam//Enz58mOsH7P+TD9l+hg5Y9aa5Ra2V"
        + "16SBzZbZG+9D7trijfc/xJtmr+WuyZQnbj/zzkF050p/QO+XSK85y6/EOmvhXdGfgDirY6B1PCJbbDBDVPn38y++65ndKzvu+oJu"
        + "d8nqyMOywfeB6VzRHppVg+tDbOoBklt6EQt8XPHPxGiNzXoVzaqtEannf20FtZyfowB3ODv51tq0S60whhWZ6CHaa6m0lphjnOLf"
        + "NmGNa6qBVhkCUnR01ukSCOpopJx37GWwyrAkDZOWNcWe707qHRd0QCIKyElIGmjDhEmzHTP4lJ32fub+OugSXa3YPn2eC/c8wmI4"
        + "ojm9Q9oCU4CN2cxq2hO5hpA3y5ydPs/01FnSHn8iYozeWK955wTnnEUAfKBnRT+srLBoGPDBYPuw8uwt5hw66G5tE26fxg+elQ/c"
        + "fulF5iu4dXtOoz3z/X2W86MIm9OYevr5vtnrfrBeiBrxgabm3Em7JK2SbKYRZeXPch5AFOAeJSUgZW2ZhFCIplYUAC52qM1GVAqX"
        + "CekfMuSQCr6qQh/YZ8mnusDr2aGB3dM0PKqn2NtwLB/aRvem9M/tIm2AwVnwvO2QjRY51dB9y5cx3H+OB9197///nv+Gt31G5z/y"
        + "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";

    internal static byte[] Bytes()
    {
        return Convert.FromBase64String(Base64);
    }

    internal static Icon Load()
    {
        using (var stream = new MemoryStream(Bytes()))
        {
            return new Icon(stream);
        }
    }
}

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
    private readonly LiveLabel biosHelp = new LiveLabel();
    private readonly Button biosRestart = new Button();
    internal Func<bool> confirmBiosRestart;
    internal Action startFirmwareRestart;
    private bool firmwareUefi;
    private string biosHelperPath;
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
        try { Icon = AppIcon.Load(); } catch (ArgumentException) { }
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
            AutoSize = true, ColumnCount = 1, RowCount = 3,
            Margin = new Padding(12, 8, 12, 4), Padding = new Padding(10, 6, 8, 6),
            BackColor = card, Tag = "card", Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right
        };
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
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
        biosHelp.AutoSize = true;
        biosHelp.AutoEllipsis = false;
        biosHelp.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        biosHelp.Margin = new Padding(0, 8, 0, 4);
        biosHelp.AccessibleDescription = "Memory speed, BIOS key, and EXPO or XMP steps.";
        biosHelp.SetText("Reading the BIOS and memory speed.", "Reading the BIOS and memory speed.", false);
        var biosButtons = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, Margin = new Padding(0, 4, 0, 0), Tag = "card"
        };
        biosButtons.Controls.Add(AddButton(biosRestart, "Restart into &BIOS", "Restart into BIOS",
            "Off until you confirm. On a UEFI PC, this restarts into the BIOS ten seconds after you say yes. It never runs by itself.",
            RestartIntoBios));
        biosRestart.Enabled = false;
        biosRestart.TabIndex = 16;
        var biosGuide = AddButton(new Button(), "BIOS ke&ys", "BIOS keys",
            "Opens the PC Ready Kit page that lists BIOS keys and their sources.",
            OpenBiosGuide);
        biosGuide.TabIndex = 17;
        biosButtons.Controls.Add(biosGuide);
        var biosBlock = new TableLayoutPanel {
            AutoSize = true, ColumnCount = 1, RowCount = 2, Margin = Padding.Empty, Tag = "card"
        };
        biosBlock.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        biosBlock.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        biosBlock.Controls.Add(biosHelp, 0, 0);
        biosBlock.Controls.Add(biosButtons, 0, 1);
        dashboard.Controls.Add(biosBlock, 0, 2);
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
        var shortcut = AddButton(new Button(), "Create &desktop shortcut", "Create desktop shortcut",
            "Off until you click it. Saves the PC Ready Kit icon in Local AppData and creates a Desktop shortcut to this program.",
            CreateDesktopShortcut);
        shortcut.TabIndex = 15;
        buttons.Controls.AddRange(new Control[] { start, report, review, undo, updates, controllers, grok, shortcut });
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
        biosHelp.MaximumSize = new Size(textWidth, 0);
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

    private void CreateDesktopShortcut()
    {
        try
        {
            var folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "PC Ready Kit");
            Directory.CreateDirectory(folder);
            var iconPath = Path.Combine(folder, "pc-ready-kit.ico");
            File.WriteAllBytes(iconPath, AppIcon.Bytes());
            var desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
            if (string.IsNullOrEmpty(desktop))
            {
                desktop = Environment.GetFolderPath(Environment.SpecialFolder.Desktop);
            }
            var linkPath = Path.Combine(desktop, "PC Ready Kit.lnk");
            var shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType == null) { throw new InvalidOperationException("Windows could not create a shortcut."); }
            var shell = Activator.CreateInstance(shellType);
            var link = shellType.InvokeMember("CreateShortcut", System.Reflection.BindingFlags.InvokeMethod, null, shell, new object[] { linkPath });
            var linkType = link.GetType();
            var flags = System.Reflection.BindingFlags.SetProperty;
            linkType.InvokeMember("TargetPath", flags, null, link, new object[] { batchPath });
            linkType.InvokeMember("WorkingDirectory", flags, null, link, new object[] { Path.GetDirectoryName(batchPath) });
            linkType.InvokeMember("IconLocation", flags, null, link, new object[] { iconPath + ",0" });
            linkType.InvokeMember("Description", flags, null, link, new object[] { "PC Ready Kit" });
            linkType.InvokeMember("Save", System.Reflection.BindingFlags.InvokeMethod, null, link, new object[0]);
            var message = "Desktop shortcut created. The icon file is in the PC Ready Kit folder in Local AppData.";
            status.SetText(message, message, true);
        }
        catch (Exception ex)
        {
            var message = "Could not create the desktop shortcut. " + ex.Message;
            status.SetText(message, message, true);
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
            biosHelperPath = Path.Combine(directory, "bios-helper.txt");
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
                    LoadBiosHelper();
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

    private void LoadBiosHelper()
    {
        try
        {
            if (string.IsNullOrEmpty(biosHelperPath) || !File.Exists(biosHelperPath)) { return; }
            var text = File.ReadAllText(biosHelperPath).Trim();
            if (text.Length == 0) { return; }
            firmwareUefi = text.IndexOf("Boot type: UEFI", StringComparison.Ordinal) >= 0;
            biosHelp.SetText(text, "RAM speed and BIOS. " + text, true);
            biosRestart.Enabled = firmwareUefi && !workerStarted;
            if (!firmwareUefi)
            {
                biosRestart.AccessibleDescription = "Unavailable because this PC is not using UEFI. Restart into BIOS is never automatic.";
            }
        }
        catch (IOException) { }
    }

    private void OpenBiosGuide()
    {
        OpenCommand("https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys", "");
    }

    private void RestartIntoBios()
    {
        if (!firmwareUefi && (confirmBiosRestart == null)) { return; }
        var allow = false;
        if (confirmBiosRestart != null) { allow = confirmBiosRestart(); }
        else
        {
            var answer = MessageBox.Show(
                "Save your work. This PC will restart in 10 seconds and open the BIOS. Nothing else is changed.",
                "Restart into BIOS",
                MessageBoxButtons.YesNo,
                MessageBoxIcon.Warning,
                MessageBoxDefaultButton.Button2);
            allow = answer == DialogResult.Yes;
        }
        if (!allow)
        {
            status.SetText("Restart into BIOS was not confirmed. The PC was not restarted.",
                "Restart into BIOS was not confirmed. The PC was not restarted.", true);
            return;
        }
        status.SetText("Restarting into BIOS in 10 seconds. Save your work now.",
            "Restarting into BIOS in 10 seconds. Save your work now.", true);
        if (startFirmwareRestart != null) { startFirmwareRestart(); return; }
        try
        {
            Process.Start(new ProcessStartInfo("shutdown.exe", "/r /fw /t 10") {
                UseShellExecute = false, CreateNoWindow = true
            });
        }
        catch (Exception ex)
        {
            status.SetText("Could not restart into BIOS. " + ex.Message,
                "Could not restart into BIOS. " + ex.Message, true);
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
                preview.Enabled = options.Enabled = sensors.Enabled = csv.Enabled = biosRestart.Enabled = false;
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
        biosRestart.Enabled = firmwareUefi && !workerStarted;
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
