# RAM speed and BIOS helper. Key wording is verified from the vendor page named on each guide.
# Unverified boot-menu keys are marked "commonly" and are not stated as fact.

function Get-MemoryChannelName($module) {
    $text = (([string]$module.BankLabel) + ' ' + ([string]$module.DeviceLocator)).ToUpperInvariant()
    if ($text -match 'CHANNEL\s*([A-H])') { return $Matches[1] }
    if ($text -match 'DIMM[\s_]*([A-H])') { return $Matches[1] }
    if ($text -match '\b([A-H])\d\b') { return $Matches[1] }
    return $null
}

function Get-BiosKeyGuide([string]$BoardMaker, [string]$BoardProduct, [string]$SystemMaker, [string]$SystemModel) {
    $board = ([string]$BoardMaker + ' ' + [string]$BoardProduct).ToUpperInvariant()
    $system = ([string]$SystemMaker + ' ' + [string]$SystemModel).ToUpperInvariant()
    $blob = $board + ' ' + $system
    $brand = 'Fallback'
    if ($blob -match 'SURFACE') { $brand = 'Microsoft' }
    elseif ($board -match 'ASUS') { $brand = 'ASUS' }
    elseif ($board -match 'MICRO-STAR|\bMSI\b') { $brand = 'MSI' }
    elseif ($board -match 'GIGABYTE|AORUS') { $brand = 'Gigabyte' }
    elseif ($board -match 'ASROCK') { $brand = 'ASRock' }
    elseif ($board -match 'BIOSTAR') { $brand = 'Biostar' }
    elseif ($board -match '\bEVGA\b') { $brand = 'EVGA' }
    elseif ($board -match '\bNZXT\b') { $brand = 'NZXT' }
    elseif ($system -match 'DELL|ALIENWARE') { $brand = 'Dell' }
    elseif ($system -match 'HEWLETT|\bHP\b|\bOMEN\b|COMPAQ') { $brand = 'HP' }
    elseif ($system -match 'LENOVO|LEGION') { $brand = 'Lenovo' }
    elseif ($system -match '\bACER\b|PREDATOR') { $brand = 'Acer' }
    elseif ($system -match 'CYBERPOWER|IBUYPOWER') { $brand = 'Prebuilt' }
    $guides = @{
        ASUS = @{
            Bios = 'Delete or F2'
            BiosHow = 'Restart, then tap Delete or F2 over and over as soon as the screen turns on.'
            Boot = 'Esc on an ASUS notebook. Inside an ASUS BIOS, F8 opens the boot menu.'
            BootCommon = $false
            Steps = 'In ASUS BIOS, open Ai Tweaker. Set Ai Overclock Tuner to DOCP, EXPO, or XMP when that choice is shown. Press F10 to save.'
            Source = 'https://www.asus.com/support/faq/1044236/'
            BootSource = 'https://www.asus.com/us/support/faq/1013017/'
        }
        MSI = @{
            Bios = 'Delete'
            BiosHow = 'Restart, then tap Delete over and over as soon as the screen turns on.'
            Boot = 'F11'
            BootCommon = $false
            Steps = 'In MSI BIOS, open the OC menu. Turn on A-XMP or EXPO. Press F10 to save.'
            Source = 'https://us.msi.com/support/technical_details/MB_BIOS_Entry'
            BootSource = 'https://www.msi.com/support/technical_details/MB_Boot_OS_Entry'
        }
        Gigabyte = @{
            Bios = 'Delete'
            BiosHow = 'Restart, then tap Delete over and over as soon as the screen turns on.'
            Boot = 'F12 on a Gigabyte notebook. On a Gigabyte motherboard the startup screen names the boot menu key. It is commonly F12.'
            BootCommon = $true
            Steps = 'In Gigabyte BIOS, open Tweaker and set Extreme Memory Profile (XMP) or EXPO. Press F10 to save.'
            Source = 'https://www.gigabyte.com/Support/Consumer/FAQ/81'
            BootSource = 'https://download.gigabyte.com/FileList/Manual/mb_manual_intel800-bios_e_v2.pdf'
        }
        ASRock = @{
            Bios = 'F2 or Delete'
            BiosHow = 'Restart, then tap F2 or Delete over and over as soon as the screen turns on.'
            Boot = 'F11'
            BootCommon = $false
            Steps = 'In ASRock BIOS, press F6 for Advanced mode, open OC Tweaker, and set the DRAM profile. Press F10 to save.'
            Source = 'https://www.asrock.com/support/qa/TSDQA-45.pdf'
            BootSource = 'https://www.asrock.com/support/qa/TSDQA-45.pdf'
        }
        Biostar = @{
            Bios = 'Delete'
            BiosHow = 'Restart, then tap Delete over and over as soon as the screen turns on.'
            Boot = 'F9'
            BootCommon = $false
            Steps = 'In Biostar BIOS, open the memory or OC page and enable the XMP or EXPO profile if it is listed. Save and exit.'
            Source = 'https://www.biostar.com.tw/app/en/support/faq_content.php?S_ID=468'
            BootSource = 'https://www.biostar.com.tw/app/en/support/faq_content.php?S_ID=468'
        }
        EVGA = @{
            Bios = 'Delete'
            BiosHow = 'Restart, then tap Delete over and over as soon as the screen turns on. Do not hold the key down.'
            Boot = 'Not listed in the EVGA guide we checked. Read the first screen.'
            BootCommon = $true
            Steps = 'In EVGA BIOS, open the Memory page and enable the XMP or EXPO profile if it is listed. Save and exit.'
            Source = 'https://www.evga.com/support/faq/FAQdetails.aspx?faqid=59608'
            BootSource = 'https://www.evga.com/support/faq/FAQdetails.aspx?faqid=59608'
        }
        NZXT = @{
            Bios = 'F2 or Delete'
            BiosHow = 'Restart, then tap F2 or Delete over and over as soon as the NZXT screen turns on.'
            Boot = 'Not listed in the NZXT guide we checked. Read the first screen.'
            BootCommon = $true
            Steps = 'In NZXT BIOS, open the memory or OC page and enable EXPO or XMP if it is listed. Save and exit.'
            Source = 'https://support.nzxt.com/hc/en-us/articles/11652846587803-Updating-your-NZXT-Motherboard-BIOS'
            BootSource = 'https://support.nzxt.com/hc/en-us/articles/11652846587803-Updating-your-NZXT-Motherboard-BIOS'
        }
        Dell = @{
            Bios = 'F2'
            BiosHow = 'Restart, then tap F2 over and over as soon as the Dell logo turns on. Tap. Do not hold the key.'
            Boot = 'F12'
            BootCommon = $false
            Steps = 'Dell BIOS does not use the enthusiast EXPO menu. If a memory profile is offered, it is under the performance or memory settings. Save and exit.'
            Source = 'https://www.dell.com/support/kbdoc/en-us/000126121/access-uefi-bios-system-setup-from-windows-on-your-dell-system'
            BootSource = 'https://www.dell.com/support/kbdoc/en-us/000126121/access-uefi-bios-system-setup-from-windows-on-your-dell-system'
        }
        HP = @{
            Bios = 'Esc, then F10'
            BiosHow = 'Restart, then tap Esc over and over until the Startup Menu opens. Then press F10 for BIOS setup.'
            Boot = 'Esc, then F9'
            BootCommon = $false
            Steps = 'HP BIOS does not use the enthusiast EXPO menu. If a memory profile is offered, look under advanced system settings. Save and exit.'
            Source = 'https://support.hp.com/us-en/document/ish_3900499-3190557-16'
            BootSource = 'https://h10032.www1.hp.com/ctg/Manual/c01738687.pdf'
        }
        Lenovo = @{
            Bios = 'F2 on IdeaPad, or F1 on ThinkPad and ThinkCentre'
            BiosHow = 'Restart, then tap F2 over and over on an IdeaPad, or F1 on a ThinkPad, ThinkCentre, or ThinkStation, as soon as the screen turns on. Some IdeaPad models also have a Novo button.'
            Boot = 'F12'
            BootCommon = $false
            Steps = 'Lenovo BIOS does not use the enthusiast EXPO menu. If a memory profile is offered, it is under configuration. Save and exit.'
            Source = 'https://support.lenovo.com/us/en/solutions/ht500216'
            BootSource = 'https://support.lenovo.com/us/en/solutions/ht117672'
        }
        Acer = @{
            Bios = 'F2 on a notebook, Delete on a desktop'
            BiosHow = 'Restart, then tap F2 on a notebook, or Delete on a desktop, over and over as soon as the screen turns on.'
            Boot = 'Commonly F12. The Acer article we checked does not name the boot menu key.'
            BootCommon = $true
            Steps = 'In Acer BIOS, look for a memory profile if the board offers one. Press F10 to save. Press F9 for defaults if you need to undo a change.'
            Source = 'https://community.acer.com/en/kb/articles/86-how-to-enter-the-bios-setup'
            BootSource = 'https://community.acer.com/en/kb/articles/86-how-to-enter-the-bios-setup'
        }
        Microsoft = @{
            Bios = 'Volume up and power'
            BiosHow = 'Shut the Surface down. Hold the volume-up button, press and release power, and keep holding volume up until the UEFI screen appears.'
            Boot = 'Surface has no function-key boot menu. Use the UEFI boot settings, or hold volume up and press power.'
            BootCommon = $false
            Steps = 'Surface UEFI does not offer EXPO or XMP. Memory speed is fixed by the device.'
            Source = 'https://support.microsoft.com/en-us/surface/how-to-use-surface-uefi'
            BootSource = 'https://support.microsoft.com/en-us/surface/how-to-use-surface-uefi'
        }
        Prebuilt = @{
            Bios = 'Use the motherboard brand'
            BiosHow = 'CyberPowerPC and iBUYPOWER use the motherboard maker BIOS. The board name was not recognized, so the key is commonly Delete.'
            Boot = 'Commonly F11 or F12. Check the first screen.'
            BootCommon = $true
            Steps = 'Find the motherboard brand on the board or in this report, then follow that brand. EXPO and XMP live in that BIOS, not in a CyberPowerPC or iBUYPOWER menu.'
            Source = 'https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys'
            BootSource = 'https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys'
        }
        Fallback = @{
            Bios = 'Commonly Delete'
            BiosHow = 'The BIOS key for this brand was not verified. It is commonly Delete. Restart, then tap Delete over and over as soon as the screen turns on. The first screen often prints the real key.'
            Boot = 'Commonly F8, F11, or F12. Read the first screen.'
            BootCommon = $true
            Steps = 'If the BIOS offers EXPO or XMP, turn on that memory profile and save. If you do not see it, leave the memory on automatic.'
            Source = 'https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys'
            BootSource = 'https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys'
        }
    }
    $guide = $guides[$brand]
    [pscustomobject]@{
        Brand = $brand
        BiosKey = $guide.Bios
        BiosHow = $guide.BiosHow
        BootKey = $guide.Boot
        BootCommon = [bool]$guide.BootCommon
        Steps = $guide.Steps
        Source = $guide.Source
        BootSource = $guide.BootSource
    }
}

function Get-RamBiosLines($BoardMaker, $BoardModel, $BiosVendor, $BiosVersion, $Firmware, $CpuName, $Modules, $SystemMaker, $SystemModel) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('RAM speed and BIOS')
    $firmware = if ($Firmware) { [string]$Firmware } else { 'Unknown' }
    $lines.Add('Boot type: ' + $firmware)
    $boardName = (([string]$BoardMaker).Trim() + ' ' + ([string]$BoardModel).Trim()).Trim()
    if (-not $boardName) { $boardName = 'not reported' }
    $lines.Add('Motherboard: ' + $boardName)
    $biosName = (([string]$BiosVendor).Trim() + ' ' + ([string]$BiosVersion).Trim()).Trim()
    if (-not $biosName) { $biosName = 'not reported' }
    $lines.Add('BIOS: ' + $biosName)
    $items = @($Modules | Where-Object { $_ })
    $channels = New-Object System.Collections.Generic.List[string]
    $slowRated = 0
    $slowRunning = 0
    foreach ($module in $items) {
        $slot = ([string]$module.DeviceLocator).Trim()
        if (-not $slot) { $slot = 'slot not named' }
        $part = ([string]$module.PartNumber).Trim()
        if (-not $part) { $part = 'part number not reported' }
        $gb = 0.0
        $capacity = 0L
        if ([long]::TryParse([string]$module.Capacity, [ref]$capacity) -and $capacity -gt 0) { $gb = [Math]::Round($capacity / 1GB, 1) }
        $rated = 0
        $running = 0
        [void][int]::TryParse([string]$module.Speed, [ref]$rated)
        [void][int]::TryParse([string]$module.ConfiguredClockSpeed, [ref]$running)
        $ratedText = if ($rated -gt 0) { [string]$rated } else { 'not reported' }
        $runningText = if ($running -gt 0) { [string]$running } else { 'not reported' }
        $sizeText = if ($gb -gt 0) { ('{0:N1} GB' -f $gb) } else { 'size not reported' }
        $lines.Add("Stick $slot, part $part, $sizeText, rated $ratedText, running $runningText.")
        if ($rated -gt 0 -and $running -gt 0 -and $running -lt $rated -and $slowRated -eq 0) {
            $slowRated = $rated
            $slowRunning = $running
        }
        $channel = Get-MemoryChannelName $module
        if ($channel -and -not $channels.Contains($channel)) { $channels.Add($channel) }
    }
    $channelText = if ($channels.Count -gt 0) { [string]$channels.Count } else { 'not reported' }
    $lines.Add("Memory modules: $($items.Count). Channels seen: $channelText.")
    if ($items.Count -eq 1) {
        $lines.Add('One memory module is installed. Add a matching stick for dual channel.')
    } elseif ($channels.Count -eq 1) {
        $lines.Add('These modules are in one channel. Add a matching stick for dual channel.')
    }
    if ($slowRated -gt 0) {
        $lines.Add("Your RAM is rated $slowRated but running at $slowRunning. Turning on EXPO (AMD) or XMP (Intel) in the BIOS usually fixes this.")
    }
    $guide = Get-BiosKeyGuide $BoardMaker $BoardModel $SystemMaker $SystemModel
    $lines.Add('BIOS key: ' + $guide.BiosHow)
    if ($guide.BootCommon) { $lines.Add('Boot menu: ' + $guide.BootKey) }
    else { $lines.Add('Boot menu key: ' + $guide.BootKey) }
    $lines.Add($guide.Steps)
    $lines.Add('The first restart after you turn on EXPO or XMP can take a minute while the memory trains. Leave the PC on. If it does not start, turn it off, clear CMOS or load BIOS defaults, and it will boot at a safe speed.')
    $lines.Add('Source: ' + $guide.Source)
    return @($lines)
}

function Get-LiveRamBiosLines {
    $board = $null
    $bios = $null
    $pc = $null
    try { $board = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue | Select-Object -First 1 } catch {}
    try { $bios = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1 } catch {}
    try { $pc = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1 } catch {}
    $cpu = ''
    try { $cpu = @(Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) -join ' / ' } catch {}
    $modules = @()
    try { $modules = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue) } catch {}
    $firmware = 'Unknown'
    try {
        $kind = [int](Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name PEFirmwareType -ErrorAction Stop).PEFirmwareType
        if ($kind -eq 2) { $firmware = 'UEFI' }
        elseif ($kind -eq 1) { $firmware = 'Legacy BIOS' }
    } catch {}
    Get-RamBiosLines $board.Manufacturer $board.Product $bios.Manufacturer $bios.SMBIOSBIOSVersion $firmware $cpu $modules $pc.Manufacturer $pc.Model
}
