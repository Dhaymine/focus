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


if __name__ == "__main__":
    unittest.main()
