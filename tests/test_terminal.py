"""Terminal configuration deployment checks."""
import shutil
import subprocess
import tomllib
import unittest
from test_deploy import DeploymentTests as BaseDeploymentTests

class TerminalTests(unittest.TestCase):
    def test_toml(self):
        from test_deploy import ROOT
        for path in ("apps/starship/starship.toml", "apps/mise/config.toml",
                     "apps/yazi/yazi.toml", "apps/yazi/keymap.toml"):
            with (ROOT / path).open("rb") as stream:
                tomllib.load(stream)

    @unittest.skipUnless(shutil.which("zsh"), "Zsh not installed")
    def test_zsh_syntax(self):
        from test_deploy import ROOT
        for path in ("apps/zsh/zshrc", "apps/zsh/aliases.zsh"):
            subprocess.run(["zsh", "-n", str(ROOT / path)], check=True)

# Extend the existing integration fixture without duplicating its tests.
class TerminalDeploymentTests(BaseDeploymentTests):
    def test_terminal_targets(self):
        self.sync("--profile", "vm", "--apply")
        rc = (self.home / ".zshrc").read_text()
        self.assertIn('desktop_editor="zed"', rc)
        self.assertIn("desktop_mise=1", rc)
        for target, source in (
            (".config/zsh/aliases.zsh", "apps/zsh/aliases.zsh"),
            (".config/starship.toml", "apps/starship/starship.toml"),
            (".config/mise/config.toml", "apps/mise/config.toml"),
            (".config/yazi/yazi.toml", "apps/yazi/yazi.toml"),
            (".config/yazi/keymap.toml", "apps/yazi/keymap.toml"),
        ):
            self.assertEqual((self.home / target).read_bytes(),
                             (self.repo / source).read_bytes())
        self.sync("--verify")
        self.assertEqual(self.sync().stdout, "")

    def test_inactive_mise(self):
        profile = self.repo / "hardware/vm/profile.toml"
        profile.write_text(profile.read_text().replace('"gamemode"]', '"gamemode", "mise"]'))
        self.sync("--profile", "vm", "--apply")
        self.assertFalse((self.home / ".config/mise/config.toml").exists())
        self.assertIn("desktop_mise=0", (self.home / ".zshrc").read_text())

del BaseDeploymentTests
