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
        'VideoLAN.VLC', '7zip.7zip', 'REALiX.HWiNFO', 'Piriform.Speccy',
        'Bitwarden.Bitwarden', 'Tailscale.Tailscale', 'NVAccess.NVDA'
    )
    $requested = @($env:GAMING_PC_SELECTED_APPS -split ';' | Where-Object { $_ })
    if (-not $requested.Count -or @($requested | Where-Object { $_ -notin $catalog }).Count) {
        throw 'Choose one or more apps from the setup catalog.'
    }
    $selected = @($catalog | Where-Object { $_ -in $requested })
    Install-Apps $selected
}
