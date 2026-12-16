#!/bin/bash
# Bewijs van persistente data: account maken -> opnieuw deployen -> inloggen lukt nog.
# Gebruik:  bash scripts/test_persistence.sh docker|venv external   (in LABVM, via router-1)
#           bash scripts/test_persistence.sh docker|venv local      (op ubuntu-te zelf)
set -euo pipefail
MODE="${1:-docker}"; WHERE="${2:-external}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
case "$MODE" in docker|venv) ;; *) echo "Gebruik: $0 docker|venv external|local"; exit 2;; esac

if [ "$WHERE" = external ]; then
    source "$SCRIPT_DIR/common.sh"
    URL="https://$ROUTER_EXT_IP:$EXT_PORT_LOGIN"
    redeploy() { remote "bash ~/flask-deployment/scripts/start_$MODE.sh"; }
else
    URL="https://localhost:5555"
    redeploy() { bash "$HOME/flask-deployment/scripts/start_$MODE.sh"; }
fi

USER_NAME="persist_$(date +%s)"; PASS="Bewaar-Mij-123"
post() { curl -sk -m 10 -X POST -F "username=$USER_NAME" -F "password=$1" "$URL$2"; }

echo "== 1. Account aanmaken: $USER_NAME ($MODE, $URL)"
post "$PASS" /signup/v2 | tee /dev/stderr | grep -q "signup successful"
echo "== 2. Login vóór de redeploy"
post "$PASS" /login/v2 | grep -q "login successful" && echo "OK   | login vóór redeploy"

echo "== 3. Opnieuw deployen ($MODE): oude app/container weg, nieuwe start"
redeploy > /tmp/persist_redeploy.log 2>&1 || { tail -20 /tmp/persist_redeploy.log; exit 1; }
tail -3 /tmp/persist_redeploy.log

echo "== 4. Login ná de redeploy (zelfde account)"
for _ in $(seq 1 10); do
    R="$(post "$PASS" /login/v2 || true)"
    [ -n "$R" ] && break; sleep 2
done
if echo "$R" | grep -q "login successful"; then
    echo "OK   | account $USER_NAME bestaat nog na redeploy -> data is persistent"
else
    echo "FAIL | login na redeploy: $R"; exit 1
fi
echo "== 5. Fout wachtwoord moet nog steeds geweigerd worden"
post "fout" /login/v2 | grep -q "Invalid" && echo "OK   | fout wachtwoord geweigerd"
