#!/bin/bash
# Draait OP DE SERVER. (Her)start beide apps op de achtergrond in hun venv.
set -euo pipefail
APP_ROOT="$HOME/flask-deployment"
VENV_ROOT="$HOME/venvs"
LOG_DIR="$HOME/flask_logs"
DATA_DIR="$HOME/flask_data"
VERSION="$(git -C "$APP_ROOT" rev-parse --short HEAD)"

# Backup van de login-database vóór de nieuwe versie start
bash "$APP_ROOT/scripts/backup_db.sh"

# Poort vrijmaken als de Docker-versie nog draait
if command -v docker >/dev/null; then
    D="docker"; docker info >/dev/null 2>&1 || D="sudo -n docker"
    $D rm -f flask_app flask_app_login >/dev/null 2>&1 || true
fi

start_app() {   # $1=app  $2=poort
    local app="$1" port="$2" pidfile="$LOG_DIR/$1.pid"
    if [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; then
        echo "-- $app draait al (PID $(cat "$pidfile")) -> stoppen"
        kill "$(cat "$pidfile")"; sleep 1
    fi
    cd "$APP_ROOT/$app"
    APP_VERSION="$VERSION" DB_PATH="$DATA_DIR/user.db" APP_PORT="$port" \
        nohup "$VENV_ROOT/$app/bin/python" "$app.py" >> "$LOG_DIR/$app.log" 2>&1 &
    echo $! > "$pidfile"
    echo "-- $app gestart: PID $(cat "$pidfile"), poort $port, log $LOG_DIR/$app.log"
}

start_app flask_app 5050
start_app flask_app_login 5555
echo "== Wachten tot beide poorten antwoorden"
for i in $(seq 1 15); do
    curl -s -o /dev/null http://localhost:5050/ && curl -sk -o /dev/null https://localhost:5555/ && break
    [ "$i" -eq 15 ] && { echo "FOUT: apps antwoorden niet"; for f in "$LOG_DIR"/*.log; do echo "--- $f"; tail -n 20 "$f"; done; exit 1; }
    sleep 1
done
echo "== Luisterende poorten (PID + proces)"
command -v ss >/dev/null && ss -lntp | grep -E ':(5050|5555)\b' || true
echo "== Lokale test"
curl -s -o /dev/null -w "flask_app        http://localhost:5050  -> HTTP %{http_code}\n" http://localhost:5050/
curl -sk -o /dev/null -w "flask_app_login  https://localhost:5555 -> HTTP %{http_code}\n" https://localhost:5555/
