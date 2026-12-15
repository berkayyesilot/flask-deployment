#!/bin/bash
# Draait IN LABVM. Deel 1: volledige venv-deployment op de CML-server, zonder manuele tussenstappen.
set -euo pipefail
source "$(dirname "$0")/common.sh"
LOG="$SCRIPT_DIR/deploy_venv_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$LOG") 2>&1

step "Verbinding met server $TARGET (poort $SSH_PORT)"
remote 'echo "Ingelogd op: $(hostname) ($(hostname -I))"'
step "1. Laatste versie ophalen uit GitHub"
remote_script "$SCRIPT_DIR/fetch_code.sh" "$REPO_URL" "$BRANCH"
step "2. Prep-script uitvoeren (mappen, venvs, dependencies)"
remote 'bash ~/flask-deployment/scripts/prep_venv.sh'
step "3. Beide apps starten in hun venv"
remote 'bash ~/flask-deployment/scripts/start_venv.sh'
step "4. Externe test vanuit LABVM"
bash "$SCRIPT_DIR/test_apps.sh" external || true
echo; echo "Log: $LOG"
