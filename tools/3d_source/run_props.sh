#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BLENDER_BIN="${BLENDER_BIN:-/Applications/Blender.app/Contents/MacOS/Blender}"

if [[ ! -x "$BLENDER_BIN" ]]; then
  echo "ERROR: Blender binary not found at $BLENDER_BIN" >&2
  exit 1
fi

"$BLENDER_BIN" --background --python "$SCRIPT_DIR/build_props.py"
