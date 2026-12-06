#!/usr/bin/env bash
# Builds dist/focus_<version>-<build>_<arch>.deb from the Flutter Linux bundle.
#   flutter build linux --release && bash tools/package_linux_deb.sh
# Layout: /opt/focus (bundle), /usr/bin/focus (symlink), desktop entry, icons.
set -euo pipefail
# shellcheck source=tools/linux_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/linux_common.sh"
require_bundle

PKG="focus_${VERSION}-${BUILD}_${DEB_ARCH}"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ROOTFS="$STAGE/$PKG"

install -d "$ROOTFS/DEBIAN" "$ROOTFS/opt/focus" "$ROOTFS/usr/bin" \
  "$ROOTFS/usr/share/applications" "$ROOTFS/usr/share/metainfo" \
  "$ROOTFS/usr/share/doc/focus"

cp -a "$BUNDLE/." "$ROOTFS/opt/focus/"
prune_unused_jni_bridge "$ROOTFS/opt/focus"
ln -s /opt/focus/focus "$ROOTFS/usr/bin/focus"

install -m 0644 "$ROOT/linux/packaging/$APP_ID.desktop" "$ROOTFS/usr/share/applications/$APP_ID.desktop"
install -m 0644 "$ROOT/linux/packaging/$APP_ID.metainfo.xml" "$ROOTFS/usr/share/metainfo/$APP_ID.metainfo.xml"
for s in 48 128 256 512; do
  if [[ -f "$(icon_path $s)" ]]; then
    install -D -m 0644 "$(icon_path $s)" "$ROOTFS/usr/share/icons/hicolor/${s}x${s}/apps/focus.png"
  fi
done

cat > "$ROOTFS/usr/share/doc/focus/copyright" <<COPY
Copyright (C) 2026 Dhaymine. All rights reserved.
COPY

# Normalise permissions: directories 755, files 644, executables stay 755.
find "$ROOTFS" -type d -exec chmod 0755 {} +
normalise_bundle_permissions "$ROOTFS/opt/focus"

# Every library the package ships must resolve on the build machine.
check_bundle_libs "$ROOTFS/opt/focus"

INSTALLED_KB="$(du -sk "$ROOTFS" | cut -f1)"

# Runtime libraries. Alternatives cover the t64 renames (Ubuntu 24.04, Debian
# 13) and the jsoncpp soname changes between releases.
cat > "$ROOTFS/DEBIAN/control" <<CONTROL
Package: focus
Version: ${VERSION}-${BUILD}
Section: utils
Priority: optional
Architecture: ${DEB_ARCH}
Installed-Size: ${INSTALLED_KB}
Maintainer: Dhaymine <noreply@localhost>
Depends: libc6, libstdc++6, libgtk-3-0t64 | libgtk-3-0, libglib2.0-0t64 | libglib2.0-0, libsqlite3-0, libsecret-1-0, libjsoncpp25 | libjsoncpp26 | libjsoncpp24, libgstreamer1.0-0, libgstreamer-plugins-base1.0-0, gstreamer1.0-plugins-base, gstreamer1.0-plugins-good
Recommends: zenity | kdialog, gnome-keyring | kwalletmanager | libsecret-tools, policykit-1 | pkexec | polkitd, gstreamer1.0-libav, gstreamer1.0-plugins-ugly
Description: FOCUS personal productivity app
 Pomodoro timer with cycles and custom sounds, tasks with reminders,
 countdowns, statistics, a focus mode (closes programs and blocks websites)
 and optional cloud synchronization.
CONTROL

cat > "$ROOTFS/DEBIAN/postinst" <<'POST'
#!/bin/sh
set -e
if [ "$1" = "configure" ]; then
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q /usr/share/applications || true
  command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
fi
exit 0
POST
cp "$ROOTFS/DEBIAN/postinst" "$ROOTFS/DEBIAN/postrm"
sed -i 's/\[ "\$1" = "configure" \]/[ "$1" = "remove" ] || [ "$1" = "purge" ]/' "$ROOTFS/DEBIAN/postrm"
chmod 0755 "$ROOTFS/DEBIAN/postinst" "$ROOTFS/DEBIAN/postrm"

mkdir -p "$OUT"
dpkg-deb --root-owner-group --build "$ROOTFS" "$OUT/$PKG.deb" >/dev/null
echo "Built $OUT/$PKG.deb"
