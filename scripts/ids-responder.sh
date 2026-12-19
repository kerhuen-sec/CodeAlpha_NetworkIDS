#!/bin/bash
# Automated response for the lab IDS (run as root on the monitored Ubuntu host).
# Watches Suricata's fast.log; when the custom ICMP ping rule fires, it blocks the
# attacker's ICMP traffic with iptables and removes the block after 120 seconds.
LOG=/var/ossec/logs/active-responses.log
tail -Fn0 /var/log/suricata/fast.log | while read -r line; do
  case "$line" in
    *"LOCAL ICMP Ping Detected"*)
      ip=$(echo "$line" | sed -n 's/.*{ICMP} \([0-9.]*\):.*/\1/p')
      [ -z "$ip" ] && continue
      if ! iptables -C INPUT -s "$ip" -p icmp -j DROP 2>/dev/null; then
        iptables -I INPUT -s "$ip" -p icmp -j DROP
        echo "$(date '+%Y/%m/%d %H:%M:%S') ids-responder: BLOCKED ICMP from $ip" >> $LOG
        ( sleep 120; iptables -D INPUT -s "$ip" -p icmp -j DROP; echo "$(date '+%Y/%m/%d %H:%M:%S') ids-responder: UNBLOCKED ICMP from $ip" >> $LOG ) &
      fi ;;
  esac
done
