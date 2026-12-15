#!/bin/bash
# Taak "Preparing Pipelines - Creating a bash script" (CI/CD-presentatie, dia 20)
#  1. bestanden van sample_app downloaden van GitHub
#  2. correcte Dockerfile voorzien
#  3. image bouwen: sample_deployment_image
#  4. container starten: sample_deployment_container (--rm: verdwijnt als hij stopt)
#  5. app testen en info over image + container loggen in sample_deploy_log
#  6. log aangevuld met datum, tijd en andere relevante info
#
# Gebruik:  bash sample_deployment.sh            (deploy + test)
#           bash sample_deployment.sh cleanup    (container stoppen en image verwijderen)
set -euo pipefail

REPO_URL="https://github.com/yroosel/sample_app.git"
WORK_DIR="$HOME/sample_deployment"
APP_DIR="$WORK_DIR/sample_app"
IMAGE="sample_deployment_image"
CONTAINER="sample_deployment_container"
HOST_PORT="${HOST_PORT:-5050}"
LOG="$WORK_DIR/sample_deploy_log"
D="docker"; docker info >/dev/null 2>&1 || D="sudo docker"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG"; }

if [ "${1:-}" = "cleanup" ]; then
    $D stop "$CONTAINER" 2>/dev/null || true      # --rm verwijdert de container automatisch
    $D image rm "$IMAGE" 2>/dev/null || true
    echo "Container gestopt en image verwijderd."
    exit 0
fi

mkdir -p "$WORK_DIR"
log "===== Start deployment op $(hostname) door $USER ====="
log "Docker: $($D --version) | Git: $(git --version)"

log "1. Code ophalen uit $REPO_URL"
if [ -d "$APP_DIR/.git" ]; then
    git -C "$APP_DIR" pull --quiet
else
    git clone --quiet "$REPO_URL" "$APP_DIR"
fi
log "   commit: $(git -C "$APP_DIR" log -1 --format='%h %s (%ci)')"

log "2. Dockerfile aanmaken"
cat > "$APP_DIR/Dockerfile" <<'DOCKERFILE'
FROM python:3.11-slim-bullseye
WORKDIR /app
COPY . .
RUN pip install --no-cache-dir flask
EXPOSE 5050
CMD ["python", "sample_app.py"]
DOCKERFILE
tee -a "$LOG" < "$APP_DIR/Dockerfile" >/dev/null

log "3. Image bouwen: $IMAGE"
$D build -t "$IMAGE" "$APP_DIR" >> "$LOG" 2>&1

log "4. Container starten: $CONTAINER (host $HOST_PORT -> container 5050, --rm)"
$D rm -f "$CONTAINER" >/dev/null 2>&1 || true
$D run -d --rm --name "$CONTAINER" -p "$HOST_PORT:5050" "$IMAGE" >> "$LOG"

log "5. App testen"
for i in $(seq 1 10); do
    if curl -s "http://localhost:$HOST_PORT/" | grep -q "date and time\|Date"; then
        log "   TEST OK: http://localhost:$HOST_PORT antwoordt (poging $i)"
        break
    fi
    [ "$i" -eq 10 ] && { log "   TEST MISLUKT"; $D logs "$CONTAINER" >> "$LOG" 2>&1; exit 1; }
    sleep 1
done
curl -s "http://localhost:$HOST_PORT/" >> "$LOG"; echo >> "$LOG"

log "6. Informatie over image en container"
{
    echo "--- docker images $IMAGE"
    $D images "$IMAGE"
    echo "--- docker ps"
    $D ps --filter "name=$CONTAINER"
    echo "--- image: id, aangemaakt, grootte"
    $D image inspect -f 'ID={{.Id}} Created={{.Created}} Size={{.Size}} bytes' "$IMAGE"
    echo "--- container: id, status, IP, poorten, autoremove"
    $D container inspect -f 'ID={{.Id}} Status={{.State.Status}} IP={{.NetworkSettings.IPAddress}} AutoRemove={{.HostConfig.AutoRemove}}' "$CONTAINER"
    $D port "$CONTAINER"
    echo "--- container logs"
    $D logs "$CONTAINER" 2>&1 | tail -5
} >> "$LOG" 2>&1
log "===== Deployment voltooid. Log: $LOG ====="
