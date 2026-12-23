#!/usr/bin/env bash
# Add rate-limiting event_filter for TCP SYN scan burst (SID 1000002)
set -euo pipefail

if ! grep -q "sig_id 1000002" /etc/snort/threshold.conf; then
    cat <<'EOF' >> /etc/snort/threshold.conf

# Limit R2 (TCP SYN port-scan burst) to 1 alert per source IP per minute
event_filter gen_id 1, sig_id 1000002, type limit, track by_src, count 1, seconds 60
EOF
fi

tail -n 5 /etc/snort/threshold.conf
