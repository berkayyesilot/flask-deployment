#!/bin/bash
# Draait OP DE SERVER. Stopt de venv-apps via hun PID-bestand.
LOG_DIR="$HOME/flask_logs"
for app in flask_app flask_app_login; do
    f="$LOG_DIR/$app.pid"
    if [ -f "$f" ] && kill -0 "$(cat "$f")" 2>/dev/null; then
        echo "Stop $app (PID $(cat "$f"))"; kill "$(cat "$f")"
    fi
    rm -f "$f"
done
