#!/bin/bash
# Gedeelde instellingen voor de deploy-scripts die in LABVM draaien.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF="$SCRIPT_DIR/deploy.conf"
if [ ! -f "$CONF" ]; then
    echo "FOUT: $CONF ontbreekt. Kopieer deploy.conf.example naar deploy.conf en vul het in." >&2
    exit 1
fi
# shellcheck source=/dev/null
source "$CONF"

# Eén gedeelde SSH-verbinding (ControlMaster): wachtwoord hoogstens één keer intypen
mkdir -p "$HOME/.ssh"
SSH_OPTS=(-p "$SSH_PORT" -o ControlMaster=auto -o "ControlPath=$HOME/.ssh/cm-%r@%h:%p"
          -o ControlPersist=120 -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10)
TARGET="$SSH_USER@$ROUTER_EXT_IP"

remote()        { ssh "${SSH_OPTS[@]}" "$TARGET" "$@"; }
remote_script() { local f="$1"; shift; ssh "${SSH_OPTS[@]}" "$TARGET" "bash -s -- $*" < "$f"; }
step()          { echo; echo "===== [$(date '+%F %T')] $* ====="; }
