"""GDB helpers for the Arch runtime test (sourced by tools/arch_gdb_run.gdb).

Everything here is defensive on purpose: a failing GDB command must never stop
the later ones, because the later ones are the evidence. The output uses fixed
markers (FOCUS_*) that tools/arch_crash_report.py parses.

Nothing here changes how the application runs; it only observes it.
"""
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
