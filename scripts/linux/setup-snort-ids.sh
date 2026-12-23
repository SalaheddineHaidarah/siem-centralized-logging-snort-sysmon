#!/usr/bin/env bash
# Configure Snort 2.9 base settings and deploy custom rules
set -euo pipefail

LAB_IFACE="${LAB_IFACE:-enp0s8}"
LAB_NET="${LAB_NET:-192.168.56.0/24}"
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

[ -f /etc/snort/snort.conf.orig ] || cp /etc/snort/snort.conf /etc/snort/snort.conf.orig
cp /etc/snort/snort.conf.orig /etc/snort/snort.conf

sed -i "s|^ipvar HOME_NET .*|ipvar HOME_NET ${LAB_NET}|" /etc/snort/snort.conf
sed -i 's|^# *include threshold.conf|include threshold.conf|' /etc/snort/snort.conf
cp "${REPO_ROOT}/configs/snort/local.rules" /etc/snort/rules/local.rules

snort -T -c /etc/snort/snort.conf -i "$LAB_IFACE"
echo "Snort base configuration validated."
