#!/usr/bin/env bash
set -euo pipefail
exec "$(dirname "$0")/../scripts/show_users.sh" "$@"
