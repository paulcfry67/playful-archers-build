#!/usr/bin/env bash
# playful-archers-build — install Paul's favorite apps on Omarchy.
# (This is the omarchy branch. Plain Arch machines use the main branch.)
#
# Intended order on a new machine:
#   1. Install Omarchy
#   2. Run omarchy-plasma  (https://github.com/paulcfry67/omarchy-plasma)
#   3. Run this script
#
# Usage: ./install.sh [--server] [--nvidia] [--epson] [--dry-run]
#   --server   Also install server roles: Jenkins, VMs, xrdp, backup server
#   --nvidia   Also install Nvidia settings, CUDA and GPU AI tools
#   --epson    Also install the Epson inkjet printer driver
#   --dry-run  Show the commands without running them
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG="$DIR/packages"
SERVER=0; NVIDIA=0; EPSON=0; DRY=0

for arg in "$@"; do
  case "$arg" in
    --server)  SERVER=1 ;;
    --nvidia)  NVIDIA=1 ;;
    --epson)   EPSON=1 ;;
    --dry-run) DRY=1 ;;
    -h|--help) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $arg (try --help)" >&2; exit 1 ;;
  esac
done

(( EUID != 0 )) || { echo "Run as your normal user, not root (sudo is used where needed)." >&2; exit 1; }

# Read a list file: strip comments, trailing spaces and blank lines.
read_list() { sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1"; }
run() { if (( DRY )); then echo "  + $*"; else "$@"; fi; }

# ---------- preflight ----------
if ! command -v omarchy >/dev/null; then
  echo "Omarchy not found. On plain Arch, use the main branch: git checkout main" >&2; exit 1
fi
if [[ ! -f /usr/share/wayland-sessions/plasma.desktop ]]; then
  echo "  ! Plasma isn't installed yet. Run omarchy-plasma first, then re-run this script." >&2
  (( DRY )) || exit 1
fi

# ---------- choose lists ----------
lists=("$PKG/apps.txt" "$PKG/dev.txt")
(( SERVER )) && lists+=("$PKG/server.txt")
(( EPSON ))  && lists+=("$PKG/hw-epson.txt")
(( NVIDIA )) && lists+=("$PKG/hw-nvidia.txt")

echo "==> Updating system"
# Omarchy blocks a direct `pacman -Syu`; its own updater also snapshots and migrates.
run omarchy update -y

# Sort every package into official repo or AUR by asking pacman's sync database.
repo=(); aur=()
while read -r p; do
  if pacman -Si "$p" &>/dev/null; then repo+=("$p"); else aur+=("$p"); fi
done < <(for f in "${lists[@]}"; do read_list "$f"; done | awk '!seen[$0]++')

# ---------- repo packages ----------
echo "==> Installing ${#repo[@]} repo packages (already-installed ones are skipped)"
run sudo pacman -S --needed --noconfirm "${repo[@]}"

# ---------- AUR packages ----------
if (( ${#aur[@]} )); then
  echo "==> Installing ${#aur[@]} AUR packages: ${aur[*]}"
  run yay -S --needed --noconfirm "${aur[@]}"
fi

if (( DRY )); then
  echo "==> Dry run only: nothing was installed. Run ./install.sh without --dry-run to install."
else
  echo "==> Done. Next: run ./configure.sh to enable services and apply settings."
fi
