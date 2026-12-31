"""Native Starship data, conditional Powerline layout and appearance deployment."""
import importlib.util
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import tomllib
import unittest

from test_deploy import ROOT
from test_workflow import plan_targets, write_targets, env_for
from appearance.generate import resolve_appearance, mix, contrast, prompt_slots, foot_palette_payload
from settings.metadata import appearance_metadata
from appearance.editor import candidate
from render import render
from appearance.live_preview import apply
from types import SimpleNamespace
import copy
import json

spec = importlib.util.spec_from_file_location("powerline", ROOT / "apps/starship/powerline.py")
powerline = importlib.util.module_from_spec(spec)
spec.loader.exec_module(powerline)
PALETTE = [("#112233", "#ffffff"), ("#334455", "#ffffff"),
           ("#556677", "#ffffff"), ("#778899", "#000000")]
SGR = re.compile(r"\x1b\[[0-9;]+m")


class PromptTests(unittest.TestCase):
    def test_visible_order_and_matching_separators(self):
        left, right = powerline.parse("time=10:12\nidentity=eillcon@arch\ndirectory=~\n"
                                      "repository=configs\nbranch= main\noperation=MERGING")
        self.assertEqual(left, ["10:12", "eillcon@arch", "~"])
        self.assertEqual(right, ["configs", " main", "MERGING"])
        result = powerline.compose(left, right, PALETTE, 100)
        self.assertIn(powerline.sgr("#112233", "#334455") + powerline.LEFT, result)
        self.assertIn(powerline.sgr("#334455", "#556677") + powerline.LEFT, result)
        self.assertIn(powerline.sgr("#556677") + powerline.RIGHT, result)
        self.assertIn(powerline.sgr("#334455", "#556677") + powerline.RIGHT, result)
        self.assertNotIn(powerline.sgr("#778899"), result)
        plain = SGR.sub("", result)
        self.assertEqual(powerline.width(plain), 99)
        self.assertTrue(plain.startswith(powerline.CAP_LEFT))
        self.assertTrue(plain.endswith(" configs " + powerline.CAP_RIGHT))
        self.assertNotIn("\n", plain)

    def test_context_and_narrow_terminal(self):
        l, r = powerline.parse("time=10:12\nidentity=user@host\ndirectory=~\nlanguage=py v3.13\n"
                               "language=node v24\nstatus=!2")
        self.assertEqual(l[-1], "py v3.13 · node v24")
        self.assertFalse(r)
        self.assertNotIn(powerline.RIGHT, powerline.compose(l, r, PALETTE, 80))
        r = ["repo", "main", "!2"]
        self.assertIn("\n", powerline.compose(l, r, PALETTE, 30))
        self.assertIn("!2", powerline.compose(l, r, PALETTE, 30))
        self.assertEqual(powerline.clean("evil\x1b\r"), "evil")

    def test_theme_modes_inheritance_and_contrast(self):
        colors = {"foreground": "text", "background": "background",
                  "light": "#ffffff", "dark": "#000000"}
        raw = (ROOT / "apps/starship/starship.toml").read_bytes()
        for mode, endpoint in colors.items():
            with self.subTest(mode=mode):
                edited = candidate({"name": "test", "wallpaper": "f40"}, [
                    {"group": "style", "key": "promptGradient", "component": "starship", "value": mode},
                    {"group": "style", "key": "promptGradientStep", "component": "starship", "value": 15}])
                appearance = resolve_appearance(ROOT, theme_override=edited)
                theme = appearance["colors"]
                endpoint = theme.get(endpoint, endpoint)
                data = render(ROOT, "starship", "starship.toml", ".config/starship.toml",
                              "starship_theme", raw, {"appearance": appearance})
                args = re.findall(r'"(#[0-9a-f]{6})"', tomllib.loads(data.decode())["custom"]["powerline"]["command"])
                for i, (bg, fg) in enumerate(zip(args[::2], args[1::2])):
                    self.assertEqual(bg, mix(theme["accent"], endpoint, i*.15))
                    self.assertGreaterEqual(contrast(bg, fg), 4.5)
                self.assertEqual(len(args), 8)
        modes = next(x for x in appearance_metadata()["style"] if x["key"] == "promptGradient")
        self.assertEqual(set(modes["choices"]), set(colors))
        self.assertIn("starship", modes["scopes"])
        with self.assertRaises(ValueError):
            resolve_appearance(ROOT, theme_override={"name":"test","style":{"promptGradient":"bad"}})

    def test_indexed_gradient_live_payload_and_caps(self):
        expected = {
            "f40": ["#e36c4b", "#e48a6e", "#e4a790", "#e5c4b3"],
            "iss": ["#8eadcd", "#a4bcd6", "#b9ccde", "#cedbe7"],
            "pantheon": ["#c4c4c4", "#cdcdcd", "#d6d6d6", "#dfdfdf"],
        }
        from resolve import resolve
        from targets import collect
        for theme_id, backgrounds in expected.items():
            a = resolve_appearance(ROOT, theme_id)
            slots = prompt_slots(a)
            self.assertEqual([slots[i] for i in (240,242,244,246)], backgrounds)
            self.assertEqual(len(set(backgrounds)),4)
            rendered = collect(ROOT, resolve(ROOT,"vm"), theme=theme_id)[0]
            foot = rendered[".config/foot/foot.ini"][1].decode()
            starship = tomllib.loads(rendered[".config/starship.toml"][1].decode())
            payload = foot_palette_payload(a)
            for index, color in slots.items():
                self.assertIn(f"\n{index}={color[1:]}\n",foot)
                self.assertIn(f"\x1b]4;{index};{color}\x1b\\",payload)
            self.assertIn('"240" "241" "242" "243" "244" "245" "246" "247"',starship["custom"]["powerline"]["command"])
            self.assertEqual(starship["character"]["success_symbol"],"[❯](bold 240)")
        pal = [(240,241),(242,243),(244,245),(246,247)]
        l, r = ["time","identity","directory"],["repo","main","!2"]
        output = powerline.compose(l,r,pal,100)
        self.assertTrue(output.startswith("\x1b[38;5;240;49m"+powerline.CAP_LEFT))
        self.assertTrue(output.endswith("\x1b[38;5;240;49m"+powerline.CAP_RIGHT+powerline.RESET))
        self.assertIn("\x1b[38;5;240;48;5;242m"+powerline.LEFT,output)
        self.assertIn("\x1b[38;5;244;49m"+powerline.RIGHT,output)
        self.assertEqual(powerline.width(SGR.sub("",output)),99)

    def test_gradient_only_change_triggers_live_foot_palette(self):
        before = resolve_appearance(ROOT,"iss")
        after = copy.deepcopy(before)
        after["style"]["promptGradient"] = "dark"
        calls = []
        def runner(args, **kwargs):
            calls.append(args)
            return SimpleNamespace(stdout="",stderr="")
        self.assertEqual(apply(ROOT,Path("/unused"),after,before,runner),"")
        self.assertEqual(len(calls),1)
        self.assertTrue(calls[0][1].endswith("foot-live.py"))
        self.assertEqual(prompt_slots(json.loads(calls[0][-1])),prompt_slots(after))
        self.assertNotEqual(prompt_slots(before),prompt_slots(after))
        calls.clear()
        self.assertEqual(apply(ROOT,Path("/unused"),before,after,runner),"")
        self.assertEqual(prompt_slots(json.loads(calls[0][-1])),prompt_slots(before))


@unittest.skipUnless(shutil.which("starship") and shutil.which("git"), "Actual Starship and Git required")
class NativePromptTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        write_targets(self.home, {k:v for k,v in plan_targets().items() if k.startswith(".config/starship")})
        self.env = env_for(self.home)
        self.env.update(TERM="xterm-256color", STARSHIP_SHELL="unknown", COLUMNS="160")
        self.repo = self.home / "repo"
        self.repo.mkdir()
        self.git("init", "-b", "main")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "user.name", "Test")
        for filename in ("modified", "removed", "rename"):
            (self.repo / filename).write_text("original\n")
        self.git("add", ".")
        self.git("commit", "-m", "initial")

    def git(self, *args, check=True):
        return subprocess.run(["git", *args], cwd=self.repo, env=self.env, check=check,
                              capture_output=True, text=True)

    def prompt(self, cwd=None, status=0):
        result = subprocess.run(["starship", "prompt", "--status", str(status)], cwd=cwd or self.repo,
                                env=self.env, capture_output=True, text=True, timeout=8, check=True,
                                start_new_session=True)
        self.assertNotIn("WARN", result.stderr)
        self.assertNotIn("ERROR", result.stderr)
        return result.stdout

    def test_native_clean_nonrepo_dirty_and_detached(self):
        clean = SGR.sub("", self.prompt())
        self.assertIn(" main", clean)
        self.assertIn(" repo ", clean)
        self.assertEqual(clean.count("\n"), 1)
        self.assertEqual(powerline.width(clean.splitlines()[0]), 159)
        self.assertNotIn("!1", clean)
        self.assertNotIn(" repo ", SGR.sub("", self.prompt(self.home)))
        (self.repo/"modified").write_text("changed")
        self.git("stash")
        (self.repo/"modified").write_text("changed again")
        (self.repo/"removed").unlink()
        self.git("mv", "rename", "newname")
        (self.repo/"staged").write_text("new")
        self.git("add", "staged")
        (self.repo/"untracked").write_text("new")
        dirty = SGR.sub("", self.prompt())
        for indicator in ("!1", "−1", "»1", "+1", "?1", "$1"):
            self.assertIn(indicator, dirty)
        self.git("reset", "--hard", "HEAD")
        self.git("checkout", "--detach")
        self.assertIn(" " + self.git("rev-parse", "--short", "HEAD").stdout.strip()[:7], SGR.sub("", self.prompt()))

    def test_ahead_behind(self):
        self.git("branch", "upstream")
        self.git("branch", "--set-upstream-to=upstream", "main")
        self.git("commit", "--allow-empty", "-m", "local")
        self.assertIn("↑1", SGR.sub("", self.prompt()))
        self.git("checkout", "upstream")
        self.git("commit", "--allow-empty", "-m", "remote")
        self.git("checkout", "main")
        diverged = SGR.sub("", self.prompt())
        self.assertIn("↑1", diverged)
        self.assertIn("↓1", diverged)
        self.git("reset", "--hard", "HEAD~1")
        behind = SGR.sub("", self.prompt())
        self.assertIn("↓1", behind)
        self.assertNotIn("↑1", behind)

    def test_language_failure_and_merge(self):
        (self.repo / "project.py").write_text("print(1)\n")
        output = self.prompt(status=1)
        self.assertIn("py ", SGR.sub("", output))
        self.assertIn("❯", output)
        self.assertIn("\x1b[1;38;5;248m", output)
        self.git("checkout", "-b", "other")
        (self.repo / "modified").write_text("other\n")
        self.git("commit", "-am", "other")
        self.git("checkout", "main")
        (self.repo / "modified").write_text("main\n")
        self.git("commit", "-am", "main")
        self.assertNotEqual(self.git("merge", "other", check=False).returncode, 0)
        output = SGR.sub("", self.prompt())
        self.assertIn("=1", output)
        self.assertIn("MERGING", output)


if __name__ == "__main__":
    unittest.main()
