#!/bin/bash
# Draait OP DE SERVER (ubuntu-te). Bereidt de server voor op de venv-deployment.
# Idempotent: opnieuw uitvoeren hergebruikt bestaande mappen en venvs.
set -euo pipefail
APP_ROOT="$HOME/flask-deployment"
VENV_ROOT="$HOME/venvs"
LOG_DIR="$HOME/flask_logs"
DATA_DIR="$HOME/flask_data"
APPS="flask_app flask_app_login"

echo "== 1. Systeempakketten controleren"
need=""
command -v git >/dev/null         || need="$need git"
command -v python3 >/dev/null     || need="$need python3"
python3 -c "import ensurepip" 2>/dev/null || need="$need python3-venv python3-pip"
if [ -n "$need" ]; then
    echo "Installeren:$need"
    sudo -n apt-get update -qq
    # shellcheck disable=SC2086
    sudo -n env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq $need
else
    echo "git, python3 en venv zijn aanwezig"
fi
python3 --version; git --version

echo "== DNS controleren (OpenDNS)"
DNS_SCRIPT="$HOME/flask-deployment/scripts/ensure_dns.sh"
if [ -f "$DNS_SCRIPT" ]; then bash "$DNS_SCRIPT"; else echo "(ensure_dns.sh staat nog niet op de server: eerste deployment)"; fi

echo "== 2. Mappen aanmaken"
mkdir -p "$VENV_ROOT" "$LOG_DIR" "$DATA_DIR"
ls -ld "$VENV_ROOT" "$LOG_DIR" "$DATA_DIR"

echo "== 3. Venv per app + dependencies uit requirements.txt"
for app in $APPS; do
    venv="$VENV_ROOT/$app"
    req="$APP_ROOT/$app/requirements.txt"
    [ -f "$req" ] || { echo "FOUT: $req niet gevonden (eerst code ophalen)"; exit 1; }
    if [ ! -x "$venv/bin/python" ]; then
        echo "-- venv aanmaken: $venv"
        python3 -m venv "$venv"
    else
        echo "-- venv bestaat al: $venv (hergebruikt)"
    fi
    "$venv/bin/python" -m pip install --quiet --upgrade pip
    "$venv/bin/python" -m pip install --quiet -r "$req"
    echo "   interpreter: $("$venv/bin/python" -c 'import sys; print(sys.executable)')"
    echo "   flask: $("$venv/bin/python" -m pip show flask | grep ^Version)"
done

echo "== 4. Test: import van de apps in hun venv"
for app in $APPS; do
    (cd "$APP_ROOT/$app" && DB_PATH="$DATA_DIR/user.db" "$VENV_ROOT/$app/bin/python" -c "import $app; print('import OK: $app')")
done
echo "Prep venv voltooid."
