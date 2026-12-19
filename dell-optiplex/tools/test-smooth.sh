#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Check smooth speed: hold 25%, 50% and 75% for 30 s each and report how steady the fan is.
set -u
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }
d=$(dirname "$(grep -l '^dell_smm$' /sys/class/hwmon/hwmon*/name)")
M=/sys/module/dell_smm_hwmon/parameters
lo=$(cat $M/smooth_min_rpm); hi=$(cat $M/smooth_max_rpm)
systemctl stop coolercontrold 2>/dev/null
trap 'echo 2 > $d/pwm1_enable; systemctl start coolercontrold 2>/dev/null; echo "fan returned to BIOS"' EXIT
echo 1 > "$d/pwm1_enable"
for p in 64 128 192; do
  echo $p > "$d/pwm1"; v=()
  for i in $(seq 1 60); do sleep 0.5; [ $i -gt 24 ] && v+=($(cat $d/fan1_input)); done
  printf 'pwm=%3s target=%4s rpm: ' $p $((lo + (hi - lo) * p / 255))
  printf '%s\n' "${v[@]}" | awk '{s+=$1;q+=$1*$1; if(m==""||$1<m)m=$1; if($1>M)M=$1} END {printf "mean=%d min=%d max=%d sd=%d\n", s/NR, m, M, sqrt(q/NR-(s/NR)^2)}'
done
