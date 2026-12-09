$deviceInventory = @{ Items = $null }

function Get-PresentDevices {
    if ($null -eq $deviceInventory.Items) {
        $deviceInventory.Items = @(Get-CimInstance Win32_PnPEntity -Filter 'Present = TRUE')
    }
    $deviceInventory.Items
}

function Invoke-InventoryChecks($checks) {
    foreach ($check in $checks) {
        Report "--- $($check.Name) ---"
        try { & ($check.Run) } catch { Record-Issue "$($check.Name) - $($_.Exception.Message)" }
    }
}

function Get-PartRatedSpeed([string]$PartNumber) {
    if ([string]::IsNullOrWhiteSpace($PartNumber)) { return $null }
    $text = $PartNumber.Trim()
    $found = New-Object System.Collections.Generic.List[int]
    foreach ($match in [regex]::Matches($text, '[A-Za-z](2[4-9]\d{2}|[3-8]\d{3})(?!\d)')) {
        $speed = [int]$match.Groups[1].Value
        if ($speed % 100 -eq 0) { $found.Add($speed) }
    }
    foreach ($match in [regex]::Matches($text, '-(2[4-9]\d{2}|[3-8]\d{3})[A-Za-z]')) {
        $speed = [int]$match.Groups[1].Value
        if ($speed % 100 -eq 0) { $found.Add($speed) }
    }
    $unique = @($found | Sort-Object -Unique)
    if ($unique.Count -ne 1) { return $null }
    return $unique[0]
}

function Get-MemoryNotes($modules) {
    $items = @($modules | Where-Object { $_ })
    $notes = New-Object System.Collections.Generic.List[string]
    if ($items.Count -eq 1) {
        $notes.Add('One memory module is installed. Dual-channel mode needs two matching modules.')
    }
    $compared = @()
    foreach ($module in $items) {
        $rated = Get-PartRatedSpeed ([string]$module.PartNumber)
        $configured = 0
        if (-not [int]::TryParse([string]$module.ConfiguredClockSpeed, [ref]$configured)) { return @($notes) }
        if (-not $rated -or $configured -le 0) { return @($notes) }
        $compared += [pscustomobject]@{ Part = ([string]$module.PartNumber).Trim(); Rated = $rated; Configured = $configured }
    }
    $slow = @($compared | Where-Object { $_.Configured -lt $_.Rated })
    if ($slow.Count -gt 0) {
        $detail = ($slow | ForEach-Object { 'It is rated {0} and running at {1}.' -f $_.Rated, $_.Configured }) -join ' '
        $notes.Add('This memory is running slower than the part number. ' + $detail)
        $notes.Add('EXPO or XMP may be off in BIOS.')
    }
    return @($notes)
}

function Test-DefenderPassiveNote($status) {
    if ($null -eq $status) { return $null }
    $realtime = $false
    if ($null -ne $status.RealTimeProtectionEnabled) { $realtime = [bool]$status.RealTimeProtectionEnabled }
    if ([string]$status.AMRunningMode -eq 'Passive' -and -not $realtime) {
        return 'Defender is in passive mode, another antivirus such as Malwarebytes appears to be primary. Make sure its real-time protection is on.'
    }
    return $null
}

function Get-DriverReportLines($drivers) {
    $best = @{}
    foreach ($driver in @($drivers)) {
        $name = ([string]$driver.DeviceName).Trim()
        $version = ([string]$driver.DriverVersion).Trim()
        if (-not $name -or -not $version) { continue }
        if (-not $best.ContainsKey($name)) { $best[$name] = $driver }
    }
    $rows = @($best.Values | Sort-Object { ([string]$_.DeviceClass).Trim() }, { ([string]$_.DeviceName).Trim() })
    $unsigned = @($rows | Where-Object { $_.IsSigned -eq $false })
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('Driver summary')
    $lines.Add("Total drivers: $($rows.Count)")
    $lines.Add("Unsigned drivers: $($unsigned.Count)")
    if ($unsigned.Count -eq 0) { $lines.Add('Drivers with problems: none') }
    else {
        $lines.Add('Drivers with problems: unsigned')
        foreach ($item in $unsigned) { $lines.Add("- $(([string]$item.DeviceName).Trim()) is not signed") }
    }
    $groups = @(
        @{ Title = 'Graphics'; Class = 'DISPLAY'; Name = 'Graphics|Radeon|GeForce' }
        @{ Title = 'Chipset'; Class = 'SYSTEM'; Name = 'Chipset' }
        @{ Title = 'Network'; Class = 'NET'; Name = 'Ethernet|Wi-Fi|Wireless|Network Adapter' }
        @{ Title = 'Audio'; Class = 'MEDIA'; Name = 'Audio' }
    )
    foreach ($group in $groups) {
        $named = @($rows | Where-Object { ([string]$_.DeviceName) -match $group.Name } | Select-Object -First 1)
        $match = if ($named.Count -gt 0) { $named } else { @($rows | Where-Object { ([string]$_.DeviceClass) -eq $group.Class } | Select-Object -First 1) }
        if ($match.Count -eq 0) { $lines.Add("$($group.Title): not listed") }
        else {
            $item = $match[0]
            $date = ''
            if ($item.DriverDate) {
                try { $date = ([datetime]$item.DriverDate).ToString('M/d/yyyy') } catch { $date = [string]$item.DriverDate }
            }
            $lines.Add("$($group.Title): $(([string]$item.DeviceName).Trim()), version $(([string]$item.DriverVersion).Trim()), date $date")
        }
    }
    $lines.Add('A date of 6/20/2006 on a Microsoft driver is normal. Those are Windows built-in drivers.')
    $lines.Add('Driver list')
    foreach ($item in $rows) {
        $date = ''
        if ($item.DriverDate) {
            try { $date = ([datetime]$item.DriverDate).ToString('yyyy-MM-dd') } catch { $date = [string]$item.DriverDate }
        }
        $signed = if ($item.IsSigned -eq $false) { 'unsigned' } elseif ($item.IsSigned -eq $true) { 'signed' } else { 'sign status unknown' }
        $class = ([string]$item.DeviceClass).Trim()
        if (-not $class) { $class = 'no class' }
        $provider = ([string]$item.DriverProviderName).Trim()
        if (-not $provider) { $provider = 'no provider' }
        $lines.Add("$class | $(([string]$item.DeviceName).Trim()) | $provider | $(([string]$item.DriverVersion).Trim()) | $date | $signed")
    }
    return @($lines)
}

function Split-DriverInventory($drivers) {
    $rows = New-Object System.Collections.Generic.List[object]
    $bare = New-Object System.Collections.Generic.List[string]
    foreach ($driver in @($drivers)) {
        $name = ([string]$driver.DeviceName).Trim()
        if (-not $name) { continue }
        $class = ([string]$driver.DeviceClass).Trim()
        $provider = ([string]$driver.DriverProviderName).Trim()
        $version = ([string]$driver.DriverVersion).Trim()
        $date = if ($null -eq $driver.DriverDate) { '' } else { ([string]$driver.DriverDate).Trim() }
        $signed = if ($null -eq $driver.IsSigned) { '' } else { ([string]$driver.IsSigned).Trim() }
        if (-not $class -and -not $provider -and -not $version -and -not $date -and -not $signed) { $bare.Add($name) }
        else { $rows.Add($driver) }
    }
    [pscustomobject]@{
        Rows = @($rows)
        Bare = @($bare | Sort-Object -Unique)
    }
}

$platformChecks = @(
    @{ Name = 'Windows, PC and motherboard'; Seconds = 3; Run = {
        Report (Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber)
        Report (Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer,Model)
        Report (Get-CimInstance Win32_BaseBoard | Select-Object Manufacturer,Product,Version)
        Report (Get-CimInstance Win32_BIOS | Select-Object Manufacturer,SMBIOSBIOSVersion)
    } }
    @{ Name = 'CPU and memory'; Seconds = 3; Run = {
        Report (Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors)
        $pc = Get-CimInstance Win32_ComputerSystem
        Report ('Memory installed: {0:N1} GB' -f ($pc.TotalPhysicalMemory / 1GB))
        $memory = @(Get-CimInstance Win32_PhysicalMemory)
        Report ($memory | Select-Object DeviceLocator,Manufacturer,PartNumber,
            @{Name='SizeGiB'; Expression={[Math]::Round($_.Capacity / 1GB, 1)}},Speed,ConfiguredClockSpeed)
        foreach ($note in (Get-MemoryNotes $memory)) { Report $note }
        foreach ($line in (Get-LiveRamBiosLines)) { Report $line }
    } }
    @{ Name = 'Graphics and displays'; Seconds = 3; Run = {
        Report (Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,CurrentHorizontalResolution,CurrentVerticalResolution,CurrentRefreshRate)
        $names = foreach ($display in (Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue | Where-Object Active)) {
            $name = -join ($display.UserFriendlyName | Where-Object { $_ -gt 0 } | ForEach-Object { [char]$_ })
            if ($name.Trim()) { $name.Trim() }
        }
        Report 'Active display names'
        if ($names) {
            Report ($names | Sort-Object -Unique)
        } else {
            Report (Get-CimInstance Win32_DesktopMonitor | Select-Object Name,MonitorManufacturer)
        }
    } }
    @{ Name = 'Storage drives'; Seconds = 4; Run = {
        $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
        Report ('System drive: {0:N1} GB free of {1:N1} GB' -f ($disk.FreeSpace / 1GB), ($disk.Size / 1GB))
        $physical = @()
        if (Get-Command Get-PhysicalDisk -ErrorAction SilentlyContinue) {
            $physical = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
        }
        if ($physical.Count -gt 0) {
            Report ($physical | Select-Object FriendlyName,MediaType,BusType,HealthStatus,
                @{Name='SizeGiB'; Expression={[Math]::Round($_.Size / 1GB, 1)}})
        } else {
            Report (Get-CimInstance Win32_DiskDrive | Select-Object Model,InterfaceType,Status,
                @{Name='SizeGiB'; Expression={[Math]::Round($_.Size / 1GB, 1)}})
        }
    } }
    @{ Name = 'Network hardware'; Seconds = 2; Run = {
        Report (Get-CimInstance Win32_NetworkAdapter -Filter 'PhysicalAdapter = TRUE' |
            Sort-Object Name | Select-Object Name,Manufacturer,NetEnabled)
    } }
)

$deviceChecks = @(
    @{ Name = 'USB, Bluetooth, audio and other peripherals'; Seconds = 5; Run = {
        $classes = 'AudioEndpoint','Bluetooth','Camera','HIDClass','Image','Keyboard','Media','Mouse','Ports','PrintQueue','Printer','USB','USBDevice','WPD'
        $peripherals = @(Get-PresentDevices | Where-Object { $_.PNPClass -in $classes -and $_.Name })
        if ($peripherals.Count -eq 0) { Report 'No matching devices reported by Windows.' }
        Report ($peripherals | Sort-Object PNPClass,Name,Manufacturer,Status -Unique |
            Select-Object @{Name='Class'; Expression={$_.PNPClass}},Name,Manufacturer,Status)
    } }
    @{ Name = 'Game controllers, wheels and flight sticks'; Seconds = 2; Run = {
        $controllerNames = '\b(game\s?pad|game controller|gaming controller|flight stick|joystick|racing wheel|steering wheel|rudder|pedals?|hotas|throttle|xinput|xbox|dualsense|dualshock|nintendo switch|switch pro|8bitdo|steam controller|thrustmaster|fanatec|moza|logitech g(29|920|923))\b'
        $controllers = @(Get-PresentDevices | Where-Object {
            $_.PNPClass -in @('XboxComposite','XnaComposite') -or
            $_.CompatibleID -match '^HID_DEVICE_(SYSTEM_GAME|UP:0001_U:000[458])$' -or
            $_.Name -match $controllerNames
        })
        if ($controllers.Count -eq 0) {
            Report 'No matching controller detected. Connect or turn on the controller and rescan.'
        } else {
            Report ($controllers | Sort-Object PNPClass,Name,Manufacturer,Status -Unique |
                Select-Object @{Name='Class'; Expression={$_.PNPClass}},Name,Manufacturer,Status)
            Report 'The Windows list can include virtual controllers. Use Game Controllers to test input.'
        }
    } }
    @{ Name = 'Windows device status'; Seconds = 2; Run = {
        $problemDevices = @(Get-PresentDevices | Where-Object {
            $null -ne $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -ne 0
        })
        if ($problemDevices.Count -eq 0) {
            Report 'No nonzero Device Manager status codes on present devices.'
        } else {
            Report ($problemDevices | Sort-Object PNPClass,Name,ConfigManagerErrorCode -Unique |
                Select-Object @{Name='Class'; Expression={$_.PNPClass}},Name,Manufacturer,
                @{Name='Code'; Expression={$_.ConfigManagerErrorCode}})
            Report 'Code 22 means disabled. Code 28 means a driver is missing.'
        }
    } }
)
