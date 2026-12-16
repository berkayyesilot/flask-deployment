#!/bin/bash
# Draait OP DE SERVER (of vanuit LABVM: ssh -p 2222 cisco@10.10.20.123 'bash ~/flask-deployment/scripts/show_users.sh').
# Toont de gebruikers in de login-database met een INGEKORTE hash: bewijs dat accounts bewaard
# blijven en dat er geen wachtwoorden in platte tekst staan.
set -euo pipefail
QUERY='import sqlite3, sys
db = sqlite3.connect(sys.argv[1])
if not db.execute("SELECT name FROM sqlite_master WHERE name=\"USERS\"").fetchone():
    print("  (nog geen tabel USERS)"); sys.exit()
rows = db.execute("SELECT USERNAME, CREATED, ITERATIONS, SALT, HASH FROM USERS ORDER BY CREATED").fetchall()
print("  %-22s %-20s %-8s %-10s %s" % ("gebruiker", "aangemaakt", "iter.", "salt", "hash (ingekort)"))
for u, c, it, s, h in rows:
    print("  %-22s %-20s %-8s %-10s %s..." % (u, c, it, s[:8], h[:16]))
print("  Totaal: %d gebruiker(s)" % len(rows))'

echo "== Docker-database (volume login_data, container flask_app_login)"
D="docker"; docker info >/dev/null 2>&1 || D="sudo -n docker"
if command -v docker >/dev/null && $D container inspect flask_app_login >/dev/null 2>&1; then
    $D exec flask_app_login python -c "$QUERY" /data/user.db
else
    echo "  (container flask_app_login draait niet)"
fi

echo "== venv-database (~/flask_data/user.db)"
if [ -s "$HOME/flask_data/user.db" ]; then
    python3 -c "$QUERY" "$HOME/flask_data/user.db"
else
    echo "  (geen venv-database)"
fi
