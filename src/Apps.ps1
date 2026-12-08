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
