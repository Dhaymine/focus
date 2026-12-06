"""GDB helpers for the Arch runtime test (sourced by tools/arch_gdb_run.gdb).

Everything here is defensive on purpose: a failing GDB command must never stop
the later ones, because the later ones are the evidence. The output uses fixed
markers (FOCUS_*) that tools/arch_crash_report.py parses.

Nothing here changes how the application runs; it only observes it.
"""
import json
import re

import gdb

_state = {"throws": 0, "result": None}

# Signals that mean "the process died" (the shell would report 128 + number).
_FATAL = {
    "SIGABRT": 134,
    "SIGSEGV": 139,
    "SIGBUS": 135,
    "SIGILL": 132,
    "SIGFPE": 136,
    "SIGTRAP": 133,
}


def _run(cmd):
    """Run one GDB command, print its output under a header, never raise."""
    print("\n##### gdb: %s" % cmd)
    try:
        out = gdb.execute(cmd, to_string=True)
        print(out)
    except Exception as exc:  # gdb.error, gdb.MemoryError, ...
        print("(gdb command failed: %s)" % exc)


def focus_throw():
    """Called from the `catch throw` command list on every C++ throw."""
    _state["throws"] += 1
    print("\nFOCUS_THROW_BEGIN n=%d" % _state["throws"])
    try:
        thread = gdb.selected_thread()
        print("thread: %s" % (thread.num if thread else "?"))
    except Exception as exc:
        print("thread: <unavailable: %s>" % exc)
    # $_exception is provided by GDB while a `catch throw` command list runs.
    try:
        value = gdb.parse_and_eval("$_exception")
        print("type: %s" % value.type)
        print("value: %s" % value)
    except Exception as exc:
        print("type: <unavailable: %s>" % exc)
        print("value: <unavailable>")
    try:
        print(gdb.execute("bt 40", to_string=True))
    except Exception as exc:
        print("(bt failed: %s)" % exc)
    print("FOCUS_THROW_END")


def _on_stop(event):
    if _state["result"] is not None:
        return
    if isinstance(event, gdb.SignalEvent):
        name = event.stop_signal
        if name == "SIGINT":
            # The harness's timeout sends SIGINT: the app was still running.
            _state["result"] = "alive"
            print("\nFOCUS_GDB_RESULT alive signal=SIGINT (still running at the timeout)")
        else:
            status = _FATAL.get(name, 128)
            _state["result"] = "crashed"
            print("\nFOCUS_GDB_RESULT crashed signal=%s status=%d" % (name, status))


def _on_exit(event):
    if _state["result"] is not None:
        return
    code = getattr(event, "exit_code", None)
    _state["result"] = "exited"
    print("\nFOCUS_GDB_RESULT exited status=%s" % ("unknown" if code is None else code))


def focus_dump():
    """Full evidence at the point where the process stopped (abort, segfault)."""
    print("\nFOCUS_DUMP_BEGIN throws_seen=%d" % _state["throws"])
    for cmd in (
        "info program",
        "info threads",
        "bt full",
        "thread apply all bt full",
        "info sharedlibrary",
    ):
        _run(cmd)
    print("\nFOCUS_DUMP_END")


gdb.events.stop.connect(_on_stop)
gdb.events.exited.connect(_on_exit)


# ---------------------------------------------------------------------------
# Post-mortem analysis of a core file (gdb FOCUS /path/to/core -ex 'python focus_core_analysis()')
# ---------------------------------------------------------------------------

def _read_cstring(addr, limit=200):
    try:
        raw = bytes(gdb.selected_inferior().read_memory(addr, limit))
    except Exception:
        return None
    raw = raw.split(b"\0", 1)[0]
    if len(raw) < 4:
        return None
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError:
        return None
    return text if all(c.isprintable() for c in text) else None


def _literals_of_thrower(tnum):
    """Candidate string literals the code that called __cxa_throw loads just
    before the call (the thrown `char const*` is one of them). Reads machine
    code from the core; says nothing if it cannot."""
    try:
        frame = gdb.newest_frame()
        while frame is not None and frame.name() != "__cxa_throw":
            frame = frame.older()
        if frame is None:
            return
        thrower = frame.older()
        if thrower is None:
            return
        thrower.select()
        pc = thrower.pc()
        for ins in thrower.architecture().disassemble(pc - 120, pc):
            for addr in re.findall(r"#\s*(0x[0-9a-fA-F]+)", ins["asm"]):
                text = _read_cstring(int(addr, 16))
                if text:
                    print("FOCUS_LITERAL t=%d addr=%s text=%s" % (tnum, addr, json.dumps(text)))
    except Exception as exc:
        print("FOCUS_LITERAL_ERROR t=%d %s" % (tnum, exc))


def focus_core_analysis():
    """Structured facts first (parsed by arch_crash_report.py), full text after."""
    print("FOCUS_CORE_BEGIN")
    try:
        print("FOCUS_CORE_SIGNAL signo=%s code=%s" % (
            gdb.parse_and_eval("$_siginfo.si_signo"), gdb.parse_and_eval("$_siginfo.si_code")))
    except Exception as exc:
        print("FOCUS_CORE_SIGNAL unavailable=%s" % json.dumps(str(exc)))
    try:
        current = gdb.selected_thread()
        threads = list(gdb.selected_inferior().threads())
    except Exception as exc:
        print("FOCUS_CORE_ERROR %s" % json.dumps(str(exc)))
        return
    cur_num = current.num if current else -1
    for t in threads:
        try:
            t.switch()
            print("FOCUS_THREAD n=%d lwp=%s name=%s current=%d" % (
                t.num, t.ptid[1], json.dumps(t.name or ""), 1 if t.num == cur_num else 0))
            frame, i = gdb.newest_frame(), 0
            while frame is not None and i < 80:
                pc = frame.pc()
                print("FOCUS_FRAME t=%d i=%d pc=0x%x lib=%s func=%s" % (
                    t.num, i, pc, gdb.solib_name(pc) or "-", frame.name() or "??"))
                frame, i = frame.older(), i + 1
            _literals_of_thrower(t.num)
        except Exception as exc:
            print("FOCUS_THREAD_ERROR n=%s %s" % (getattr(t, "num", "?"), json.dumps(str(exc))))
    try:
        current.switch()
    except Exception:
        pass
    for cmd in ("thread", "info threads", "bt full", "thread apply all bt full",
                "info sharedlibrary"):
        _run(cmd)
    print("\nFOCUS_CORE_END")


def focus_save_core(path):
    """Used by the GDB re-run: keep a core of a crash that GDB itself caught."""
    if _state["result"] != "crashed":
        return
    try:
        gdb.execute("generate-core-file %s" % path)
    except Exception as exc:
        print("(generate-core-file failed: %s)" % exc)
