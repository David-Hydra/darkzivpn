from flask import Flask, render_template, request, redirect
import sqlite3
import subprocess

app = Flask(__name__)
DB = "/opt/zivpn-ultra/config/accounts.db"
KEY = open("/opt/zivpn-ultra/config/keys/master.key").read().strip()

def query(sql):
    conn = subprocess.Popen(['sqlcipher', DB], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    out, _ = conn.communicate(f"PRAGMA key='{KEY}'; {sql};")
    return [line.split('|') for line in out.strip().split('\n') if line and '|' in line]

@app.route('/')
def index():
    users = query("SELECT u,e,d,s FROM accounts")
    return render_template('index.html', users=users)

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5001, debug=False)
