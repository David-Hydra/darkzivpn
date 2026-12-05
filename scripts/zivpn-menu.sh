#!/bin/bash

DB="/opt/zivpn-ultra/config/accounts.db"
KEY=$(cat /opt/zivpn-ultra/config/keys/master.key)

exec_sql() {
    echo "$1" | sqlcipher $DB "PRAGMA key='$KEY';"
}

create_user() {
    read -p "Username: " u
    read -p "Password: " p
    read -p "Days: " d
    e=$(date -d "+$d days" +%Y-%m-%d)
    hp=$(openssl passwd -1 "$p")
    exec_sql "INSERT INTO accounts VALUES('$u','$hp','$e',0,'active');"
    echo "✅ $u | Expires: $e"
}

list_users() {
    exec_sql "SELECT u,e,d,s FROM accounts ORDER BY e;"
}

ban_expired() {
    exec_sql "UPDATE accounts SET s='expired' WHERE e < date('now');"
    echo "Expired accounts banned."
}

menu() {
    while true; do
        clear
        echo "DARK ZIVPN ADMIN"
        echo "1) Create User"
        echo "2) List Users"
        echo "3) Ban Expired"
        echo "4) Exit"
        read -p "> " c
        case $c in
            1) create_user ;;
            2) list_users; pause ;;
            3) ban_expired; pause ;;
            4) exit ;;
        esac
    done
}

menu
