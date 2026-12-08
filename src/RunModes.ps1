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
