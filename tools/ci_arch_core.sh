#!/usr/bin/env bash
# CI only. Sourced by ci_arch_verify.sh (smoke), inside the clean `archlinux` image.
#
# Purpose: keep the core dump of the NORMAL (non-GDB) crashing run and analyse it.
#
# How a core gets from the crashing process to a file the workflow can upload:
#   * kernel.core_pattern is a HOST-wide setting; a container cannot change it. The
#     workflow sets it on the runner (sudo sysctl) to /diag/core/core.%e.%p.%t.
#     For a non-piped pattern the kernel opens that path in the CRASHING process's
#     mount namespace, i.e. inside this container, where /diag is the bind mount of
#     the runner's ./diagnostics. A piped pattern ("|/usr/share/apport/...",
#     "|systemd-coredump ...") would run on the host and nothing would appear here.
#   * `docker run --ulimit core=-1` lifts the size limit; ulimit -c is set below.
#   * the core is written by root with mode 0600; _diag_publish (ci_arch_diagnose.sh)
#     chmods/chowns /diag for the runner user.
#
# Nothing here changes the verdict or the exit status of the smoke test.

CORE_TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CORE_DIR="${FOCUS_CORE_DIR:-/diag/core}"

# arch_core_preflight <diag dir>: record and CHECK that a core can be written.
arch_core_preflight() {
  local diag="$1" pattern
  mkdir -p "$CORE_DIR" 2>/dev/null
  ulimit -c unlimited 2>/dev/null || echo "WARNING: cannot raise the core size limit"
  pattern="$(cat /proc/sys/kernel/core_pattern 2>&1)"
  {
    echo "ulimit -c (soft): $(ulimit -Sc)"
    echo "ulimit -c (hard): $(ulimit -Hc)"
    echo "core_pattern: $pattern"
    echo "core_uses_pid: $(cat /proc/sys/kernel/core_uses_pid 2>&1)"
    echo "suid_dumpable: $(cat /proc/sys/fs/suid_dumpable 2>&1)"
    echo "core dir: $(ls -ld "$CORE_DIR" 2>&1)"
    echo "writable: $([[ -w "$CORE_DIR" ]] && echo yes || echo NO)"
    echo "coredumpctl: $(command -v coredumpctl || echo 'not installed')"
    echo "df:"; df -h "$CORE_DIR" 2>&1
  } >"$diag/core-setup.txt" 2>&1
  cat "$diag/core-setup.txt"
  case "$pattern" in
    "|"*) echo "ERROR: core_pattern is piped to a HOST helper; no core file can appear in this container." \
            | tee -a "$diag/core-setup.txt" ;;
    /*)   case "$pattern" in "$CORE_DIR"/*) ;; *)
            echo "WARNING: core_pattern ($pattern) is outside $CORE_DIR; the search below will still look for it." \
              | tee -a "$diag/core-setup.txt" ;; esac ;;
    *)    echo "NOTE: relative core_pattern '$pattern': the core lands in the crashing process's cwd." \
            | tee -a "$diag/core-setup.txt" ;;
  esac
}

# Prints candidate core files (ELF type ET_CORE), newest first, one per line.
arch_core_find() {
  {
    find "$CORE_DIR" -maxdepth 1 -type f -size +0 2>/dev/null
    find / -xdev \( -path /proc -o -path /sys -o -path /dev -o -path /diag \) -prune -o \
         -type f -size +1M \( -name 'core' -o -name 'core.*' -o -name '*.core' \) -print 2>/dev/null
  } | sort -u | while IFS= read -r f; do
    [[ "$(head -c4 "$f" 2>/dev/null | tail -c3)" == ELF ]] || continue
    [[ "$(od -An -tu1 -j16 -N1 "$f" 2>/dev/null | tr -d ' ')" == 4 ]] || continue   # e_type 4 = ET_CORE
    printf '%s %s\n' "$(stat -c %Y "$f")" "$f"
  done | sort -rn | cut -d' ' -f2-
}

# arch_core_analyze <diag dir> <exit status of the plain run>
# Finds the core, installs GDB, writes core-gdb.log and core-summary.md, compresses
# the core. Always returns 0.
arch_core_analyze() {
  local diag="$1" status="$2" core size
  echo "--- looking for the core dump of the plain run (status $status)"
  mapfile -t cores < <(arch_core_find)
  if [[ ${#cores[@]} -eq 0 ]]; then
    {
      echo "## Core dump analysis"
      echo
      echo "**No core file was produced by the plain run (exit status $status).** Evidence:"
      echo
      echo '```'; cat "$diag/core-setup.txt" 2>/dev/null; echo '```'
      echo
      echo "Typical reasons: core_pattern piped to a host helper or not set by the workflow;"
      echo "\`ulimit -c\` 0 (needs \`docker run --ulimit core=-1\`); the pattern's directory is not"
      echo "mounted in the container. A GDB timeout is NOT evidence that the app works."
    } >"$diag/core-summary.md"
    cat "$diag/core-summary.md"
    return 0
  fi

  core="${cores[0]}"
  size="$(stat -c %s "$core")"
  echo "core dump: $core ($size bytes)"
  ls -l "${cores[@]}"

  "${PM[@]}" -S gdb >"$diag/pacman-gdb.log" 2>&1 \
    || echo "WARNING: could not install gdb (see $diag/pacman-gdb.log)"
  export DEBUGINFOD_URLS="${DEBUGINFOD_URLS:-https://debuginfod.archlinux.org}"
  if command -v gdb >/dev/null; then
    FOCUS_CORE_FILE="$core" timeout -s KILL 900 gdb -q -batch \
      -iex 'set debuginfod enabled on' -iex 'set pagination off' -iex 'set confirm off' \
      -iex 'set width 0' -iex 'set height 0' -iex 'set print frame-arguments scalars' \
      -ex 'set sysroot /' \
      -x "$CORE_TOOLS/arch_core_gdb.py" -ex 'python core_dump()' \
      /usr/lib/focus/focus "$core" >"$diag/core-gdb.log" 2>&1
    echo "gdb exit status: $?" >>"$diag/core-gdb.log"
  else
    echo "gdb unavailable" >"$diag/core-gdb.log"
  fi

  {
    echo "- core location in the artifact: \`core/$(basename "$core").zst\`"
    echo "- core size: $size bytes ($(( size / 1048576 )) MiB, uncompressed)"
    echo "- package: $(pacman -Q focus 2>&1)"
    echo
    sed -n '/^FOCUS_CORE_SUMMARY_BEGIN/,/^FOCUS_CORE_SUMMARY_END/{//!p}' "$diag/core-gdb.log"
  } >"$diag/core-summary.md"
  grep -q 'Core dump analysis' "$diag/core-summary.md" \
    || { printf '## Core dump analysis\n\n**GDB produced no summary** (see `core-gdb.log`).\n' | cat - "$diag/core-summary.md" >"$diag/core-summary.tmp"
         mv "$diag/core-summary.tmp" "$diag/core-summary.md"; }
  cat "$diag/core-summary.md"

  # Keep the core, compressed (a Flutter core is hundreds of MiB). The raw file is
  # removed only after the compressed copy is verified.
  if command -v zstd >/dev/null && zstd -T0 -q -3 -f "$core" -o "$CORE_DIR/$(basename "$core").zst" \
       && zstd -tq "$CORE_DIR/$(basename "$core").zst"; then
    ls -l "$CORE_DIR/$(basename "$core").zst"
    [[ "$core" == "$CORE_DIR"/* ]] && rm -f "$core"
  else
    echo "WARNING: zstd failed; leaving the raw core in place"
  fi
  return 0
}
