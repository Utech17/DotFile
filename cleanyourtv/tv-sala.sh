#!/usr/bin/env bash
# Acceso directo para TV Sala Sansui
export TV_HOST="192.168.1.80"
export TV_PORT="5555"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
"$SCRIPT_DIR/venv/bin/python3" "$SCRIPT_DIR/tv.py" "$@"
