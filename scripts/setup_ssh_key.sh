#!/bin/bash
# Eenmalig IN LABVM: SSH-sleutel aanmaken en naar ubuntu-te kopiëren,
# zodat de deploy-scripts zonder wachtwoord kunnen werken. Vraagt één keer het wachtwoord.
set -euo pipefail
source "$(dirname "$0")/common.sh"
[ -f "$HOME/.ssh/id_ed25519" ] || ssh-keygen -t ed25519 -N "" -f "$HOME/.ssh/id_ed25519"
ssh-copy-id -p "$SSH_PORT" -o StrictHostKeyChecking=accept-new "$TARGET"
ssh -p "$SSH_PORT" -o BatchMode=yes "$TARGET" 'echo "Sleutel werkt: ingelogd op $(hostname)"'
