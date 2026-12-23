#!/usr/bin/env bash
# Sanitized Ubuntu central rsyslog + Snort collector bootstrap (host-only lab)
set -euo pipefail

LAB_IFACE="${LAB_IFACE:-enp0s8}"
LAB_IP="${LAB_IP:-192.168.56.10/24}"
LAB_NET="${LAB_NET:-192.168.56.0/24}"
LAB_USER="${LAB_USER:-labuser}"

# 1. Hostname, timezone & NTP sync
hostnamectl set-hostname srv-log
grep -q 'srv-log' /etc/hosts || echo "127.0.1.1 srv-log" >> /etc/hosts
timedatectl set-timezone Africa/Casablanca
timedatectl set-ntp true

# 2. Optional lab user (requires LAB_USER_PASS env var — never hardcode secrets)
if [ -n "${LAB_USER_PASS:-}" ] && ! id "$LAB_USER" >/dev/null 2>&1; then
    useradd -m -s /bin/bash "$LAB_USER"
    echo "${LAB_USER}:${LAB_USER_PASS}" | chpasswd
fi

# 3. Configure host-only network interface
if command -v nmcli >/dev/null 2>&1; then
    nmcli con delete "tp-hostonly" 2>/dev/null || true
    nmcli con add type ethernet ifname "$LAB_IFACE" con-name "tp-hostonly" \
        ipv4.method manual ipv4.addresses "$LAB_IP" autoconnect yes
    nmcli con up "tp-hostonly"
else
    ip addr flush dev "$LAB_IFACE"
    ip addr add "$LAB_IP" dev "$LAB_IFACE"
    ip link set "$LAB_IFACE" up
fi

# 4. Prepare remote & IDS log directories and deploy rsyslog central config
mkdir -p /var/log/remote /var/log/ids
chown syslog:adm /var/log/remote /var/log/ids
cp "$(dirname "$0")/../../configs/rsyslog/10-central.conf" /etc/rsyslog.d/10-central.conf
rsyslogd -N1
systemctl restart rsyslog

# 5. Install Snort, jq, curl, ufw
export DEBIAN_FRONTEND=noninteractive
echo "snort snort/interface string ${LAB_IFACE}" | debconf-set-selections
echo "snort snort/address_range string ${LAB_NET}" | debconf-set-selections
echo "snort snort/startup select manual" | debconf-set-selections
apt-get update -qq
apt-get install -y -qq snort jq curl ufw
systemctl disable --now snort || true

if ufw status | grep -q "Status: active"; then
    ufw allow from "$LAB_NET" to any port 514
fi

echo "Central collector ready on ${LAB_IP} (UDP/TCP 514)."
