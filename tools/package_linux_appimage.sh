#!/usr/bin/env bash
# Builds dist/FOCUS-<version>-<arch>.AppImage from the Flutter Linux bundle.
#   flutter build linux --release && tools/package_linux_appimage.sh
#
# Environment:
#   APPIMAGETOOL   path to appimagetool (downloaded when unset and not on PATH)
#   UPDATE_INFO    AppImage update information, e.g.
#                  "gh-releases-zsync|OWNER|REPO|latest|FOCUS-*-x86_64.AppImage.zsync"
#                  When set, the AppImage can update itself (AppImageUpdate)
#                  and a .zsync file is produced next to it.
set -euo pipefail
# shellcheck source=tools/linux_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/linux_common.sh"
require_bundle

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
APPDIR="$STAGE/FOCUS.AppDir"
LIBDIR="$APPDIR/usr/lib/focus"
EXTRA="$APPDIR/usr/lib/focus-extra"

install -d "$LIBDIR" "$EXTRA"
cp -a "$BUNDLE/." "$LIBDIR/"

# libdartjni.so is the native half of package:jni, which reaches the app only
# through Android-only plugins (path_provider_android, shared_preferences_android).
# Nothing in lib/ imports package:jni and the Linux plugin registrant does not
# register it, so it is never loaded on Linux. It links against libjvm.so,
# which does not exist on a normal desktop, so shipping it only breaks the
# dependency check. Drop it, but only after proving that no other bundled
# binary needs it (otherwise we would silently break that binary).
command -v readelf >/dev/null || { echo "readelf (binutils) is required" >&2; exit 1; }
while IFS= read -r -d '' f; do
  if readelf -d "$f" 2>/dev/null | grep -q 'NEEDED.*\[libdartjni\.so\]'; then
    echo "error: $f links against libdartjni.so; refusing to remove it." >&2
    echo "       Focus would then need a bundled JRE (libjvm.so) on Linux." >&2
    exit 1
  fi
done < <(find "$LIBDIR" -type f \( -name 'focus' -o -name '*.so' -o -name '*.so.*' \) ! -name 'libdartjni.so' -print0)
find "$LIBDIR" -type f -name 'libdartjni.so' -print -delete | sed 's/^/removed unused JNI bridge: /'

# Flutter's install step leaves some libraries without the execute bit, which
# makes ldd (and some loaders) complain. Same normalisation as the DEB script.
find "$APPDIR" -type d -exec chmod 0755 {} +
find "$LIBDIR" -type f \( -name '*.so' -o -name '*.so.*' -o -name focus \) -exec chmod 0755 {} +

# Libraries that are not on every distribution (Fedora has no jsoncpp by
# default) or that are loaded at run time by name (SQLite for Drift). The
# GTK/GLib/GStreamer stack always comes from the host system.
find_lib() { ldconfig -p | awk -v re="$1" '$1 ~ re { print $NF; exit }'; }
for re in '^libsqlite3\.so\.0$' '^libsecret-1\.so\.0$' '^libjsoncpp\.so\.[0-9]+$'; do
  path="$(find_lib "$re")"
  if [[ -n "$path" ]]; then
    cp -L "$path" "$EXTRA/"
  else
    echo "warning: no library matching $re on this machine; not bundled" >&2
  fi
done

cat > "$APPDIR/AppRun" <<'RUN'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
export LD_LIBRARY_PATH="$HERE/usr/lib/focus/lib:$HERE/usr/lib/focus-extra${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$HERE/usr/lib/focus/focus" "$@"
RUN
chmod 0755 "$APPDIR/AppRun"

install -m 0644 "$ROOT/linux/packaging/$APP_ID.desktop" "$APPDIR/$APP_ID.desktop"
echo "X-AppImage-Version=$VERSION" >> "$APPDIR/$APP_ID.desktop"
cp "$(icon_path 256)" "$APPDIR/focus.png"
cp "$(icon_path 256)" "$APPDIR/.DirIcon"
install -D -m 0644 "$ROOT/linux/packaging/$APP_ID.metainfo.xml" "$APPDIR/usr/share/metainfo/$APP_ID.appdata.xml"
for s in 48 128 256 512; do
  install -D -m 0644 "$(icon_path $s)" "$APPDIR/usr/share/icons/hicolor/${s}x${s}/apps/focus.png"
done

# Dependency check on the final AppDir, using the same search path as AppRun.
# Every required library must resolve; only a missing one fails the build.
# libjvm.so is deliberately not special-cased: if it shows up again, a
# JNI library has crept back in and this must fail.
CHECK_LIBS="$LIBDIR/lib:$EXTRA${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
mapfile -t CHECK < <(find "$LIBDIR" -type f \( -name focus -o -name '*.so' -o -name '*.so.*' \))
missing="$(LD_LIBRARY_PATH="$CHECK_LIBS" ldd "${CHECK[@]}" 2>&1 | grep 'not found' || true)"
if [[ -n "$missing" ]]; then
  echo "Unresolved shared libraries in the AppDir:" >&2
  echo "$missing" | sort -u >&2
  exit 1
fi
echo "OK: all shared libraries of the AppDir resolve"

TOOL="${APPIMAGETOOL:-$(command -v appimagetool || true)}"
if [[ -z "$TOOL" ]]; then
  TOOL="$STAGE/appimagetool"
  curl -fsSL -o "$TOOL" \
    "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-${APPIMAGE_ARCH}.AppImage"
  chmod +x "$TOOL"
fi

mkdir -p "$OUT"
OUT_ABS="$(cd "$OUT" && pwd)"
NAME="FOCUS-${VERSION}-${APPIMAGE_ARCH}.AppImage"
ARGS=()
if [[ -n "${UPDATE_INFO:-}" ]]; then ARGS+=(-u "$UPDATE_INFO"); fi

# appimagetool writes the .zsync file into the current directory.
# --appimage-extract-and-run: CI machines have no FUSE.
( cd "$OUT_ABS" && ARCH="$APPIMAGE_ARCH" "$TOOL" --appimage-extract-and-run \
    "${ARGS[@]}" "$APPDIR" "$OUT_ABS/$NAME" )
chmod +x "$OUT_ABS/$NAME"
echo "Built $OUT_ABS/$NAME"
