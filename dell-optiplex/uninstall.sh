#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Remove the patched driver and go back to Ubuntu's own dell-smm-hwmon.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }
NAME=dell-smm-optiplex
for v in $(ls /var/lib/dkms/$NAME 2>/dev/null | grep -vE "^(kernel|original_module)"); do
  dkms remove "$NAME/$v" --all || true
  rm -rf "/usr/src/$NAME-$v"
done
systemctl stop coolercontrold 2>/dev/null || true
modprobe -r dell_smm_hwmon && modprobe dell_smm_hwmon
systemctl start coolercontrold 2>/dev/null || true
echo "Back on the stock driver: $(modinfo -F filename dell_smm_hwmon)"
