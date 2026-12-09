param([string]$MatrixReport)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$batch = Join-Path $root 'pc-ready-kit.bat'
$bundle = [IO.File]::ReadAllText($batch)
$withoutHeader = ($bundle -split '(?m)^:SETUP_ENGINE\r?$',2)[1]
$engine, $guiAndSource = $withoutHeader -split '(?m)^:SETUP_GUI\r?$',2
$gui, $source = $guiAndSource -split '(?m)^:WINDOW_SOURCE\r?$',2
foreach ($script in @($engine,$gui)) { [void][scriptblock]::Create($script) }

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
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$testSource = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'WindowSmoke.cs') -Raw
$refs = 'System.dll','System.Core.dll','System.Drawing.dll','System.Windows.Forms.dll',
    (Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'Accessibility.dll')
Add-Type -ReferencedAssemblies $refs -TypeDefinition ($source + $testSource)
$powershell = Join-Path $PSHOME 'powershell.exe'
$layout = if ($env:RUNNER_TEMP) { Join-Path $env:RUNNER_TEMP 'layout-shots' } else { Join-Path $env:TEMP 'pc-ready-layout-shots' }
New-Item -ItemType Directory -Force -Path $layout | Out-Null
$env:PC_READY_LAYOUT_DIR = $layout
[WindowSmoke]::Check($batch,$powershell,'')

$selection = [Collections.Generic.Dictionary[string,string]]::new()
foreach ($mode in @('overview','hardware','preview')) {
    $folder = [WindowSmoke]::MakeRunFolder($false)
    try {
        $null = [WindowSmoke]::RunWorker($batch,$powershell,$mode,$folder,$selection,0)
        $file = if ($mode -eq 'overview') { 'overview.txt' } else { 'report.txt' }
        $output = Get-Content -LiteralPath (Join-Path $folder $file) -Raw
        $expected = switch ($mode) {
            'overview' { '(?m)^CPU\s+\S' }
            'hardware' { 'Installed driver inventory' }
            'preview' { 'Preview only' }
        }
        if ($output -notmatch $expected) { throw "Incomplete $mode report." }
        if (Test-Path -LiteralPath (Join-Path $folder 'undo-privacy.reg')) { throw "$mode created an undo file." }
        Write-Host "Packaged worker passed $mode."
    } finally {
        Remove-Item -LiteralPath $folder -Recurse -Force
    }
}

# Exercise the real settings apply and rollback code against disposable registry
# entries under both hives. Import the backup through the packaged admin worker.
$fixture = [Guid]::NewGuid().ToString('N')
$paths = "HKCU:\SOFTWARE\GamingPcSetupSmoke-$fixture","HKLM:\SOFTWARE\GamingPcSetupSmoke-$fixture"
$folder = [WindowSmoke]::MakeRunFolder($false)
$undo = Join-Path $folder 'undo-privacy.reg'
$elevatedFolder = [WindowSmoke]::MakeRunFolder($true)
function Report($value) {}
function Record-Issue([string]$message) { throw $message }
. (Join-Path $root 'src\WindowsPreferences.ps1')
function Get-WindowsPreferences {
    New-Preference 'Existing registry value' $paths[0] 'Sample' 29
    New-Preference 'New registry value' $paths[1] 'Sample' 23
}
try {
    foreach ($path in $paths) { $null = New-Item -Path $path -Force }
    $null = New-ItemProperty -LiteralPath $paths[0] -Name 'Sample' -Value 13 -PropertyType DWord
    Set-WindowsPrivacy -Preview
    if ((Get-Item -LiteralPath $paths[0]).GetValue('Sample') -ne 13 -or
        $null -ne (Get-Item -LiteralPath $paths[1]).GetValue('Sample') -or (Test-Path -LiteralPath $undo)) {
        throw 'Privacy preview modified the fixture.'
    }
    Set-WindowsPrivacy
    if ((Get-Item -LiteralPath $paths[0]).GetValue('Sample') -ne 29 -or
        (Get-Item -LiteralPath $paths[1]).GetValue('Sample') -ne 23) { throw 'Privacy apply did not set fixture values.' }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $digest = [Convert]::ToBase64String($sha.ComputeHash([IO.File]::ReadAllBytes($undo))) }
    finally { $sha.Dispose() }
    $selection['GAMING_PC_UNDO_PATH'] = $undo
    $selection['GAMING_PC_UNDO_DIGEST'] = $digest
    $log = [WindowSmoke]::RunWorker($batch,$powershell,'undo',$elevatedFolder,$selection,0)
    if ($log -notmatch '100%.*Final report') { throw 'The elevated worker did not emit completion progress.' }
    if ((Get-Item -LiteralPath $paths[0]).GetValue('Sample') -ne 13 -or
        $null -ne (Get-Item -LiteralPath $paths[1]).GetValue('Sample')) { throw 'Undo did not restore the original state.' }
    Write-Host 'Privacy preview, apply and packaged undo passed on disposable registry entries.'
} finally {
    foreach ($path in ($paths + @($folder,$elevatedFolder))) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
    }
}

# Verify the app selection layer with an installer stub so CI makes zero installs.
. (Join-Path $root 'src\Apps.ps1')
function Install-Apps([string[]]$ids) { $script:observed = $ids }
$env:GAMING_PC_SELECTED_APPS = 'Mozilla.Firefox;Valve.Steam;9PGW18NPBZV5;Mozilla.Firefox'
Install-SelectedApps
if (($observed -join ';') -cne 'Valve.Steam;9PGW18NPBZV5;Mozilla.Firefox') { throw 'App selection did not match the requested catalog entries.' }
$env:GAMING_PC_SELECTED_APPS = 'Outside.Catalog'
try {
    Install-SelectedApps
    throw 'Unexpected acceptance of a non-catalog app.'
} catch {
    if ($_.Exception.Message -ne 'Choose one or more apps from the setup catalog.') { throw }
}
Remove-Item Env:GAMING_PC_SELECTED_APPS
$env:GAMING_PC_SELECTED_APPS = 'NVAccess.NVDA;Bitwarden.Bitwarden;Tailscale.Tailscale'
Install-SelectedApps
if (($observed -join ';') -cne 'Bitwarden.Bitwarden;Tailscale.Tailscale;NVAccess.NVDA') {
    throw "Optional apps were not kept in catalog order: $($observed -join ';')"
}
$env:GAMING_PC_SELECTED_APPS = 'Piriform.Speccy'
try {
    Install-SelectedApps
    throw 'Speccy must not be a WinGet catalog app.'
} catch {
    if ($_.Exception.Message -ne 'Choose one or more apps from the setup catalog.') { throw }
}
Remove-Item Env:GAMING_PC_SELECTED_APPS
$modes = Get-Content -LiteralPath (Join-Path $root 'src\RunModes.ps1') -Raw
if ($modes -match 'NVAccess\.NVDA') { throw 'NVDA must stay opt-in and must not be installed by a setup mode.' }
if ($modes -match 'Piriform\.Speccy') { throw 'Speccy must not be installed by a setup mode.' }
if (-not (Test-WinGetSuccess 1 'No applicable upgrade found. The package does not apply to your system.')) {
    throw 'A no-applicable WinGet result must not be an error.'
}
if (Test-WinGetSuccess 5 'Install failed.') { throw 'A real WinGet failure was accepted.' }
function Assert-RestorePointMode([string]$name, [bool]$expected) {
    $match = [regex]::Match($modes, "(?ms)^    '$([regex]::Escape($name))' \{.*?\r?\n    \}")
    if (-not $match.Success) { throw "Could not find mode $name." }
    $has = $match.Value -match '\$restorePointStep'
    if ($has -ne $expected) { throw "Mode $name restore point is $has, expected $expected." }
}
foreach ($name in @('full','privacy','apps','utilities','hardware-vlc','hwinfo','repair','install-drivers')) {
    Assert-RestorePointMode $name $true
}
foreach ($name in @('overview','hardware','drivers','preview','undo')) {
    Assert-RestorePointMode $name $false
}
if ($engine -notmatch "runMode = 'hardware'") { throw 'A missing mode should fall back to a hardware scan.' }
if ($engine -match "runMode = 'full'") { throw 'The engine must not default to Full PC setup.' }
if ($bundle -notmatch 'set "GAMING_PC_SETUP_MODE=hardware"') { throw 'Console mode should default to hardware.' }
if ($bundle -notmatch "runMode -eq 'full'") { throw 'Console full setup should still be able to open Windows Update.' }
Write-Host 'Catalog selection, opt-in apps, restore-point coverage and console default passed.'

. (Join-Path $root 'src\RestorePoint.ps1')
if (Test-CheckpointSupportsConfirm ([pscustomobject]@{ Parameters = @{} })) { throw 'Confirm must be omitted when unsupported.' }
if (-not (Test-CheckpointSupportsConfirm ([pscustomobject]@{ Parameters = @{ Confirm = 'present' } }))) {
    throw 'Confirm support was not detected.'
}
. (Join-Path $root 'src\HardwareInventory.ps1')
. (Join-Path $root 'src\RamBios.ps1')
if ((Get-PartRatedSpeed 'CMH64GX5M2D5600Z40') -ne 5600) { throw 'Could not read the rated speed from the part number.' }
if ($null -ne (Get-PartRatedSpeed 'not-a-speed')) { throw 'An unknown part number should not invent a rated speed.' }
$memoryNote = (Get-MemoryNotes @([pscustomobject]@{ PartNumber = 'CMH64GX5M2D5600Z40'; ConfiguredClockSpeed = 4800 })) -join ' '
if ($memoryNote -notmatch 'Dual-channel' -or $memoryNote -notmatch 'EXPO or XMP') { throw $memoryNote }
$asusGuide = Get-BiosKeyGuide 'ASUSTeK COMPUTER INC.' 'ROG STRIX B650-A GAMING WIFI' 'ASUS' 'Desktop'
if ($asusGuide.Brand -ne 'ASUS' -or $asusGuide.BiosKey -notmatch 'Delete' -or $asusGuide.BootCommon) { throw "ASUS BIOS guide was $($asusGuide.BiosKey)" }
$dellGuide = Get-BiosKeyGuide 'Dell Inc.' '0ABC123' 'Alienware' 'Aurora'
if ($dellGuide.Brand -ne 'Dell' -or $dellGuide.BiosKey -ne 'F2' -or $dellGuide.BootKey -ne 'F12') { throw "Dell BIOS guide was $($dellGuide.BiosKey) / $($dellGuide.BootKey)" }
$fallbackGuide = Get-BiosKeyGuide 'Custom Boards' 'X1' 'Homebuilt' 'PC'
if ($fallbackGuide.Brand -ne 'Fallback' -or $fallbackGuide.BiosHow -notmatch 'commonly') { throw $fallbackGuide.BiosHow }
$prebuilt = Get-BiosKeyGuide 'Unknown OEM' 'MB-1' 'CyberPowerPC' 'Gamer'
if ($prebuilt.Brand -ne 'Prebuilt') { throw "CyberPower should follow the board brand, got $($prebuilt.Brand)" }
$boardFirst = Get-BiosKeyGuide 'Micro-Star' 'MAG B650' 'iBUYPOWER' 'Gaming'
if ($boardFirst.Brand -ne 'MSI') { throw "A known board should win over the PC maker, got $($boardFirst.Brand)" }
$slowStick = [pscustomobject]@{ DeviceLocator = 'DIMM_A1'; BankLabel = 'P0 CHANNEL A'; PartNumber = 'CMH64GX5M2D5600Z40'; Capacity = 32GB; Speed = 5600; ConfiguredClockSpeed = 4800 }
$ramLines = @(Get-RamBiosLines 'ASUSTeK' 'B650' 'American Megatrends' '1.0' 'UEFI' 'AMD Ryzen 7 7800X3D' @($slowStick) 'ASUS' 'Desktop') -join "`n"
if ($ramLines -notmatch 'Your RAM is rated 5600 but running at 4800') { throw $ramLines }
if ($ramLines -notmatch 'Add a matching stick for dual channel') { throw $ramLines }
if ($ramLines -notmatch 'Boot type: UEFI') { throw $ramLines }
if ($ramLines -notmatch 'memory trains') { throw $ramLines }
$driverLines = Get-DriverReportLines @(
    [pscustomobject]@{ DeviceName = 'LIGHTSPEED Receiver'; DeviceClass = ''; DriverProviderName = ''; DriverVersion = ''; DriverDate = $null; IsSigned = $null }
    [pscustomobject]@{ DeviceName = 'LIGHTSPEED Receiver'; DeviceClass = 'USB'; DriverProviderName = 'Logitech'; DriverVersion = '1.2.3'; DriverDate = '2024-01-01'; IsSigned = $true }
    [pscustomobject]@{ DeviceName = 'RtkFilter0'; DeviceClass = ''; DriverProviderName = ''; DriverVersion = ''; DriverDate = $null; IsSigned = $null }
)
$driverText = $driverLines -join "`n"
if ($driverText -notmatch 'Total drivers: 1' -or $driverText -match 'RtkFilter0' -or $driverText -notmatch '6/20/2006') {
    throw "Driver summary was wrong. $driverText"
}
$passive = Test-DefenderPassiveNote ([pscustomobject]@{ AMRunningMode = 'Passive'; RealTimeProtectionEnabled = $false })
if ($passive -notmatch 'passive mode') { throw 'Defender passive mode should be a note.' }
if (Test-DefenderPassiveNote ([pscustomobject]@{ AMRunningMode = 'Normal'; RealTimeProtectionEnabled = $true })) {
    throw 'Normal Defender status should not add a note.'
}
Remove-Item Env:GAMING_PC_SPECCY -ErrorAction SilentlyContinue
function Invoke-WebRequest { throw 'Speccy was downloaded.' }
function Start-Process { throw 'Speccy was launched.' }
Install-OptionalSpeccy
$restoreRoot = Join-Path ([IO.Path]::GetTempPath()) ('gaming-pc-restore-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $restoreRoot | Out-Null
$script:report = Join-Path $restoreRoot 'report.txt'
function Report($value) { Add-Content -LiteralPath $script:report -Value ($value | Out-String -Width 220) }
$runMode = 'privacy'
$script:recorded = New-Object System.Collections.Generic.List[string]
function Record-Issue([string]$message) { $script:recorded.Add($message); Report "Needs attention - $message" }
function Add-Note([string]$message) { Report "Note - $message" }
try {
    function Checkpoint-Computer {
        param($Description, $RestorePointType, $Confirm, $WarningVariable, $WarningAction, $ErrorAction)
        throw 'The System Restore service is disabled.'
    }
    Set-Content -LiteralPath $script:report -Value ''
    New-SetupRestorePoint
    $text = Get-Content -LiteralPath $script:report -Raw
    if ($text -notmatch 'System Protection is off' -or $text -notmatch 'Setup will continue' -or $script:recorded.Count -lt 1) {
        throw "Expected a counted System Protection skip. $text"
    }

    function Checkpoint-Computer {
        param($Description, $RestorePointType, $Confirm, $WarningVariable, $WarningAction, $ErrorAction)
        throw 'A new system restore point cannot be created because one has already been created within the past 1440 minutes. The default value is 1440 (24 hours).'
    }
    Set-Content -LiteralPath $script:report -Value ''
    New-SetupRestorePoint
    $text = Get-Content -LiteralPath $script:report -Raw
    if ($text -notmatch '24 hours' -or $text -match 'Created a system restore point') {
        throw "Expected the 24-hour limit to be logged without claiming success. $text"
    }

    function Checkpoint-Computer {
        param($Description, $RestorePointType, $Confirm, $WarningVariable, $WarningAction, $ErrorAction)
        throw 'Disk full while writing the restore point.'
    }
    Set-Content -LiteralPath $script:report -Value ''
    New-SetupRestorePoint
    $text = Get-Content -LiteralPath $script:report -Raw
    if ($text -notmatch 'Setup will continue') { throw "An unexpected restore error should not stop setup. $text" }

    $script:checkpointCalls = 0
    function Checkpoint-Computer {
        param($Description, $RestorePointType, $Confirm, $WarningVariable, $WarningAction, $ErrorAction)
        $script:checkpointCalls++
        if ($Description -notmatch 'privacy') { throw "Unexpected restore description: $Description" }
        if ($RestorePointType -ne 'MODIFY_SETTINGS') { throw "Unexpected restore type: $RestorePointType" }
    }
    Set-Content -LiteralPath $script:report -Value ''
    New-SetupRestorePoint
    $text = Get-Content -LiteralPath $script:report -Raw
    if ($script:checkpointCalls -ne 1 -or $text -notmatch 'Created a system restore point') {
        throw "Expected one restore point. $text"
    }
    Write-Host 'Restore point skip, limit and success handling passed.'
} finally {
    Remove-Item -LiteralPath $restoreRoot -Recurse -Force -ErrorAction SilentlyContinue
}

$os = Get-CimInstance Win32_OperatingSystem
$arch = $env:PROCESSOR_ARCHITECTURE
$matrix = @(
    "Windows CI passed on $($os.Caption), build $($os.BuildNumber), $arch GitHub-hosted VM."
    'The smoke test covered packaged hardware scan and privacy preview, registry apply/undo on temporary test keys, Run labels, app selection including opt-in Speccy, Bitwarden, Tailscale and NVDA, restore-point skip and success handling, the console hardware default, window font, high contrast, accessible names and HWiNFO sample decoding.'
)
$matrix | Write-Host
if ($MatrixReport) { Set-Content -LiteralPath $MatrixReport -Value $matrix -Encoding UTF8 }
