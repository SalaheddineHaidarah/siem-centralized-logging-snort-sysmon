#!/usr/bin/env bash
# Route Snort alerts via syslog (LOG_LOCAL5) into /var/log/ids/snort.log
set -euo pipefail

LAB_IFACE="${LAB_IFACE:-enp0s8}"
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

if ! grep -q "output alert_syslog: LOG_LOCAL5 LOG_ALERT" /etc/snort/snort.conf; then
    sed -i '/^# output alert_syslog:/a output alert_syslog: LOG_LOCAL5 LOG_ALERT' /etc/snort/snort.conf
    if ! grep -q "output alert_syslog: LOG_LOCAL5 LOG_ALERT" /etc/snort/snort.conf; then
        echo "output alert_syslog: LOG_LOCAL5 LOG_ALERT" >> /etc/snort/snort.conf
    fi
fi

cp "${REPO_ROOT}/configs/rsyslog/30-snort.conf" /etc/rsyslog.d/30-snort.conf
rsyslogd -N1
systemctl restart rsyslog
snort -T -c /etc/snort/snort.conf -i "$LAB_IFACE" 2>&1 | tail -n 5
echo "Snort -> rsyslog (/var/log/ids/snort.log) pipeline active."
