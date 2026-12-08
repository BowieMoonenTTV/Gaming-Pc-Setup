param([string]$windowSource, [string]$bundleDigest)
$ErrorActionPreference = 'Stop'
# powershell.exe is not PerMonitorV2. Set DPI awareness before WinForms loads.
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class DpiStart {
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr value);
    [DllImport("shcore.dll")] static extern int SetProcessDpiAwareness(int awareness);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    public static void Enable() {
        try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return; } catch (Exception) {}
        try { if (SetProcessDpiAwareness(2) == 0) return; } catch (Exception) {}
        try { SetProcessDPIAware(); } catch (Exception) {}
    }
}
'@
[DpiStart]::Enable()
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
