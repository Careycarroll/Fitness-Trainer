#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BLENDER_BIN="/Applications/Blender.app/Contents/MacOS/Blender"

if [ ! -x "$BLENDER_BIN" ]; then
  echo "Error: Blender not found at $BLENDER_BIN" >&2
  exit 1
fi

"$BLENDER_BIN" --background --python "$REPO_ROOT/tools/3d_source/prep_zanatomy.py"
