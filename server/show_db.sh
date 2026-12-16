#!/usr/bin/env bash
set -euo pipefail
exec bash "$(dirname "$0")/../scripts/show_users.sh" "$@"
