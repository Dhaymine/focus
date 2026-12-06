"""Tests for tools/arch_crash_report.py (run: python3 -m unittest tools/test_arch_crash_report.py).

The logs are synthetic but follow the exact GDB output format the harness
produces; they check that the report names the right origin, and that it
refuses to claim one when the evidence is missing.
"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arch_crash_report as R  # noqa: E402

PLAIN = """\
(com.focus.app.focus:1413): Atk-CRITICAL **: atk_socket_embed: assertion 'plug_id != NULL' failed
terminate called after throwing an instance of 'char const*'
terminate called recursively
"""


def gdb_log(thrower_lines, throw_value='0x7f0001 "Failed to unlock the keyring"', result=True):
    bt = "\n".join(thrower_lines)
    log = f"""
FOCUS_THROW_BEGIN n=1
thread: 1
type: const char *
value: {throw_value}
#0  0x00007ffff7e5a8c0 in __cxa_throw () from /usr/lib/libstdc++.so.6
{bt}
FOCUS_THROW_END
"""
    if result:
        log += "\nFOCUS_GDB_RESULT crashed signal=SIGABRT status=134\n"
    log += f"""
FOCUS_DUMP_BEGIN throws_seen=1

##### gdb: bt full
#0  0x00007ffff7a8b32c in ?? () from /usr/lib/libc.so.6
#1  0x00007ffff7a3e6c8 in raise () from /usr/lib/libc.so.6
#2  0x00007ffff7a264b8 in abort () from /usr/lib/libc.so.6
#3  0x00007ffff7e9d0a5 in ?? () from /usr/lib/libstdc++.so.6
#4  0x00007ffff7eb1f1a in std::terminate() () from /usr/lib/libstdc++.so.6
#5  0x00007ffff7e5a8e4 in __cxa_throw () from /usr/lib/libstdc++.so.6
{bt}
        local = 1

##### gdb: thread apply all bt full
FOCUS_DUMP_END
"""
    return log


SECRET = [
    "#6  0x00007fffd0012345 in SecretStorage::readFromKeyring() () from /usr/lib/focus/lib/libflutter_secure_storage_linux_plugin.so",
    "#7  0x00007fffd0013000 in handle_method_call () from /usr/lib/focus/lib/libflutter_secure_storage_linux_plugin.so",
    "#8  0x00007ffff7c01000 in ?? () from /usr/lib/focus/lib/libflutter_linux_gtk.so",
]
AUDIO = [
    "#6  0x00007fffd0012345 in AudioPlayer::AudioPlayer () from /usr/lib/focus/lib/libaudioplayers_linux_plugin.so",
    "#7  0x00007ffff7c01000 in ?? () from /usr/lib/focus/lib/libflutter_linux_gtk.so",
]
ATK = [
    "#6  0x00007fffd0012345 in atk_socket_embed () from /usr/lib/libatk-1.0.so.0",
    "#7  0x00007ffff7c01000 in ?? () from /usr/lib/libgtk-3.so.0",
]


class ReportTests(unittest.TestCase):
    def run_report(self, gdb, lib_dir="/nonexistent"):
        text, code = R.analyse(gdb, PLAIN, 134, lib_dir)
        return text, code

    def test_secure_storage_origin(self):
        text, code = self.run_report(gdb_log(SECRET))
        self.assertEqual(code, 0)
        self.assertIn("Failed to unlock the keyring", text)
        self.assertIn("const char *", text)
        self.assertIn("flutter_secure_storage_linux plugin", text)
        self.assertIn("ATK/AT-SPI frames on the aborting thread's stack: **no**", text)
        self.assertIn("not the cause", text)

    def test_audioplayers_origin(self):
        text, _ = self.run_report(gdb_log(AUDIO, throw_value='0x1 "Not all elements could be created."'))
        self.assertIn("audioplayers_linux plugin (GStreamer)", text)

    def test_atk_on_stack_is_reported(self):
        text, _ = self.run_report(gdb_log(ATK))
        self.assertIn("**yes**", text)
        self.assertIn("investigate it", text)

    def test_literal_found_in_bundled_library(self):
        with tempfile.TemporaryDirectory() as d:
            lib = os.path.join(d, "lib")
            os.mkdir(lib)
            with open(os.path.join(lib, "libaudioplayers_linux_plugin.so"), "wb") as fh:
                fh.write(b"\x00junk\x00Failed to unlock the keyring\x00more")
            with open(os.path.join(lib, "libother_plugin.so"), "wb") as fh:
                fh.write(b"nothing here")
            text, _ = self.run_report(gdb_log(SECRET), lib_dir=lib)
            self.assertIn("libaudioplayers_linux_plugin.so", text)
            self.assertNotIn("libother_plugin.so`", text)

    def test_not_reproduced_is_not_called_a_pass(self):
        log = "\nFOCUS_GDB_RESULT alive signal=SIGINT (still running at the timeout)\n"
        text, code = self.run_report(log)
        self.assertEqual(code, 1)
        self.assertIn("did not reproduce", text)
        self.assertIn("authoritative failure", text)

    def test_missing_gdb_output_is_inconclusive(self):
        text, code = self.run_report("")
        self.assertEqual(code, 2)
        self.assertIn("inconclusive", text)
        self.assertIn("NOT evidence", text)

    def test_unknown_origin_is_not_guessed(self):
        text, _ = self.run_report(gdb_log(["#6  0x00005555 in ?? ()"]))
        self.assertNotIn("plugin", text.split("### Origin")[1])
        self.assertIn("unresolved", text.split("### Origin")[1])


def core_log(extra=""):
    def stack(t, thrower_lib, thrower_func, crashing):
        rows = [("abort", "/usr/lib/libc.so.6"), ("__verbose_terminate_handler", "/usr/lib/libstdc++.so.6"),
                ("std::terminate()", "/usr/lib/libstdc++.so.6"), ("__cxa_throw", "/usr/lib/libstdc++.so.6"),
                (thrower_func, thrower_lib), ("g_main_context_dispatch", "/usr/lib/libglib-2.0.so.0")]
        return "".join("FOCUS_FRAME t=%d i=%d pc=0x%x lib=%s func=%s\n" % (t, i, 0x7000 + i, lib, fn)
                       for i, (fn, lib) in enumerate(rows))
    return ("FOCUS_CORE_BEGIN\nFOCUS_CORE_SIGNAL signo=6 code=-6\n"
            'FOCUS_THREAD n=1 lwp=100 name="focus" current=0\n' + stack(1, "/usr/lib/focus/lib/libaudioplayers_linux_plugin.so", "AudioPlayer::OnBus", False) +
            'FOCUS_THREAD n=2 lwp=101 name="gdbus" current=1\n' + stack(2, "/usr/lib/focus/lib/libflutter_secure_storage_linux_plugin.so", "SecretStorage::read", True) +
            'FOCUS_THREAD n=3 lwp=102 name="dart:io" current=0\nFOCUS_FRAME t=3 i=0 pc=0x1 lib=/usr/lib/libc.so.6 func=epoll_wait\n'
            + extra + "FOCUS_CORE_END\n")


class CoreTests(unittest.TestCase):
    def test_every_thread_in_terminate_is_reported(self):
        text, ok = R.analyse_core(core_log(), "- core: /diag/core.focus.1.2 (123 bytes)", "/nonexistent")
        self.assertTrue(ok)
        self.assertIn("crashing thread: 2 (gdbus)", text)
        self.assertIn("more than one thread is inside terminate", text)
        self.assertIn("Thread 1", text)
        self.assertIn("Thread 2", text)
        self.assertNotIn("Thread 3", text)           # epoll_wait thread is not on the terminate path
        self.assertIn("audioplayers_linux plugin", text)
        self.assertIn("flutter_secure_storage_linux plugin", text)
        self.assertIn("/diag/core.focus.1.2 (123 bytes)", text)

    def test_literal_candidates_are_matched_to_a_library(self):
        import json
        with tempfile.TemporaryDirectory() as d:
            with open(os.path.join(d, "libx_plugin.so"), "wb") as fh:
                fh.write(b"..Could not create element..")
            extra = "FOCUS_LITERAL t=2 addr=0x1 text=%s\n" % json.dumps("Could not create element")
            text, _ = R.analyse_core(core_log(extra), "", d)
            self.assertIn("Could not create element", text)
            self.assertIn("also present in", text)

    def test_missing_core_is_not_a_clean_result(self):
        text, ok = R.analyse_core("", "- no core file was written", "/x")
        self.assertFalse(ok)
        self.assertIn("missing evidence, not a clean result", text)

    def test_terminate_without_throw_is_explained(self):
        log = ("FOCUS_CORE_BEGIN\n" 'FOCUS_THREAD n=1 lwp=1 name="x" current=1\n'
               "FOCUS_FRAME t=1 i=0 pc=0x1 lib=/usr/lib/libc.so.6 func=abort\n"
               "FOCUS_FRAME t=1 i=1 pc=0x2 lib=/usr/lib/libstdc++.so.6 func=std::terminate()\n"
               "FOCUS_FRAME t=1 i=2 pc=0x3 lib=/usr/lib/focus/lib/libfoo.so func=noexcept_fn\nFOCUS_CORE_END\n")
        text, _ = R.analyse_core(log, "", "/x")
        self.assertIn("no `__cxa_throw` frame", text)
        self.assertIn("terminate reached from (no throw frame)", text)
        self.assertIn("origin NOT identified", text)

    def test_nested_terminate_stack_from_the_real_core(self):
        """Shape of the real CI core: terminate -> rethrow -> terminate, thrower far above."""
        rows = [("__pthread_kill_implementation", "/usr/lib/libc.so.6"), ("__GI_raise", "/usr/lib/libc.so.6"),
                ("__GI_abort", "/usr/lib/libc.so.6"), ("__gnu_cxx::__verbose_terminate_handler", "/usr/lib/libstdc++.so.6"),
                ("__cxxabiv1::__terminate", "/usr/lib/libstdc++.so.6"), ("__cxa_call_terminate", "/usr/lib/libstdc++.so.6"),
                ("__cxxabiv1::__gxx_personality_v0", "/usr/lib/libstdc++.so.6"), ("??", "/usr/lib/focus/lib/libflutter_linux_gtk.so"),
                ("_Unwind_RaiseException", "/usr/lib/focus/lib/libflutter_linux_gtk.so"),
                ("_Unwind_Resume_or_Rethrow", "/usr/lib/libgcc_s.so.1"), ("__cxxabiv1::__cxa_rethrow", "/usr/lib/libstdc++.so.6"),
                ("__gnu_cxx::__verbose_terminate_handler", "/usr/lib/libstdc++.so.6"), ("__cxxabiv1::__terminate", "/usr/lib/libstdc++.so.6"),
                ("std::terminate()", "/usr/lib/libstdc++.so.6"), ("__cxa_throw", "/usr/lib/libstdc++.so.6"),
                ("SecretStorage::warmupKeyring()", "/usr/lib/focus/lib/libflutter_secure_storage_linux_plugin.so"),
                ("SecretStorage::readFromKeyring()", "/usr/lib/focus/lib/libflutter_secure_storage_linux_plugin.so"),
                ("method_call_cb", "/usr/lib/focus/lib/libflutter_secure_storage_linux_plugin.so"),
                ("??", "/usr/lib/focus/lib/libflutter_linux_gtk.so")]
        log = 'FOCUS_CORE_BEGIN\nFOCUS_THREAD n=1 lwp=1 name="" current=1\n' + "".join(
            "FOCUS_FRAME t=1 i=%d pc=0x%x lib=%s func=%s\n" % (i, i, lib, fn) for i, (fn, lib) in enumerate(rows)) + "FOCUS_CORE_END\n"
        text, _ = R.analyse_core(log, "", "/x")
        self.assertIn("SecretStorage::warmupKeyring()", text)            # no longer cut off at 14 frames
        self.assertIn("thrown by: **flutter_secure_storage_linux plugin", text)
        self.assertIn("provided by `/usr/lib/focus/lib/libflutter_linux_gtk.so`", text)
        self.assertIn("terminate called recursively", text)

    def test_regression_zero_counter_is_labelled_as_the_rerun(self):
        text, _ = R.analyse("\nFOCUS_GDB_RESULT alive signal=SIGINT (still running at the timeout)\n", PLAIN, 134, "/x")
        self.assertIn("did not crash", text)
        self.assertIn("NOTHING about the original crash", text)


if __name__ == "__main__":
    unittest.main()
