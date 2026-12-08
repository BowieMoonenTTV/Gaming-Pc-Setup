param([string]$windowSource, [string]$bundleDigest)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
try {
    Add-Type -AssemblyName System.Drawing
    $refs = 'System.dll','System.Core.dll','System.Drawing.dll','System.Windows.Forms.dll',
        (Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'Accessibility.dll')
    Add-Type -ReferencedAssemblies $refs -TypeDefinition $windowSource
    [SetupWindow]::Run($env:GAMING_PC_SETUP_FILE, $env:SETUP_POWERSHELL, $bundleDigest)
} catch {
    $log = Join-Path $env:TEMP 'pc-ready-kit-error.log'
    try { Add-Content -LiteralPath $log -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + [Environment]::NewLine + ($_ | Out-String)) } catch {}
    [System.Windows.Forms.MessageBox]::Show('PC Ready Kit hit a problem and stopped. The details were saved in pc-ready-kit-error.log in your temporary folder.', 'PC Ready Kit', 'OK', 'Error') | Out-Null
    exit 1
}
