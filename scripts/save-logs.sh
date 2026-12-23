#!/usr/bin/env bash
# Adds the log lines written since the last save to one file per day on the SD
# card. Logs are kept in RAM (see harden-device.sh), so without this they are
# gone after a reboot. Run by save-logs.service.
set -euo pipefail

LOG_DIR="${LOG_DIR:-/var/log/tide-tracker}"
# In RAM on purpose: after a reboot the journal starts again, and so should this.
CURSOR="${CURSOR:-/run/save-logs.cursor}"
KEEP_DAYS=30

mkdir -p "$LOG_DIR"
# -b: only this boot, or logs an earlier setup left in /var/log/journal would be
# copied again after every reboot.
journalctl -b --quiet --no-pager -o short-iso --cursor-file="$CURSOR" >>"$LOG_DIR/$(date +%F).log"
find "$LOG_DIR" -name '*.log' -mtime "+$KEEP_DAYS" -delete
