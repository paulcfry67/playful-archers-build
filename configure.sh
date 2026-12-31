#!/usr/bin/env bash
# playful-archers-build — configure the apps installed by install.sh (omarchy branch).
#
# Usage: ./configure.sh [options]
#   --update-time HH:MM   Time of the nightly update download (default 02:00)
#   --no-auto-update      Don't set up the nightly download
#   --dry-run             Show what would be done without changing anything
#
# Safe to run more than once: every step checks before it changes anything.
set -euo pipefail

UPDATE_TIME="02:00"; AUTO_UPDATE=1; DRY=0

while (( $# )); do
  case "$1" in
    --update-time)    [[ $# -ge 2 && $2 =~ ^[0-2][0-9]:[0-5][0-9]$ ]] || { echo "--update-time needs HH:MM" >&2; exit 1; }
                      UPDATE_TIME="$2"; shift ;;
    --full-update)    echo "--full-update isn't available on Omarchy: 'omarchy update' has to be run by you." >&2; exit 1 ;;
    --no-auto-update) AUTO_UPDATE=0 ;;
    --dry-run)        DRY=1 ;;
    -h|--help)        sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)" >&2; exit 1 ;;
  esac
  shift
done

(( EUID != 0 )) || { echo "Run as your normal user, not root (sudo is used where needed)." >&2; exit 1; }

step() { printf '\n==> %s\n' "$*"; }
ok()   { printf '  ✓ %s\n' "$*"; }
run()  { if (( DRY )); then echo "  + $*"; else "$@"; fi; }

# Write stdin to a root-owned file, only if its content changed.
write_root_file() {
  local dest="$1" mode="$2" content
  content="$(cat)"
  if [[ -f "$dest" ]] && [[ "$(cat "$dest")" == "$content" ]]; then
    ok "$dest already up to date"; return
  fi
  if (( DRY )); then
    echo "  + write $dest:"; printf '%s\n' "$content" | sed 's/^/      /'
  else
    printf '%s\n' "$content" | sudo install -D -m "$mode" /dev/stdin "$dest"
    ok "Wrote $dest"
  fi
}

unit_exists() { systemctl list-unit-files "$1" --no-legend 2>/dev/null | grep -q .; }

(( DRY )) || sudo true

# ---------- 1. vi runs vim ----------
step "vi → vim"
# A symlink rather than an alias, so it also works under sudo, in scripts and for git.
if [[ "$(readlink /usr/local/bin/vi 2>/dev/null)" == /usr/bin/vim ]]; then
  ok "vi already points to vim"
elif [[ -x /usr/bin/vim ]] || (( DRY )); then
  run sudo ln -sf /usr/bin/vim /usr/local/bin/vi
  ok "vi now runs vim (/usr/local/bin/vi)"
else
  echo "  ! vim not installed; run install.sh first"
fi

# ---------- bash settings ----------
step "Bash settings"
BASHRC="$HOME/.bashrc"
if [[ -f "$BASHRC" ]] && grep -qF '# >>> playful-archers-build >>>' "$BASHRC"; then
  ok "$BASHRC already has them"
elif (( DRY )); then
  echo "  + append vi mode and the [user@host dir]\$ prompt to $BASHRC"
else
  cat >> "$BASHRC" <<'EOF'

# >>> playful-archers-build >>>
set -o vi
# Prompt: [user@host dir]$   Set before each prompt, so it wins over Omarchy's own.
__playful_prompt() { PS1='[\u@\h \W]\$ '; }
PROMPT_COMMAND+=(__playful_prompt)
# <<< playful-archers-build <<<
EOF
  ok "Added vi mode and the [user@host dir]\$ prompt to $BASHRC (applies to new terminals)"
fi

# ---------- 2. services ----------
step "Services"
# Only units that exist are touched, so --server packages are covered when installed.
SERVICES=(
  NetworkManager.service   # networking
  bluetooth.service        # Bluetooth
  cups.socket              # printing, started on demand
  tailscaled.service       # Tailscale VPN
  cronie.service           # cron jobs
  atd.service              # one-off `at` jobs
  fstrim.timer             # weekly SSD trim
  paccache.timer           # weekly package-cache cleanup (keeps 3 versions)
  libvirtd.service         # --server
  xrdp.service             # --server
)
for unit in "${SERVICES[@]}"; do
  if ! unit_exists "$unit"; then continue; fi
  if systemctl is-enabled --quiet "$unit" 2>/dev/null; then
    ok "$unit already enabled"
  else
    run sudo systemctl enable --now "$unit"
    ok "Enabled $unit"
  fi
done

# Syncthing runs as your user, not as root.
if command -v syncthing >/dev/null; then
  if systemctl --user is-enabled --quiet syncthing.service 2>/dev/null; then
    ok "syncthing (user) already enabled"
  else
    run systemctl --user enable --now syncthing.service
    ok "Enabled syncthing for $USER"
  fi
fi

# ---------- 3. groups ----------
step "Groups"
# Docker is left alone: Omarchy has its own opt-in, omarchy-setup-security-sudoless-docker
for g in libvirt; do
  getent group "$g" >/dev/null || continue
  if id -nG "$USER" | tr ' ' '\n' | grep -qx "$g"; then
    ok "$USER already in $g"
  else
    run sudo usermod -aG "$g" "$USER"
    ok "Added $USER to $g (takes effect at next login)"
  fi
done

# ---------- 4. nightly update ----------
step "Nightly update download"
if (( ! AUTO_UPDATE )); then
  echo "  Skipped (--no-auto-update)"
else
  write_root_file /usr/local/sbin/playful-auto-update 0755 <<'EOF'
#!/usr/bin/env bash
# Nightly update download, run by playful-auto-update.timer. Installed by playful-archers-build.
# Log: journalctl -u playful-auto-update
exec pacman -Syuw --noconfirm
EOF

  write_root_file /etc/systemd/system/playful-auto-update.service 0644 <<EOF
[Unit]
Description=Nightly update download (playful-archers-build)
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/playful-auto-update
Nice=10
IOSchedulingClass=idle
EOF

  write_root_file /etc/systemd/system/playful-auto-update.timer 0644 <<EOF
[Unit]
Description=Download updates nightly at $UPDATE_TIME

[Timer]
OnCalendar=*-*-* $UPDATE_TIME:00
# If the machine was off at $UPDATE_TIME, run soon after the next boot.
Persistent=true

[Install]
WantedBy=timers.target
EOF

  run sudo systemctl daemon-reload
  run sudo systemctl enable --now playful-auto-update.timer
  ok "Updates download nightly at $UPDATE_TIME; install them with: omarchy update"
fi

step "Done"
cat <<EOF
  Check the nightly update:  systemctl list-timers playful-auto-update.timer
  Read its last run:         journalctl -u playful-auto-update -n 50
  Install updates (AUR included): omarchy update
EOF
