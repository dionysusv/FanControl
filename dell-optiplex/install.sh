#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Install the patched dell-smm-hwmon with DKMS so it is rebuilt and signed for every new kernel.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
NAME=dell-smm-optiplex
VER=1.4
SRC=/usr/src/$NAME-$VER
apt-get install -y dkms
mkdir -p "$SRC"
cp "$HERE/dell-smm-hwmon.c" "$HERE/Makefile" "$HERE/dkms.conf" "$SRC/"
for v in $(ls /var/lib/dkms/$NAME 2>/dev/null | grep -vE "^(kernel|original_module)"); do
  dkms remove "$NAME/$v" --all >/dev/null 2>&1 || true
done
dkms add "$NAME/$VER"
dkms install "$NAME/$VER"
echo "--- installed: $(modinfo -F filename dell_smm_hwmon)"
echo "--- signed by: $(modinfo -F signer dell_smm_hwmon)"
# Load the new driver now (the fan goes back to the BIOS for a moment)
systemctl stop coolercontrold 2>/dev/null || true
modprobe -r dell_smm_hwmon && modprobe dell_smm_hwmon
systemctl start coolercontrold 2>/dev/null || true
echo "--- done"
