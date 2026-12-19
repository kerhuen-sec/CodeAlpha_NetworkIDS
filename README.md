# Network Intrusion Detection System (CodeAlpha Cyber Security Internship, Task 4)

A small network intrusion detection lab built with **Suricata** (network IDS) and **Wazuh** (monitoring dashboard). Traffic from an attacker machine is detected by Suricata, forwarded to Wazuh for visualisation, and a response script blocks the attacker automatically.

> **Ethical use:** every test in this project was run only against my own lab virtual machines.

---

## 1. Task requirements and where each one is met

| # | Requirement | Status | Evidence |
|---|---|---|---|
| 1 | Set up a network IDS (Suricata) | Done | Figures 1, 2 |
| 2 | Configure rules and alerts for suspicious activity | Done | Figures 3, 4, 8 |
| 3 | Monitor network traffic continuously | Done | Figures 1, 4, 5, 6 |
| 4 | Implement a response mechanism | Done (script-based, see section 7) | Figures 10, 11, 12, 13 |
| 5 | Visualise detected attacks (optional) | Done | Figures 6, 9, 13 |

## 2. Lab setup

| Machine | Address | Role |
|---|---|---|
| **Ubuntu 24.04** (VirtualBox) | 10.0.2.4 | Monitored host: Suricata, Wazuh agent, response script |
| **Kali Linux** (VirtualBox) | 10.0.2.15 | Wazuh server and dashboard, and the attacker machine |

Software: Suricata 8.0.8, Wazuh 4.14.11, Emerging Threats Open rules (about 53,700 rules), iptables, nmap.

```
 Kali (attacker + Wazuh server)  --- ping / nmap --->  Ubuntu (Suricata + Wazuh agent)
        10.0.2.15                                              10.0.2.4
              ^                                                    |
              |------- alerts (eve.json) via Wazuh agent ----------|
```

## 3. How it was built (summary)

**Kali: Wazuh server** (needs at least 4 GB RAM and 2 CPUs)
```bash
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh && sudo bash ./wazuh-install.sh -a
```

**Ubuntu: Suricata and rules**
```bash
sudo add-apt-repository ppa:oisf/suricata-stable -y
sudo apt update && sudo apt install -y suricata
sudo suricata-update                      # Emerging Threats Open rules
```
Custom rules go in `/var/lib/suricata/rules/local.rules` (file in this repo: `rules/local.rules`).

**Ubuntu: key edits in `/etc/suricata/suricata.yaml`**
```yaml
vars:
  address-groups:
    HOME_NET: "[10.0.2.4]"
    EXTERNAL_NET: "any"
default-rule-path: /var/lib/suricata/rules
rule-files:
  - suricata.rules
  - local.rules
af-packet:
  - interface: enp0s3
```

**Ubuntu: Wazuh agent** installed from the dashboard's "Deploy new agent" command (server address = Kali), then told to read Suricata's log with the block in `wazuh/ossec_localfile_block.xml`.

**Kali: dashboard rule** `wazuh/local_rules.xml` adds Wazuh rule 100100, which matches the Suricata ping alert.

## 4. Custom Suricata rules

| SID | Detects | Notes |
|---|---|---|
| 1000001 | ICMP echo requests (ping) sent to the monitored host | Simple rule used to prove detection and trigger the response |
| 1000002 | SYN port scan | Alerts when one source sends 20 or more SYN packets within 5 seconds |

## 5. Evidence

Each figure lists the machine, the command, what it shows, and the task requirement it supports.

### Figure 1: Services running
![Figure 1](screenshots/01_Services_Suricata_WazuhAgent_running.png)
- **Machine:** Ubuntu
- **Command:** `sudo systemctl status suricata --no-pager | grep -E "Active|Loaded"` and the same for `wazuh-agent`
- **Shows:** both services are enabled and `active (running)`.
- **Requirements:** 1 (IDS set up), 3 (continuous monitoring).

### Figure 2: Configuration test
![Figure 2](screenshots/02_Suricata_config_test_rules_loaded.png)
- **Machine:** Ubuntu
- **Command:** `sudo suricata -T -c /etc/suricata/suricata.yaml -v 2>&1 | grep -E "rule files processed|successfully loaded"`
- **Shows:** 2 rule files processed, over 53,000 rules loaded, 0 failed, configuration valid.
- **Requirements:** 1, 2.

### Figure 3: Custom rules
![Figure 3](screenshots/03_Custom_rules_local_rules.png)
- **Machine:** Ubuntu
- **Command:** `sudo cat /var/lib/suricata/rules/local.rules`
- **Shows:** the two custom rules (ping SID 1000001, port scan SID 1000002).
- **Requirement:** 2.

### Figure 4: Ping detected
![Figure 4](screenshots/04_Ping_detected_fast_log.png)
- **Machine:** Ubuntu (traffic generated from Kali with `ping -c 20 10.0.2.4`)
- **Command:** `sudo grep "LOCAL ICMP" /var/log/suricata/fast.log | tail -5`
- **Shows:** "LOCAL ICMP Ping Detected" alerts from 10.0.2.15 to 10.0.2.4. The Emerging Threats rule `GPL ICMP PING *NIX` (SID 2100366) also fires on the same packets.
- **Requirements:** 2, 3.

### Figure 5: Agent connected
![Figure 5](screenshots/05_Wazuh_agent_active.png)
- **Machine:** Kali (Wazuh dashboard, Agents)
- **Shows:** the Ubuntu agent is registered and `active`.
- **Requirement:** 3.

### Figure 6: Ping alerts in the dashboard
![Figure 6](screenshots/06_Wazuh_dashboard_ping_alerts.png)
- **Machine:** Kali (Threat Hunting, Events, last 24 hours)
- **Query:** `data.alert.signature: "LOCAL ICMP Ping Detected"`
- **Shows:** Suricata alerts forwarded to Wazuh, shown over time.
- **Requirements:** 3, 5.

### Figure 7: Attack simulation
![Figure 7](screenshots/07_Attack_nmap_scan_from_Kali.png)
- **Machine:** Kali
- **Command:** `sudo nmap -sS -p 1-1000 10.0.2.4`
- **Shows:** a SYN port scan launched against the lab host.
- **Requirement:** attack test for 2 and 3.

### Figure 8: Port scan detected
![Figure 8](screenshots/08_Port_scan_detected_fast_log.png)
- **Machine:** Ubuntu
- **Command:** `sudo grep "Port Scan" /var/log/suricata/fast.log | tail -3`
- **Shows:** "LOCAL Possible Port Scan (SYN)" from 10.0.2.15. The rule uses a threshold (`type both`), so a scan produces one alert per 5-second window rather than one per packet.
- **Requirements:** 2, 3.

### Figure 9: Port scan alert in the dashboard
![Figure 9](screenshots/09_Wazuh_dashboard_scan_alerts.png)
- **Machine:** Kali (Threat Hunting, Events)
- **Query:** `data.alert.signature: "LOCAL Possible Port Scan (SYN)"`
- **Shows:** the scan alert visible for analysis.
- **Requirements:** 3, 5.

### Figure 10: Attacker blocked automatically
![Figure 10](screenshots/10_Active_response_ping_blocked.png)
- **Machine:** Kali
- **Command:** `ping -O -c 15 10.0.2.4`
- **Shows:** one reply, then "no answer yet" for the remaining pings, because the response script blocked ICMP from Kali after the first alert.
- **Requirement:** 4.

### Figure 11: Firewall rule created by the response
![Figure 11](screenshots/11_Active_response_iptables_rule.png)
- **Machine:** Ubuntu
- **Command:** `sudo iptables -L INPUT -n | grep 10.0.2.15`
- **Shows:** a `DROP` rule for source 10.0.2.15 (protocol `1` = ICMP), created without any manual command.
- **Requirement:** 4.

### Figure 12: Block and automatic unblock
![Figure 12](screenshots/12_Active_response_log_blocked_unblocked.png)
- **Machine:** Ubuntu
- **Command:** `sudo grep ids-responder /var/ossec/logs/active-responses.log | tail -4`
- **Shows:** each `BLOCKED` line followed by an `UNBLOCKED` line exactly 120 seconds later.
- **Requirement:** 4.

### Figure 13: Rule 100100 in the dashboard
![Figure 13](screenshots/13_Wazuh_dashboard_response_rule_100100.png)
- **Machine:** Kali (Threat Hunting, Events)
- **Query:** `rule.id: 100100`
- **Shows:** Wazuh rule 100100 (level 10, "Suricata: ICMP ping detected from 10.0.2.15, response triggered") matching the ping alerts on agent `kike` (918 hits at the time of capture).
- **Requirements:** 4, 5.

> **Note on time zones:** the Wazuh dashboard (Kali) and the response log (Ubuntu) use different time zones, so the same events appear about 6 hours apart (for example, 20:17 on Dec 17 in the dashboard and 02:17 on Dec 18 in the response log).

## 6. Results

- Suricata detected ICMP pings and a SYN port scan from the attacker, using both custom rules and Emerging Threats rules.
- Wazuh received the alerts from the agent and showed them in Threat Hunting, with a custom rule (100100) for the ping alerts.
- After the ping alert fired, the response script blocked the attacker's ICMP traffic within seconds and removed the block after 120 seconds, repeating the cycle on each new alert.

## 7. Response mechanism and an honest note

The response is `scripts/ids-responder.sh`, running on the Ubuntu host. It watches Suricata's `fast.log`; when the ping rule fires it adds an iptables `DROP` rule for the attacker's ICMP traffic and removes it after 120 seconds.

I first tried Wazuh's built-in active response (files in `wazuh/attempted-active-response/`). The script worked when tested by hand, Wazuh rule 100100 fired, and the agent received the command configuration, but the manager never executed the response automatically in my lab. With limited time I did not find the root cause, so I implemented the response with a local script instead. The Wazuh rule 100100 is still used to show the same alerts in the dashboard.

## 8. Problems met and how they were fixed

| Problem | Fix |
|---|---|
| Wazuh installer stopped on its hardware check (under 4 GB RAM / 2 CPUs) | Gave the VM more memory and CPUs |
| Both VMs showed the same address (10.0.2.15) on VirtualBox's default NAT, so the agent could not reach the server | Put the VMs on a shared network so each had its own address |
| Agent was pointing at its own address | Set the agent's server address to the Wazuh server (Kali) |
| Suricata failed with `eth0: No such device` | Changed the capture interface to `enp0s3` |
| Custom rule file was not loaded | Added `local.rules` to `rule-files` in `suricata.yaml` |
| Duplicate configuration blocks after pasting twice | Removed the duplicates and validated the config before restarting |
| Wazuh active response did not trigger | Used the local response script (section 7) |

## 9. Limitations and next steps

- The response blocks ICMP only; a real deployment would block more carefully and avoid blocking legitimate hosts.
- The responder script does not restart automatically after a reboot. A systemd service would fix that.
- The ping rule is deliberately simple and would be noisy on a real network. It is used here to prove detection and response.
- Next steps: find out why the Wazuh active response did not execute, run Suricata in IPS mode for inline blocking, and add a response to the port-scan rule.

## 10. Repository contents

```
rules/local.rules                          custom Suricata rules
scripts/ids-responder.sh                   automated response script (used)
wazuh/local_rules.xml                      Wazuh rule 100100
wazuh/ossec_localfile_block.xml            makes the agent read Suricata's eve.json
wazuh/attempted-active-response/           first attempt using Wazuh active response
screenshots/                               evidence, figures 1 to 13
```
