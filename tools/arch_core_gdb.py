"""GDB analysis of a core dump of the crashed app (post-mortem, read-only).

    gdb -q -batch -iex 'set debuginfod enabled on' -x arch_core_gdb.py \
        -ex 'python core_dump()' /usr/lib/focus/focus core.focus.123.456

Everything is defensive: a failing GDB command never stops the later ones.
Facts that cannot be read stay "unknown"; nothing here guesses.

Markers on stdout (parsed by tools/ci_arch_core.sh):
    FOCUS_CORE_SUMMARY_BEGIN / FOCUS_CORE_SUMMARY_END   Markdown summary
"""
try:
    import gdb  # only exists inside GDB
except ImportError:  # unit tests import the pure helpers without GDB
    gdb = None

TERMINATE_FRAMES = (
    "__cxa_throw",
    "__cxa_rethrow",
    "__cxa_call_terminate",
    "__cxa_call_unexpected",
    "__gxx_personality",
    "__verbose_terminate_handler",
    "std::terminate",
    "__terminate",
    "abort",
    "raise",
    "pthread_kill",
    "__pthread_kill",
    "gsignal",
)
# Frames that belong to the C/C++ runtime: never "the responsible code".
RUNTIME_LIBS = ("libstdc++", "libgcc_s", "libc.so", "libm.so", "ld-linux", "libpthread")

# (regex on library path or frame text, description). First match wins.
COMPONENTS = [
    ("flutter_secure_storage", "flutter_secure_storage_linux plugin (libsecret)"),
    ("audioplayers", "audioplayers_linux plugin (GStreamer)"),
    ("window_manager|screen_retriever", "window_manager / screen_retriever plugin (GTK)"),
    ("file_selector|url_launcher", "Flutter Linux plugin (file_selector / url_launcher)"),
    ("_plugin\\.so", "another Flutter Linux plugin"),
    ("libgst|gstreamer", "GStreamer"),
    ("libsecret", "libsecret"),
    ("libdbus|libgdbus|libgio", "D-Bus / GIO"),
    ("libatk|libatspi|atk-bridge", "ATK / AT-SPI"),
    ("libgtk-3|libgdk-3", "GTK / GDK"),
    ("libflutter_linux_gtk", "Flutter Linux embedder (engine)"),
    ("libapp\\.so", "Dart AOT snapshot (libapp.so)"),
    ("libEGL|libGL|libgbm|libmesa|dri\\.so|libvulkan", "Mesa / GL driver"),
]

# Itanium ABI type_info names of the types that can be thrown as literals.
MANGLED = {
    "PKc": "char const*",
    "Pc": "char*",
    "i": "int",
    "l": "long",
    "b": "bool",
    "NSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEE": "std::string",
}


def component_of(text):
    import re
    for pattern, name in COMPONENTS:
        if re.search(pattern, text or ""):
            return name
    return None


def is_runtime(lib):
    return bool(lib) and any(r in lib for r in RUNTIME_LIBS)


def demangle(name):
    return MANGLED.get(name, name)


def find_thrower(frames):
    """frames: innermost first, dicts with name/lib/pc. Returns (index_of___cxa_throw,
    first non-runtime frame above it) or (None, None)."""
    for i, f in enumerate(frames):
        if "__cxa_throw" in (f["name"] or ""):
            for g in frames[i + 1:]:
                if not is_runtime(g["lib"]):
                    return i, g
            return i, None
    return None, None


def summary_markdown(facts):
    L = ["## Core dump analysis", ""]
    L.append("- core file: `%s`" % facts.get("core", "unknown"))
    L.append("- signal: %s" % facts.get("signal", "unknown"))
    L.append("- crashing thread: %s" % facts.get("thread", "unknown"))
    th = facts.get("terminating_threads") or []
    L.append("- threads with terminate/abort/throw frames: %s" % (", ".join(th) or "none found"))
    L.append("")
    L.append("### Exception")
    L.append("")
    if facts.get("throw_frame_index") is None:
        L.append("- No `__cxa_throw` frame on the crashing thread. The abort did NOT come "
                 "from an uncaught `throw` on that thread; read the full backtrace in `core-gdb.log`.")
    else:
        L.append("- type (mangled): `%s` = `%s`" % (facts.get("type_mangled", "unknown"),
                                                   facts.get("type", "unknown")))
        L.append("- value: `%s`" % facts.get("value", "unknown (argument not readable: "
                                                    "no debug info for libstdc++? see core-gdb.log)"))
    L.append("")
    L.append("### Responsible code (first non-runtime frame above `__cxa_throw`)")
    L.append("")
    t = facts.get("thrower")
    if t:
        L.append("- function: `%s`" % t["name"])
        L.append("- library: `%s`" % (t["lib"] or "main executable"))
        L.append("- component: **%s**" % (component_of((t["lib"] or "") + " " + t["name"])
                                          or "unknown"))
        L.append("- pc: `0x%x`" % t["pc"])
        if t["name"] in ("??", ""):
            L.append("- the frame has no symbol: read the raw frames in `core-gdb.log`.")
    else:
        L.append("- unknown")
    L.append("")
    L.append("### Frames of the crashing thread (innermost first)")
    L.append("")
    for f in facts.get("frames", [])[:25]:
        L.append("- `#%d %s` — %s" % (f["level"], f["name"], f["lib"] or "main executable"))
    return "\n".join(L) + "\n"


# --------------------------------------------------------------------------
# Everything below needs GDB.
# --------------------------------------------------------------------------

def _run(cmd):
    print("\n##### gdb: %s" % cmd)
    try:
        print(gdb.execute(cmd, to_string=True))
    except Exception as exc:
        print("(gdb command failed: %s)" % exc)


def _read_cstr(addr, limit=512):
    inf = gdb.selected_inferior()
    data = b""
    while len(data) < limit:
        try:
            chunk = bytes(inf.read_memory(addr + len(data), 1))
        except Exception:
            break
        if chunk == b"\0":
            break
        data += chunk
    return data.decode("utf-8", "replace")


def _read_ptr(addr):
    return int.from_bytes(bytes(gdb.selected_inferior().read_memory(addr, 8)), "little")


def _walk():
    frames = []
    f = gdb.newest_frame()
    while f is not None and len(frames) < 120:
        try:
            name = f.name()
        except Exception:
            name = None
        pc = f.pc()
        frames.append({"level": len(frames), "name": name or "??", "pc": pc,
                       "lib": gdb.solib_name(pc)})
        try:
            f = f.older()
        except gdb.error:
            break
    return frames


def _read_throw_args(level):
    """value / type of the thrown object, from the __cxa_throw frame's arguments."""
    out = {}
    f = gdb.newest_frame()
    for _ in range(level):
        f = f.older()
    f.select()
    arg = {}
    for key, names in (("obj", ("obj", "thrown_exception")), ("tinfo", ("tinfo",))):
        for nm in names:
            try:
                arg[key] = int(f.read_var(nm))
                break
            except Exception:
                pass
    if "tinfo" in arg:
        try:
            # std::type_info layout (Itanium ABI): { vptr, const char* __name }
            raw = _read_cstr(_read_ptr(arg["tinfo"] + 8))
            out["type_mangled"] = raw
            out["type"] = demangle(raw)
        except Exception as exc:
            out["type_error"] = str(exc)
    if "obj" in arg and out.get("type_mangled") in ("PKc", "Pc"):
        try:
            out["value"] = _read_cstr(_read_ptr(arg["obj"]))
        except Exception as exc:
            out["value_error"] = str(exc)
    return out


def core_dump():
    import os
    facts = {"core": os.environ.get("FOCUS_CORE_FILE", "unknown")}
    try:
        facts["signal"] = "%s (si_signo)" % gdb.parse_and_eval("$_siginfo.si_signo")
    except Exception:
        facts["signal"] = "unknown (no siginfo in core)"

    _run("info threads")
    cur = gdb.selected_thread()
    facts["thread"] = ("%d (LWP %d)" % (cur.num, cur.ptid[1])) if cur else "unknown"

    print("\nFOCUS_CORE_CRASHING_THREAD %s" % facts["thread"])
    _run("thread")
    _run("bt full")
    _run("thread apply all bt full")
    _run("info sharedlibrary")
    _run("info proc mappings")

    # Which threads show terminate/abort/throw frames (two threads aborting at the
    # same time is what makes libstdc++ print "terminate called recursively").
    terminating = []
    try:
        for th in gdb.selected_inferior().threads():
            th.switch()
            names = [f["name"] for f in _walk()]
            if any(any(t in (n or "") for t in TERMINATE_FRAMES) for n in names):
                terminating.append("%d (LWP %d)" % (th.num, th.ptid[1]))
    except Exception as exc:
        print("(thread scan failed: %s)" % exc)
    facts["terminating_threads"] = terminating

    # Back to the crashing thread for the exception details.
    try:
        cur.switch()
        frames = _walk()
        facts["frames"] = frames
        idx, thrower = find_thrower(frames)
        facts["throw_frame_index"] = idx
        facts["thrower"] = thrower
        if idx is not None:
            facts.update(_read_throw_args(idx))
    except Exception as exc:
        print("(exception analysis failed: %s)" % exc)

    print("\nFOCUS_CORE_SUMMARY_BEGIN")
    print(summary_markdown(facts))
    print("FOCUS_CORE_SUMMARY_END")
