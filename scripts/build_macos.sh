#!/bin/zsh

set -euo pipefail

PROJECT_ROOT="${0:A:h:h}"
BUILD_DIR="$PROJECT_ROOT/builds/macos"
APP_PATH="$BUILD_DIR/Desktop Fighter.app"
GODOT_BIN="$($PROJECT_ROOT/scripts/prepare_godot_macos.sh --with-templates | tail -n 1)"

mkdir -p "$BUILD_DIR"

if pgrep -x "Desktop Fighter" >/dev/null 2>&1; then
  echo "Desktop Fighter 正在运行，请先从菜单栏退出后再构建。" >&2
  exit 1
fi

echo "正在构建 macOS Universal 2 应用…"
"$GODOT_BIN" --headless --path "$PROJECT_ROOT" \
  --export-release "macOS" "$APP_PATH"

if [[ ! -d "$APP_PATH" ]]; then
  echo "构建结束，但没有生成应用。" >&2
  exit 1
fi

codesign --verify --deep --strict "$APP_PATH"
echo "构建完成：$APP_PATH"
