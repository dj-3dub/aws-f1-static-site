#!/bin/bash

LOG_MAIN="/var/log/auto-update.log"
LOG_PKGS="/var/log/auto-update-packages.log"
DATE=$(date)

echo "[ $DATE ] Starting system update..." >> "$LOG_MAIN"
echo "==== $DATE ====" >> "$LOG_PKGS"

# Save current kernel
CURRENT_KERNEL=$(uname -r)

# Refresh the package index, then record what is going to be upgraded
apt update >> "$LOG_MAIN" 2>&1
apt list --upgradable 2>/dev/null | tail -n +2 >> "$LOG_PKGS"

# Run updates
apt -y upgrade >> "$LOG_MAIN" 2>&1
apt -y autoremove >> "$LOG_MAIN" 2>&1

# Compare the newest installed kernel with the running one, e.g. 6.8.0-45-generic
NEW_KERNEL=$(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'linux-image-[0-9]*' 2>/dev/null |
    awk '$1 == "ii" { sub(/^linux-image-/, "", $2); print $2 }' | sort -V | tail -n 1)

if [ -n "$NEW_KERNEL" ] && [ "$NEW_KERNEL" != "$CURRENT_KERNEL" ]; then
    echo "[ $DATE ] Kernel was updated. Manual reboot recommended." | tee -a "$LOG_MAIN"
    echo "REBOOT REQUIRED (Kernel update): $NEW_KERNEL" >> "$LOG_PKGS"
else
    echo "[ $DATE ] No kernel update detected. No reboot needed." >> "$LOG_MAIN"
fi

echo -e "\n" >> "$LOG_PKGS"
