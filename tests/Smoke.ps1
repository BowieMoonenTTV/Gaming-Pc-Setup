param([string]$MatrixReport)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$batch = Join-Path $root 'gaming-pc-setup-universal.bat'
$bundle = [IO.File]::ReadAllText($batch)
$withoutHeader = ($bundle -split '(?m)^:SETUP_ENGINE\r?$',2)[1]
$engine, $guiAndSource = $withoutHeader -split '(?m)^:SETUP_GUI\r?$',2
$gui, $source = $guiAndSource -split '(?m)^:WINDOW_SOURCE\r?$',2
foreach ($script in @($engine,$gui)) { [void][scriptblock]::Create($script) }

Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$testSource = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'WindowSmoke.cs') -Raw
Add-Type -ReferencedAssemblies 'System.dll','System.Core.dll','System.Drawing.dll','System.Windows.Forms.dll' -TypeDefinition ($source + $testSource)
$powershell = Join-Path $PSHOME 'powershell.exe'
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
Write-Host 'Catalog selection, Run labels and synthetic HWiNFO samples passed.'

$os = Get-CimInstance Win32_OperatingSystem
$arch = $env:PROCESSOR_ARCHITECTURE
$matrix = @(
    "Windows CI passed on $($os.Caption), build $($os.BuildNumber), $arch GitHub-hosted VM."
    'The smoke test covered packaged hardware scan and privacy preview, registry apply/undo on temporary test keys, Run labels, app selection and HWiNFO sample decoding.'
)
$matrix | Write-Host
if ($MatrixReport) { Set-Content -LiteralPath $MatrixReport -Value $matrix -Encoding UTF8 }
