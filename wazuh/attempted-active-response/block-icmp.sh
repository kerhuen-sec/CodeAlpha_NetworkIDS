#!/bin/bash
# First attempt: Wazuh active-response script (installed on the Ubuntu agent).
# Tested manually and it blocked/unblocked correctly, but the Wazuh manager did not
# trigger it automatically in this lab. See the README, section 7.
read INPUT_JSON
ACTION=$(echo "$INPUT_JSON" | python3 -c "import sys,json;print(json.load(sys.stdin)['command'])")
SRCIP=$(echo "$INPUT_JSON" | python3 -c "import sys,json;print(json.load(sys.stdin)['parameters']['alert']['data']['src_ip'])")
LOG=/var/ossec/logs/active-responses.log
[ -z "$SRCIP" ] && exit 1
case "$ACTION" in
  add)
    iptables -C INPUT -s "$SRCIP" -p icmp -j DROP 2>/dev/null || iptables -I INPUT -s "$SRCIP" -p icmp -j DROP
    echo "$(date '+%Y/%m/%d %H:%M:%S') block-icmp: BLOCKED ICMP from $SRCIP" >> $LOG ;;
  delete)
    while iptables -C INPUT -s "$SRCIP" -p icmp -j DROP 2>/dev/null; do iptables -D INPUT -s "$SRCIP" -p icmp -j DROP; done
    echo "$(date '+%Y/%m/%d %H:%M:%S') block-icmp: UNBLOCKED ICMP from $SRCIP" >> $LOG ;;
esac
exit 0
