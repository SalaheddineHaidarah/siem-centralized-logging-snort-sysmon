#!/usr/bin/env bash
# Cross-source SOC correlation across auth.log, Snort IDS, web-tp syslog, and Sysmon JSON
set -euo pipefail

WINDOW_UTC="${1:-2026-12-21 17:05}"
CLIENT_IP="${CLIENT_IP:-192.168.56.11}"

echo "=== 1. SSH Authentication Events (auth.log) ==="
grep -E "Invalid user|Failed password|Accepted" /var/log/auth.log | grep "$CLIENT_IP" || true

echo ""
echo "=== 2. Snort IDS Alert Summary (/var/log/ids/snort.log) ==="
grep -o "\[1:[0-9]*:[0-9]*\] [^\[]*" /var/log/ids/snort.log | sort | uniq -c || true

echo ""
echo "=== 3. HTTP Lab Server Logs (web-tp) ==="
grep "web-tp" /var/log/syslog || true

echo ""
echo "=== 4. Sysmon EID 1 — Process Creation (UTC >= ${WINDOW_UTC}) ==="
jq -r --arg w "$WINDOW_UTC" 'select(.eid==1 and .utc >= $w) | "\(.utc) | pid=\(.pid) | \(.image) | \(.cmd) | parent=\(.parent)"' /var/log/remote/sysmon.json

echo ""
echo "=== 5. Sysmon EID 3 — Network Connections (UTC >= ${WINDOW_UTC}) ==="
jq -r --arg w "$WINDOW_UTC" 'select(.eid==3 and .utc >= $w) | "\(.utc) | pid=\(.pid) | \(.image) -> \(.dst_ip):\(.dst_port)"' /var/log/remote/sysmon.json

echo ""
echo "=== 6. Sysmon EID 11 & 22 — File Creation & DNS Queries (UTC >= ${WINDOW_UTC}) ==="
jq -r --arg w "$WINDOW_UTC" 'select((.eid==11 or .eid==22) and .utc >= $w) | "\(.utc) | eid=\(.eid) | \(.image) | \(.target // .query)"' /var/log/remote/sysmon.json
