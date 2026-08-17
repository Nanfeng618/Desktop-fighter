#!/bin/zsh

set -euo pipefail

PROJECT_ROOT="${0:A:h}"
cd "$PROJECT_ROOT"
./scripts/start_macos.sh
