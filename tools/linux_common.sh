#!/usr/bin/env bash
# Shared helpers for the Linux packaging scripts (sourced, not run).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUNDLE="${BUNDLE:-$ROOT/build/linux/x64/release/bundle}"
OUT="${OUT:-$ROOT/dist}"
APP_ID="com.focus.app.focus"

# "1.0.0+1" in pubspec.yaml -> VERSION=1.0.0 BUILD=1. VERSION can be forced
# from the environment (the release workflow uses the git tag).
_pub_version="$(sed -n 's/^version:[[:space:]]*\([^[:space:]]*\).*/\1/p' "$ROOT/pubspec.yaml" | head -n1)"
VERSION="${VERSION:-${_pub_version%%+*}}"
if [[ "$_pub_version" == *+* ]]; then BUILD="${BUILD:-${_pub_version##*+}}"; else BUILD="${BUILD:-1}"; fi

case "$(uname -m)" in
  x86_64)  APPIMAGE_ARCH=x86_64;  DEB_ARCH=amd64 ;;
  aarch64) APPIMAGE_ARCH=aarch64; DEB_ARCH=arm64 ;;
  *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

require_bundle() {
  if [[ ! -x "$BUNDLE/focus" ]]; then
    echo "Flutter bundle not found at $BUNDLE (run: flutter build linux --release)" >&2
    exit 1
  fi
}

# Icons come from tools/apply_branding.py.
icon_path() { echo "$ROOT/linux/packaging/icons/${1}x${1}/focus.png"; }
