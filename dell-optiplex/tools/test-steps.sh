#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Check that the BIOS hands the fan over: step through high, lowest and low and watch the real RPM.
set -u
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }
d=$(dirname "$(grep -l '^dell_smm$' /sys/class/hwmon/hwmon*/name)")
P=/sys/module/dell_smm_hwmon/parameters/smooth
systemctl stop coolercontrold 2>/dev/null
echo N > $P
trap 'echo 2 > $d/pwm1_enable; echo Y > $P; systemctl start coolercontrold 2>/dev/null; echo "fan returned to BIOS"' EXIT
echo 1 > "$d/pwm1_enable" || { echo "manual mode refused: this model is not handed over"; exit 2; }
for step in "high 255" "lowest 0" "low 128"; do
  set -- $step
  echo "$2" > "$d/pwm1"
  for i in 2 4 6 8 10 12; do sleep 2; echo "$1 t+${i}s rpm=$(cat $d/fan1_input)"; done
done
