# Centralized SIEM Logging, Sysmon Telemetry & Snort IDS Correlation Lab

A complete **host-only SOC / Blue-Team detection lab** built at **ISMAGI Rabat (CI3 — Cybersecurity & Cloud Computing)** combining **centralized rsyslog collection**, **Windows Sysmon JSON telemetry**, **Snort 2.9 custom IDS signatures**, alert-noise tuning (`event_filter`), and **cross-source incident correlation** across an 8-stage simulated attack chain.

> **Author:** Salaheddine Haidarah (`Haidarah Salaheddine`) — [GitHub](https://github.com/SalaheddineHaidarah) · [Portfolio](https://salaheddinehaidarah.github.io/) · [LinkedIn](https://www.linkedin.com/in/salaheddine-haidarah-887261223/)

---

## Lab Architecture

```mermaid
flowchart LR
    WIN["Windows 10 Client<br/>192.168.56.11<br/>Sysmon + PowerShell Forwarder"] -- "TCP/UDP 514<br/>(JSON + Syslog)" --> RSYSLOG["Ubuntu Central Collector<br/>srv-log · 192.168.56.10<br/>rsyslog 10-central.conf"]
    WIN -- "ICMP / SYN Scan / SSH / HTTP 8080" --> SNORT["Snort 2.9 IDS Sensor<br/>6 Custom Rules + threshold.conf"]
    SNORT -- "LOG_LOCAL5<br/>30-snort.conf" --> IDS_LOG["/var/log/ids/snort.log"]
    RSYSLOG -- "$programname == sysmon" --> SYSMON_JSON["/var/log/remote/sysmon.json"]
    RSYSLOG -- "Dynamic Host/Program" --> REMOTE_LOG["/var/log/remote/%HOSTNAME%/*.log"]
    RSYSLOG -- "Local Auth & HTTP" --> AUTH_WEB["/var/log/auth.log & syslog (web-tp)"]
    IDS_LOG --> CORR["SOC Correlation Pipeline<br/>(jq + grep UTC timeline)"]
    SYSMON_JSON --> CORR
    AUTH_WEB --> CORR
```

---

## Custom Snort 2.9 Detection Signatures (`configs/snort/local.rules`)

| Rule | SID | Trigger Condition | MITRE ATT&CK | Observed Lab Alerts |
| :--- | :--- | :--- | :--- | :--- |
| **R1** | `1000001` | ICMP Echo Request (`itype:8`) targeting `$HOME_NET` | T1018 — Remote System Discovery | `4` |
| **R2** | `1000002` | `>20` TCP SYN packets from same source in `5s` (rate-limited via `event_filter`) | T1046 — Network Service Discovery | `1` *(throttled)* |
| **R3** | `1000003` | `>5` TCP connections to `22/tcp` from same source in `60s` | T1110 — Brute Force / SSH Enum | `6` |
| **R4** | `1000004` | HTTP URI on `8080/tcp` containing `cmd=` (webshell indicator) | T1505.003 — Web Shell | `1` |
| **R5** | `1000005` | `.ps1` download over HTTP `8080` with `PowerShell` User-Agent | T1105 — Ingress Tool Transfer | `1` |
| **R6** | `1000006` | HTTP request on `8080/tcp` with `sqlmap` User-Agent | T1595.002 — Vulnerability Scanning | `1` |

Alert storm prevention is enforced via `configs/snort/threshold.conf`:
```text
event_filter gen_id 1, sig_id 1000002, type limit, track by_src, count 1, seconds 60
```

---

## Repository Layout

```text
.
├── configs/
│   ├── rsyslog/
│   │   ├── 10-central.conf          # UDP/TCP 514 ingestion + Sysmon JSON & dynamic host routing
│   │   └── 30-snort.conf            # Isolates LOG_LOCAL5 Snort alerts to /var/log/ids/snort.log
│   └── snort/
│       ├── local.rules              # 6 custom detection signatures (SID 1000001–1000006)
│       └── threshold.conf           # Rate-limiting filter for TCP SYN port-scan noise
├── scripts/
│   ├── linux/
│   │   ├── setup-central-collector.sh
│   │   ├── setup-snort-ids.sh
│   │   ├── enable-snort-syslog.sh
│   │   ├── add-snort-event-filter.sh
│   │   └── correlate-attack.sh      # Cross-log SOC correlation (auth.log + snort.log + sysmon.json)
│   └── windows/
│       ├── simulate-sysmon-events.ps1
│       ├── attack-phase1-recon-ssh.ps1
│       └── attack-phase2-download-webshell.ps1
└── evidence/
    ├── snort-alerts-sample.log      # Captured Snort alert telemetry from lab execution
    └── web-tp-sample.log            # Captured HTTP/8080 access logs correlated with R4/R5/R6
```

---

## Multi-Source Attack Correlation Workflow

During the controlled exercise (host-only segment `192.168.56.0/24`), each phase executed from the Windows client (`192.168.56.11`) was correlated in **UTC** across **3 independent log sources**:

1. **Reconnaissance & Port Scan (E1–E2):** Sysmon **EID 1** (`PING.EXE`, `powershell.exe`) + **EID 3** (`NetworkConnect` to `192.168.56.10`) ↔ Snort **SID 1000001** (ICMP) & **SID 1000002** (TCP SYN burst, capped to 1 alert/min).
2. **SSH User Enumeration (E3):** `sshd` `Invalid user` / `preauth` entries in `/var/log/auth.log` ↔ Snort **SID 1000003** (`SSH connexions repetees`).
3. **Payload Staging & Execution (E6–E7):** `web-tp` HTTP 200 GET `/maj.ps1` ↔ Snort **SID 1000005** (`.ps1` + PowerShell UA) ↔ Sysmon **EID 1** (`powershell -ExecutionPolicy Bypass`), **EID 11** (`FileCreate`), and **EID 22** (DNS query `c2.ci3-lab.example`).
4. **Webshell & Scanner Probe (E8):** `web-tp` HTTP 404 GET `/shell.php?cmd=whoami` ↔ Snort **SID 1000004** (`cmd=`) + **SID 1000006** (`sqlmap`).

Run the correlation pipeline on the collector:
```bash
bash scripts/linux/correlate-attack.sh "2026-12-21 17:05"
```

---

## Security & Scope Disclaimer

All scripts, rules, and attack simulations in this repository were designed exclusively for an **isolated VirtualBox host-only lab (`192.168.56.0/24`)**. Credentials have been replaced with environment variables (`LAB_USER_PASS`). Never run attack simulations against unauthorized networks.
