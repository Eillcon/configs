"""Exercise the real Zsh and util-linux PTY recorder across shell replacement."""
import os
from pathlib import Path
import shutil
import tempfile
import unittest

try:
    import pexpect
except ImportError:
    pexpect = None

ROOT = Path(__file__).resolve().parents[2]
COMPONENT = ROOT / "linux/components/zsh"


@unittest.skipUnless(pexpect and shutil.which("zsh") and shutil.which("script"),
                     "Real Zsh, script and optional pexpect required")
class CopyLastTests(unittest.TestCase):
    def test_reload_and_repeated_copy(self):
        with tempfile.TemporaryDirectory() as temp:
            home = Path(temp)
            bindir = home / ".local/bin"
            bindir.mkdir(parents=True)
            shutil.copyfile(COMPONENT / "cl-copy", bindir / "cl-copy")
            linux = home / "configs/linux"
            linux.mkdir(parents=True)
            for script, output in (("install.sh", "INSTALL_RESULT"), ("sync.sh", "SYNC_RESULT")):
                path = linux / script
                path.write_text(f"#!/bin/sh\nprintf '%s\\n' {output}\n")
                path.chmod(0o700)
            (home / ".zshrc").write_text(
                "PROMPT='CLPROMPT> '\n"
                "unsetopt ZLE\n"
                f"source '{COMPONENT / 'aliases.zsh'}'\n"
                f"source '{COMPONENT / 'copy-last.zsh'}'\n")
            env = {k: v for k, v in os.environ.items()
                   if not k.startswith("CL_") and k not in ("ZSH_EXECUTION_STRING",)}
            env.update(HOME=temp, ZDOTDIR=temp, XDG_RUNTIME_DIR=temp, TERM="dumb")
            child = pexpect.spawn("zsh", ["-i"], cwd=temp, env=env, encoding="utf-8", timeout=10)
            try:
                child.expect_exact("CLPROMPT> ")
                for command, expected in (("cpull", "INSTALL_RESULT"), ("csync", "SYNC_RESULT")):
                    child.sendline(command)
                    child.expect_exact(expected)
                    child.expect_exact("CLPROMPT> ")
                    for _ in range(2):
                        child.sendline("cl --print")
                        child.expect_exact("CLPROMPT> " + command)
                        child.expect_exact(expected)
                        child.expect_exact("CLPROMPT> ")
                        self.assertNotIn("No completed commands", child.before)
                # A direct same-PID exec does not use the convenience wrappers.
                child.sendline("exec zsh -i")
                child.expect_exact("CLPROMPT> ")
                child.sendline("cl --print")
                child.expect_exact("CLPROMPT> exec zsh -i")
                child.expect_exact("CLPROMPT> ")
                child.sendline("exit")
                child.expect(pexpect.EOF)
            finally:
                child.close(force=True)


if __name__ == "__main__":
    unittest.main()
