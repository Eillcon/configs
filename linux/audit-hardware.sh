#!/usr/bin/env bash
# Read-only snapshot; run from a local graphical session on each machine.
set -u
section() { printf "\n--- %s ---\n" "$*"; }
run() { if command -v "$1" >/dev/null 2>&1; then "$@" || true; else printf "%s not installed\n" "$1"; fi; }
section "System and session"
uname -r; printf "Desktop=%s Session=%s\n" "${XDG_CURRENT_DESKTOP:-unknown}" "${XDG_SESSION_TYPE:-unknown}"
run lscpu | grep -E "^(Architecture|CPU\(s\)|Model name):" || true
section "Memory and storage"
free -m; df -h /
printf "Processes: "; ps -e --no-headers | wc -l
section "30-second CPU sample (leave system idle)"
read_cpu() { awk '/^cpu / { for (i=2;i<=9;i++) total+=$i; print total, $5+$6; exit }' /proc/stat; }
read -r t1 i1 < <(read_cpu); sleep 30; read -r t2 i2 < <(read_cpu)
awk -v t="$((t2-t1))" -v i="$((i2-i1))" 'BEGIN { if(t>0) printf "CPU busy excluding idle and I/O wait: %.2f%%\n",100*(t-i)/t }'
section "Desktop process PSS (KiB)"
for proc in mango quickshell kwin_wayland plasmashell; do
    while read -r pid; do
        [[ -n $pid ]] || continue
        awk -v p="$proc" -v n="$pid" '/^Pss:/ {printf "%s PID %s: %s KiB\n",p,n,$2}' "/proc/$pid/smaps_rollup" 2>/dev/null || true
    done < <(pgrep -x "$proc" || true)
done
section "Hardware drivers"
run lspci -k | grep -A3 -Ei "VGA|3D controller|network controller|audio device|ethernet" || true
run nvidia-smi --query-gpu=name,driver_version,memory.used,memory.total,utilization.gpu,power.draw --format=csv
if [[ -r /sys/module/nvidia_drm/parameters/modeset ]]; then cat /sys/module/nvidia_drm/parameters/modeset; fi
section "Display modes (run in the graphical session)"
if [[ ${XDG_CURRENT_DESKTOP:-} == *KDE* ]]; then run kscreen-doctor -o; else run wlr-randr; fi
section "Bluetooth"
run systemctl is-active bluetooth.service; run rfkill list bluetooth; run bluetoothctl list; run bluetoothctl show
section "Audio"
run wpctl status
section "Gaming and graphics packages"
pacman -Q | grep -E "^(linux-cachyos|linux-firmware|intel-ucode|nvidia|lib32-nvidia|cachyos-gaming|proton-cachyos|steam |wine|umu-launcher|gamemode|lib32-gamemode|gamescope|mangohud|lib32-mangohud|vulkan|lib32-vulkan|xorg-xwayland|bluez|wlr-randr|wdisplays|yazi)" || true
section "Repositories"
run pacman-conf --repo-list
