#!/usr/bin/env bash
# CI only. Sourced by ci_arch_verify.sh (smoke) inside the clean `archlinux`
# image, AFTER the plain startup test failed. It never changes the verdict:
# the caller still exits with the status of the original run (for example 134).
#
# What it produces in $FOCUS_DIAG_DIR (default /diag, mounted by the workflow):
#   environment.txt   versions, D-Bus / display / keyring state of the container
#   gdb.log           the app under GDB: every C++ throw, then bt full of all threads
#   variant-*.log     the same app with a session bus, a keyring, an AT-SPI bus ...
#   report.md         exact exception, origin, ATK finding, variant table
#
# Everything here only observes. No application feature, no Impeller or
# accessibility setting is changed for the product; the variants are labelled
# experiments whose only purpose is to tell causes apart.

_DIAG_TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_APP=/usr/lib/focus/focus

arch_diag_dir() {
  DIAG="${FOCUS_DIAG_DIR:-/diag}"
  mkdir -p "$DIAG" 2>/dev/null && [[ -w "$DIAG" ]] || { DIAG="$(mktemp -d)"; }
  echo "$DIAG"
}

_diag_environment() {
  {
    echo "## kernel / image"; uname -a
    echo; echo "## package versions"
    pacman -Q gtk3 glib2 gstreamer gst-plugins-base gst-plugins-good libsecret \
      mesa xorg-server-xvfb gdb at-spi2-core dbus gnome-keyring focus 2>&1
    echo; echo "## environment the app sees (no session, as in the smoke test)"
    env | grep -E '^(DBUS|XDG|DISPLAY|WAYLAND|GDK|GTK|NO_AT|LIBGL|HOME|USER)' | sort
    echo; echo "## D-Bus sockets"
    ls -l /run/dbus/system_bus_socket "/run/user/$(id -u)/bus" 2>&1
    echo; echo "## bundled libraries"
    ls -1 /usr/lib/focus/lib
    echo; echo "## the bundle's native Flutter plugins and what they link"
    for f in /usr/lib/focus/lib/lib*_plugin.so; do
      echo "--- $(basename "$f")"
      ldd "$f" 2>&1 | grep -E 'secret|gst|dbus|gio|gtk|atk|jsoncpp' || true
    done
  } >"$1" 2>&1
}

# The app under GDB, started in a fresh virtual display.
_diag_gdb() {
  local diag="$1" run_secs="${FOCUS_GDB_RUN_SECONDS:-20}"
  export DEBUGINFOD_URLS="${DEBUGINFOD_URLS:-https://debuginfod.archlinux.org}"
  echo "--- GDB run (log: $diag/gdb.log)"
  (
    # Time the APP, not gdb: start counting once the process exists, so symbol
    # loading never eats the budget. SIGINT = "still running" for the hooks.
    for _ in $(seq 1 600); do
      pid="$(pgrep -nx focus 2>/dev/null || true)"
      [[ -n "$pid" ]] && break
      sleep 0.2
    done
    [[ -n "${pid:-}" ]] || exit 0
    sleep "$run_secs"
    kill -0 "$pid" 2>/dev/null && kill -INT "$pid" 2>/dev/null
    exit 0
  ) &
  local watchdog=$!
  timeout -s KILL 600 xvfb-run -a gdb -q -batch \
    -iex 'set debuginfod enabled on' \
    -x "$_DIAG_TOOLS/arch_gdb_hooks.py" -x "$_DIAG_TOOLS/arch_gdb_run.gdb" \
    -ex run -ex 'python focus_dump()' -ex "python focus_save_core('$diag/gdb-rerun-core')" -ex kill \
    --args "$_APP" >"$diag/gdb.log" 2>&1
  echo "gdb exit status: $?" >>"$diag/gdb.log"
  kill "$watchdog" 2>/dev/null; wait "$watchdog" 2>/dev/null
  _diag_compress "$diag/gdb-rerun-core" "$diag"
  grep -E '^FOCUS_GDB_RESULT|^FOCUS_THROW_BEGIN' "$diag/gdb.log" | sed 's/^/gdb: /' || true
}

# One experiment: same app, different desktop services. Exit 124 = still running
# when the timeout ended it (started fine).
_variant() {
  local diag="$1" name="$2" script="$3" code
  timeout 20 xvfb-run -a bash -c "$script" >"$diag/variant-$name.log" 2>&1
  code=$?
  echo "$code" >"$diag/variant-$name.status"
  printf '| %s | %s |\n' "$name" "$code" >>"$diag/variants.md"
  echo "variant $name: exit $code"
}

_diag_variants() {
  local diag="$1" atspi
  atspi="$(command -v at-spi-bus-launcher || echo /usr/lib/at-spi-bus-launcher)"
  : >"$diag/variants.md"
  _variant "$diag" session-bus \
    "exec dbus-run-session -- $_APP"
  _variant "$diag" session-bus+keyring \
    "exec dbus-run-session -- bash -c 'echo -n \"\" | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1; dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner string:org.freedesktop.secrets; exec $_APP'"
  # Experiment, never a fix: does the crash still happen with no AT-SPI bridge?
  _variant "$diag" experiment-NO_AT_BRIDGE \
    "NO_AT_BRIDGE=1 exec $_APP"
  _variant "$diag" desktop-like \
    "exec dbus-run-session -- bash -c 'echo -n \"\" | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1; $atspi --launch-immediately & openbox & sleep 2; exec $_APP'"
}

# Runs as root inside the container, but $DIAG is a bind mount of the runner's
# workspace. Everything left there must be readable by, and owned by, the host
# user (HOST_UID/HOST_GID, passed by the workflow); otherwise actions/upload-artifact
# fails with EACCES, and the next job's cleanup cannot remove root-owned files.
# Runs from an EXIT trap, so it also applies when the script stops half way.
_diag_publish() {
  local d="$1"
  [[ -d "$d" ]] || return 0
  find "$d" -type d -exec chmod 0755 {} + 2>/dev/null
  find "$d" -type f -exec chmod 0644 {} + 2>/dev/null
  if [[ -n "${HOST_UID:-}" ]]; then
    chown -R "$HOST_UID:${HOST_GID:-$HOST_UID}" "$d" 2>/dev/null
  fi
  return 0
}

# Called BEFORE the normal run. "(core dumped)" only means the kernel tried: whether a
# FILE exists depends on `ulimit -c` and on /proc/sys/kernel/core_pattern, which is a
# host-kernel setting a container cannot change. The workflow sets it to
# /diag/core.%e.%p.%t (an absolute path is opened inside the crashing process's own
# filesystem, i.e. in this container's bind-mounted /diag). We only verify and record.
arch_core_prepare() {
  local d pattern
  d="$(arch_diag_dir)"
  trap "_diag_publish '$d'" EXIT
  ulimit -c unlimited 2>/dev/null
  pattern="$(cat /proc/sys/kernel/core_pattern 2>&1)"
  {
    echo "ulimit -c (soft/hard): $(ulimit -Sc) / $(ulimit -Hc)"
    echo "core_pattern: $pattern"
    echo "core_uses_pid: $(cat /proc/sys/kernel/core_uses_pid 2>&1)"
    echo "cwd: $PWD"
    if [[ "$pattern" == \|* ]]; then
      echo "PROBLEM: core_pattern pipes cores to a program on the HOST ('${pattern%% *}'); no file will appear in this container."
    elif [[ "$pattern" != /* ]]; then
      echo "NOTE: relative core_pattern: the core is written to the crashing process's cwd."
    elif [[ "$pattern" != /diag/* ]]; then
      echo "NOTE: core_pattern is outside /diag: the core will not be in the uploaded directory."
    else
      echo "OK: core files go to $(dirname "$pattern") (uploaded)."
    fi
    [[ "$(ulimit -Sc)" == unlimited ]] || echo "PROBLEM: core size limit is $(ulimit -Sc); a core would be truncated or not written."
  } | tee "$d/core-setup.txt"
}

# Newest core written by the app; every candidate location is listed in core-search.txt.
_diag_find_cores() {
  local d="$1"
  {
    echo "## candidate core files (>100 KB), searched in: $d /tmp /var/tmp $PWD / /var/lib/systemd/coredump"
    find "$d" /tmp /var/tmp "$PWD" /var/lib/systemd/coredump -xdev -maxdepth 2 -type f \
      \( -name 'core' -o -name 'core.*' -o -name '*.core' -o -name 'core-*' \) -size +100k -printf '%s bytes  %p\n' 2>/dev/null | sort -u
    find / -xdev -maxdepth 1 -type f \( -name 'core' -o -name 'core.*' \) -size +100k -printf '%s bytes  %p\n' 2>/dev/null
    echo "## coredumpctl"
    if command -v coredumpctl >/dev/null; then coredumpctl list --no-pager 2>&1 | tail -5; else echo "(not installed in this container)"; fi
    echo "## ulimit / pattern after the crash"
    echo "ulimit -c: $(ulimit -c)   core_pattern: $(cat /proc/sys/kernel/core_pattern 2>&1)"
  } >"$d/core-search.txt" 2>&1
  { find "$d" /tmp /var/tmp "$PWD" -xdev -maxdepth 2 -type f \( -name 'core.focus.*' -o -name 'core' -o -name 'core.*' \) \
      -size +100k -printf '%T@ %p\n' 2>/dev/null | sort -rn | cut -d' ' -f2-; } | grep -v '\.zst$' | awk '!seen[$0]++' | head -5
}

# gdb on the core, here, with the very libraries that were mapped when it crashed.
_diag_core() {
  local d="$1" core size note=""
  local found; found="$(_diag_find_cores "$d")"
  core="$(grep -F 'focus' <<<"$found" | head -1)"
  [[ -n "$core" ]] || core="$(head -1 <<<"$found")"
  if [[ -z "$core" ]]; then
    note="- **no core file was written.** See \`core-setup.txt\` (ulimit, core_pattern) and \`core-search.txt\` (every location searched) for the reason."
    echo "$note" >"$d/core-note.md"; : >"$d/core-gdb.log"
    echo "--- no core file found (see core-setup.txt / core-search.txt)"
    return 0
  fi
  size="$(stat -c %s "$core")"
  note="- core file: \`$core\` ($size bytes, $(du -h "$core" | cut -f1)); uploaded compressed (\`.zst\`, or \`.gz\` if zstd is missing) in artifact \`arch-smoke-core\`"
  echo "--- analysing core $core ($size bytes)"
  export DEBUGINFOD_URLS="${DEBUGINFOD_URLS:-https://debuginfod.archlinux.org}"
  timeout -s KILL 900 gdb -q -batch -iex 'set debuginfod enabled on' -ex 'set pagination off' \
    -x "$_DIAG_TOOLS/arch_gdb_hooks.py" -ex 'python focus_core_analysis()' \
    "$_APP" "$core" >"$d/core-gdb.log" 2>&1
  echo "gdb exit status: $?" >>"$d/core-gdb.log"
  echo "$note" >"$d/core-note.md"
  # Keep the evidence, but not 1+ GB of raw core in the workspace.
  _diag_compress "$core" "$d"
}

# Compress a core into $2 (zstd, else gzip); the raw copy is removed only if it was in $2.
_diag_compress() {
  local f="$1" d="$2" out
  [[ -f "$f" ]] || return 0
  if command -v zstd >/dev/null; then out="$d/$(basename "$f").zst"; zstd -q -T0 -3 -f "$f" -o "$out"
  else out="$d/$(basename "$f").gz"; gzip -3 -c "$f" >"$out"; fi
  if [[ -s "$out" ]]; then
    [[ "$f" == "$d"/* ]] && rm -f "$f"
  else
    echo "WARNING: could not compress $f; it stays uncompressed in $d"; rm -f "$out"
  fi
}

# What the first (crashing) run left behind: later runs in the same container start from it.
_diag_state() {
  { echo "## files created under \$HOME ($HOME) since the container started"
    find "$HOME" -xdev -type f -newer /proc/1 2>/dev/null | head -50
    echo "## sizes"; du -sh "$HOME"/.local/share "$HOME"/.config "$HOME"/.cache 2>/dev/null; } >"$1" 2>&1
}

# arch_diagnose <status of the original run> <log of the original run>
arch_diagnose() {
  local status="$1" plain="$2" diag
  umask 022
  diag="$(arch_diag_dir)"
  trap "_diag_publish '$diag'" EXIT
  # install -m: do not inherit the 0600 that mktemp gave the capture file.
  install -m 0644 "$plain" "$diag/plain.log" 2>/dev/null || true
  echo "$status" >"$diag/plain.status"
  echo "=== Arch smoke test failed with status $status; collecting evidence in $diag"

  _diag_environment "$diag/environment.txt"
  _diag_state "$diag/state-after-first-run.txt"
  # Installed only now, so the authoritative run above saw the unchanged image.
  if ! "${PM[@]}" -S gdb zstd dbus gnome-keyring at-spi2-core openbox procps-ng \
        >"$diag/pacman-diag.log" 2>&1; then
    echo "WARNING: could not install the diagnostic tools (see $diag/pacman-diag.log)"
  fi

  # Primary evidence: the core of the NORMAL crashing run (not a re-run).
  if command -v gdb >/dev/null; then _diag_core "$diag"
  else echo "- gdb unavailable: cannot analyse the core" >"$diag/core-note.md"; : >"$diag/core-gdb.log"; fi

  if command -v gdb >/dev/null; then _diag_gdb "$diag"
  else echo "WARNING: gdb is not available; no backtrace" | tee "$diag/gdb.log"; fi

  echo "--- desktop-service variants (experiments, 20 s each)"
  _diag_variants "$diag"

  {
    if command -v python3 >/dev/null; then
      python3 "$_DIAG_TOOLS/arch_crash_report.py" --gdb-log "$diag/gdb.log" \
        --core-log "$diag/core-gdb.log" --core-note "$(cat "$diag/core-note.md" 2>/dev/null)" \
        --plain-log "$diag/plain.log" --plain-status "$status" --lib-dir /usr/lib/focus/lib
    else
      echo "## Arch smoke test: crash analysis"
      echo; echo "python3 is missing, so no automatic analysis. Original status: $status. Read gdb.log."
    fi
    echo
    echo "### Desktop-service variants"
    echo
    echo "Exit 124 = still running when the 20 s timeout ended it (started fine). Same package, same Xvfb;"
    echo "only the services around it differ. \`experiment-NO_AT_BRIDGE\` exists to test the ATK hypothesis"
    echo "and is not applied to the product."
    echo
    echo "| variant | exit |"; echo "|---|---|"
    echo "| baseline (the failed smoke run) | $status |"
    cat "$diag/variants.md"
    echo
    echo "### Limits of this test"
    echo
    echo "Every run above is headless (Xvfb in a container). GitHub-hosted runners have no GPU, no login"
    echo "session and no desktop compositor, so a pass or failure here is NOT a real-desktop result."
    echo "Run \`tools/arch_desktop_diagnose.sh\` on a real Arch desktop for that."
  } >"$diag/report.md"

  echo; echo "================ report.md ================"
  cat "$diag/report.md"
  echo "============================================"
}
