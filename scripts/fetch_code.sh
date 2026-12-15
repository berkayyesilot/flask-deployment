#!/bin/bash
# Draait OP DE SERVER. Haalt de laatste versie van de repo op.
# Gebruik: fetch_code.sh <REPO_URL> [BRANCH]
set -euo pipefail
REPO_URL="${1:?REPO_URL ontbreekt}"
BRANCH="${2:-main}"
APP_ROOT="$HOME/flask-deployment"

if ! command -v git >/dev/null; then
    echo "git ontbreekt -> installeren"
    sudo -n apt-get update -qq && sudo -n apt-get install -y -qq git
fi

if [ -d "$APP_ROOT/.git" ]; then
    echo "Repo bestaat al -> bijwerken (git fetch + reset)"
    git -C "$APP_ROOT" fetch --quiet origin "$BRANCH"
    git -C "$APP_ROOT" checkout --quiet "$BRANCH"
    git -C "$APP_ROOT" reset --hard --quiet "origin/$BRANCH"
else
    echo "Eerste deployment -> git clone"
    git clone --quiet --branch "$BRANCH" "$REPO_URL" "$APP_ROOT"
fi
echo "Versie op server: $(git -C "$APP_ROOT" log -1 --format='%h %s (%ci)')"
