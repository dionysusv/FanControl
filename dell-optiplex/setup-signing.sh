#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Create a Machine Owner Key (MOK) for signing the patched driver and queue it
# for enrolment. Needed once, only when Secure Boot is on.
# After running this, reboot and choose "Enroll MOK" on the blue MOK Manager screen.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }
K=/var/lib/shim-signed/mok
mkdir -p "$K"
if [ ! -f "$K/MOK.priv" ] || [ ! -f "$K/MOK.der" ]; then
  cfg=$(mktemp)
  cat > "$cfg" <<'CNF'
[ req ]
distinguished_name = dn
x509_extensions = ext
prompt = no
[ dn ]
CN = Dell fan driver signing key
[ ext ]
basicConstraints = critical,CA:FALSE
keyUsage = digitalSignature
extendedKeyUsage = codeSigning,1.3.6.1.4.1.2312.16.1.2
subjectKeyIdentifier = hash
CNF
  openssl req -new -x509 -newkey rsa:2048 -nodes -days 36500 -config "$cfg" \
    -keyout "$K/MOK.priv" -outform DER -out "$K/MOK.der"
  chmod 600 "$K/MOK.priv"
  rm -f "$cfg"
fi
if mokutil --test-key "$K/MOK.der" 2>/dev/null | grep -q 'already enrolled'; then
  echo "Signing key is already enrolled. Run install.sh."
  exit 0
fi
echo "Choose a one-time password. You type it again on the blue screen after rebooting."
mokutil --import "$K/MOK.der"
echo "Now reboot, choose Enroll MOK > Continue > Yes, type the password, then Reboot."
