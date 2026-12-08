function Get-RestorePointSkipReason([string]$detail) {
    $text = [string]$detail
    if ($text -match '1440|24 hours|already been created|frequency|once every') {
        return 'Windows allows about one restore point every 24 hours.'
    }
    if ($text -match 'disabled|not enabled|System Protection|protection is off|service is not|not running|80070422|80042302|unavailable') {
        return 'System Protection is off or System Restore is unavailable.'
    }
    return 'Windows could not create a restore point.'
}

function New-SetupRestorePoint {
    $type = if ($runMode -eq 'install-drivers') { 'DEVICE_DRIVER_INSTALL' }
        elseif ($runMode -in @('apps','utilities','hardware-vlc','hwinfo')) { 'APPLICATION_INSTALL' }
        else { 'MODIFY_SETTINGS' }
    $description = "Gaming PC Setup before $runMode"
    if ($description.Length -gt 64) { $description = $description.Substring(0, 64) }
    $warnings = $null
    $created = $false
    $failure = ''
    try {
        # Confirm is forced off so a non-interactive setup does not wait on a prompt.
        Checkpoint-Computer -Description $description -RestorePointType $type -Confirm:$false `
            -WarningVariable warnings -WarningAction SilentlyContinue -ErrorAction Stop
        $created = $true
    } catch {
        $failure = $_.Exception.Message
    }
    $detail = (@($warnings | ForEach-Object { "$_" }) + @($failure) | Where-Object { $_ }) -join ' '
    $detail = $detail.Trim()
    if ($created -and -not $detail) {
        $message = "Created a system restore point before changing this PC ($runMode)."
    } else {
        $reason = Get-RestorePointSkipReason $detail
        $message = "No system restore point was created. $reason Setup will continue."
        if ($detail) { $message = "$message $detail" }
    }
    Write-Host $message
    Report $message
}
