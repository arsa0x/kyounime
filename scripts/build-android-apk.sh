#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=android-env.sh
source "$SCRIPT_DIR/android-env.sh"

echo
echo "======================================"
echo " KyouNime Android APK Build"
echo "======================================"
flutter doctor -v

echo
echo "Starting APK build..."
flutter build apk --split-per-abi "$@"

echo
echo "======================================"
echo " APK build completed"
echo "======================================"

find build/app/outputs/flutter-apk \
    -maxdepth 1 \
    -type f \
    -name '*.apk' \
    -exec ls -lh {} \;
