#!/usr/bin/env bash
set -euo pipefail

LAB_NAME="${1:-nieuw-lab}"
SANDBOX_DIR="/tmp/sandbox_${LAB_NAME}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "=== Sandbox wissen: $LAB_NAME ==="

if command -v docker >/dev/null 2>&1; then
  docker ps -a --filter "name=^/${LAB_NAME}_" -q | xargs -r docker rm -f
fi

rm -rf "$SANDBOX_DIR"
mkdir -p "$SANDBOX_DIR"
rm -f /tmp/backup_db_* /tmp/netplan_backup_* 2>/dev/null || true

echo "=== Sandbox gewist. Nieuw lab opbouwen ==="

for script in \
  "$ROOT_DIR/nieuw_lab.sh" \
  "$ROOT_DIR/scripts/nieuw_lab.sh" \
  "$HOME/Desktop/prepare.sh" \
  "$HOME/Desktop/flask-app/prepare.sh" \
  "$ROOT_DIR/prepare.sh" \
  "$ROOT_DIR/scripts/prepare.sh"; do
  if [[ -x "$script" ]]; then
    echo "Opbouwscript gevonden: $script"
    "$script" "$LAB_NAME"
    exit 0
  fi
done

echo "Fout: geen opbouwscript (nieuw_lab.sh of prepare.sh) gevonden." >&2
exit 1
