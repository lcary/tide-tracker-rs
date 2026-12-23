#!/usr/bin/env bash
# Tide-Tracker one-shot installer
set -euo pipefail

REPO_URL="https://github.com/lcary/tide-tracker-rs.git"
INSTALL_DIR="${INSTALL_DIR:-$HOME/tide-tracker-rs}"
CFG_FILE="${INSTALL_DIR}/tide-config.toml"
BIN_PATH="${INSTALL_DIR}/tide-tracker"
# Set to 1 to install the "TideTracker-Setup" Wi-Fi hotspot. Off by default
# until it has been tested much more; use normal Raspberry Pi OS Wi-Fi setup.
INSTALL_WIFI_HOTSPOT="${INSTALL_WIFI_HOTSPOT:-0}"

# ---------------------------------------------------------------------
# 1. Clone or update repo (depth=1 keeps it light for curl|sh install)
# ---------------------------------------------------------------------
if [[ ! -d $INSTALL_DIR/.git ]]; then
  echo "Cloning Tide Tracker repo → $INSTALL_DIR"
  git clone --depth=1 "$REPO_URL" "$INSTALL_DIR"
else
  echo "Repo already present, pulling latest"
  git -C "$INSTALL_DIR" pull --ff-only
fi

cd "$INSTALL_DIR"

# ---------------------------------------------------------------------
# 2. Re-run as root; optional Wi-Fi setup hotspot
# ---------------------------------------------------------------------
if [[ $EUID -ne 0 ]]; then
  echo "Re-running installer with sudo"
  exec sudo --preserve-env=INSTALL_DIR,CFG_FILE,BIN_PATH,INSTALL_WIFI_HOTSPOT "$0" "$@"
fi

if [[ "$INSTALL_WIFI_HOTSPOT" == "1" ]]; then
  echo "Installing the optional Wi-Fi setup hotspot"
  bash ./scripts/wifi-setup.sh
fi

# ---------------------------------------------------------------------
# 3. Fetch or build the binary
# ---------------------------------------------------------------------
echo "Downloading pre-built binary"
bash ./scripts/get-binary.sh      # adjust if you add --arch/--release flags

# ---------------------------------------------------------------------
# 4. System service / cron hooks
# ---------------------------------------------------------------------
echo "Installing Tide Tracker service"
bash ./scripts/setup-tide-tracker.sh \
  --binary "$BIN_PATH" \
  --config "$CFG_FILE"

# ---------------------------------------------------------------------
# 4b. Reliability: stop the display going stale for weeks at a time
# ---------------------------------------------------------------------
# Wi-Fi power save wedges this board's brcmfmac chip after days-to-weeks, and
# volatile logs meant those failures left no evidence. harden-device.sh fixes
# both (plus the watchdog); net-selfheal recovers the link automatically
# instead of waiting for someone to pull the power.
echo "Applying device hardening (Wi-Fi power save, persistent logs, watchdog, self-heal)"
bash ./scripts/harden-device.sh

# ---------------------------------------------------------------------
# 5. Fin
# ---------------------------------------------------------------------
echo "✅ Installation complete!"
echo "  • Logs:  journalctl -u tide-tracker -f"
echo "  • Config: $CFG_FILE"
