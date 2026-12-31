# playful-archers-build (omarchy branch)

My favorite apps for [Omarchy](https://omarchy.org), without the ones Omarchy already includes. Plain Arch machines (PHILLIPS, LEONA) use the [`main` branch](https://github.com/paulcfry67/playful-archers-build/tree/main).

## New machine

1. Install Omarchy.
2. Add Plasma with [omarchy-plasma](https://github.com/paulcfry67/omarchy-plasma), then reboot.
3. Install and configure:
   ```bash
   git clone -b omarchy https://github.com/paulcfry67/playful-archers-build.git
   cd playful-archers-build
   ./install.sh
   ./configure.sh
   ```

## install.sh options

| Flag | Adds |
|---|---|
| `--server` | `server.txt`: Jenkins, QEMU/libvirt VMs, xrdp, restic backup server, ntfy, system mail |
| `--nvidia` | `hw-nvidia.txt`: Nvidia settings, CUDA, cuDNN, Ollama, ONNX Runtime (the driver comes from Omarchy) |
| `--epson` | `hw-epson.txt`: Epson inkjet driver |
| `--dry-run` | Prints the commands without running them |

`apps.txt` and `dev.txt` are always installed. It starts with `omarchy update -y`, because Omarchy blocks a direct `pacman -Syu`. Run from Plasma, that update pauses for about a minute at "Restarting shell"; let it continue.

## What configure.sh does

| Step | Change |
|---|---|
| vi → vim | Symlinks `/usr/local/bin/vi` to vim |
| Bash | Adds `set -o vi` and a `[user@host dir]$` prompt to the end of `~/.bashrc`, once. To undo it, delete the block marked `playful-archers-build` |
| Services | Enables Bluetooth, CUPS, Tailscale, cron, `at`, SSD trim, package-cache cleanup, Syncthing, and libvirt and xrdp when `--server` installed them |
| Groups | Adds you to `libvirt` when it exists |
| Nightly download | Downloads updates at 02:00, so `omarchy update` has less to fetch. It never installs them |

Options: `--update-time HH:MM`, `--no-auto-update`, `--dry-run`.

Docker comes with Omarchy, which asks for your password to use it. To use it without `sudo`, run `omarchy-setup-security-sudoless-docker`.

## Removed because Omarchy has it

Checked against a new Omarchy 4.6.3 machine on 2026-12-30.

- **Lists:** `pacman-contrib`, `plocate`, `zram-generator`, `man-db`, `unzip`, `btop`, `xdg-utils`, `pipewire`, `pipewire-alsa`, `pipewire-jack`, `pipewire-pulse`, `wireplumber`, `gst-plugin-pipewire`, `libpulse`, `networkmanager`, `nss-mdns`, `bluez`, `bluez-utils`, `cups`, `cups-filters`, `ghostscript`, `system-config-printer`, `gnome-keyring`, `libreoffice-fresh`, `qpdf`, `base-devel`, `git`, `cmake`, `python`, `uv`, `nodejs`, `neovim`, `jq`, `socat`, `inetutils`, `docker`, `docker-compose`
- **AMD:** `vulkan-radeon` and `sof-firmware` are already there. `xf86-video-amdgpu` and `xf86-video-ati` are only for X11 sessions.
- **Too slow to build:** `gcc13`, `gcc13-fortran` and `imhex` compile from source in the AUR, which can take hours. `okteta` is the hex editor instead of `imhex`.
- **Not needed here:** `desktop-plasma.txt` (omarchy-plasma does this) and `hw-nvidia-driver.txt` (Omarchy does this).
