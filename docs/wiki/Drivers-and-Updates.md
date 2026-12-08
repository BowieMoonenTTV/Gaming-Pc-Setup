# Drivers and updates

This page describes driver review, driver install, and the Windows Update software check in Gaming PC Setup v0.1.0.

The program uses the Windows Update service on this PC. It does not download drivers from a vendor website. The driver report says: "Windows Update matches drivers to this PC. Check the PC or device maker for updates that it does not offer here."

The release notes say driver updates still need physical-PC testing. The steps below are what the source does. A successful install on your hardware is unverified by this wiki.

## Driver review

Choose **Driver review** and then **Run**. This mode does not ask for administrator approval, and it does not install drivers.

It does two things:

1. It writes the installed-driver inventory. See [Hardware detection](Hardware-Detection-and-Speccy-HWiNFO).
2. It searches Windows Update with `IsInstalled=0 and IsHidden=0 and Type='Driver'`.

A search result code other than 2 throws "Windows Update driver search returned status" plus the code. Result code 2 is the success code this program expects from Windows Update.

It skips an update when the driver class contains "firmware", or when the title contains BIOS, UEFI, or firmware.

For each remaining update the report line is the title, the provider, the driver date, and an eligibility word. The date format is `yyyy-MM-dd`. The same rows are saved as `drivers.tsv` in the report folder. The columns are:

1. Update identity, as the Windows Update id, a colon, and the revision number
2. Title
3. Provider
4. Driver class
5. Installed version for that hardware id, or the text "See installed driver inventory"
6. Driver date
7. Eligibility

Eligibility is one of these three strings:

- "Terms require review" when the Windows Update license has not been accepted
- "Installer interaction required" when the package can ask for user input
- "Ready for selection" otherwise

If the list is empty, the report says "Windows Update did not offer any matching non-firmware drivers."

After this mode finishes, **Review drivers** is enabled.

## Install selected drivers

**Review drivers** opens "Review matching Windows drivers." Each row shows the title, provider, class, installed version, driver date, and status.

You can leave a box checked only when the status is "Ready for selection." Other rows are forced back to unchecked. **Install selected** stays disabled until one ready row is checked.

Install runs the internal mode `install-drivers`. It asks for administrator approval. It accepts only identities that look like a Windows Update GUID, a colon, and a revision number.

For each selected driver it searches Windows Update again. If the driver is no longer offered, it records "A selected driver is no longer offered. Run Driver review again to refresh the list."

It refuses a driver with "Review the driver terms in Windows Update" when the license is not accepted. It refuses with "Install this interactive package in Windows Update" when the package can ask for input.

It downloads the driver if it is not already downloaded. It installs with Windows Update, and it sets `AllowSourcePrompts` to false. It stops that driver when:

- the download does not finish
- Windows needs a restart before the install
- Windows Update is busy

A result code other than 2 is recorded with the result code and the HRESULT. After a successful install, if Windows asks for a restart, the report says "Restart Windows to finish the driver change. Review remaining drivers afterward." Remaining selected drivers are left with "Remaining drivers are waiting for a restart." The run stops there.

## Windows Update software check

This is separate from driver review. Full PC setup runs it. It searches with `IsInstalled=0 and IsHidden=0 and Type='Software'`. It lists each update title. It does not install those updates. If the result code is not 2, it records the status. If there are no updates, it says "No software updates reported." It always adds "Open Windows Update to review and install system updates."

The **Windows Update** button opens `ms-settings:windowsupdate`. It does not start a scan by itself.

A published `/console` run is Full PC setup with no folder preset, so when it finishes it also opens Windows Update settings and the report in Notepad. See [Run modes](Run-Modes).

## Defender

Full PC setup updates Defender signatures when it can, then runs a quick scan. That is not a driver install. The report includes running mode, whether antivirus and real-time protection are enabled, the signature time, and the quick-scan end time. A signature-update failure is recorded and the quick scan still runs.

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) does not change the Windows Update search text or the driver eligibility rules.

Driver review still does not install drivers. Its detail line says so.

Installing the drivers you selected tries to create a restore point first. Driver review, the software-update search, and preview do not. If Windows cannot create the point, the report says so and the install continues. See [Run modes](Run-Modes).

In that branch, only `/console full` opens Windows Update settings and Notepad. `/console` alone is a hardware scan and leaves those windows alone.
