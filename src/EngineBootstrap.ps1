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


