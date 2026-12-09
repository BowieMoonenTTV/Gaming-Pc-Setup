# RAM speed and BIOS keys

PC Ready Kit reads the motherboard, the BIOS, and each memory module from Windows. It tells you when memory is running slower than the speed Windows reports for that module. It also names the BIOS key for the motherboard brand.

This page lists those keys and the pages they come from. A key marked **commonly** was not stated in the vendor page we checked. Do not treat a commonly key as a fact.

## What the program says

For each memory module it lists the slot, the part number, the size, the rated speed (`Speed`), and the running speed (`ConfiguredClockSpeed`).

When the running speed is lower, it says: "Your RAM is rated X but running at Y. Turning on EXPO (AMD) or XMP (Intel) in the BIOS usually fixes this."

When only one module is installed, or every module is in the same channel, it says to add a matching stick for dual channel.

The first restart after you turn EXPO or XMP on can take a minute while the memory trains. Leave the PC on. If it does not start, turn it off, clear CMOS or load BIOS defaults, and it will boot at a safe speed.

**Restart into BIOS** is a button. It is off until you confirm it. It is available only when Windows says the PC is using UEFI. It restarts in 10 seconds and opens the firmware. It never runs by itself.

## Keys

| Brand | BIOS key | Boot menu | Status | Source |
| --- | --- | --- | --- | --- |
| ASUS | Delete or F2 | Esc on a notebook. F8 opens the boot menu after you are inside BIOS. | BIOS key verified. Notebook boot key verified. | [ASUS BIOS entry](https://www.asus.com/support/faq/1044236/) and [ASUS boot options](https://www.asus.com/us/support/faq/1013017/) |
| MSI | Delete | F11 | Verified | [MSI BIOS entry](https://us.msi.com/support/technical_details/MB_BIOS_Entry) and [MSI boot menu](https://www.msi.com/support/technical_details/MB_Boot_OS_Entry) |
| Gigabyte and AORUS | Delete | F12 on a Gigabyte notebook. On a motherboard, the startup screen names the key. It is commonly F12. | BIOS key verified. Notebook boot key verified. Motherboard boot key is commonly. | [Gigabyte FAQ](https://www.gigabyte.com/Support/Consumer/FAQ/81) and [Gigabyte BIOS setup](https://download.gigabyte.com/FileList/Manual/mb_manual_intel800-bios_e_v2.pdf) |
| ASRock | F2 or Delete | F11 | Verified | [ASRock Q&A](https://www.asrock.com/support/qa/TSDQA-45.pdf) |
| Biostar | Delete | F9 | Verified | [Biostar FAQ](https://www.biostar.com.tw/app/en/support/faq_content.php?S_ID=468) |
| EVGA | Delete | Not named. Read the first screen. | BIOS key verified. Boot menu not verified. | [EVGA BIOS FAQ](https://www.evga.com/support/faq/FAQdetails.aspx?faqid=59608) |
| NZXT | F2 or Delete | Not named. Read the first screen. | BIOS key verified. Boot menu not verified. | [NZXT BIOS update](https://support.nzxt.com/hc/en-us/articles/11652846587803-Updating-your-NZXT-Motherboard-BIOS) |
| Dell and Alienware | F2 | F12 | Verified | [Dell BIOS setup](https://www.dell.com/support/kbdoc/en-us/000126121/access-uefi-bios-system-setup-from-windows-on-your-dell-system) |
| HP and OMEN | Esc, then F10 | Esc, then F9 | Verified | [HP BIOS setup](https://support.hp.com/us-en/document/ish_3900499-3190557-16) and [HP MultiBoot](https://h10032.www1.hp.com/ctg/Manual/c01738687.pdf) |
| Lenovo and Legion | F2 on IdeaPad. F1 on ThinkPad, ThinkCentre, and ThinkStation. | F12 | Verified | [Lenovo IdeaPad BIOS](https://support.lenovo.com/us/en/solutions/ht500216) and [Lenovo boot menu](https://support.lenovo.com/us/en/solutions/ht117672) |
| Acer and Predator | F2 on a notebook. Delete on a desktop. | Commonly F12. The Acer article does not name it. | BIOS key verified. Boot menu is commonly. | [Acer BIOS setup](https://community.acer.com/en/kb/articles/86-how-to-enter-the-bios-setup) |
| Microsoft Surface | Hold volume up and press power. | No function-key boot menu. | Verified | [Surface UEFI](https://support.microsoft.com/en-us/surface/how-to-use-surface-uefi) |
| CyberPowerPC and iBUYPOWER | Use the motherboard brand. | Use the motherboard brand. | The PC maker does not publish its own key. | This page |
| Other brands | Commonly Delete. | Commonly F8, F11, or F12. Read the first screen. | Not verified. | This page |

## Memory profile menus

These are the menu names to look for after you are in the BIOS. Names vary by BIOS version. If you do not see the name, do not guess. Leave the memory on automatic.

- ASUS: Ai Tweaker, then Ai Overclock Tuner. The choices can be DOCP, EXPO, or XMP.
- MSI: OC menu, then A-XMP or EXPO.
- Gigabyte: Tweaker, then Extreme Memory Profile (XMP) or EXPO.
- ASRock: press F6 for Advanced mode, open OC Tweaker, then the DRAM profile.
- Other brands: look for EXPO or XMP. Dell, HP, Lenovo, and Surface often do not offer those enthusiast profiles.

## If the PC does not start

The first restart can take a minute while the memory trains. Leave it on. If it never starts, turn the power off, clear CMOS, or load BIOS defaults. The PC then boots at a safe memory speed. The motherboard manual shows the clear-CMOS jumper or button.
