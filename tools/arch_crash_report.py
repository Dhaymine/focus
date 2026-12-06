#!/usr/bin/env python3
"""Turns the GDB log of a crashed Arch smoke run into a short Markdown report.

    arch_crash_report.py --gdb-log gdb.log [--plain-log plain.log]
                         [--plain-status 134] [--lib-dir /usr/lib/focus/lib]

It answers, from evidence only:
  * which C++ exception ended the process (type and value),
  * which function / shared library threw it, and what component that is,
  * whether the ATK warning is on the crash path.
It never decides anything the log does not show: unknown stays "unknown".
"""
import argparse
import os
import re
import sys

FRAME_RE = re.compile(r"^#(\d+)\s+(?:0x[0-9a-fA-F]+ in )?(.+?)\s*$")
FROM_RE = re.compile(r"\s(?:from|at)\s+(\S+?)(?::\d+)?$")

# (regex on the frame text, human description). First match wins, so the
# specific plugins come before the generic libraries they call into.
COMPONENTS = [
    (r"flutter_secure_storage", "flutter_secure_storage_linux plugin (libsecret / D-Bus Secret Service)"),
    (r"audioplayers", "audioplayers_linux plugin (GStreamer)"),
    (r"window_manager|screen_retriever", "window_manager / screen_retriever plugin (GTK)"),
    (r"file_selector|url_launcher", "Flutter Linux plugin (file_selector / url_launcher)"),
    (r"_plugin\.so", "another Flutter Linux plugin"),
    (r"libgst|gstreamer", "GStreamer"),
    (r"libsecret", "libsecret (Secret Service client)"),
    (r"libdbus|libgdbus|libgio|GDBus|g_dbus", "D-Bus / GIO"),
    (r"libatk|libatspi|atk-bridge|\batk_", "ATK / AT-SPI (accessibility)"),
    (r"libgtk-3|libgdk-3|\bgtk_|\bgdk_", "GTK / GDK"),
    (r"libflutter_linux_gtk|\bfl_", "Flutter Linux embedder (engine)"),
    (r"libapp\.so", "Dart AOT snapshot (libapp.so)"),
    (r"libEGL|libGL|libgbm|libmesa|dri\.so|libvulkan", "Mesa / GL driver"),
]
RUNTIME_ONLY = re.compile(r"libstdc\+\+|libgcc_s|libc\.so|libm\.so|ld-linux|libpthread")
ATK_RE = re.compile(r"libatk|libatspi|atk-bridge|\batk_")


def read(path):
    if not path or not os.path.exists(path):
        return ""
    with open(path, "r", errors="replace") as fh:
        return fh.read()


def frames_of(block):
    out = []
    for line in block.splitlines():
        m = FRAME_RE.match(line)
        if m:
            out.append((int(m.group(1)), m.group(2)))
    return out


def lib_of(frame_text):
    m = FROM_RE.search(frame_text)
    return m.group(1) if m else None


def component_of(frame_text):
    for pattern, name in COMPONENTS:
        if re.search(pattern, frame_text):
            return name
    return None


def section(log, header):
    """Text of the first '##### gdb: <header>' section."""
    m = re.search(r"^##### gdb: %s\s*$(.*?)(?=^##### gdb: |^FOCUS_DUMP_END|\Z)"
                  % re.escape(header), log, re.S | re.M)
    return m.group(1) if m else ""


def throw_blocks(log):
    blocks = []
    for m in re.finditer(r"FOCUS_THROW_BEGIN n=(\d+)(.*?)FOCUS_THROW_END", log, re.S):
        body = m.group(2)
        t = re.search(r"^type: (.*)$", body, re.M)
        v = re.search(r"^value: (.*)$", body, re.M)
        blocks.append({
            "n": int(m.group(1)),
            "type": t.group(1).strip() if t else "?",
            "value": v.group(1).strip() if v else "?",
            "frames": frames_of(body),
        })
    return blocks


def quoted(value):
    m = re.search(r'"((?:[^"\\]|\\.)*)"', value)
    return m.group(1) if m else None


def libs_containing(literal, lib_dir):
    """Bundled libraries whose bytes contain the thrown string literal."""
    if not literal or len(literal) < 6 or not lib_dir or not os.path.isdir(lib_dir):
        return []
    needle = literal.encode("utf-8", "replace")
    found = []
    roots = [lib_dir, os.path.dirname(lib_dir.rstrip("/"))]
    for root in roots:
        for name in sorted(os.listdir(root)):
            path = os.path.join(root, name)
            if not os.path.isfile(path) or os.path.islink(path):
                continue
            try:
                with open(path, "rb") as fh:
                    if needle in fh.read():
                        found.append(path)
            except OSError:
                pass
    return found


def analyse(gdb_log, plain_log, plain_status, lib_dir):
    lines = ["### Secondary: GDB re-run (a second, different execution)", ""]

    m = re.search(r"terminate called after throwing an instance of '([^']*)'", plain_log)
    if m:
        lines.append("- Process message: `terminate called after throwing an instance of '%s'`" % m.group(1))
    if "Atk-CRITICAL" in plain_log:
        lines.append("- ATK warning in the log: yes (`atk_socket_embed`)")

    results = re.findall(r"^FOCUS_GDB_RESULT (.*)$", gdb_log, re.M)
    if not gdb_log.strip() or not results:
        lines += ["", "**GDB run: inconclusive.** No result marker in the GDB log "
                  "(gdb missing, ptrace refused, or it could not start the app). "
                  "Read `gdb.log`; this is NOT evidence that the app is fine."]
        return "\n".join(lines) + "\n", 2
    lines.append("- GDB run: `%s`" % results[-1])

    if not results[-1].startswith("crashed"):
        verdict = ("**The crash did not reproduce under GDB** (ptrace changes timing). "
                   "The un-debugged run above remains the authoritative failure.")
        lines += ["", verdict]
        blocks = throw_blocks(gdb_log)
        lines.append("- C++ exceptions logged in the GDB re-run: %d. That run did not crash, so this "
                     "counter describes a healthy run and says NOTHING about the original crash "
                     "(the core dump analysis, if present, is the evidence for that)." % len(blocks))
        return "\n".join(lines) + "\n", 1

    blocks = throw_blocks(gdb_log)
    lines.append("- C++ throws seen before the crash: %d" % len(blocks))

    # The aborting thread's stack: `bt full` of the stopped (current) thread.
    stack = frames_of(section(gdb_log, "bt full"))
    thrower = None
    for i, (_, text) in enumerate(stack):
        if "__cxa_throw" in text and i + 1 < len(stack):
            thrower = stack[i + 1:i + 9]
            break

    last = blocks[-1] if blocks else None
    if last:
        lines += ["", "### The exception", "",
                  "- type: `%s`" % last["type"],
                  "- value: `%s`" % last["value"]]
    else:
        lines += ["", "### The exception", "",
                  "- No `catch throw` event was logged (the abort did not come from a C++ throw, "
                  "or the catchpoint could not be set). See the backtrace in `gdb.log`."]

    lines += ["", "### Where it was thrown (frames above `__cxa_throw`, innermost first)", ""]
    candidates = thrower or (last["frames"][1:9] if last and last["frames"] else [])
    origin = None
    for n, text in candidates:
        lines.append("- `#%d %s`" % (n, text[:200]))
        if origin is None and not RUNTIME_ONLY.search(text):
            origin = component_of(text) or ("main executable / unresolved: %s" % text[:80])
    if not candidates:
        lines.append("- (no frames recovered)")

    literal = quoted(last["value"]) if last else None
    owners = libs_containing(literal, lib_dir)
    if literal:
        lines += ["", "### Which bundled library contains the thrown string literal", ""]
        lines += ["- `%s`" % p for p in owners] or ["- none of the bundled files (look in system libraries)"]

    lines += ["", "### Origin", "",
              "- **%s**" % (origin or "unknown (frames carry no library or symbol)")]
    for p in owners:
        c = component_of(p)
        if c:
            lines.append("- string literal lives in: %s (`%s`)" % (c, os.path.basename(p)))

    whole = "\n".join(t for _, t in stack)
    atk_on_stack = bool(ATK_RE.search(whole))
    lines += ["", "### ATK warning", "",
              "- ATK/AT-SPI frames on the aborting thread's stack: **%s**" % ("yes" if atk_on_stack else "no"),
              "- " + ("the ATK code is on the crash path: investigate it." if atk_on_stack else
                      "the warning is not on the crash path; it is not the cause of this abort.")]
    return "\n".join(lines) + "\n", 0


THREAD_RE = re.compile(r'^FOCUS_THREAD n=(\d+) lwp=(\S+) name=(".*") current=(\d)$', re.M)
CFRAME_RE = re.compile(r"^FOCUS_FRAME t=(\d+) i=(\d+) pc=(0x[0-9a-f]+) lib=(\S+) func=(.*)$", re.M)
LIT_RE = re.compile(r"^FOCUS_LITERAL t=(\d+) addr=(0x[0-9a-f]+) text=(.*)$", re.M)
TERMINATE_PATH = re.compile(r"terminate|__cxa_throw|__cxa_rethrow|__cxa_call_terminate|__gxx_personality|_Unwind_")
ABORT_PATH = re.compile(r"^(abort|raise|gsignal|pthread_kill|__pthread_kill\w*|__GI_\w+)$")
NOISE = re.compile(r"__verbose_terminate|__cxa_|__gxx_|_Unwind")


def _json(text, default=""):
    import json
    try:
        return json.loads(text)
    except ValueError:
        return default


def analyse_core(core_log, core_note, lib_dir):
    """Report on a core dump of the normal (un-debugged) crashing run."""
    import collections
    lines = ["## Arch smoke test: core dump analysis (the normal, non-GDB crash)", ""]
    if core_note:
        lines += [core_note.rstrip(), ""]
    if "FOCUS_CORE_BEGIN" not in core_log:
        lines += ["**No core analysis available** (no core file, or gdb could not load it). "
                  "Why is in `core-setup.txt` / `core-search.txt`. This is missing evidence, "
                  "not a clean result."]
        return "\n".join(lines) + "\n", False

    sig = re.search(r"^FOCUS_CORE_SIGNAL (.*)$", core_log, re.M)
    lines.append("- signal recorded in the core: `%s`" % (sig.group(1) if sig else "unknown"))

    threads = {int(n): (lwp, _json(name), cur == "1")
               for n, lwp, name, cur in THREAD_RE.findall(core_log)}
    frames = collections.defaultdict(list)
    for t, i, pc, lib, func in CFRAME_RE.findall(core_log):
        frames[int(t)].append((int(i), pc, lib, func.strip()))
    crashing = [n for n, v in threads.items() if v[2]]
    lines.append("- threads in the core: %d; crashing thread: %s" % (
        len(threads), ", ".join("%d (%s)" % (n, threads[n][1] or "unnamed") for n in crashing) or "unknown"))

    libs = sorted({lib for fl in frames.values() for _, _, lib, _ in fl if lib != "-"})
    lines.append("- shared libraries seen on thread stacks: %d (full list: `info sharedlibrary` in core-gdb.log)" % len(libs))

    thrower_threads = [n for n, fl in frames.items() if any(f[3] == "__cxa_throw" for f in fl)]
    terminate_threads = [n for n, fl in frames.items() if any("terminate" in f[3] for f in fl)]
    lines.append("- threads whose stack contains `__cxa_throw`: %s" % (thrower_threads or "none"))
    lines.append("- threads whose stack contains `std::terminate`: %s" % (terminate_threads or "none"))
    if len(terminate_threads) > 1:
        lines.append("- **more than one thread is inside terminate**: this is what libstdc++'s "
                     "`terminate called recursively` means (its handler was entered a second time).")

    owners = []
    for n in sorted(set(thrower_threads) | set(terminate_threads)):
        fl = sorted(frames[n])
        lines += ["", "### Thread %d `%s`%s" % (n, threads[n][1] or "unnamed",
                                              " (crashing thread)" if threads[n][2] else "")]
        # The stack may contain SEVERAL terminate sequences (libstdc++'s handler rethrows to
        # name the exception, which can terminate again). The thrower sits above the OUTERMOST one.
        noisy = [k for k, f in enumerate(fl) if TERMINATE_PATH.search(f[3]) or ABORT_PATH.match(f[3])
                 or NOISE.search(f[3])]
        first = noisy[0] if noisy else 0
        last = noisy[-1] if noisy else 0
        shown = fl[first:last + 15]
        origin = None
        for k, (i, pc, lib, func) in enumerate(shown):
            lines.append("- `#%d %s  [%s]`" % (i, func, lib))
        for i, pc, lib, func in fl[last + 1:last + 15]:
            if RUNTIME_ONLY.search(lib):
                continue
            c = component_of(lib + " " + func)
            if c:
                origin = c
                break
            origin = origin or "application / unresolved (`%s`)" % lib
        if not any(f[3] == "__cxa_throw" for f in fl):
            lines.append("- (no `__cxa_throw` frame: terminate was reached another way, e.g. a "
                         "`noexcept` frame or an unwinder failure; read the frames above)")
        foreign = sorted({lib for _, _, lib, func in fl
                          if func.startswith("_Unwind_") and "libgcc_s" not in lib and lib != "-"})
        if foreign:
            lines.append("- observation: `_Unwind_*` frames are provided by %s, not by libgcc_s "
                         "(that library carries its own unwinder; it takes part in the rethrow that "
                         "libstdc++'s handler does while reporting)" % ", ".join("`%s`" % f for f in foreign))
        if len(noisy) and sum(1 for k in noisy if "__terminate" in fl[k][3]) > 1:
            lines.append("- terminate was entered more than once on this stack: this is the "
                         "`terminate called recursively` in the log")
        has_throw = any(f[3] == "__cxa_throw" for f in fl)
        lines.append("- %s: **%s**" % ("thrown by" if has_throw else "terminate reached from (no throw frame)",
                                       origin or "unknown"))
        if origin and has_throw:
            owners.append(origin)

    lits = [(int(t), a, _json(x)) for t, a, x in LIT_RE.findall(core_log)]
    if lits:
        lines += ["", "### String literals loaded just before `__cxa_throw` (candidates read from the machine code)", ""]
        for t, addr, text in lits:
            lines.append("- thread %d `%s` @ %s" % (t, text, addr))
            for path in libs_containing(text, lib_dir):
                lines.append("  - also present in `%s`" % path)
    lines += ["", "### Verdict", ""]
    if owners:
        lines.append("- the uncaught exception was thrown from: **%s**" % "; ".join(sorted(set(owners))))
    else:
        lines.append("- origin NOT identified from the core; read `core-gdb.log` (insufficient evidence).")
    return "\n".join(lines) + "\n", True


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--gdb-log", required=True)
    ap.add_argument("--core-log")
    ap.add_argument("--core-note", default="")
    ap.add_argument("--plain-log")
    ap.add_argument("--plain-status", default="?")
    ap.add_argument("--lib-dir", default="/usr/lib/focus/lib")
    a = ap.parse_args(argv)
    plain = read(a.plain_log)
    head = ["## Arch smoke test: result", "",
            "- original (un-debugged) run: exit status **%s**" % a.plain_status]
    m = re.search(r"terminate called after throwing an instance of '([^']*)'", plain)
    if m:
        head.append("- process message: `terminate called after throwing an instance of '%s'`" % m.group(1))
    if "terminate called recursively" in plain:
        head.append("- process message: `terminate called recursively`")
    sys.stdout.write("\n".join(head) + "\n\n")
    if a.core_log is not None:
        sys.stdout.write(analyse_core(read(a.core_log), a.core_note, a.lib_dir)[0] + "\n")
    sys.stdout.write(analyse(read(a.gdb_log), plain, a.plain_status, a.lib_dir)[0])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
