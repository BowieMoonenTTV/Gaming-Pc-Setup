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
