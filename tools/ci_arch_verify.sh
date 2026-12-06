#!/usr/bin/env bash
# CI only. Runs inside a clean official `archlinux` image with the built
# packages mounted read-only at /dist:
#   docker run --rm -v "$PWD/dist:/dist:ro" -v "$PWD/tools:/tools:ro" \
#     archlinux:latest bash /tools/ci_arch_verify.sh verify|smoke
#   verify  install with pacman -U and check the installed files and libraries
#   smoke   start the app under a virtual display
set -euo pipefail

PM=(pacman --noconfirm --needed)
if pacman --help 2>&1 | grep -q -- '--disable-sandbox'; then PM+=(--disable-sandbox); fi
"${PM[@]}" -Syu

shopt -s nullglob
pkgs=(/dist/focus-*-x86_64.pkg.tar.zst)
[[ ${#pkgs[@]} -eq 1 ]] || { echo "expected exactly one package in /dist, found ${#pkgs[@]}" >&2; exit 1; }

# `pacman -U` pulls the runtime dependencies from the repositories.
pacman --noconfirm -U "${pkgs[0]}"

case "${1:-verify}" in
verify)
  "${PM[@]}" -S desktop-file-utils >/dev/null
  fail=0
  need() { if ! eval "$1"; then echo "FAIL: $2" >&2; fail=1; else echo "ok:   $2"; fi; }

  need '[[ -x /opt/focus/focus ]]' 'executable /opt/focus/focus'
  need '[[ "$(readlink /usr/bin/focus)" == /opt/focus/focus ]]' '/usr/bin/focus launcher symlink'
  need 'command -v focus >/dev/null' '`focus` is on PATH'
  need '[[ -f /opt/focus/lib/libapp.so && -f /opt/focus/lib/libflutter_linux_gtk.so ]]' 'Flutter app and engine libraries'
  need '[[ -d /opt/focus/data/flutter_assets && -f /opt/focus/data/icudtl.dat ]]' 'Flutter data (assets, ICU)'
  need '[[ ! -e /opt/focus/lib/libdartjni.so ]]' 'unused JNI bridge is not shipped'
  need '[[ -f /usr/share/applications/com.focus.app.focus.desktop ]]' 'desktop entry'
  need 'desktop-file-validate /usr/share/applications/com.focus.app.focus.desktop' 'desktop entry validates'
  need '[[ "$(sed -n "s/^Exec=//p" /usr/share/applications/com.focus.app.focus.desktop)" == focus ]]' 'desktop entry Exec=focus'
  for s in 48 128 256 512; do
    need "[[ -f /usr/share/icons/hicolor/${s}x${s}/apps/focus.png ]]" "icon ${s}x${s}"
  done
  need '[[ -f /usr/share/metainfo/com.focus.app.focus.metainfo.xml ]]' 'AppStream metainfo'
  need '[[ -f /usr/share/licenses/focus/LICENSE ]]' 'license file'
  need '! pacman -Ql focus | grep -q " /usr/local/"' 'nothing installed under /usr/local'
  need 'pacman -Qk focus' 'installed files match the package (pacman -Qk)'

  echo "--- shared libraries (every ELF file, no exclusions)"
  while IFS= read -r -d '' f; do
    out="$(LD_LIBRARY_PATH=/opt/focus/lib ldd "$f" 2>&1 | grep 'not found' || true)"
    if [[ -n "$out" ]]; then echo "Unresolved in $f:"; echo "$out"; fail=1; fi
  done < <(find /opt/focus -type f \( -name focus -o -name '*.so' -o -name '*.so.*' \) -print0)

  # Loaded by name at run time (Drift/sqlite3), so ldd cannot see it.
  need 'ldconfig -p | grep -q "libsqlite3.so.0"' 'libsqlite3.so.0 resolvable (loaded at run time)'

  pacman -Qi focus
  [[ $fail -eq 0 ]] && echo "OK: package installs and all libraries resolve"
  exit $fail
  ;;
smoke)
  "${PM[@]}" -S xorg-server-xvfb xorg-xauth mesa ttf-dejavu dbus >/dev/null
  export LIBGL_ALWAYS_SOFTWARE=1
  set +e
  timeout 20 xvfb-run -a focus
  code=$?
  # 124 = still running when the timeout stopped it = it started fine.
  [[ $code -eq 124 ]] && { echo "OK: focus started and kept running"; exit 0; }
  echo "focus exited with status $code" >&2
  exit 1
  ;;
*) echo "usage: $0 verify|smoke" >&2; exit 2 ;;
esac
