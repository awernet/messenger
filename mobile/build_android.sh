#!/bin/bash
# =============================================================
#  build_android.sh - Auto-build Android APK via Docker
#  Usage:
#    bash build_android.sh              # debug APK
#    bash build_android.sh release      # release APK (needs keystore)
#    bash build_android.sh release sign # sign release APK
# =============================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_TYPE="${1:-debug}"
SIGN="${2:-}"
OUTPUT_DIR="$SCRIPT_DIR/dist"
FLUTTER_IMAGE="ghcr.io/cirruslabs/flutter:3.22.0"

RED='\033[0;31m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'; YELLOW='\033[1;33m'; NC='\033[0m'
ok()   { echo -e "${GREEN}  ok  $1${NC}"; }
info() { echo -e "${CYAN}  ..  $1${NC}"; }
fail() { echo -e "${RED}  ERR $1${NC}"; exit 1; }

echo ""
echo "======================================"
echo "  Messenger Android Build"
echo "  Mode: $BUILD_TYPE"
echo "======================================"
echo ""

# Check Docker
if ! command -v docker &> /dev/null; then
  fail "Docker not found. Install Docker first."
fi
ok "Docker found"

# Create output dir
mkdir -p "$OUTPUT_DIR"

# Pull Flutter image if needed
info "Checking Flutter Docker image..."
docker pull "$FLUTTER_IMAGE" --quiet 2>/dev/null || true
ok "Flutter image ready"

# Build command
if [ "$BUILD_TYPE" = "release" ]; then
  BUILD_CMD="flutter build apk --release --no-tree-shake-icons"
  APK_PATH="build/app/outputs/flutter-apk/app-release.apk"
  OUTPUT_NAME="messenger-release.apk"
else
  BUILD_CMD="flutter build apk --debug"
  APK_PATH="build/app/outputs/flutter-apk/app-debug.apk"
  OUTPUT_NAME="messenger-debug.apk"
fi

info "Building $BUILD_TYPE APK..."

docker run --rm \
  -v "$SCRIPT_DIR":/app \
  -w /app \
  "$FLUTTER_IMAGE" \
  bash -c "
    set -e
    echo '--- Flutter version ---'
    flutter --version
    echo '--- Getting packages ---'
    flutter pub get
    echo '--- Building APK ---'
    $BUILD_CMD
  "

# Copy APK to dist/
if [ -f "$SCRIPT_DIR/$APK_PATH" ]; then
  cp "$SCRIPT_DIR/$APK_PATH" "$OUTPUT_DIR/$OUTPUT_NAME"
  SIZE=$(du -sh "$OUTPUT_DIR/$OUTPUT_NAME" | cut -f1)
  ok "APK built: dist/$OUTPUT_NAME ($SIZE)"
else
  fail "APK not found at $APK_PATH"
fi

# Optional: sign release APK
if [ "$BUILD_TYPE" = "release" ] && [ "$SIGN" = "sign" ]; then
  KEYSTORE="${KEYSTORE_PATH:-$SCRIPT_DIR/keystore.jks}"
  ALIAS="${KEY_ALIAS:-messenger}"
  PASS="${KEY_PASSWORD:-}"

  if [ ! -f "$KEYSTORE" ]; then
    echo ""
    info "No keystore found. Generating debug keystore for testing..."
    keytool -genkeypair \
      -alias "$ALIAS" \
      -keyalg RSA -keysize 2048 \
      -validity 10000 \
      -keystore "$KEYSTORE" \
      -storepass "${PASS:-messenger123}" \
      -keypass "${PASS:-messenger123}" \
      -dname "CN=Messenger, O=Messenger, L=Unknown, S=Unknown, C=US" \
      2>/dev/null
    ok "Test keystore generated: keystore.jks"
    PASS="${PASS:-messenger123}"
  fi

  info "Signing APK..."
  SIGNED="$OUTPUT_DIR/messenger-release-signed.apk"
  apksigner sign \
    --ks "$KEYSTORE" \
    --ks-key-alias "$ALIAS" \
    --ks-pass "pass:$PASS" \
    --key-pass "pass:$PASS" \
    --out "$SIGNED" \
    "$OUTPUT_DIR/$OUTPUT_NAME" \
    2>/dev/null && ok "APK signed: dist/messenger-release-signed.apk" \
    || echo -e "${YELLOW}  !! apksigner not found, APK not signed${NC}"
fi

echo ""
echo "======================================"
echo "  Done!"
echo "  Output: dist/$OUTPUT_NAME"
echo ""
echo "  Install on device:"
echo "  adb install dist/$OUTPUT_NAME"
echo "======================================"
echo ""
