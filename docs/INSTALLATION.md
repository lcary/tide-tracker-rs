# Installation

Detailed installation steps are listed below.

## WiFi Connect Integration (optional, off by default)

The setup hotspot is experimental: it has not worked reliably for users and needs much more testing on real devices before it is enabled again. Until then, `install.sh` does not install it. Set up WiFi with Raspberry Pi Imager before first boot, or on the Pi with `sudo nmcli --ask device wifi connect "<network name>"`.

If you opt in, WiFi Connect provides a captive portal for WiFi setup on headless devices. When no internet connection is detected at startup, it automatically creates a "TideTracker-Setup" hotspot (password: "pi-tides") for configuration.

### Installation
```bash
sudo ./scripts/wifi-setup.sh
# or, as part of the full install:
INSTALL_WIFI_HOTSPOT=1 ./install.sh
```

### Usage
- **Automatic**: Service runs on boot, activates portal when offline
- **Manual**: `sudo systemctl start wifi-connect.service`
- **Monitor**: `journalctl -u wifi-connect.service -f`
- **Update**: `sudo ./scripts/wifi-update.sh` (updates connectivity script only)

### Disable

If an earlier install enabled the hotspot, turn it off with:

```bash
sudo systemctl disable --now wifi-connect.service
```

### Troubleshooting
```bash
# Check status
systemctl status wifi-connect.service

# Test connectivity  
ping -c 3 1.1.1.1

# Manual debug mode
sudo systemctl stop wifi-connect.service
sudo /usr/local/sbin/wifi-connect --portal-ssid "TideTracker-Setup" --portal-passphrase "pi-tides"
```

## Systemd Integration

We use systemd to run the tide tracker service.

### 1. Install Binary
```bash
sudo cp target/release/tide-tracker /usr/local/bin/
sudo chmod +x /usr/local/bin/tide-tracker
```

### 2. Create Service File
Create `/etc/systemd/system/tide-tracker.service`:
```ini
[Unit]
Description=Tide Tracker Display Update
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/tide-tracker
User=root
Group=root
StandardOutput=journal
StandardError=journal

# Memory limits for Raspberry Pi
MemoryMax=4M
MemoryHigh=2M

# Security hardening
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
ProtectKernelTunables=true
ProtectControlGroups=true
RestrictRealtime=true
```

### 3. Create Timer File
Create `/etc/systemd/system/tide-tracker.timer`:
```ini
[Unit]
Description=Update tide tracker every 10 minutes
Requires=tide-tracker.service

[Timer]
OnBootSec=2min
OnUnitActiveSec=10min
AccuracySec=1min

[Install]
WantedBy=timers.target
```

### 4. Enable and Start
```bash
sudo systemctl daemon-reload
sudo systemctl enable tide-tracker.timer
sudo systemctl start tide-tracker.timer

# Check status
sudo systemctl status tide-tracker.timer
sudo journalctl -u tide-tracker.service -f
```

## Looking After the SD Card

A failed SD card stops the tide tracker, and losing power while the card is being written to can damage it.

- **Shut down before unplugging** when you can: run `sudo poweroff` and wait about 15 seconds.
- **Use Raspberry Pi OS Lite.** The full desktop doesn't fit well in the Zero 2 W's memory, so it writes a lot to swap on the card.
- **Use a "high endurance" card** from a known brand.

`install.sh` also runs `scripts/harden-device.sh`, which keeps routine writes off the card:

- **Logs are kept in RAM and saved to the card in batches:** 5 minutes after boot, then every hour, within seconds of an error, and at every shutdown or reboot. They are in `/var/log/tide-tracker`, one file per day, for 30 days. If someone pulls the plug, up to an hour of ordinary messages is lost.
- **Swap is only used when memory is nearly full.**

To write every log line to the card as it happens while you debug a problem, run this on the Pi. Run it again without `PERSIST_LOGS=1` to go back.
```bash
sudo PERSIST_LOGS=1 bash scripts/harden-device.sh
```
