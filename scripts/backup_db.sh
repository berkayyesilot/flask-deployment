#!/bin/bash
# Draait OP DE SERVER. Maakt een backup van de login-database vóór een deployment.
#   venv  : ~/flask_data/user.db
#   Docker: /data/user.db in de container flask_app_login (named volume login_data)
# Backups komen in ~/flask_backups/ ; de 10 nieuwste worden bewaard.
set -euo pipefail
BACKUP_DIR="$HOME/flask_backups"
STAMP="$(date +%Y%m%d_%H%M%S)"
mkdir -p "$BACKUP_DIR"

# 1. venv-database (bestand op de server)
if [ -s "$HOME/flask_data/user.db" ]; then
    cp "$HOME/flask_data/user.db" "$BACKUP_DIR/user_venv_$STAMP.db"
    echo "Backup venv-database  -> $BACKUP_DIR/user_venv_$STAMP.db"
fi

# 2. Docker-database (in het volume, via de container)
if command -v docker >/dev/null; then
    D="docker"; docker info >/dev/null 2>&1 || D="sudo -n docker"
    if $D container inspect flask_app_login >/dev/null 2>&1; then
        if $D cp flask_app_login:/data/user.db "$BACKUP_DIR/user_docker_$STAMP.db" 2>/dev/null; then
            echo "Backup Docker-database -> $BACKUP_DIR/user_docker_$STAMP.db"
        fi
    fi
fi

# Enkel de 10 nieuwste backups per soort houden
for kind in venv docker; do
    { ls -1t "$BACKUP_DIR"/user_${kind}_*.db 2>/dev/null || true; } | tail -n +11 | xargs -r rm -f
done
echo "Aantal backups: $(ls -1 "$BACKUP_DIR" | wc -l)"
