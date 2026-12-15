#!/usr/bin/env bash
# Usage: sample.sh [seconds] [PID ...]. Read-only. Counts processes visible here.
# Run outside PID isolation for desktop measurements. Record theme, outputs,
# active clients, menu state and cold/warm session age alongside each sample.
# Default PID selection includes every current-user mmsg. Pass explicit PIDs
# when multiple sessions or short-lived queries could contaminate the sample.
set -euo pipefail
export LC_ALL=C
seconds=${1-30}
if (( $# )); then shift; fi
[[ $seconds =~ ^[1-9][0-9]*$ ]] || { echo 'Expected positive whole seconds' >&2; exit 2; }
if (( ! $# )); then
    mapfile -t pids < <(pgrep -u "$UID" -x 'quickshell|mango|mmsg' || :)
    set -- "${pids[@]}"
fi
(( $# )) || { echo 'No desktop processes visible. Check PID namespace.' >&2; exit 1; }
declare -A initial_ticks initial_start
snapshot() {
    local phase=$1 pid line pss dirty
    shift
    local -a fields processes
    read -r uptime _ </proc/uptime
    read -r _ user nice system idle wait irq softirq steal _ </proc/stat
    busy=$((user+nice+system+irq+softirq+steal))
    total=$((busy+idle+wait))
    processes=(/proc/[0-9]*)
    printf '%s uptime_s=%s processes=%d busy_ticks=%d total_ticks=%d\n' "$phase" "$uptime" "${#processes[@]}" "$busy" "$total"
    free -m
    for pid; do
        [[ $pid =~ ^[1-9][0-9]*$ ]] || { echo 'Invalid PID' >&2; exit 2; }
        read -r line <"/proc/$pid/stat"
        # Strip through the last ')' to tolerate spaces in comm. Array starts at field 3.
        read -ra fields <<< "${line##*) }"
        ticks=$((fields[11]+fields[12]))
        if [[ $phase == start ]]; then
            initial_ticks[$pid]=$ticks
            initial_start[$pid]=${fields[19]}
        fi
        [[ ${fields[19]} == "${initial_start[$pid]}" ]] || { echo 'PID reused' >&2; exit 1; }
        read -r pss dirty < <(awk '/^Pss:/ {p=$2} /^Private_Dirty:/ {d=$2}
            END {if (p!="" && d!="") print p,d}' "/proc/$pid/smaps_rollup")
        printf 'pid=%d name=%s delta_ticks=%d pss_KiB=%d private_dirty_KiB=%d\n' \
            "$pid" "$(<"/proc/$pid/comm")" "$((ticks-initial_ticks[$pid]))" "$pss" "$dirty"
    done
}
printf 'clock_Hz=%s online_cpus=%s\n' "$(getconf CLK_TCK)" "$(getconf _NPROCESSORS_ONLN)"
df -h /
snapshot start "$@"
start_busy=$busy start_total=$total
sleep "$seconds"
snapshot end "$@"
awk -v b="$((busy-start_busy))" -v t="$((total-start_total))" \
    'BEGIN {if (t<=0) exit 1; printf "system_busy_pct=%.3f (%d/%d ticks, includes steal)\n",100*b/t,b,t}'
