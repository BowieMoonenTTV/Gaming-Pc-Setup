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
