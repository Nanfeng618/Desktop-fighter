#!/bin/zsh

set -euo pipefail

PROJECT_ROOT="${0:A:h:h}"
GODOT_BIN="$($PROJECT_ROOT/scripts/prepare_godot_macos.sh | tail -n 1)"

echo "正在启动 Desktop Fighter…"
exec "$GODOT_BIN" --path "$PROJECT_ROOT"
