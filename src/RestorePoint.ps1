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
