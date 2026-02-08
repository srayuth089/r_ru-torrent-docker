#!/bin/bash
set -e

echo "=== Starting ruTorrent + rtorrent + Tor (All-in-One) ==="

# Ensure runtime directories exist with correct permissions
mkdir -p /run/rtorrent
chown rtorrent-daemon:rtorrent-common /run/rtorrent
chmod 0770 /run/rtorrent

# Ensure all rtorrent directories exist with correct permissions
mkdir -p /srv/rtorrent/{.session,download,log,watch/load,watch/start}
chown -R rtorrent-daemon:rtorrent-common /srv/rtorrent
chmod -R 0770 /srv/rtorrent

# Start Tor in background
echo "Starting Tor..."
tor -f /etc/tor/torrc &

# Wait for Tor to bootstrap
echo "Waiting for Tor to bootstrap..."
for i in $(seq 1 60); do
    if curl -s --socks5-hostname 127.0.0.1:9050 https://check.torproject.org/ > /dev/null 2>&1; then
        echo "Tor is ready!"
        break
    fi
    if [ $i -eq 60 ]; then
        echo "WARNING: Tor did not bootstrap in time, continuing anyway..."
    fi
    sleep 2
done

# Verify Tor connectivity
TOR_EXIT=$(curl -s --socks5-hostname 127.0.0.1:9050 https://api.ipify.org 2>/dev/null || echo "FAILED")
echo "Tor exit IP: ${TOR_EXIT}"
REAL_IP=$(curl -s https://api.ipify.org 2>/dev/null || echo "UNKNOWN")
echo "Real IP: ${REAL_IP}"

if [ "$TOR_EXIT" != "FAILED" ] && [ "$REAL_IP" != "UNKNOWN" ] && [ "$TOR_EXIT" = "$REAL_IP" ]; then
    echo "WARNING: Tor IP matches real IP! Tor may not be working."
elif [ "$TOR_EXIT" != "FAILED" ]; then
    echo "OK: Tor is hiding your real IP."
fi

# ─── iptables: Route all rtorrent-daemon traffic through Tor ────────
# Get the UID of rtorrent-daemon
RT_UID=$(id -u rtorrent-daemon)
echo "Setting up iptables for rtorrent-daemon (UID: ${RT_UID})..."

# Redirect all TCP traffic from rtorrent-daemon to Tor's TransPort
iptables -t nat -A OUTPUT -m owner --uid-owner ${RT_UID} -p tcp -j REDIRECT --to-ports 9040

# Redirect all DNS (UDP port 53) from rtorrent-daemon to Tor's DNSPort
iptables -t nat -A OUTPUT -m owner --uid-owner ${RT_UID} -p udp --dport 53 -j REDIRECT --to-ports 5353

echo "iptables rules applied — all rtorrent traffic routed through Tor."

# Start Apache
echo "Starting Apache..."
apachectl start

# Start rtorrent (traffic is transparently routed through Tor via iptables)
echo "Starting rtorrent (all traffic through Tor via iptables)..."
exec su -s /bin/bash rtorrent-daemon -c \
    "rtorrent -n -o import=/srv/rtorrent/.rtorrent.rc"
