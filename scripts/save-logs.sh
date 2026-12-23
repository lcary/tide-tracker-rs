#!/usr/bin/env bash
# Adds the log lines written since the last save to one file per day on the SD
# card. Logs are kept in RAM (see harden-device.sh), so without this they are
# gone after a reboot. Run by save-logs.service.
#
#   save-logs.sh          save once
#   save-logs.sh --watch  save 5 minutes after boot, every hour, and right after
#                         an error is logged
set -euo pipefail

LOG_DIR="${LOG_DIR:-/var/log/tide-tracker}"
# In RAM on purpose: after a reboot the journal starts again, and so should this.
CURSOR="${CURSOR:-/run/save-logs.cursor}"
KEEP_DAYS=30

save() {
    local log
    log="$LOG_DIR/$(date +%F).log"
    mkdir -p "$LOG_DIR"
    # The lock keeps two saves at once from writing the same lines twice.
    # -b: only this boot, or logs an earlier setup left in /var/log/journal would
    # be copied again after every reboot.
    # sync: Linux may otherwise hold the lines in RAM for another 30 seconds.
    flock "$CURSOR.lock" \
        journalctl -b --quiet --no-pager -o short-iso --cursor-file="$CURSOR" >>"$log" &&
        sync "$log" &&
        find "$LOG_DIR" -name '*.log' -mtime "+$KEEP_DAYS" -delete
}

if [[ "${1:-}" != "--watch" ]]; then
    save
    exit
fi

# A failed save must not end the loop: the next one picks up the same lines.
exec 3< <(exec journalctl --follow --lines=0 --quiet --priority=err --output=cat)
wait_for=300
while :; do
    status=0
    read -r -t "$wait_for" -u 3 _ || status=$?
    if ((status == 0)); then
        # An error. Give related lines a moment to arrive, skip the rest of a
        # burst, and then pause so a repeating error can't wear out the card.
        sleep 2
        read -r -N 100000 -t 1 -u 3 _ || true
        save || true
        sleep 60
    elif ((status > 128)); then
        # No error for $wait_for seconds: time for the regular save.
        save || true
    else
        echo "journalctl stopped; systemd will start this again"
        save || true
        exit 1
    fi
    wait_for=3600
done
