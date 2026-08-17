#!/bin/zsh

set -euo pipefail

PROJECT_ROOT="${0:A:h:h}"
GODOT_VERSION="4.7.1"
GODOT_RELEASE="${GODOT_VERSION}-stable"
TOOLS_DIR="$PROJECT_ROOT/.tools"
GODOT_DIR="$TOOLS_DIR/godot-$GODOT_VERSION-macos"
GODOT_APP="$GODOT_DIR/Godot.app"
GODOT_BIN="$GODOT_APP/Contents/MacOS/Godot"
RELEASE_BASE="https://github.com/godotengine/godot/releases/download/$GODOT_RELEASE"

if [[ ! -x "$GODOT_BIN" ]]; then
  ARCHIVE="$TOOLS_DIR/Godot_v${GODOT_RELEASE}_macos.universal.zip"
  mkdir -p "$TOOLS_DIR" "$GODOT_DIR"
  echo "首次运行：正在下载 Godot $GODOT_VERSION for macOS…"
  curl --fail --location --retry 3 \
    "$RELEASE_BASE/Godot_v${GODOT_RELEASE}_macos.universal.zip" \
    --output "$ARCHIVE"
  ditto -x -k "$ARCHIVE" "$GODOT_DIR"
  rm -f "$ARCHIVE"
fi

if [[ ! -x "$GODOT_BIN" ]]; then
  echo "无法准备 Godot $GODOT_VERSION。" >&2
  exit 1
fi

if [[ "${1:-}" == "--with-templates" ]]; then
  TEMPLATE_DIR="$HOME/Library/Application Support/Godot/export_templates/${GODOT_VERSION}.stable"
  TEMPLATE_RELEASE="$TEMPLATE_DIR/macos.zip"
  if [[ ! -f "$TEMPLATE_RELEASE" ]]; then
    TEMPLATE_ARCHIVE="$TOOLS_DIR/Godot_v${GODOT_RELEASE}_export_templates.tpz"
    TEMPLATE_UNPACK_DIR="$TOOLS_DIR/export-templates-$GODOT_VERSION"
    mkdir -p "$TOOLS_DIR" "$TEMPLATE_UNPACK_DIR" "$TEMPLATE_DIR"
    echo "首次构建：正在下载 Godot macOS 导出模板（文件较大）…"
    curl --fail --location --retry 3 \
      "$RELEASE_BASE/Godot_v${GODOT_RELEASE}_export_templates.tpz" \
      --output "$TEMPLATE_ARCHIVE"
    ditto -x -k "$TEMPLATE_ARCHIVE" "$TEMPLATE_UNPACK_DIR"
    ditto "$TEMPLATE_UNPACK_DIR/templates/" "$TEMPLATE_DIR/"
    rm -f "$TEMPLATE_ARCHIVE"
    rm -rf "$TEMPLATE_UNPACK_DIR"
  fi
fi

print -r -- "$GODOT_BIN"
