#!/bin/bash
# Block UDP flood
iptables -A INPUT -p udp --dport 5555 -m hashlimit --hashlimit 10/minute --hashlimit-burst 20 --hashlimit-mode srcip --hashlimit-name udp_limit -j ACCEPT
iptables -A INPUT -p udp --dport 5555 -j DROP

# Fallback TCP 443 (stealth)
iptables -t nat -A PREROUTING -p tcp --dport 443 -j REDIRECT --to-port 22

# Log only if needed
if [ "$(cat /opt/zivpn-ultra/config/zivpn.conf | grep LOGGING | cut -d= -f2)" = "0" ]; then
    mkdir /tmp/.log && mount -t tmpfs tmpfs /tmp/.log
fi
