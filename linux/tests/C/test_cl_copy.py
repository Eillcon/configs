import importlib.machinery
import importlib.util
from pathlib import Path
import unittest

path = Path(__file__).resolve().parents[2] / "chezmoi/dot_local/bin/executable_cl-copy"
loader = importlib.machinery.SourceFileLoader("cl_copy", str(path))
spec = importlib.util.spec_from_loader(loader.name, loader)
cl = importlib.util.module_from_spec(spec)
loader.exec_module(cl)


class TranscriptTests(unittest.TestCase):
    def marker(self, kind, index):
        return f"\x1b]9999;CL:cl.test:{kind}:{index}\x07".encode()

    def test_commands_and_output(self):
        m = self.marker
        raw = (b"startup\r\n" + m("S", 1) + b"\x1b[32mhello\x1b[0m\r\n" +
               m("E", 1) + b"prompt; cl output\r\n" +
               m("S", 2) + b"error\r\n" + m("E", 2) +
               m("S", 3) + b"unfinished")
        self.assertEqual(cl.records(raw, b"echo hello\0false\0sleep 9\0", "cl.test"),
                         ["$ echo hello\nhello", "$ false\nerror"])

    def test_no_output_and_multiline(self):
        m = self.marker
        self.assertEqual(cl.records(m("S", 1) + m("E", 1), b"cd /tmp\ntrue\0", "cl.test"),
                         ["$ cd /tmp\ntrue"])

    def test_control_sequences(self):
        self.assertEqual(cl.clean_output(b"\x1b]52;c;secret\x07\x1b]0;title\x07aX\bB\r\n0%\r100%\r\n"), "aB\n100%")

    def test_prompt(self):
        m = self.marker
        prompts = "\x1b[32meillcon in arch on branch\x1b[0m\n❯ \0".encode()
        self.assertEqual(cl.records(m("S", 1) + b"hello\r\n" + m("E", 1),
                                    b"echo hello\0", "cl.test", prompts),
                         ["eillcon in arch on branch\n❯ echo hello\nhello"])

    def test_fullscreen(self):
        self.assertEqual(cl.clean_output(b"\x1b[?1049hstuff\x1b[?1049l"),
                         "[Full-screen terminal application output omitted]")

    def test_other_session(self):
        self.assertEqual(cl.records(self.marker("S", 1) + self.marker("E", 1),
                                    b"true\0", "cl.other"), [])


if __name__ == "__main__":
    unittest.main()
