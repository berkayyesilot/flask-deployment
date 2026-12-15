#!/bin/bash
# Draait IN LABVM. Deel 2: volledige Docker-deployment op de CML-server.
set -euo pipefail
source "$(dirname "$0")/common.sh"
LOG="$SCRIPT_DIR/deploy_docker_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$LOG") 2>&1

step "Verbinding met server $TARGET (poort $SSH_PORT)"
remote 'echo "Ingelogd op: $(hostname) ($(hostname -I))"'
step "1. Prep-script: Docker controleren/installeren, service starten, testen"
remote_script "$SCRIPT_DIR/prep_docker.sh"
step "2. Laatste versie ophalen uit GitHub"
remote_script "$SCRIPT_DIR/fetch_code.sh" "$REPO_URL" "$BRANCH"
step "3-5. Images bouwen, oude containers vervangen, nieuwe starten"
remote 'bash ~/flask-deployment/scripts/start_docker.sh'
step "6. Externe test vanuit LABVM"
bash "$SCRIPT_DIR/test_apps.sh" external || true
echo; echo "Log: $LOG"
