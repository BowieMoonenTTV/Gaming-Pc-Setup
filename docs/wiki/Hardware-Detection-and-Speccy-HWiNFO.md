# Hardware detection, Speccy, and HWiNFO

This page describes what Gaming PC Setup v0.1.0 reads from the local PC. It does not upload the inventory.

The memory speed in the report is the speed Windows reports. The README says to check the DIMM label, the motherboard specifications, or the BIOS before you treat that number as an XMP or EXPO profile.

Live HWiNFO on a physical PC, and the vendor installers, are called out in the release notes as still needing physical-PC testing. The behavior below is what the source does. A live reading on your hardware is unverified by this wiki.

## The summary at the top of the window

When the window opens, it runs the internal mode `overview` without administrator approval. The status starts as "Reading Windows hardware information..."

The summary file `overview.txt` has four lines:

1. `PC` plus the manufacturer and model from `Win32_ComputerSystem`, then `Board` plus the baseboard product.
2. `CPU` plus the processor names.
3. `GPU` plus the video controller names.
4. `RAM` plus gigabytes from `TotalPhysicalMemory`, then the configured clock speeds, then the module-reported speeds.

If a speed is missing, the line says "Configured speed unavailable" or "module speed unavailable."

If the summary cannot be read, the window says "Hardware summary unavailable." When the file is missing it adds "Try Hardware scan only."

## Hardware scan only

Hardware scan only runs the platform checks, the device checks, and an installed-driver inventory. It does not change the PC.

### Platform checks

| Section | What it reports |
| --- | --- |
| Windows, PC and motherboard | Operating system caption, version, and build. Computer manufacturer and model. Baseboard manufacturer, product, and version. BIOS manufacturer and SMBIOS version. |
| CPU and memory | Processor name, cores, and logical processors. Installed memory in GB. Each module's locator, manufacturer, part number, size in GiB, `Speed`, and `ConfiguredClockSpeed`. |
| Graphics and displays | Video controller name, driver version, resolution, and refresh rate. Active monitor names from `WmiMonitorID`. If those names are empty, it lists `Win32_DesktopMonitor` name and manufacturer. |
| Storage drives | Free space and size of the system drive. Physical disks from `Get-PhysicalDisk` when that command exists, including name, media type, bus, health, and size. Otherwise disk model, interface, status, and size from `Win32_DiskDrive`. |
| Network hardware | Physical network adapters: name, manufacturer, and whether the adapter is enabled. |

### Device checks

Peripherals are present devices whose class is one of: AudioEndpoint, Bluetooth, Camera, HIDClass, Image, Keyboard, Media, Mouse, Ports, PrintQueue, Printer, USB, USBDevice, WPD. The report lists class, name, manufacturer, and status. If none match, it says "No matching devices reported by Windows."

Game controllers, wheels, and flight sticks are present devices that match any of these:

- Class `XboxComposite` or `XnaComposite`
- A compatible id of `HID_DEVICE_SYSTEM_GAME` or `HID_DEVICE_UP:0001_U:0004`, `0005`, or `0008`
- A name that matches the program's controller, wheel, joystick, or flight-stick words, including Xbox, DualSense, DualShock, Nintendo Switch, 8BitDo, Thrustmaster, Fanatec, Moza, and Logitech G29, G920, and G923

If none match, the report says "No matching controller detected. Connect or turn on the controller and rescan." If some match, it says the Windows list can include virtual controllers, and it tells you to use Game Controllers to test input. The **Game Controllers** button opens `joy.cpl`.

Windows device status lists present devices whose Device Manager code is not zero. If there are none, the report says "No nonzero Device Manager status codes on present devices." The report explains two codes: code 22 means disabled, and code 28 means a driver is missing. It does not explain other codes.

The installed-driver inventory lists class, device name, provider, version, date, and whether the driver is signed, from `Win32_PnPSignedDriver`.

## Speccy

Full PC setup installs Speccy with WinGet id `Piriform.Speccy`. That is the only place v0.1.0 installs it. The app picker does not list Speccy.

The program does not start Speccy. It does not read a Speccy report. Hardware numbers in this program come from Windows and, when you connect it, from HWiNFO.

## HWiNFO

**Install / connect HWiNFO** does one of two things:

- If the shared-memory feed can already be read, or if `HWiNFO64` or `HWiNFO_ARM64` is already running in this Windows session, it waits for data.
- Otherwise it looks for `HWiNFO64.exe` or `HWiNFO_ARM64.exe` under `Program Files\HWiNFO64` and `Program Files (x86)\HWiNFO64`. If it finds one, it starts it.
- If it cannot read the feed and cannot find the program, it installs `REALiX.HWiNFO` through WinGet. That install asks for administrator approval. After a successful install it tries to open the program again.

The temperature line then says "In HWiNFO Sensors Settings, enable Shared Memory Support." If the install finished but the executable was still not found, it says "Open HWiNFO from Start and enable Shared Memory Support."

The window timer runs often, and it reads the feed only when at least 2 seconds have passed since the last read.

### Shared memory

The feed name in the source is `Global\HWiNFO_SENS_SM2`. The header check looks for the value `0x53695748`. A comment in the source points to the layout reference `https://github.com/Seraksab/Hwinfo.SharedMemory.Net`.

The reading is ignored when it is older than about 90 seconds or more than about 120 seconds ahead of the PC clock. Temperatures outside -60 to 150 degrees Celsius are ignored. Fahrenheit values are converted.

CPU text prefers these labels, in order: `CPU Package`, `CPU (Tctl/Tdie)`, then `CPU Die (average)` or `CPU (Tdie)`, then `CPU Temperature` when the sensor group contains "CPU".

GPU text prefers `GPU Temperature` or `GPU Core Temperature`, then `GPU Hot Spot Temperature`. A hot-spot match is labeled "GPU hotspot".

When a temperature is found, the line is "HWiNFO live" plus the CPU and GPU text. When the feed is connected but neither temperature matches, the line is "HWiNFO connected" and "CPU/GPU temperatures unavailable." Before any feed, the line is "HWiNFO waiting for live data."

The README says shared memory in the free edition of HWiNFO is time-limited. The program does not enforce that limit. HWiNFO's own license page is [https://www.hwinfo.com/licenses/](https://www.hwinfo.com/licenses/).

### CSV log

**Use CSV log** opens a file picker titled "Choose an active HWiNFO sensor CSV log." The filter is `*.csv`. A path that starts with `\\` is rejected with "Choose a sensor log on a local drive."

The reader accepts comma or semicolon separators. It uses the last complete row. It keeps only columns whose header contains `[C]` or `[°C]`, with a value from 0 to 160. CPU columns must match its CPU caption pattern, such as CPU Package, CPU (Tctl/Tdie), or CPU Die. GPU columns must match `GPU Temperature`.

The window shows `CPU` and `GPU` in degrees Celsius, or "Unavailable" for a missing value. If the file was not written in the last 20 seconds, it says "Sensor log paused. Start logging in HWiNFO." A missing file says "Sensor log unavailable."

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) does not change the Windows inventory queries or the HWiNFO reader.

It adds Speccy to the app picker, still unchecked, with the description "Hardware specifications" and id `Piriform.Speccy`. Full PC setup still installs Speccy. The program still does not launch Speccy or read a Speccy report.

The hardware-scan detail line in that branch adds "This does not change the PC." The opening summary announces its text to a screen reader when the text changes. See [Accessibility](Accessibility).
