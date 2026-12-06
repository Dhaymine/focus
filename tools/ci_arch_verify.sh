#!/usr/bin/env bash
# CI only. Runs inside a clean official `archlinux` image with the built
# packages mounted read-only at /dist:
#   docker run --rm -v "$PWD/dist:/dist:ro" -v "$PWD/tools:/tools:ro" \
#     archlinux:latest bash /tools/ci_arch_verify.sh verify|smoke
#   verify  install with pacman -U and check the installed files and libraries
#   smoke   start the app under a virtual display; if it does not stay up, collect
#           evidence (GDB backtrace of the crash, desktop-service variants) into
#           $FOCUS_DIAG_DIR (default /diag) and still fail with the ORIGINAL status
set -euo pipefail

# shellcheck source=tools/ci_arch_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/ci_arch_common.sh"
# shellcheck source=tools/ci_arch_diagnose.sh
source "$(dirname "${BASH_SOURCE[0]}")/ci_arch_diagnose.sh"
# shellcheck source=tools/ci_arch_core.sh
source "$(dirname "${BASH_SOURCE[0]}")/ci_arch_core.sh"
arch_prepare_pacman

shopt -s nullglob
pkgs=(/dist/focus-*-x86_64.pkg.tar.zst)
[[ ${#pkgs[@]} -eq 1 ]] || { echo "expected exactly one package in /dist, found ${#pkgs[@]}" >&2; exit 1; }

# `pacman -U` pulls the runtime dependencies from the repositories.
pacman --noconfirm -U "${pkgs[0]}"

case "${1:-verify}" in
verify)
  "${PM[@]}" -S desktop-file-utils binutils >/dev/null
  fail=0
  need() { if ! eval "$1"; then echo "FAIL: $2" >&2; fail=1; else echo "ok:   $2"; fi; }

  need '[[ ! -e /opt/focus ]]' 'nothing installed under /opt'
  need '[[ -x /usr/lib/focus/focus ]]' 'executable /usr/lib/focus/focus'
  need '[[ "$(readlink /usr/bin/focus)" == /usr/lib/focus/focus ]]' '/usr/bin/focus launcher symlink'
  need 'command -v focus >/dev/null' '`focus` is on PATH'
  need '[[ -f /usr/lib/focus/lib/libapp.so && -f /usr/lib/focus/lib/libflutter_linux_gtk.so ]]' 'Flutter app and engine libraries'
  need '[[ -d /usr/lib/focus/data/flutter_assets && -f /usr/lib/focus/data/icudtl.dat ]]' 'Flutter data (assets, ICU)'
  need '[[ ! -e /usr/lib/focus/lib/libdartjni.so ]]' 'unused JNI bridge is not shipped'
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
    out="$(LD_LIBRARY_PATH=/usr/lib/focus/lib ldd "$f" 2>&1 | grep 'not found' || true)"
    if [[ -n "$out" ]]; then echo "Unresolved in $f:"; echo "$out"; fail=1; fi
  done < <(find /usr/lib/focus -type f \( -name focus -o -name '*.so' -o -name '*.so.*' \) -print0)

  echo "--- ELF files: install location and RUNPATH (readelf)"
  while IFS= read -r f; do
    [[ -f "$f" ]] || continue
    [[ "$(head -c4 "$f" | tail -c3)" == ELF ]] || continue
    case "$f" in
      /usr/lib/focus/*|/usr/bin/*) ;;
      *) echo "FAIL: ELF file outside /usr/lib/focus: $f"; fail=1 ;;
    esac
    while IFS= read -r line; do
      line="${line#*[}"; line="${line%]*}"
      IFS=: read -ra parts <<<"$line"
      for entry in "${parts[@]}"; do
        case "$entry" in
          '$ORIGIN'*|/usr/lib|/usr/lib/*) ;;
          *) echo "FAIL: insecure RUNPATH '$entry' in $f"; fail=1 ;;
        esac
      done
    done < <(readelf -d "$f" 2>/dev/null | grep -E '\((RPATH|RUNPATH)\)')
  done < <(pacman -Qlq focus)
  # Each plugin must resolve all its libraries (the Flutter engine) through its
  # own RUNPATH, without help from LD_LIBRARY_PATH.
  for f in /usr/lib/focus/lib/lib*_plugin.so; do
    need "! env -u LD_LIBRARY_PATH ldd $f 2>&1 | grep -q 'not found'" "$(basename "$f") resolves its libraries by RUNPATH alone"
  done

  # Loaded by name at run time (Drift/sqlite3), so ldd cannot see it.
  need 'ldconfig -p | grep -q "libsqlite3.so.0"' 'libsqlite3.so.0 resolvable (loaded at run time)'

  pacman -Qi focus
  [[ $fail -eq 0 ]] && echo "OK: package installs and all libraries resolve"
  exit $fail
  ;;
smoke)
  "${PM[@]}" -S xorg-server-xvfb xorg-xauth mesa ttf-dejavu dbus >/dev/null
  export LIBGL_ALWAYS_SOFTWARE=1
  plain_log="$(mktemp)"
  # Keep a core dump of THIS (plain, non-GDB) run. Runs before the app starts, so
  # the core limit is inherited by xvfb-run and focus. Also publishes /diag on exit.
  diag_dir="$(arch_diag_dir)"
  trap "_diag_publish '$diag_dir'" EXIT
  umask 022
  arch_core_preflight "$diag_dir"
  set +e
  timeout 20 xvfb-run -a focus 2>&1 | tee "$plain_log"
  code=${PIPESTATUS[0]}
  # 124 = still running when the timeout stopped it = it started fine.
  [[ $code -eq 124 ]] && { echo "OK: focus started and kept running"; exit 0; }
  echo "focus exited with status $code" >&2
  # 1) The core dump of the plain run is the primary evidence.
  arch_core_analyze "$diag_dir" "$code"
  # 2) Then the older GDB run (does not reproduce the crash; kept as secondary).
  # This only adds evidence; the result is still the original failure, with
  # the original exit status (134 = SIGABRT), never 0 and never a generic 1.
  arch_diagnose "$code" "$plain_log"
  exit "$code"
  ;;
*) echo "usage: $0 verify|smoke" >&2; exit 2 ;;
esac
