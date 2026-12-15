#!/bin/bash
# Draait OP DE SERVER. Bouwt beide images en vervangt de containers.
set -euo pipefail
APP_ROOT="$HOME/flask-deployment"
VERSION="$(git -C "$APP_ROOT" rev-parse --short HEAD)"
D="docker"; docker info >/dev/null 2>&1 || D="sudo -n docker"

# Poorten vrijmaken als de venv-versie nog draait
bash "$APP_ROOT/scripts/stop_venv.sh" || true

deploy_container() {  # $1=app  $2=hostpoort  $3=containerpoort  $4..=extra run-opties
    local app="$1" hport="$2" cport="$3"; shift 3
    echo "-- Image bouwen: $app:$VERSION"
    $D build --quiet -t "$app:$VERSION" -t "$app:latest" "$APP_ROOT/$app"
    echo "-- Oude container stoppen en verwijderen (indien aanwezig)"
    $D rm -f "$app" >/dev/null 2>&1 || true
    echo "-- Nieuwe container starten: host $hport -> container $cport"
    $D run -d --name "$app" --restart unless-stopped \
        -p "$hport:$cport" -e APP_VERSION="$VERSION" "$@" "$app:$VERSION" >/dev/null
}

deploy_container flask_app 5050 5050
deploy_container flask_app_login 5555 5555 -v login_data:/data

sleep 4
echo "== Containers"
$D ps --filter name=flask_app --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'
for c in flask_app flask_app_login; do
    [ "$($D inspect -f '{{.State.Running}}' "$c")" = "true" ] || { echo "FOUT: $c draait niet"; $D logs "$c"; exit 1; }
done
echo "== Lokale test"
curl -s -o /dev/null -w "flask_app        http://localhost:5050  -> HTTP %{http_code}\n" http://localhost:5050/
curl -sk -o /dev/null -w "flask_app_login  https://localhost:5555 -> HTTP %{http_code}\n" https://localhost:5555/
echo "== Oude, ongebruikte images opruimen"
$D image prune -f >/dev/null
