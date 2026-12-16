#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

echo "=== Stap 1: Bestaande containers, images en volumes op server wissen ==="
ssh -p 2222 cisco@10.10.20.123 'docker rm -f flask_app flask_app_login 2>/dev/null || true'
ssh -p 2222 cisco@10.10.20.123 'docker volume rm login_data 2>/dev/null || true'
ssh -p 2222 cisco@10.10.20.123 'docker rmi -f flask_app:latest flask_app_login:latest flask_app-image flask_app_login-image 2>/dev/null || true'
ssh -p 2222 cisco@10.10.20.123 'pkill -f flask_app 2>/dev/null || true'

echo "=== Stap 2: Database, venvs en logs wissen ==="
ssh -p 2222 cisco@10.10.20.123 'rm -rf ~/flask_data ~/flask_logs ~/venvs 2>/dev/null || true'

echo "=== Stap 3: Alles opnieuw opbouwen vanaf LABVM ==="
bash scripts/deploy_venv.sh
bash scripts/deploy_docker.sh

echo "=== ALLES GESLAAGD ==="
