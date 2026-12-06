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

# libdartjni.so is the native half of package:jni. It reaches the app only
# through Android-only plugins (path_provider_android,
# shared_preferences_android); nothing in lib/ imports package:jni and the Linux
# plugin registrant does not register it, so it is never loaded on Linux. It
# links against libjvm.so, which a desktop system does not have, so shipping it
# only produces an unresolvable dependency. Remove it from a staged bundle, but
# only after proving that no other binary in the bundle needs it.
prune_unused_jni_bridge() {
  local dir="$1" f
  command -v readelf >/dev/null || { echo "readelf (binutils) is required" >&2; return 1; }
  while IFS= read -r -d '' f; do
    if readelf -d "$f" 2>/dev/null | grep -q 'NEEDED.*\[libdartjni\.so\]'; then
      echo "error: $f links against libdartjni.so; refusing to remove it." >&2
      echo "       Focus would then need a JRE (libjvm.so) on Linux." >&2
      return 1
    fi
  done < <(find "$dir" -type f \( -name focus -o -name '*.so' -o -name '*.so.*' \) ! -name libdartjni.so -print0)
  find "$dir" -type f -name libdartjni.so -print -delete | sed 's/^/removed unused JNI bridge: /'
}

# Directories 755; the launcher and every shared library 755 (Flutter's install
# step leaves some libraries without the execute bit, which makes ldd warn).
normalise_bundle_permissions() {
  local dir="$1"
  find "$dir" -type d -exec chmod 0755 {} +
  find "$dir" -type f \( -name '*.so' -o -name '*.so.*' -o -name focus \) -exec chmod 0755 {} +
}

# Fails (exit status 1, naming the offending ELF) when any binary in the bundle
# has an unresolved shared library. Strict: nothing is excluded.
#   check_bundle_libs <bundle-dir> <extra LD_LIBRARY_PATH entries...>
check_bundle_libs() {
  local dir="$1" f out bad=0 lp
  shift
  lp="$dir/lib"; for f in "$@"; do lp="$lp:$f"; done
  while IFS= read -r -d '' f; do
    out="$(LD_LIBRARY_PATH="$lp${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ldd "$f" 2>&1 | grep 'not found' || true)"
    if [[ -n "$out" ]]; then
      echo "Unresolved in ${f#"$dir"/}:" >&2
      echo "$out" | sort -u >&2
      bad=1
    fi
  done < <(find "$dir" -type f \( -name focus -o -name '*.so' -o -name '*.so.*' \) -print0)
  return $bad
}

# Plugin libraries are built with the checkout's linux/flutter/ephemeral
# directory as RUNPATH. Rewrite it to a relative one (tools/fix_elf_runpath.py).
#   sanitize_bundle_runpaths <bundle-dir>
sanitize_bundle_runpaths() {
  command -v python3 >/dev/null || { echo "python3 is required" >&2; return 1; }
  python3 "$ROOT/tools/fix_elf_runpath.py" "$1"
}

# Independent proof (readelf, not the rewriter) that no ELF file carries a
# RUNPATH/RPATH entry that is neither relative ($ORIGIN) nor under /usr/lib.
# Prints each offender; exit status 1 when there is one.
#   check_bundle_runpaths <dir>
check_bundle_runpaths() {
  local dir="$1" f line entry bad=0 parts
  command -v readelf >/dev/null || { echo "readelf (binutils) is required" >&2; return 1; }
  while IFS= read -r -d '' f; do
    while IFS= read -r line; do
      line="${line#*[}"; line="${line%]*}"
      IFS=: read -ra parts <<<"$line"
      for entry in "${parts[@]}"; do
        case "$entry" in
          '$ORIGIN'*|'${ORIGIN}'*|/usr/lib|/usr/lib/*) ;;
          *) echo "Insecure RUNPATH '$entry' in ${f#"$dir"/}" >&2; bad=1 ;;
        esac
      done
    done < <(readelf -d "$f" 2>/dev/null | grep -E '\((RPATH|RUNPATH)\)')
  done < <(find "$dir" -type f -print0)
  return $bad
}
