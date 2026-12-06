#!/usr/bin/env bash
# Run FOCUS under GDB in YOUR real Arch Linux desktop session (X11 or Wayland),
# with the same hooks the CI uses, and print the same crash report.
#
#   bash tools/arch_desktop_diagnose.sh [path-to-focus] [seconds]
#
# Defaults: the installed /usr/bin/focus, 20 seconds. Needs: gdb (sudo pacman -S gdb).
# Nothing is installed or changed; run it from a terminal INSIDE the desktop
# session (so DISPLAY / WAYLAND_DISPLAY and the session D-Bus are the real ones).
#
# This is the real-desktop check that GitHub Actions cannot do: runners have
# no GPU, no login session and no compositor. Compare its report with the
# Xvfb one from CI (artifact `arch-smoke-diagnostics`).
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="$(readlink -f "${1:-$(command -v focus || echo /usr/lib/focus/focus)}")"
SECS="${2:-20}"
OUT="${FOCUS_DIAG_DIR:-$PWD/focus-desktop-diagnostics}"
mkdir -p "$OUT"

command -v gdb >/dev/null || { echo "gdb is required: sudo pacman -S gdb" >&2; exit 2; }
[[ -x "$APP" ]] || { echo "cannot find an executable focus ($APP)" >&2; exit 2; }
[[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] ||
  { echo "no DISPLAY / WAYLAND_DISPLAY: run this from a terminal in your desktop session" >&2; exit 2; }

{
  echo "## session"
  echo "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-?} XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP:-?}"
  echo "DISPLAY=${DISPLAY:-} WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-} GDK_BACKEND=${GDK_BACKEND:-}"
  echo "DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-}"
  echo "## Secret Service (keyring) owner on the session bus"
  dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
    org.freedesktop.DBus.NameHasOwner string:org.freedesktop.secrets 2>&1 | tail -1
  echo "## AT-SPI bus"
  dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
    org.freedesktop.DBus.NameHasOwner string:org.a11y.Bus 2>&1 | tail -1
  pacman -Q focus gtk3 glib2 gstreamer gst-plugins-good libsecret mesa gdb 2>&1
} | tee "$OUT/environment.txt"

# Same mechanism as the CI: SIGINT to the app after $SECS seconds = "still running".
(
  for _ in $(seq 1 600); do pid="$(pgrep -nx focus || true)"; [[ -n "$pid" ]] && break; sleep 0.2; done
  [[ -n "${pid:-}" ]] || exit 0
  sleep "$SECS"; kill -0 "$pid" 2>/dev/null && kill -INT "$pid" 2>/dev/null
) &
watchdog=$!

gdb -q -batch \
  -x "$HERE/arch_gdb_hooks.py" -x "$HERE/arch_gdb_run.gdb" \
  -ex run -ex 'python focus_dump()' -ex kill \
  --args "$APP" >"$OUT/gdb.log" 2>&1
kill "$watchdog" 2>/dev/null; wait "$watchdog" 2>/dev/null

python3 "$HERE/arch_crash_report.py" --gdb-log "$OUT/gdb.log" \
  --plain-status "(real desktop)" --lib-dir "$(dirname "$APP")/lib" | tee "$OUT/report.md"
echo
echo "Logs: $OUT  (send gdb.log and report.md if the app crashed)"
