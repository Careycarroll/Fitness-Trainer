#!/usr/bin/env bash
# Local release builder & publisher for Fitness-Trainer (Android APK + macOS .app zip).
# Usage:
#   ./tools/release.sh              # Analyze, test, build Android + macOS, tag, and publish GitHub Release
#   ./tools/release.sh --dry-run    # Analyze, test, and build artifacts locally without tagging/publishing
#   ./tools/release.sh --skip-tests # Skip flutter analyze/test (use only if just verified)

set -euo pipefail

DRY_RUN=false
SKIP_TESTS=false
ALLOW_DIRTY=false

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --skip-tests) SKIP_TESTS=true ;;
    --allow-dirty) ALLOW_DIRTY=true ;;
    -h|--help)
      sed -n '2,6p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$REPO_ROOT/flutter_app"
PUBSPEC="$APP_DIR/pubspec.yaml"

RAW_VERSION="$(grep -E '^version:' "$PUBSPEC" | head -n 1 | awk '{print $2}')"
if [[ -z "$RAW_VERSION" ]]; then
  echo "Error: could not read version from $PUBSPEC" >&2
  exit 1
fi

SEMVER="${RAW_VERSION%%+*}"
TAG="v${SEMVER}"
OUT_DIR="$APP_DIR/build/release"
APK_OUT="$OUT_DIR/fitness-trainer-android-${TAG}.apk"
MAC_OUT="$OUT_DIR/fitness-trainer-macos-${TAG}.zip"

echo "==> Preparing release $TAG (pubspec: $RAW_VERSION)"

cd "$REPO_ROOT"
if [[ "$ALLOW_DIRTY" == false && "$DRY_RUN" == false ]]; then
  if [[ -n "$(git status --porcelain)" ]]; then
    echo "Error: working tree has uncommitted changes. Commit or stash before releasing (or pass --dry-run)." >&2
    exit 1
  fi
fi

if [[ "$DRY_RUN" == false ]]; then
  if git rev-parse "$TAG" >/dev/null 2>&1; then
    echo "Error: git tag $TAG already exists. Bump version in flutter_app/pubspec.yaml first." >&2
    exit 1
  fi
fi

if [[ ! -f "$APP_DIR/android/key.properties" ]]; then
  echo "WARNING: flutter_app/android/key.properties not found — Android APK will use debug signing."
fi

cd "$APP_DIR"
if [[ "$SKIP_TESTS" == false ]]; then
  echo "==> Running flutter analyze && flutter test..."
  flutter analyze
  flutter test
fi

echo "==> Building Android release APK..."
flutter build apk --release

echo "==> Building macOS release app..."
flutter build macos --release

mkdir -p "$OUT_DIR"
cp "$APP_DIR/build/app/outputs/flutter-apk/app-release.apk" "$APK_OUT"
rm -f "$MAC_OUT"
ditto -c -k --sequesterRsrc --keepParent \
  "$APP_DIR/build/macos/Build/Products/Release/fitness_trainer.app" \
  "$MAC_OUT"

echo "==> Packaged artifacts:"
ls -lh "$APK_OUT" "$MAC_OUT"

if [[ "$DRY_RUN" == true ]]; then
  echo "==> Dry run complete. No git tag or GitHub Release created."
  exit 0
fi

cd "$REPO_ROOT"
echo "==> Tagging $TAG and pushing to origin..."
git tag -a "$TAG" -m "Release $TAG"
git push origin main "$TAG"

echo "==> Publishing GitHub Release $TAG..."
gh release create "$TAG" "$APK_OUT" "$MAC_OUT" \
  --title "$TAG" \
  --generate-notes

echo "==> Release $TAG published successfully!"
