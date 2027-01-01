#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$REPO_ROOT/tools/3d_source/prep_mannequin.py"

if command -v blender >/dev/null 2>&1; then
  BLENDER_BIN="$(command -v blender)"
elif [[ -x "/Applications/Blender.app/Contents/MacOS/Blender" ]]; then
  BLENDER_BIN="/Applications/Blender.app/Contents/MacOS/Blender"
else
  echo "Blender not found. Install it first:"
  echo "  brew install --cask blender"
  echo "or download from https://www.blender.org/download/"
  exit 1
fi

echo "Running Blender pipeline with: $BLENDER_BIN"
"$BLENDER_BIN" --background --python-exit-code 1 --python "$SCRIPT"
