import os, sys, types, unittest
sys.path.insert(0, os.path.dirname(__file__))
import arch_core_gdb as m


def fr(level, name, lib=None, pc=0x1000):
    return {"level": level, "name": name, "lib": lib, "pc": pc}


class FindThrower(unittest.TestCase):
    STACK = [
        fr(0, "__pthread_kill_implementation", "/usr/lib/libc.so.6"),
        fr(1, "abort", "/usr/lib/libc.so.6"),
        fr(2, "__gnu_cxx::__verbose_terminate_handler", "/usr/lib/libstdc++.so.6"),
        fr(3, "std::terminate", "/usr/lib/libstdc++.so.6"),
        fr(4, "__cxa_throw", "/usr/lib/libstdc++.so.6"),
        fr(5, "do_thing", "/usr/lib/focus/lib/libfoo_plugin.so"),
        fr(6, "g_main_context_dispatch", "/usr/lib/libglib-2.0.so.0"),
    ]

    def test_first_non_runtime_frame_above_throw(self):
        idx, t = m.find_thrower(self.STACK)
        self.assertEqual(idx, 4)
        self.assertEqual(t["name"], "do_thing")

    def test_no_throw_frame(self):
        idx, t = m.find_thrower(self.STACK[:3])
        self.assertIsNone(idx)
        self.assertIsNone(t)

    def test_unsymbolised_thrower_is_reported_as_such(self):
        stack = self.STACK[:5] + [fr(5, "??", "/usr/lib/focus/lib/libapp.so")]
        _, t = m.find_thrower(stack)
        self.assertEqual(t["name"], "??")
        self.assertIn("Dart AOT", m.component_of(t["lib"]))


class Summary(unittest.TestCase):
    def test_with_exception(self):
        idx, t = m.find_thrower(FindThrower.STACK)
        text = m.summary_markdown({
            "core": "/diag/core/core.focus.1.2", "signal": "6", "thread": "3 (LWP 9)",
            "terminating_threads": ["3 (LWP 9)"], "frames": FindThrower.STACK,
            "throw_frame_index": idx, "thrower": t,
            "type_mangled": "PKc", "type": m.demangle("PKc"), "value": "boom"})
        self.assertIn("`PKc` = `char const*`", text)
        self.assertIn("value: `boom`", text)
        self.assertIn("function: `do_thing`", text)

    def test_without_throw_frame_does_not_invent_an_exception(self):
        text = m.summary_markdown({"throw_frame_index": None, "frames": []})
        self.assertIn("did NOT come from an uncaught `throw`", text)
        self.assertIn("- unknown", text)

    def test_unknown_value_stays_unknown(self):
        text = m.summary_markdown({"throw_frame_index": 4, "type_mangled": "PKc", "type": "char const*",
                                   "thrower": None, "frames": []})
        self.assertIn("unknown (argument not readable", text)


if __name__ == "__main__":
    unittest.main()
