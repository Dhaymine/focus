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
    lines = ["## Arch smoke test: crash analysis", ""]
    lines.append("- Original (un-debugged) run: exit status **%s**" % plain_status)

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
        lines.append("- `catch throw` hits in the GDB run (which did NOT crash, so this says nothing about "
                     "the un-debugged run that aborted): %d" % len(blocks))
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


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--gdb-log", required=True)
    ap.add_argument("--plain-log")
    ap.add_argument("--plain-status", default="?")
    ap.add_argument("--lib-dir", default="/usr/lib/focus/lib")
    a = ap.parse_args(argv)
    text, _ = analyse(read(a.gdb_log), read(a.plain_log), a.plain_status, a.lib_dir)
    sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
