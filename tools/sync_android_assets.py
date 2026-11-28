#!/usr/bin/env python3
"""Sync shipped JSON data assets from js/data/ into native-android/app/src/main/assets/data/."""
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "js" / "data"
DST = ROOT / "native-android" / "app" / "src" / "main" / "assets" / "data"

def main() -> None:
    DST.mkdir(parents=True, exist_ok=True)
    count = 0
    for f in sorted(SRC.glob("*.json")):
        shutil.copy2(f, DST / f.name)
        count += 1
    print(f"Synced {count} JSON assets to {DST.relative_to(ROOT)}")

if __name__ == "__main__":
    main()
