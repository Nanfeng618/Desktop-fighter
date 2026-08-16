#!/bin/zsh

set -euo pipefail

PROJECT_ROOT="${0:A:h}"
cd "$PROJECT_ROOT"
./scripts/build_macos.sh

echo
echo "按任意键关闭此窗口。"
read -k 1
