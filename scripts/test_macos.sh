#!/bin/zsh

set -euo pipefail

PROJECT_ROOT="${0:A:h:h}"
GODOT_BIN="$($PROJECT_ROOT/scripts/prepare_godot_macos.sh | tail -n 1)"
TEST_SCRIPTS=(
  "res://tests/display_layout_test.gd"
  "res://tests/fighter_controller_test.gd"
  "res://tests/combat_test.gd"
)

mkdir -p "$PROJECT_ROOT/.godot"

# A fresh checkout has no imported textures yet. Let the editor scan and build
# the project-local import cache before running scripts that preload scenes.
echo "正在准备素材缓存…"
"$GODOT_BIN" --headless --editor --path "$PROJECT_ROOT" --quit

for TEST_SCRIPT in "${TEST_SCRIPTS[@]}"; do
  TEST_NAME="${TEST_SCRIPT:t:r}"
  LOG_PATH="$PROJECT_ROOT/.godot/$TEST_NAME.log"
  echo "正在运行 $TEST_NAME…"
  "$GODOT_BIN" --headless --path "$PROJECT_ROOT" \
    --log-file "$LOG_PATH" --script "$TEST_SCRIPT"

  if grep -Eq "SCRIPT ERROR:|ERROR: FAIL:|tests failed" "$LOG_PATH"; then
    echo "测试失败：$TEST_SCRIPT" >&2
    exit 1
  fi
done

echo "macOS 玩法测试全部通过。"
