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
    [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'PC Ready Kit', 'OK', 'Error') | Out-Null
    exit 1
}
