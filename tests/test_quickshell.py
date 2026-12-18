"""Check the actual rendered shell sources in an isolated home."""
import json
import os
import shutil
import unittest

import test_deploy


@unittest.skipUnless(shutil.which("chezmoi") and os.geteuid() != 0, "Needs unprivileged Chezmoi")
class ShellTests(unittest.TestCase):
    setUp = test_deploy.DeploymentTests.setUp
    sync = test_deploy.DeploymentTests.sync

    def test_shell_deployment(self):
        self.sync("--profile", "vm", "--apply")
        config = self.home / ".config"
        shell = config / "quickshell/personal"
        source = self.repo / "linux/quickshell"
        for path in source.rglob("*.qml"):
            if path.stat().st_size and path.parent.name in ("core", "components"):
                self.assertTrue((shell / path.relative_to(source)).stat().st_size, path)
        self.assertIn("active: false", (shell / "shell.qml").read_text())
        self.assertIn("qs -n -d", (config / "hypr/autostart.lua").read_text())
        self.assertFalse((shell / "widgets").exists())
        self.sync("--verify")

    def test_shared_data(self):
        for theme in ("f40", "iss", "pantheon"):
            self.sync("--profile", "vm", "--theme", theme, "--apply")
            config = self.home / ".config"
            lines = (config / "quickshell/personal/core/Settings.qml").read_text().splitlines()
            def read(name):
                line = next(s for s in lines if f"var {name}: " in s)
                return json.loads(line.split(": (", 1)[1][:-1])
            appearance = json.loads((config / "personal-desktop/appearance/active.json").read_text())
            self.assertEqual(read("appearance"), appearance)
            self.assertEqual(appearance["theme"], theme)
            self.assertTrue(read("shortcuts")["native"]["layout"]["key"])
            self.assertEqual(read("applications")[read("roles")["terminal"]]["command"], "foot")
