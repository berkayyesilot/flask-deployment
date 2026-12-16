#!/bin/bash
# Draait OP DE SERVER. Bereidt de server voor op Docker-containers. Idempotent.
set -euo pipefail
echo "== 1. Mappen aanmaken"
mkdir -p "$HOME/flask_logs"

echo "== DNS controleren (OpenDNS)"
DNS_SCRIPT="$HOME/flask-deployment/scripts/ensure_dns.sh"
if [ -f "$DNS_SCRIPT" ]; then bash "$DNS_SCRIPT"; else echo "(ensure_dns.sh staat nog niet op de server: eerste deployment)"; fi

echo "== 2. Docker installeren indien nodig"
if command -v docker >/dev/null; then
    echo "Docker is al geïnstalleerd: $(docker --version)"
else
    echo "Docker ontbreekt -> installeren (docker.io uit Ubuntu-repo)"
    sudo -n apt-get update -qq
    sudo -n env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq docker.io git
    sudo -n usermod -aG docker "$USER" || true
fi

echo "== 3. Docker-service activeren en starten"
sudo -n systemctl enable --now docker
systemctl is-active docker

echo "== 4. Werking controleren"
D="docker"; docker info >/dev/null 2>&1 || D="sudo -n docker"
$D info --format 'Server version: {{.ServerVersion}} | Root dir: {{.DockerRootDir}} | Containers: {{.Containers}}'
$D run --rm hello-world | grep -m1 "Hello from Docker"
echo "Prep Docker voltooid."
