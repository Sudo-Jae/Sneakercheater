#!/usr/bin/env bash
set -euo pipefail

# fedora_dual_boot_setup.sh
#
# This post-install script prepares Fedora for a dual-boot configuration with Windows 10
# on an MSI laptop using Intel + NVIDIA Optimus hardware.  It focuses on getting the
# Fedora side fully updated, installing drivers, enabling firmware and performance tuning
# tools, and providing optional extras for gaming/development workflows.  You can execute
# the entire script or comment out sections you do not need.
#
# Usage:
#   sudo ./fedora_dual_boot_setup.sh
#
# Notes:
#   * Always create a full system backup and ensure Windows Fast Startup is disabled before
#     executing this script.
#   * Some steps (RPM Fusion, NVIDIA) require an active internet connection.
#   * Read through the functions before running them to understand what will change.

REQUIRED_CMDS=(dnf grub2-mkconfig mokutil efibootmgr systemctl)

require_root() {
  if [[ $(id -u) -ne 0 ]]; then
    echo "[!] This script must be run as root." >&2
    exit 1
  fi
}

check_commands() {
  local missing=()
  for cmd in "${REQUIRED_CMDS[@]}"; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      missing+=("$cmd")
    fi
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "[!] Missing required commands: ${missing[*]}" >&2
    echo "    Install them before re-running this script." >&2
    exit 1
  fi
}

update_system() {
  echo "[+] Updating Fedora packages"
  dnf -y upgrade --refresh
}

optimize_dnf() {
  echo "[+] Optimizing DNF configuration"
  local dnf_conf=/etc/dnf/dnf.conf
  if ! grep -q '^fastestmirror' "$dnf_conf"; then
    cat <<'CFG' >>"$dnf_conf"
fastestmirror=True
max_parallel_downloads=10
defaultyes=True
keepcache=True
CFG
  fi
}

enable_rpmfusion() {
  echo "[+] Enabling RPM Fusion repositories"
  local fedora_version
  fedora_version=$(rpm -E %fedora)
  dnf install -y \
    "https://download1.rpmfusion.org/free/fedora/rpmfusion-free-release-${fedora_version}.noarch.rpm" \
    "https://download1.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${fedora_version}.noarch.rpm"
}

install_firmware_tools() {
  echo "[+] Installing firmware management tools"
  dnf install -y fwupd fwupd-plugin-modules
  fwupdmgr refresh --force
  fwupdmgr get-updates || true
}

install_nvidia_stack() {
  echo "[+] Installing NVIDIA drivers for Optimus laptops"
  dnf install -y akmod-nvidia xorg-x11-drv-nvidia-power xorg-x11-drv-nvidia-cuda \
    vulkan xorg-x11-drv-nvidia-cuda-libs
  systemctl enable nvidia-powerd.service
}

configure_hybrid_graphics() {
  echo "[+] Configuring NVIDIA PRIME Render Offload"
  mkdir -p /etc/profile.d
  cat <<'EOF_PRIME' >/etc/profile.d/prime-run.sh
export __NV_PRIME_RENDER_OFFLOAD=1
export __NV_PRIME_RENDER_OFFLOAD_PROVIDER=NVIDIA-G0
export __GLX_VENDOR_LIBRARY_NAME=nvidia
export __VK_LAYER_NV_optimus=NVIDIA_only
EOF_PRIME
  chmod +x /etc/profile.d/prime-run.sh
}

install_power_tools() {
  echo "[+] Installing power optimization utilities"
  dnf install -y powertop power-profiles-daemon tuned tuned-gtk thermald tlp tlp-rdw
  systemctl enable --now power-profiles-daemon
  systemctl enable --now thermald
  systemctl enable tlp
  systemctl mask systemd-rfkill.service systemd-rfkill.socket || true
}

configure_powertop_autotune() {
  echo "[+] Creating Powertop auto-tune service"
  cat <<'EOF_SERVICE' >/etc/systemd/system/powertop-autotune.service
[Unit]
Description=Powertop auto tune
After=multi-user.target

[Service]
Type=oneshot
ExecStart=/usr/sbin/powertop --auto-tune
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF_SERVICE
  systemctl enable powertop-autotune.service
}

install_core_apps() {
  echo "[+] Installing core productivity and development tools"
  dnf install -y gnome-tweaks gnome-extensions-app intel-media-driver \
    vim neovim tmux zsh fish htop lm_sensors nvtop util-linux-user \
    git gh gcc make cmake clang python3 python3-pip nodejs npm \
    kernel-tools kernel-headers kernel-devel mesa-dri-drivers \
    libva-utils wine winetricks
}

install_gaming_stack() {
  echo "[+] Installing optional gaming stack"
  dnf install -y steam gamemode gamescope mangohud goverlay lutris
  systemctl enable --now gamemoded.service
}

enable_flathub() {
  echo "[+] Enabling Flathub"
  flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
}

configure_btrfs_maintenance() {
  if [[ -d /etc/systemd/system ]]; then
    echo "[+] Setting up Btrfs maintenance timers"
    dnf install -y btrfsmaintenance
    systemctl enable --now btrfsmaintenance-refresh.service btrfsmaintenance-refresh.timer \
      btrfs-balance.timer btrfs-trim.timer btrfs-scrub.timer
  fi
}

refresh_boot_entries() {
  echo "[+] Refreshing GRUB menu to detect Windows"
  grub2-mkconfig -o /boot/efi/EFI/fedora/grub.cfg
  efibootmgr
}

print_windows_tips() {
  cat <<'EOF_WIN'
[Windows 10 Optimization]
1. Disable Fast Startup and Hibernation to avoid NTFS corruption:
     powercfg /h off
     Control Panel -> Power Options -> Choose what the power buttons do -> disable Fast Startup.
2. Update to the latest Intel and NVIDIA drivers from MSI's support portal.
3. Use MSI Center for BIOS and EC updates; enable "Discrete Graphics" only when gaming.
4. Apply High Performance or Ultimate Performance power plan:
     powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61
5. Install Windows Terminal, Winget, and run:
     winget upgrade --all
6. Keep BitLocker suspended before Linux kernel upgrades touching the EFI partition.
EOF_WIN
}

main() {
  require_root
  check_commands

  update_system
  optimize_dnf
  enable_rpmfusion
  install_firmware_tools
  install_nvidia_stack
  configure_hybrid_graphics
  install_power_tools
  configure_powertop_autotune
  install_core_apps
  install_gaming_stack
  enable_flathub
  configure_btrfs_maintenance
  refresh_boot_entries
  print_windows_tips

  echo "[+] Fedora dual-boot optimization complete. Reboot to apply kernel and driver updates."
  echo "    Use 'sudo powerprofilesctl set performance' before intensive workloads." 
}

main "$@"
