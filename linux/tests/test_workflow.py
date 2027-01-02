"""Stage 4 rendering, Zsh behavior and optional installed-program smoke checks."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
import resolve
import targets
import deploy

TOOLS = ("zsh", "foot", "starship", "zoxide", "fzf", "mise", "yazi")


def plan_targets(profile="vm"):
    return targets.collect(ROOT, resolve.resolve(ROOT, profile))[0]


def write_targets(home, selected):
    for name, (_, content) in selected.items():
        file = home / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(content)


def env_for(home):
    env = dict(os.environ, HOME=str(home), ZDOTDIR=str(home),
               XDG_CONFIG_HOME=str(home / ".config"), XDG_DATA_HOME=str(home / ".local/share"),
               XDG_CACHE_HOME=str(home / ".cache"), XDG_STATE_HOME=str(home / ".local/state"),
               STARSHIP_CONFIG=str(home / ".config/starship.toml"))
    env.pop("MISE_CONFIG_FILE", None)
    return env


class WorkflowTests(unittest.TestCase):
    def test_foot_uses_central_style(self):
        content = plan_targets()[".config/foot/foot.ini"][1].decode()
        self.assertIn("font=JetBrainsMono Nerd Font Mono:size=10", content)
        self.assertIn("pad=10x10", content)
        self.assertNotIn("${", content)
        self.assertIn("[colors-dark]", content)

    def test_selected_role_environment(self):
        content = plan_targets()[".zshrc"][1].decode()
        self.assertIn("desktop_editor=zeditor\n", content)
        self.assertIn("desktop_terminal=foot\n", content)
        self.assertIn("desktop_yazi=1\n", content)
        self.assertIn("desktop_mise=1\n", content)

    def test_disabled_starship_and_mise(self):
        plan = resolve.resolve(ROOT, "vm")
        plan["selected"] = [x for x in plan["selected"] if x not in {"starship", "mise"}]
        t, _ = targets.collect(ROOT, plan)
        self.assertNotIn(".config/starship.toml", t)
        self.assertNotIn(".config/starship/modules.toml", t)
        self.assertNotIn(".config/starship/powerline.py", t)
        self.assertNotIn(".config/mise/config.toml", t)
        self.assertIn("desktop_mise=0\n", t[".zshrc"][1].decode())
        self.assertIn("desktop_starship=0\n", t[".zshrc"][1].decode())

    def test_all_toml(self):
        for path, (_, data) in plan_targets().items():
            if path.endswith(".toml"):
                tomllib.loads(data.decode())

    def test_safe_package_install_alias(self):
        aliases = plan_targets()[".config/zsh/aliases.zsh"][1].decode()
        self.assertIn("alias pi='pacman -Syu'", aliases)
        self.assertIn("alias s='sudo '", aliases)

    @unittest.skipUnless(shutil.which("zsh"), "Zsh binary required")
    def test_generated_shell_syntax_and_cwd_wrapper(self):
        with tempfile.TemporaryDirectory() as d:
            home = Path(d)
            write_targets(home, plan_targets())
            # Isolated test double for yazi only; actual Zsh parses/runs the wrapper.
            bin_dir = home / ".local/bin"
            bin_dir.mkdir(parents=True, exist_ok=True)
            (home / "destination").mkdir()
            mock = bin_dir / "yazi"
            mock.write_text('#!/bin/sh\nfor arg do\n case "$arg" in --cwd-file=*) printf "%s" "$HOME/destination" > "${arg#*=}";; esac\ndone\n')
            mock.chmod(0o700)
            (home / ".zshrc.local").write_text("export CONFIGS_LOCAL_OVERRIDE=yes\n")
            env = env_for(home)
            subprocess.run(["zsh", "-n", str(home / ".zshrc")], check=True, env=env, timeout=15)
            subprocess.run(["zsh", "-n", str(home / ".config/zsh/aliases.zsh")], check=True, env=env, timeout=15)
            result = subprocess.run(["zsh", "-ic",
                '[[ $EDITOR == zeditor && $TERMINAL == foot && $CONFIGS_LOCAL_OVERRIDE == yes ]] && y && [[ $PWD == "$HOME/destination" ]]'],
                check=False, env=env, cwd=home, capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_real_home_guard_rejects_mismatched_vm_profile(self):
        import install
        with patch.object(install, "is_vm", return_value=False):
            with self.assertRaises(ValueError):
                deploy.safe_live_home("vm")


@unittest.skipUnless(all(shutil.which(tool) for tool in TOOLS), "Installed Stage 4 applications required")
class InstalledWorkflow(unittest.TestCase):
    def test_real_programs(self):
        with tempfile.TemporaryDirectory() as d:
            home = Path(d)
            write_targets(home, plan_targets())
            env = env_for(home)
            def check(*args):
                result = subprocess.run(args, cwd=home, env=env, capture_output=True, text=True, timeout=30)
                self.assertEqual(result.returncode, 0, f"{args[0]}: {result.stderr}")
            check("foot", "--check-config", "--config", str(home / ".config/foot/foot.ini"))
            check("starship", "prompt")
            check("mise", "--version")
            check("yazi", "--version")
            check("zsh", "-ic", '[[ $EDITOR == zeditor && $TERMINAL == foot ]] && (( $+functions[y] && $+functions[z] )) && whence mise >/dev/null')


if __name__ == "__main__":
    unittest.main()
