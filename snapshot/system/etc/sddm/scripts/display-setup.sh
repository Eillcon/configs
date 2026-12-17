#!/bin/sh

/usr/share/sddm/scripts/Xsetup

exec > /var/log/sddm-display.log 2>&1

echo "===== BEFORE ====="
date
xrandr --query

echo "===== EXPORTED PROFILE ====="
cat /var/lib/impasto/appearance/displays.json

echo "===== CONNECTED HARDWARE ====="
for d in /sys/class/drm/card*-*; do
    [ -f "$d/status" ] || continue
    echo "$d"
    cat "$d/status"
    sha256sum "$d/edid"
done

echo "===== APPLYING PROFILE ====="
/usr/bin/python3 /etc/sddm/scripts/display-profile.py
echo "Exit status: $?"

echo "===== AFTER ====="
xrandr --query

exit 0
