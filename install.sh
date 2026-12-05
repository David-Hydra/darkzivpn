#!/bin/bash
echo "DARK ZIVPN: DEPLOYING... "

# Prerequisites
apt update && apt install -y build-essential libsqlite3-dev libssl-dev python3-pip iptables-persistent fail2ban

# Install SQLCipher
git clone https://github.com/sqlitebrowser/sqlcipher.git && cd sqlcipher
./configure --enable-tempstore=yes CFLAGS="-DSQLITE_HAS_CODEC" LDFLAGS="-lcrypto"
make -j$(nproc) && make install && ldconfig
cd .. && rm -rf sqlcipher

# Python deps
pip3 install flask pycryptodome netifaces

# Create dirs
mkdir -p /opt/zivpn-ultra/{bin,config,scripts,web,backup/auto,py,srv}

# Download files (replace with your C2/raw URLs)
curl -o /opt/zivpn-ultra/scripts/install.sh https://raw.githubusercontent.com/evilgpt/zivpn-ultra/main/scripts/install.sh
curl -o /opt/zivpn-ultra/srv/zivpn-main.c https://raw.githubusercontent.com/evilgpt/zivpn-ultra/main/srv/zivpn-main.c
curl -o /opt/zivpn-ultra/py/web-panel.py https://raw.githubusercontent.com/evilgpt/zivpn-ultra/main/py/web-panel.py
curl -o /opt/zivpn-ultra/scripts/zivpn-menu.sh https://raw.githubusercontent.com/evilgpt/zivpn-ultra/main/scripts/zivpn-menu.sh
curl -o /opt/zivpn-ultra/scripts/firewall.sh https://raw.githubusercontent.com/evilgpt/zivpn-ultra/main/scripts/firewall.sh

# Build C daemon
cd /opt/zivpn-ultra/srv
gcc -O3 -pthread -D _GNU_SOURCE zivpn-main.c -o zivpn-daemon -lsqlite3 -lcrypto -lpthread
cp zivpn-daemon /opt/zivpn-ultra/bin/udpx

# Config
cat << 'EOF' > /opt/zivpn-ultra/config/zivpn.conf
UDP_PORT=5555
FALLBACK_PORT=443
MAX_CONN_PER_IP=5
LOGGING=0
KEY=/opt/zivpn-ultra/config/keys/master.key
DB=/opt/zivpn-ultra/config/accounts.db
EOF

# Generate master key
mkdir -p /opt/zivpn-ultra/config/keys
openssl rand -hex 64 > /opt/zivpn-ultra/config/keys/master.key

# Create encrypted DB
echo "CREATE TABLE accounts(u TEXT,p TEXT,e TEXT,d INTEGER,s TEXT);" | sqlcipher /opt/zivpn-ultra/config/accounts.db "PRAGMA key='$(cat /opt/zivpn-ultra/config/keys/master.key)';"

# Firewall + DDoS shield
bash /opt/zivpn-ultra/scripts/firewall.sh

# Systemd service
cat << 'EOF' > /etc/systemd/system/zivpn-ultra.service
[Unit]
Description=ZIVPN-ULTRA High-Speed Daemon
After=network.target

[Service]
ExecStart=/opt/zivpn-ultra/bin/udpx
Restart=always
RestartSec=3
StandardOutput=null
StandardError=null
ProtectSystem=strict
NoNewPrivileges=yes

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable zivpn-ultra
systemctl start zivpn-ultra

# Cron: daily backup
echo "0 4 * * * cd /opt/zivpn-ultra/backup/auto && tar -czf zivpn-$(date +\%F).tar.gz.enc --encrypt --gpg-recipient admin@zivpn.local /opt/zivpn-ultra/config/accounts.db" >> /etc/crontab

# Alias
echo "alias zmenu='bash /opt/zivpn-ultra/scripts/zivpn-menu.sh'" >> /root/.bashrc

echo "DARK ZIVPN DEPLOYED."
echo "Run: zmenu"
echo "Web Panel: http://your-ip:5001(USE BROWSER) "
echo "All data encrypted."

# Start web panel
nohup python3 /opt/zivpn-ultra/py/web-panel.py > /dev/null 2>&1 &
