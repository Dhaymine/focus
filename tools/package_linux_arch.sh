#!/usr/bin/env bash
# Builds dist/focus-<version>-<release>-x86_64.pkg.tar.zst (native Arch Linux
# package, made by makepkg) from the Flutter Linux bundle.
#   flutter build linux --release && bash tools/package_linux_arch.sh
#
# Also leaves dist/focus-<version>-linux-x86_64.tar.gz: the self-contained
# release tarball the package is built from and the `focus-bin` AUR package
# downloads.
#
# Modes:
#   (none)          bundle -> tarball -> makepkg -> .pkg.tar.zst
#   --tarball-only  stop after the tarball (no makepkg needed)
#   --srcinfo       regenerate linux/packaging/arch/*/.SRCINFO from the PKGBUILDs
#
# Environment:
#   VERSION   package version (the release workflow passes the git tag)
#   PKGREL    Arch release number (default 1)
#   SOURCE_DATE_EPOCH  timestamp for reproducible output (default: last commit)
#   GITHUB_REPOSITORY / FOCUS_URL  project URL written into the package
#
# makepkg refuses to run as root, and so does this script.
set -euo pipefail
# shellcheck source=tools/linux_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/linux_common.sh"

ARCH_DIR="$ROOT/linux/packaging/arch"
MODE="${1:-}"

if [[ $EUID -eq 0 ]]; then
  echo "Run this script as a normal user: makepkg refuses to run as root." >&2
  exit 1
fi

if [[ "$MODE" == "--srcinfo" ]]; then
  command -v makepkg >/dev/null || { echo "makepkg is required (Arch Linux)" >&2; exit 1; }
  for d in "$ARCH_DIR"/focus "$ARCH_DIR"/focus-bin; do
    ( cd "$d" && makepkg --printsrcinfo > .SRCINFO )
    echo "wrote $d/.SRCINFO"
  done
  exit 0
fi

case "$MODE" in ""|--tarball-only) ;; *) echo "Unknown option: $MODE" >&2; exit 1 ;; esac

# Only x86_64 is built and tested.
[[ "$APPIMAGE_ARCH" == x86_64 ]] || { echo "Arch packaging supports x86_64 only (this machine: $APPIMAGE_ARCH)" >&2; exit 1; }
require_bundle

# pkgver may not contain hyphens.
PKGVER="${VERSION//-/_}"
PKGREL="${PKGREL:-1}"
URL="${FOCUS_URL:-}"
[[ -n "$URL" || -z "${GITHUB_REPOSITORY:-}" ]] || URL="https://github.com/$GITHUB_REPOSITORY"
if [[ -z "${SOURCE_DATE_EPOCH:-}" ]]; then
  SOURCE_DATE_EPOCH="$(git -C "$ROOT" log -1 --format=%ct 2>/dev/null || true)"
  : "${SOURCE_DATE_EPOCH:=$(date +%s)}"
fi
export SOURCE_DATE_EPOCH

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
NAME="focus-${PKGVER}-linux-x86_64"
TOP="$STAGE/$NAME"
BUILD="$STAGE/build"
install -d "$TOP/bundle" "$BUILD"

# 1. The bundle: same content as the DEB, minus the unused JNI bridge, with
#    normalised permissions and without build-machine RUNPATHs, and proven to
#    resolve on this machine. The packages install it to /usr/lib/focus (namcap
#    only accepts ELF files under usr/lib, usr/bin, ...; /opt is rejected).
cp -a "$BUNDLE/." "$TOP/bundle/"
prune_unused_jni_bridge "$TOP/bundle"
normalise_bundle_permissions "$TOP/bundle"
sanitize_bundle_runpaths "$TOP/bundle"
check_bundle_runpaths "$TOP/bundle"
check_bundle_libs "$TOP/bundle"

# 2. Desktop integration files and license.
install -Dm644 "$ROOT/linux/packaging/$APP_ID.desktop" "$TOP/share/applications/$APP_ID.desktop"
install -Dm644 "$ROOT/linux/packaging/$APP_ID.metainfo.xml" "$TOP/share/metainfo/$APP_ID.metainfo.xml"
for s in 48 128 256 512; do
  install -Dm644 "$(icon_path $s)" "$TOP/share/icons/hicolor/${s}x${s}/apps/focus.png"
done
install -Dm644 "$ARCH_DIR/LICENSE" "$TOP/LICENSE"
find "$TOP" -type d -exec chmod 0755 {} +

# 3. Reproducible tarball: sorted names, fixed owner and mtime, no gzip header
#    timestamp.
TARBALL="$BUILD/$NAME.tar.gz"
tar --sort=name --owner=0 --group=0 --numeric-owner \
    --mtime="@$SOURCE_DATE_EPOCH" \
    --pax-option='exthdr.name=%d/PaxHeaders/%f,delete=atime,delete=ctime' \
    -C "$STAGE" -cf - "$NAME" | gzip -n -9 > "$TARBALL"

mkdir -p "$OUT"
OUT_ABS="$(cd "$OUT" && pwd)"
cp "$TARBALL" "$OUT_ABS/"
echo "Built $OUT_ABS/$NAME.tar.gz"
[[ "$MODE" == "--tarball-only" ]] && exit 0

# 4. makepkg, in a scratch copy of the PKGBUILD.
command -v makepkg >/dev/null || { echo "makepkg is required (Arch Linux)" >&2; exit 1; }
cp "$ARCH_DIR/focus/PKGBUILD" "$BUILD/PKGBUILD"
sed -i -e "s/^pkgver=.*/pkgver=$PKGVER/" -e "s/^pkgrel=.*/pkgrel=$PKGREL/" "$BUILD/PKGBUILD"
[[ -z "$URL" ]] || sed -i "s|^url=.*|url='$URL'|" "$BUILD/PKGBUILD"
(
  cd "$BUILD"
  updpkgsums                       # real sha256 of the tarball; makepkg verifies it
  makepkg --printsrcinfo > "$OUT_ABS/focus-$PKGVER-$PKGREL.SRCINFO"
  PACKAGER="${PACKAGER:-Dhaymine <noreply@localhost>}" \
  PKGDEST="$OUT_ABS" PKGEXT=.pkg.tar.zst BUILDDIR="$STAGE/makepkg" \
    makepkg --force --noconfirm --cleanbuild
)
echo "Built $OUT_ABS/focus-$PKGVER-$PKGREL-x86_64.pkg.tar.zst"
