#!/usr/bin/env bash
# Builds dist/FOCUS-<version>-<arch>.AppImage from the Flutter Linux bundle.
#   flutter build linux --release && bash tools/package_linux_appimage.sh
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

prune_unused_jni_bridge "$LIBDIR"
normalise_bundle_permissions "$APPDIR"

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

# Dependency check on the final AppDir, with the same search path as AppRun.
# Every required library must resolve; there are no exclusions.
check_bundle_libs "$LIBDIR" "$EXTRA"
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
