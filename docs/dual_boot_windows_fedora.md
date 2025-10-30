# Dual-Boot Windows 10 and Fedora on MSI Intel/NVIDIA Laptops

This quick reference complements `scripts/fedora_dual_boot_setup.sh`. Follow it to prepare
Windows, carve space for Fedora, and tune both systems.

## 1. Pre-Install Checklist
- Update BIOS/UEFI and EC firmware using **MSI Center** while in Windows.
- Back up important data from Windows.
- Disable **Fast Startup** and **Hibernation** in Windows:
  ```powershell
  powercfg /h off
  ```
- In Windows Disk Management, shrink the main NTFS partition leaving unallocated space for
  Fedora (recommended: ≥ 100 GiB).
- Download the latest Fedora Workstation ISO and create a USB with Fedora Media Writer or
  Rufus (use GPT + UEFI mode).
- In UEFI settings:
  - Leave **Secure Boot** enabled (the script will enroll NVIDIA drivers via RPM Fusion).
  - Ensure the SATA mode is set to AHCI.
  - Prioritize the USB device for the initial boot.

## 2. Installing Fedora Alongside Windows
1. Boot the Fedora USB in UEFI mode.
2. Launch the installer and select **Custom** or **Automatic** partitioning using the free
   space prepared earlier.
3. Recommended Fedora partition layout for Btrfs:
   - `EFI System Partition (ESP)` – reuse existing 260–512 MiB partition.
   - `swap` – 8–16 GiB depending on RAM (or use zram only).
   - `btrfs` – rest of the free space with subvolumes `/`, `/home`, `var/log`, `var/cache`.
4. On the **Installation Destination** screen, ensure the Windows EFI entry remains intact.
5. Complete installation and reboot into Fedora. Verify both Windows and Fedora entries appear
   in the firmware boot menu (usually <kbd>F11</kbd> on MSI laptops).

## 3. Post-Install: Run the Fedora Script
```bash
sudo ./scripts/fedora_dual_boot_setup.sh
```
This script updates Fedora, installs Intel and NVIDIA drivers, power tools, developer apps,
and gaming utilities. Review the file and comment out sections you do not need.

## 4. Manual Fedora Tweaks
- Switch GNOME to the **Performance** profile when plugged in:
  ```bash
  powerprofilesctl set performance
  ```
- Enable fractional scaling if required: `gsettings set org.gnome.mutter experimental-features ['scale-monitor-framebuffer']`
- Launch **NVIDIA X Server Settings** to confirm PRIME render offload is active.
- Optional: enable `sudo sensors-detect` and `sudo powertop` to calibrate power usage.

## 5. Windows 10 Maintenance After Fedora Install
- From Windows, run `bcdedit /set {bootmgr} displaybootmenu yes` to ensure a fallback boot menu.
- Keep Windows updated (`winget upgrade --all`) and rescan for new devices after Fedora kernel
  updates to refresh the bootloader entries.
- Re-enable **Secure Boot** if it was disabled earlier once Fedora boots successfully with
  signed NVIDIA modules.

## 6. Troubleshooting
- If Windows disappears from GRUB, boot into Fedora and run `sudo grub2-mkconfig -o /boot/efi/EFI/fedora/grub.cfg`.
- For NVIDIA driver issues, try `sudo akmods --force && sudo dracut --force` followed by a reboot.
- Should Secure Boot block NVIDIA modules, enroll the key with `sudo mokutil --import /etc/pki/akmods/certs/*.der`.
- Use `journalctl -b` to inspect boot logs for power or driver warnings.

## 7. References
- Fedora NVIDIA documentation: <https://rpmfusion.org/Howto/NVIDIA>
- Fedora dual-boot guide: <https://docs.fedoraproject.org/en-US/quick-docs/dual-boot-with-windows/>
- MSI support downloads: <https://www.msi.com/support>

