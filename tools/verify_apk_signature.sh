#!/usr/bin/env bash
# Prints the APK certificate and fails if a release build carries the debug key.
set -euo pipefail
APK="${1:-build/app/outputs/flutter-apk/app-release.apk}"
APKSIGNER="$(ls "${ANDROID_HOME:-$ANDROID_SDK_ROOT}"/build-tools/*/apksigner | sort -V | tail -1)"
OUT="$("$APKSIGNER" verify --verbose --print-certs "$APK")"
echo "$OUT"
if [ -f android/key.properties ] && echo "$OUT" | grep -qi "Android Debug"; then
  echo "::error::Release APK is signed with the debug key although a keystore was configured"
  exit 1
fi
