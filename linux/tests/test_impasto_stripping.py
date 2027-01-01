"""Static regression gates for individually approved Impasto removals.

These tests read sources only; they do not deploy or execute the shell.
"""
import ast
import json
import tempfile
from unittest.mock import patch
import re
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

IMPASTO = Path(__file__).resolve().parents[1] / "impasto"
HOME = IMPASTO / "home"
SHELL = HOME / ".config/quickshell"


class ScreenTimeRemovalTests(unittest.TestCase):
    def test_dedicated_files_removed(self):
        for name in (
            "services/ScreenTimeService.qml", "scripts/screentime.py",
            "bar/island/ScreenTimePanel.qml", "bar/modules/ScreenTimeModule.qml",
            "desktop/faces/analogue/ScreenTimeFace.qml",
            "desktop/faces/sticker/ScreenTimeFace.qml", "components/UsageBars.qml",
            "components/UsageRing.qml", "components/DayDial.qml", "components/SessionRibbon.qml",
        ):
            self.assertFalse((SHELL / name).exists(), name)

    def test_no_active_references_except_legacy_guards(self):
        pattern = re.compile(r"screentime|screen[ -]time|UsageBars|UsageRing|SessionRibbon|DayDial", re.I)
        guards = {
            "services/DesktopService.qml": {
                'if (!kept || !kept.id || ["screentime", "markets", "github", "claude", "codex", "weather"].includes(kept.id))',
            },
            "services/ShortcutService.qml": {
                'return ["Shell · Open the screen time", "Shell · Open the virtual machines", "Shell · Open the development servers", "Shell · Open the camera effects", "Shell · Show or hide the on-screen keyboard", "Shell · Open the games", "Shell · Open the pet", "Shell · Open the notes", "Shell · Open the task board", "Shell · Hide or show the desktop widgets", "Shell · Arrange the desktop widgets"].includes(description)',
            },
        }
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"} and p.name != "qmldir"):
                continue
            allowed = guards.get(str(p.relative_to(SHELL)) if p.is_relative_to(SHELL) else "", set())
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line):
                    self.assertIn(line.strip(), allowed, str(p))

    def test_legacy_guards_present(self):
        self.assertNotIn("function normalise(", (SHELL / "services/DesktopService.qml").read_text())
        text = (SHELL / "services/ShortcutService.qml").read_text()
        self.assertIn('"Shell · Open the screen time"', text)
        self.assertIn('if (description === "" || root.retired(description) || seen[description])', text)
        self.assertIn('if (!root.retired(description) && typeof kept[description] === "string")', text)

    def test_qmldir_targets_exist(self):
        for line in (SHELL / "qmldir").read_text().splitlines():
            fields = line.split()
            if fields and fields[-1].endswith(".qml"):
                self.assertTrue((SHELL / fields[-1]).is_file(), line)

    def test_retained_and_unapproved_services_present(self):
        for name in ("StatsService", "AgendaService", "TimerService", "MachineService",
                     "PrivacyService", "MediaService", "LyricsService", "CavaService",
                     "FaceService", "LauncherService", "NotificationService", "ClipboardService"):
            self.assertTrue((SHELL / "services" / (name + ".qml")).is_file(), name)
        self.assertIn("void StatsService.ready", (SHELL / "shell.qml").read_text())

    def test_python_and_json_sources_parse(self):
        for p in HOME.rglob("*.py"):
            ast.parse(p.read_text(encoding="utf-8"), filename=str(p))
        for p in HOME.rglob("*.json"):
            json.loads(p.read_text(encoding="utf-8"))


class VirtualMachineRemovalTests(unittest.TestCase):
    def test_vm_files_and_exclusive_packages_removed(self):
        for name in ("services/VmService.qml", "bar/island/MachinesPanel.qml", "scripts/vms.py"):
            self.assertFalse((SHELL / name).exists(), name)
        for name in ("pacman.txt", "aur.txt"):
            packages = (IMPASTO / "packages" / name).read_text()
            self.assertNotRegex(packages, r"(?m)^(?:qemu-desktop|quickemu)\b")

    def test_no_vm_runtime_references(self):
        pattern = re.compile(r'VmService|MachinesPanel|machine(?:Mark|Figure|State|Do)|machinesPanel|quickemu|quickget|quickshell:machines|scripts/vms\.py|\bvirtual machines?\b|"(?:machine|machines|vm)"', re.I)
        exceptions = {
            "services/ShortcutService.qml": {
                'return ["Shell · Open the screen time", "Shell · Open the virtual machines", "Shell · Open the development servers", "Shell · Open the camera effects", "Shell · Show or hide the on-screen keyboard", "Shell · Open the games", "Shell · Open the pet", "Shell · Open the notes", "Shell · Open the task board", "Shell · Hide or show the desktop widgets", "Shell · Arrange the desktop widgets"].includes(description)',
            },
            "settings/SettingsPanel.qml": {'{ id: "machine", label: Tr.t("This machine") }],'},
            "settings/SystemSection.qml": {'visible: root.tab === "machine"'},
        }
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"} and p.name not in {"qmldir", "impasto", "_impasto"}):
                continue
            allowed = exceptions.get(str(p.relative_to(SHELL)) if p.is_relative_to(SHELL) else "", set())
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line) and not line.strip().startswith(("//", "#")):
                    self.assertIn(line.strip(), allowed, str(p))

    def test_retired_activity_and_shortcut(self):
        settings = (SHELL / "services/SettingsService.qml").read_text()
        self.assertIn('besideDefaults: ["privacy", "timer", "media"]', settings)
        self.assertIn('besideChoices: ["privacy", "timer", "media", "workspace"]', settings)
        self.assertIn("Array.from(kept).filter(id => root.besideChoices.includes(id))", settings)
        shortcut = (SHELL / "services/ShortcutService.qml").read_text()
        self.assertIn('"Shell · Open the virtual machines"', shortcut)
        self.assertIn("root.retired(description)", shortcut)

    def test_host_information_and_other_services_preserved(self):
        for name in ("MachineService", "StatsService", "ControlsService", "PrivacyService", "TimerService", "PackagesService"):
            self.assertTrue((SHELL / "services" / (name + ".qml")).exists(), name)
        self.assertTrue((SHELL / "scripts/machine.py").exists())
        self.assertIn("MachineService.kernel", (SHELL / "bar/island/controls/ImpastoBlock.qml").read_text())
        self.assertIn('target: "media"', (SHELL / "Commands.qml").read_text())
        self.assertIn('target: "panel"', (SHELL / "Commands.qml").read_text())

    def test_cli_help_and_completion_without_shell(self):
        cli = HOME / ".local/bin/impasto"
        ast.parse(cli.read_text(encoding="utf-8"), filename=str(cli))
        help_text = subprocess.check_output([sys.executable, str(cli), "help"], text=True)
        completions = subprocess.check_output([sys.executable, str(cli), "complete"], text=True).splitlines()
        self.assertNotIn("impasto vm", help_text)
        self.assertNotIn("vm", completions)
        self.assertIn("timer", completions)
        self.assertIn("media", completions)



class DevelopmentServerRemovalTests(unittest.TestCase):
    def test_dedicated_files_removed(self):
        for name in ("services/ServersService.qml", "bar/island/ServersPanel.qml",
                     "scripts/servers.py"):
            self.assertFalse((SHELL / name).exists(), name)

    def test_no_active_server_manager_references(self):
        pattern = re.compile(r'ServersService|ServersPanel|serversPanel|servers\.py|'
                             r'quickshell:servers|"servers"|development servers', re.I)
        guard = ('return ["Shell · Open the screen time", "Shell · Open the virtual machines", '
                 '"Shell · Open the development servers", "Shell · Open the camera effects", "Shell · Show or hide the on-screen keyboard", "Shell · Open the games", "Shell · Open the pet", "Shell · Open the notes", "Shell · Open the task board", "Shell · Hide or show the desktop widgets", "Shell · Arrange the desktop widgets"].includes(description)')
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}
                                   and p.name not in {"qmldir", "impasto", "_impasto"}):
                continue
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line):
                    self.assertEqual(p, SHELL / "services/ShortcutService.qml")
                    self.assertEqual(line.strip(), guard)

    def test_retired_layout_ids_and_shortcut_are_filtered(self):
        controls = (SHELL / "services/ControlsService.qml").read_text()
        self.assertNotIn('id: "servers"', controls)
        self.assertEqual(controls.count('list.filter(id => root.door(id) !== null)'), 2)
        self.assertIn('.filter(id => root.topEntry(id) !== null)', controls)
        shortcut = (SHELL / "services/ShortcutService.qml").read_text()
        self.assertIn('"Shell · Open the development servers"', shortcut)
        self.assertIn('root.retired(description)', shortcut)
        commands = (SHELL / "Commands.qml").read_text()
        self.assertIn('if (names.indexOf(name) < 0)', commands)
        self.assertIn('"player", "wifi"', commands)

    def test_shared_development_tools_and_other_panels_preserved(self):
        for name in ("services/LauncherService.qml", "services/AgendaService.qml",
                     "services/PackagesService.qml", "services/PrivacyService.qml",
                     "services/ControlsService.qml"):
            self.assertTrue((SHELL / name).is_file(), name)
        self.assertTrue((HOME / ".config/nvim/lua/plugins/lsp.lua").is_file())
        packages = (IMPASTO / "packages/pacman.txt").read_text()
        for package in ("python", "git", "fnm", "neovim", "lua-language-server", "pyright",
                        "bash-language-server", "wl-clipboard"):
            self.assertRegex(packages, rf"(?m)^{package}\s")
        self.assertIn('id: "packages"', (SHELL / "services/ControlsService.qml").read_text())



class MarketRemovalTests(unittest.TestCase):
    def test_dedicated_sources_removed(self):
        for name in ("services/MarketsService.qml", "scripts/markets.py",
                     "bar/modules/MarketsModule.qml", "desktop/faces/analogue/MarketsFace.qml",
                     "desktop/faces/sticker/MarketsFace.qml"):
            self.assertFalse((SHELL / name).exists(), name)

    def test_no_active_market_references_except_legacy_filters(self):
        pattern = re.compile(r"markets|coingecko|frankfurter|BTC/EUR|EUR/USD", re.I)
        guards = {
            "services/DesktopService.qml": {
                'if (!kept || !kept.id || ["screentime", "markets", "github", "claude", "codex", "weather"].includes(kept.id))',
                'if (["markets", "github", "claude", "codex", "weather"].includes(id) || !ModuleService.entry(id))',
            },
            "services/SettingsService.qml": {
                'when: entry.when ?? "" }).filter(entry => !["markets", "github", "claude", "codex", "weather", "games", "pet", "notes"].includes(entry.id))',
            },
        }
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}
                                   and p.name not in {"qmldir", "impasto", "_impasto"}):
                continue
            allowed = guards.get(str(p.relative_to(SHELL)) if p.is_relative_to(SHELL) else "", set())
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line):
                    self.assertIn(line.strip(), allowed, str(p))

    def test_legacy_filters_present(self):
        settings = (SHELL / "services/SettingsService.qml").read_text()
        desktop = (SHELL / "services/DesktopService.qml").read_text()
        self.assertIn('.filter(entry => !["markets", "github", "claude", "codex", "weather", "games", "pet", "notes"].includes(entry.id))', settings)
        self.assertNotIn("function normalise(", desktop)
        self.assertNotIn("function add(", desktop)

    @unittest.skipUnless(shutil.which("node"), "optional Node.js for exercising QML JavaScript")
    def test_legacy_layouts_filter_only_removed_entries(self):
        settings = (SHELL / "services/SettingsService.qml").read_text()
        desktop = (SHELL / "services/DesktopService.qml").read_text()
        bar = re.search(r"    function barItems\(side: string\): var \{.*?^    \}", settings, re.M | re.S).group()
        script = (
            bar.replace("side: string): var", "side)") + "\n"
            + """
const assert = require("node:assert/strict");
const config = {
  barLeft: ["markets", "workspaces", {id:"markets", shape:"ring"}, {id:"github"}, {id:"claude", shape:"ring"}, "codex", "weather", {id:"volume", shape:"ring", figure:"on"}],
  barRight: ["notifications", "markets", "github", "claude", {id:"codex"}, {id:"weather"}, "battery"]
};
const root = { barDefaults: {} };
assert.deepEqual(barItems("left").map(x => x.id), ["workspaces", "volume"]);
assert.equal(barItems("left")[1].shape, "ring");
assert.equal(barItems("left")[1].figure, "on");
assert.deepEqual(barItems("right").map(x => x.id), ["notifications", "battery"]);
assert.equal(config.barLeft.length, 8);
"""
        )
        subprocess.run(["node", "-e", script], check=True)

    def test_shared_charts_and_unapproved_modules_remain(self):
        for name in ("components/Sparkline.qml", "components/StatCard.qml",
                     "bar/modules/StatsModule.qml", "bar/modules/NetSpeedModule.qml",
                     "services/AgendaService.qml",
                     "services/PrivacyService.qml", "services/TimerService.qml"):
            self.assertTrue((SHELL / name).is_file(), name)
        self.assertIn("Sparkline {", (SHELL / "bar/modules/StatsModule.qml").read_text())
        self.assertIn("Sparkline {", (SHELL / "bar/modules/NetSpeedModule.qml").read_text())
        self.assertIn("Sparkline {", (SHELL / "bar/island/StatsPanel.qml").read_text())



class GithubContributionRemovalTests(unittest.TestCase):
    def test_dedicated_sources_removed(self):
        for name in ("services/GithubService.qml", "scripts/github.py",
                     "bar/modules/GithubModule.qml", "components/ContributionGrid.qml",
                     "desktop/faces/GithubFace.qml", "desktop/faces/analogue/GithubFace.qml",
                     "desktop/faces/sticker/GithubFace.qml"):
            self.assertFalse((SHELL / name).exists(), name)

    def test_no_contribution_runtime_references_except_legacy_filters(self):
        pattern = re.compile(r'GithubService|GithubModule|GithubFace|githubUser|githubLevels|'
                             r'ContributionGrid|github\.py|"github"|contribution graph|'
                             r'contribution widget|contribution wall', re.I)
        guards = {
            "services/DesktopService.qml": {
                'if (!kept || !kept.id || ["screentime", "markets", "github", "claude", "codex", "weather"].includes(kept.id))',
                'if (["markets", "github", "claude", "codex", "weather"].includes(id) || !ModuleService.entry(id))',
            },
            "services/SettingsService.qml": {
                'when: entry.when ?? "" }).filter(entry => !["markets", "github", "claude", "codex", "weather", "games", "pet", "notes"].includes(entry.id))',
            },
        }
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}
                                   and p.name not in {"qmldir", "impasto", "_impasto"}):
                continue
            allowed = guards.get(str(p.relative_to(SHELL)) if p.is_relative_to(SHELL) else "", set())
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line):
                    self.assertIn(line.strip(), allowed, str(p))

    def test_other_profile_entries_preserved_and_github_removed(self):
        fuji = HOME / ".local/share/impasto/profiles/2-fuji.json"
        profile = json.loads(fuji.read_text())
        self.assertNotIn('"github"', json.dumps(profile))
        self.assertIn('"stats-13-6"', json.dumps(profile))
        self.assertIn('"media-15-4"', json.dumps(profile))

    def test_development_integrations_and_other_widgets_preserved(self):
        self.assertTrue((HOME / ".config/nvim/lua/plugins/git.lua").is_file())
        self.assertTrue((HOME / ".config/starship.toml").is_file())
        for name in ("services/PrivacyService.qml", "services/TimerService.qml",
                     "services/AgendaService.qml", "components/Sparkline.qml"):
            self.assertTrue((SHELL / name).is_file())
        self.assertRegex((IMPASTO / "packages/pacman.txt").read_text(), r"(?m)^git\s")
        self.assertIn("andreumassanet.github.io/impasto-docs/",
                      (SHELL / "settings/SettingsPanel.qml").read_text())



class AIAgentUsageRemovalTests(unittest.TestCase):
    def test_dedicated_sources_removed(self):
        for agent in ("Claude", "Codex"):
            for name in (f"services/{agent}Service.qml", f"scripts/{agent.lower()}_usage.py",
                         f"bar/modules/{agent}Module.qml", f"components/{agent}Mark.qml",
                         f"desktop/faces/analogue/{agent}Face.qml",
                         f"desktop/faces/sticker/{agent}Face.qml"):
                self.assertFalse((SHELL / name).exists(), name)

    def test_no_usage_widget_runtime_references_except_legacy_filters(self):
        pattern = re.compile(r'(?:Claude|Codex)(?:Service|Module|Face|Mark)|'
                             r'(?:claude|codex)_usage\.py|"(?:claude|codex)"', re.I)
        guards = {
            "services/DesktopService.qml": {
                'if (!kept || !kept.id || ["screentime", "markets", "github", "claude", "codex", "weather"].includes(kept.id))',
                'if (["markets", "github", "claude", "codex", "weather"].includes(id) || !ModuleService.entry(id))',
            },
            "services/SettingsService.qml": {
                'when: entry.when ?? "" }).filter(entry => !["markets", "github", "claude", "codex", "weather", "games", "pet", "notes"].includes(entry.id))',
            },
        }
        for p in SHELL.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}
                                   and p.name != "qmldir"):
                continue
            allowed = guards.get(str(p.relative_to(SHELL)), set())
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line):
                    self.assertIn(line.strip(), allowed, str(p))

    def test_retained_preview_and_shared_controls(self):
        self.assertIn('ids: ["volume", "battery", "brightness"]',
                      (SHELL / "settings/ModulesPart.qml").read_text())
        self.assertIn("Behavior on color",
                      (SHELL / "bar/modules/ChipFace.qml").read_text())
        self.assertIn('Sparkline {', (SHELL / "bar/island/StatsPanel.qml").read_text())
        for name in ("services/AgendaService.qml",
                     "services/StatsService.qml", "services/MediaService.qml",
                     "services/BatteryService.qml", "services/UpdatesService.qml",
                     "services/PrivacyService.qml", "components/Sparkline.qml"):
            self.assertTrue((SHELL / name).is_file(), name)



class WeatherRemovalTests(unittest.TestCase):
    def test_dedicated_sources_and_exclusive_package_removed(self):
        for name in ("services/WeatherService.qml", "scripts/weather.py",
                     "bar/modules/WeatherModule.qml", "components/WeatherArt.qml",
                     "bar/island/controls/WeatherCard.qml", "desktop/faces/analogue/WeatherFace.qml",
                     "desktop/faces/analogue/Sky.qml", "desktop/faces/sticker/WeatherFace.qml"):
            self.assertFalse((SHELL / name).exists(), name)
        self.assertNotRegex((IMPASTO / "packages/pacman.txt").read_text(), r"(?m)^breeze-icons\b")

    def test_no_active_weather_references_except_legacy_filters(self):
        pattern = re.compile(r"weather|wttr\.in|breeze-icons|forecast", re.I)
        guards = {
            "services/DesktopService.qml": {
                'if (!kept || !kept.id || ["screentime", "markets", "github", "claude", "codex", "weather"].includes(kept.id))',
                'if (["markets", "github", "claude", "codex", "weather"].includes(id) || !ModuleService.entry(id))',
            },
            "services/SettingsService.qml": {
                'when: entry.when ?? "" }).filter(entry => !["markets", "github", "claude", "codex", "weather", "games", "pet", "notes"].includes(entry.id))',
            },
        }
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}
                                   and p.name not in {"qmldir", "impasto", "_impasto"}):
                continue
            allowed = guards.get(str(p.relative_to(SHELL)) if p.is_relative_to(SHELL) else "", set())
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line):
                    self.assertIn(line.strip(), allowed, str(p))

    def test_clock_calendar_display_controls_and_profiles_remain(self):
        for name in ("services/AgendaService.qml", "services/BrightnessService.qml",
                     "bar/island/NightLightDetail.qml", "bar/island/controls/CalendarCard.qml",
                     "services/TimerService.qml", "services/MediaService.qml"):
            self.assertTrue((SHELL / name).is_file(), name)
        modules = (SHELL / "services/ModuleService.qml").read_text()
        self.assertIn('?? "clock"', modules)
        self.assertIn('["media", "timer", "recorder", "privacy"]', modules)
        summary = (SHELL / "bar/island/IslandSummary.qml").read_text()
        self.assertIn('visible: root.face === "clock"', summary)
        self.assertIn("model: 5", summary)
        self.assertIn("Clock {", summary)
        for p in (HOME / ".local/share/impasto/profiles").glob("*.json"):
            profile = json.dumps(json.loads(p.read_text()))
            self.assertNotIn('"weather"', profile)
            self.assertIn('"calendar"', profile)
        controls = (SHELL / "services/ControlsService.qml").read_text()
        self.assertIn('{ id: "calendar",', controls)
        self.assertIn('{ id: "brightness",', controls)

    @unittest.skipUnless(shutil.which("node"), "optional Node.js for exercising QML JavaScript")
    def test_control_centre_retired_weather_block_and_idle_fallback(self):
        controls = (SHELL / "services/ControlsService.qml").read_text()
        normalise = re.search(r"    function normalise\(list: var\): var \{.*?^    \}",
                              controls, re.M | re.S).group()
        module = (SHELL / "services/ModuleService.qml").read_text()
        face = re.search(r'readonly property string glanceFace: (.*?\n        \?\? "clock")',
                         module, re.S).group(1)
        script = normalise.replace("list: var): var", "list)") + """
const assert = require("node:assert/strict");
const root = { entry: id => ["calendar", "brightness"].includes(id) ? {id} : null,
  glanceRank: ["media", "timer", "recorder", "privacy"], glanceRows: [] };
const calendar = {id:"calendar", key:"cal", col:2, row:4, size:"2x4"};
assert.deepEqual(normalise([{id:"weather", col:2, row:2}, calendar]), [calendar]);
const glance = () => """ + face + """;
assert.equal(glance(), "clock");
root.glanceRows = ["timer", "recorder"];
assert.equal(glance(), "timer");
root.glanceRows.push("media");
assert.equal(glance(), "media");
"""
        subprocess.run(["node", "-e", script], check=True)



class CameraEffectsRemovalTests(unittest.TestCase):
    def test_effects_only_files_removed(self):
        for name in ("services/CameraService.qml", "scripts/camera.py",
                     "bar/island/CameraPanel.qml"):
            self.assertFalse((SHELL / name).exists(), name)
        for name in ("sample.jpg", "sample-mask.png"):
            self.assertFalse((HOME / ".local/share/impasto/camera" / name).exists())

    def test_no_effects_runtime_references_except_retired_shortcut(self):
        pattern = re.compile(r"CameraService|CameraPanel|camera\.py|cameraEnabled|cameraEffect|"
                             r"cameraReactions|quickshell:camera|mediapipe|v4l2loopback|"
                             r"virtual camera|camera effects|IMPASTO_CAMERA", re.I)
        guard = ('return ["Shell · Open the screen time", "Shell · Open the virtual machines", '
                 '"Shell · Open the development servers", "Shell · Open the camera effects", "Shell · Show or hide the on-screen keyboard", "Shell · Open the games", "Shell · Open the pet", "Shell · Open the notes", "Shell · Open the task board", "Shell · Hide or show the desktop widgets", "Shell · Arrange the desktop widgets"].includes(description)')
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}
                                   and p.name not in {"qmldir", "impasto", "_impasto"}):
                continue
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line):
                    self.assertEqual(p, SHELL / "services/ShortcutService.qml")
                    self.assertEqual(line.strip(), guard)

    def test_installer_no_longer_provisions_effects_but_keeps_face(self):
        setup = (IMPASTO / "setup").read_text()
        self.assertNotRegex(setup, r"verb_camera|colour_camera|mediapipe|v4l2loopback|CAMERA_MODELS|CAMERA_FILES")
        self.assertIn("applied face || soft face verb_face", setup)
        self.assertIn("face)      verb_face ;;", setup)
        self.assertIn("howdy-next", setup)
        self.assertIn("ir_camera()", setup)
        self.assertIn("verb_face()", setup)
        for name in ("pacman.txt", "aur.txt"):
            self.assertNotRegex((IMPASTO / "packages" / name).read_text(), r"mediapipe|v4l2loopback")
        packages = (IMPASTO / "packages/pacman.txt").read_text()
        for package in ("v4l-utils",):
            self.assertRegex(packages, rf"(?m)^{package}\s")

    def test_face_password_privacy_and_camera_capture_routes_preserved(self):
        lock = (SHELL / "services/LockService.qml").read_text()
        self.assertIn("readonly property PamContext pam: PamContext", lock)
        self.assertIn("readonly property PamContext face: PamContext", lock)
        self.assertIn("pam.respond(password)", lock)
        self.assertTrue((IMPASTO / "system/etc/pam.d/impasto-face").is_file())
        self.assertIn("pam_howdy.so", (SHELL / "services/FaceService.qml").read_text())
        privacy = (SHELL / "services/PrivacyService.qml").read_text()
        self.assertIn("cameraHolders.length > 0", privacy)
        self.assertIn("root.microphone || root.cameraOn || root.screen", privacy)
        self.assertIn('root.door(id) !== null', (SHELL / "services/ControlsService.qml").read_text())
        self.assertNotIn('"camera"', (SHELL / "Commands.qml").read_text())
        self.assertTrue((SHELL / "services/CaptureService.qml").is_file())
        self.assertTrue((SHELL / "services/RecorderService.qml").is_file())

    def test_privacy_reports_independent_camera_processes_without_real_devices(self):
        namespace = {"__name__": "privacy_test"}
        exec(compile((SHELL / "scripts/privacy.py").read_text(), "privacy.py", "exec"), namespace)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for pid, name, cmd, device in (
                ("1", "browser", b"browser", "/dev/video0"),
                ("2", "python", b"python independent_camera.py", "/dev/video0"),
                ("3", "wireplumber", b"wireplumber", "/dev/video0"),
                ("4", "unrelated", b"unrelated", "/dev/video1"),
            ):
                proc = root / pid
                (proc / "fd").mkdir(parents=True)
                (proc / "fd/3").symlink_to(device)
                (proc / "comm").write_text(name)
                (proc / "cmdline").write_bytes(cmd)
            with patch.object(namespace["glob"], "glob", return_value=[str(x / "fd") for x in root.iterdir()]):
                self.assertEqual(namespace["holders"]({"/dev/video0"}), ["browser", "pipewire", "python"])



class OnScreenKeyboardRemovalTests(unittest.TestCase):
    def test_osk_files_and_exclusive_provisioning_removed(self):
        for path in (SHELL / "osk/Osk.qml", SHELL / "osk/OskKey.qml",
                     SHELL / "services/OskService.qml",
                     IMPASTO / "system/etc/modules-load.d/impasto-uinput.conf",
                     IMPASTO / "system/etc/udev/rules.d/70-impasto-uinput.rules"):
            self.assertFalse(path.exists(), path)
        for name in ("packages/pacman.txt", "packages/aur.txt", "setup"):
            self.assertNotRegex((IMPASTO / name).read_text(), r"ydotool|uinput")

    def test_no_osk_runtime_references_except_retired_shortcut(self):
        pattern = re.compile(r"\bosk\b|OskService|OskKey|osk(?:FnKey|Gap|Padding|Button)|"
                             r"ydotool|uinput|on.screen keyboard|keysym_names|keysym_char|"
                             r'compile-keymap|action == "keymap"', re.I)
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}
                                   and p.name not in {"qmldir", "impasto", "_impasto"}):
                continue
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line):
                    self.assertEqual(p, SHELL / "services/ShortcutService.qml")
                    self.assertTrue(line.strip().startswith('return ["Shell · Open the screen time"'))
                    self.assertTrue(line.strip().endswith(
                        '"Shell · Show or hide the on-screen keyboard", "Shell · Open the games", "Shell · Open the pet", "Shell · Open the notes", "Shell · Open the task board", "Shell · Hide or show the desktop widgets", "Shell · Arrange the desktop widgets"].includes(description)'))

    def test_physical_keyboard_layouts_gestures_and_shortcuts_remain(self):
        inputs = (HOME / ".config/hypr/modules/input.lua").read_text()
        for fragment in ("kb_layout", "kb_options", "repeat_rate", "touchpad", "hl.gesture("):
            self.assertIn(fragment, inputs)
        section = (SHELL / "settings/InputSection.qml").read_text()
        for fragment in ("LayoutPicker {", "input:kb_layout", "input:kb_options",
                         "input:repeat_rate", 'root.tab === "pointer"'):
            self.assertIn(fragment, section)
        for name in ("services/KeyboardService.qml", "services/LockService.qml",
                     "services/CompositorService.qml"):
            self.assertTrue((SHELL / name).is_file())
        bindings = (HOME / ".config/hypr/modules/keybinds.lua").read_text()
        self.assertIn('description = "Applications · Open a terminal"', bindings)
        self.assertIn("hl.bind(chosen, action, options)", bindings)

    def test_layout_listing_still_works_with_xkb_rules(self):
        namespace = {"__name__": "compositor_test"}
        exec(compile((SHELL / "scripts/compositor.py").read_text(), "compositor.py", "exec"), namespace)
        with tempfile.TemporaryDirectory() as tmp:
            rules = Path(tmp) / "evdev.lst"
            rules.write_text("! model\n  pc105  Generic\n! layout\n  us  English (US)\n"
                             "  gb  English (UK)\n! variant\n  dvorak  us: Dvorak\n")
            namespace["XKB_RULES"] = (str(rules),)
            self.assertEqual(namespace["layouts"](), [
                {"id": "us", "label": "English (US)"},
                {"id": "gb", "label": "English (UK)"},
            ])

    @unittest.skipUnless(shutil.which("node"), "optional Node.js for exercising QML JavaScript")
    def test_old_osk_shortcut_ignored_and_other_bindings_exported(self):
        source = (SHELL / "services/ShortcutService.qml").read_text()
        retired = re.search(r"    function retired\(description: string\): bool \{.*?^    \}",
                            source, re.M | re.S).group()
        keys_text = re.search(r"readonly property string keysText: (\{.*?^    \})",
                              source, re.M | re.S).group(1)
        script = retired.replace("description: string): bool", "description)") + """
const assert = require("node:assert/strict");
const old = "Shell · Show or hide the on-screen keyboard";
const other = "Applications · Open a terminal";
const root = {retired, keys: {[old]: "SUPER + K", [other]: "SUPER + RETURN"},
              flat: s => String(s), keysHeader: ""};
assert.equal(retired(old), true);
assert.equal(retired(other), false);
const exportKeys = () => """ + keys_text + """;
assert.equal(exportKeys(), other + "\\tSUPER + RETURN\\n");
"""
        subprocess.run(["node", "-e", script], check=True)



class AnimatedWallpaperRemovalTests(unittest.TestCase):
    def setUp(self):
        script = SHELL / "scripts/theme_manager.py"
        self.backend = {"__name__": "wallpaper_test"}
        with patch.object(sys, "path", [str(script.parent)] + sys.path):
            exec(compile(script.read_text(), str(script), "exec"), self.backend)
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        self.wallpapers = root / "wallpapers"
        self.wallpapers.mkdir()
        self.state_dir = root / "state"
        self.state_dir.mkdir()
        self.state_file = self.state_dir / "state.json"
        self.link = self.state_dir / "current-wallpaper"
        self.colors = self.state_dir / "dynamic-colors.json"
        self.backend.update(WALLPAPERS_DIR=str(self.wallpapers),
                            STATE_DIR=str(self.state_dir), STATE_FILE=str(self.state_file),
                            CURRENT_WALLPAPER_LINK=str(self.link), DYNAMIC_COLORS_FILE=str(self.colors))
        self.picture = self.wallpapers / "still.JPEG"
        self.picture.write_bytes(b"image fixture")
        self.video = self.wallpapers / "video.mp4"
        self.video.write_bytes(b"video fixture")

    def test_static_collection_filters_videos_without_reading_or_deleting_them(self):
        folder = self.wallpapers / "nature"
        folder.mkdir()
        other = folder / "snow.webp"
        other.write_bytes(b"still fixture")
        gif = folder / "animated.gif"
        gif.write_bytes(b"gif fixture")
        with patch.object(subprocess, "run", side_effect=AssertionError("no decoding on scan")):
            items = self.backend["list_wallpapers"]()
        self.assertEqual({item["path"] for item in items}, {str(self.picture), str(other)})
        self.assertEqual(next(item["folder"] for item in items if item["path"] == str(other)), "nature")
        self.assertEqual(self.video.read_bytes(), b"video fixture")
        self.assertEqual(gif.read_bytes(), b"gif fixture")

    def test_legacy_state_uses_cached_still_or_static_fallback_without_writes(self):
        poster = self.state_dir / "still.png"
        poster.write_bytes(b"cached still")
        legacy = {"currentMotion": str(self.video), "currentWallpaper": str(poster),
                  "activeTheme": "adaptive", "other": "preserve"}
        self.state_file.write_text(json.dumps(legacy))
        with patch.object(subprocess, "run", side_effect=AssertionError("no playback")):
            self.assertEqual(self.backend["get_current_wallpaper"](), str(poster))
            poster.unlink()
            self.assertEqual(self.backend["get_current_wallpaper"](), str(self.picture))
            state = self.backend["load_state"]()
        self.assertNotIn("currentMotion", state)
        self.assertEqual(state["other"], "preserve")
        self.assertEqual(json.loads(self.state_file.read_text()), legacy)
        self.assertTrue(self.video.is_file())

    def test_video_rejected_and_static_transition_palette_and_link_preserved(self):
        legacy = {"currentMotion": str(self.video), "activeTheme": "adaptive", "other": 42}
        self.state_file.write_text(json.dumps(legacy))
        with patch.object(subprocess, "run", side_effect=AssertionError("no playback")),                 patch.object(sys, "stderr", __import__("io").StringIO()):
            self.assertFalse(self.backend["set_wallpaper"](str(self.video)))
        self.assertEqual(json.loads(self.state_file.read_text()), legacy)
        with patch.object(shutil, "which", return_value="/mock/awww"),                 patch.object(subprocess, "run", return_value=subprocess.CompletedProcess([], 0, b"", b"")) as run,                 patch.dict(self.backend, {"sample_colors": lambda _: ["#93C64E"]}):
            self.assertTrue(self.backend["set_wallpaper"](str(self.picture), "wave"))
        run.assert_called_once_with(["awww", "img", str(self.picture), "--transition-type",
                                     "wave", "--transition-duration", "1"],
                                    capture_output=True, timeout=15)
        self.assertEqual(self.link.resolve(), self.picture)
        self.assertEqual(json.loads(self.colors.read_text())["accent"], "#93C64E")
        self.assertEqual(json.loads(self.state_file.read_text()),
                         {"activeTheme": "adaptive", "currentWallpaper": str(self.picture), "other": 42})

    def test_restore_paints_only_blank_outputs_and_never_starts_playback(self):
        self.state_file.write_text(json.dumps({"currentMotion": str(self.video),
                                                "currentWallpaper": str(self.picture)}))
        query = f": eDP-1: 1920x1080, image: {self.picture}\n: DP-1: 1920x1080, no image\n"
        with patch.object(shutil, "which", return_value="/mock/awww"),                 patch.object(subprocess, "run", side_effect=[
                    subprocess.CompletedProcess([], 0, query, ""),
                    subprocess.CompletedProcess([], 0, b"", b"")]) as run:
            self.assertEqual(self.backend["restore_wallpaper"](), 0)
        self.assertEqual([call.args[0] for call in run.call_args_list], [
            ["awww", "query"],
            ["awww", "img", str(self.picture), "--transition-type", "none", "--outputs", "DP-1"],
        ])
        self.assertEqual(self.link.resolve(), self.picture)

    def test_playback_references_removed_and_static_ui_media_and_theme_routes_remain(self):
        pattern = re.compile(r"mpvpaper|list-animated|poster_of|start_motion|stop_motion|"
                             r"motion_running|currentMotion|QtMultimedia|WallpaperService\.animated|"
                             r"animatedProcess|MediaPlayer\.Infinite|VideoOutput", re.I)
        for p in HOME.rglob("*"):
            if not p.is_file() or p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}:
                continue
            for line in p.read_text(encoding="utf-8").splitlines():
                if pattern.search(line):
                    self.assertEqual(p, SHELL / "scripts/theme_manager.py")
                    self.assertEqual(line.strip(), 'retired = state.pop("currentMotion", "")')
        packages = (IMPASTO / "packages/pacman.txt").read_text()
        for name in ("awww", "mpv", "ffmpeg", "ffmpegthumbnailer"):
            if name == "awww":
                self.assertRegex(packages + (IMPASTO / "packages/aur.txt").read_text(), r"(?m)^awww\s")
            else:
                self.assertRegex(packages, rf"(?m)^{name}\s")
        self.assertNotRegex(packages, r"(?m)^qt6-multimedia(?:-ffmpeg)?\s")
        self.assertNotIn("mpvpaper", (IMPASTO / "packages/aur.txt").read_text())
        panel = (SHELL / "bar/island/AppearancePanel.qml").read_text()
        for fragment in ("ThemeService.setTheme(", "WallpaperService.apply(", "Image.PreserveAspectCrop",
                         "WallpaperService.favourites", "WallpaperService.collection"):
            self.assertIn(fragment, panel)
        self.assertIn("ThemeService.reloadAdaptiveColors()", (SHELL / "shell.qml").read_text())
        self.assertIn("WallpaperService.supports(path)", (SHELL / "services/ProfileService.qml").read_text())
        commands = (SHELL / "Commands.qml").read_text()
        self.assertIn("WallpaperService.wallpapers.map(entry => entry.path)", commands)
        self.assertIn("WallpaperService.supports(path)", commands)
        menu = (HOME / ".local/share/nautilus-python/extensions/impasto.py").read_text()
        self.assertIn('get_mime_type().startswith("image/")', menu)
        self.assertNotIn('"video/"', menu)



class DesktopWidgetRemovalTests(unittest.TestCase):
    def test_no_desktop_widget_or_wallpaper_spectrum_renderer(self):
        self.assertFalse(any((SHELL / "desktop/faces").rglob("*.qml")))
        for name in ("EdgeSpectrum.qml", "SpectrumBars.qml", "spectrum.frag",
                     "spectrum.frag.qsb", "ThemeSwatch.qml", "Picker.qml",
                     "Face.qml", "Inspector.qml", "Tray.qml", "Widget.qml"):
            self.assertFalse((SHELL / "desktop" / name).exists(), name)
        desktop = (SHELL / "services/DesktopService.qml").read_text()
        self.assertNotRegex(desktop, r"function (?:normalise|addSpectrum|setSpectrum|spectrumToEdge|spectrumToGrid)")
        self.assertIn("function urlOf(", desktop)

    def test_saved_desktop_rows_inert_and_preserved(self):
        settings = (SHELL / "services/SettingsService.qml").read_text()
        self.assertIn("property var desktopWidgets: []", settings)
        self.assertNotIn("alias desktopWidgets", settings)
        for p in SHELL.rglob("*.qml"):
            if p != SHELL / "services/SettingsService.qml":
                self.assertNotIn("SettingsService.desktopWidgets", p.read_text(), str(p))

    def test_dock_spectrum_uses_shared_cava_only_when_visible_and_playing(self):
        dock = (SHELL / "dock/Dock.qml").read_text()
        service = (SHELL / "services/DockService.qml").read_text()
        spectrum = (SHELL / "dock/DockSpectrum.qml").read_text()
        self.assertIn("MediaService.playing && !SettingsService.gameMode", service)
        self.assertIn("active: DockService.spectrumShown && root.visible && root.out", dock)
        self.assertIn("sourceComponent: DockSpectrum { vertical: root.vertical }", dock)
        self.assertIn("shelf.width - Theme.dockPadding - width", dock)
        self.assertIn("shelf.height - Theme.dockPadding - height", dock)
        self.assertIn("root.appsLength", service)
        self.assertIn("Theme.dockGap + root.spectrumLength", service)
        self.assertIn("Component.onCompleted: CavaService.subscribe()", spectrum)
        self.assertIn("Component.onDestruction: CavaService.release()", spectrum)
        self.assertIn("readonly property int count: 16", spectrum)
        self.assertIn("color: Theme.accent", spectrum)
        self.assertIn("y: (bars.height - height) / 2", spectrum)
        self.assertNotIn("Process {", spectrum)
        self.assertTrue((SHELL / "components/Spectrum.qml").is_file())

    def test_other_features_still_accessible_independently_and_note_data_preserved(self):
        island = (SHELL / "bar/widgets/DynamicIsland.qml").read_text()
        self.assertNotIn("BoardPanel {", island)
        self.assertFalse((SHELL / "bar/island/BoardPanel.qml").exists())
        for name in ("TasksService",
                     "StatsService", "AgendaService", "TimerService", "LyricsService", "CavaService"):
            self.assertTrue((SHELL / "services" / (name + ".qml")).is_file(), name)
        self.assertTrue((SHELL / "bar/island/LyricsDetail.qml").is_file())
        self.assertTrue((SHELL / "bar/island/MediaPanel.qml").is_file())
        self.assertIn("DesktopService.urlOf", (SHELL / "services/LockService.qml").read_text())
        self.assertIn("DesktopService.urlOf", (SHELL / "services/RecorderService.qml").read_text())



class ArcadeRemovalTests(unittest.TestCase):
    def test_arcade_files_and_runtime_references_removed(self):
        for name in ("services/GamesService.qml", "bar/island/GamesPanel.qml",
                     "bar/modules/GamesModule.qml", "bar/island/controls/GamesBlock.qml"):
            self.assertFalse((SHELL / name).exists(), name)
        self.assertFalse(any((SHELL / "bar/island/games").glob("*.qml")))
        pattern = re.compile(r"GamesService|GamesPanel|GamesModule|GamesBlock|GameBoard|"
                             r"gamesPanel|gamesModule|gamesBlock|\bgames\b|\barcade\b", re.I)
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}
                                   and p.name not in {"qmldir", "impasto", "_impasto"}):
                continue
            for line in p.read_text(encoding="utf-8").splitlines():
                if not pattern.search(line):
                    continue
                if p == SHELL / "services/SettingsService.qml":
                    self.assertIn('"weather", "games", "pet", "notes"].includes(entry.id)', line)
                elif p == SHELL / "services/ShortcutService.qml":
                    self.assertTrue(line.strip().startswith('return ["Shell · Open the screen time"'))
                    self.assertTrue(line.strip().endswith('"Shell · Open the games", "Shell · Open the pet", "Shell · Open the notes", "Shell · Open the task board", "Shell · Hide or show the desktop widgets", "Shell · Arrange the desktop widgets"].includes(description)'))
                else:
                    self.fail(f"Unexpected arcade reference: {p}: {line}")

    def test_performance_mode_and_independent_gaming_routes_remain(self):
        settings = (SHELL / "services/SettingsService.qml").read_text()
        self.assertIn("property bool gameMode: false", settings)
        self.assertIn("readonly property alias gameMode: config.gameMode", settings)
        controls = (SHELL / "services/ControlsService.qml").read_text()
        self.assertIn('key: "game";', controls)
        self.assertIn('SettingsService.set("gameMode", !SettingsService.gameMode)', controls)
        commands = (SHELL / "Commands.qml").read_text()
        self.assertIn('target: "game"', commands)
        self.assertIn('SettingsService.set("gameMode", on)', commands)
        shell = (SHELL / "shell.qml").read_text()
        self.assertIn('name: "game"', shell)
        self.assertIn('SettingsService.set("gameMode", on)', shell)
        bindings = (HOME / ".config/hypr/modules/keybinds.lua").read_text()
        self.assertIn('quickshell:game"', bindings)
        self.assertIn("hl.dsp.window.fullscreen", bindings)
        self.assertIn("SettingsService.gameMode", (SHELL / "services/CompositorService.qml").read_text())
        for name in ("dock/Dock.qml", "dock/DockSpectrum.qml", "services/LauncherService.qml",
                     "services/CavaService.qml"):
            self.assertTrue((SHELL / name).is_file(), name)
        self.assertFalse((SHELL / "bar/island/BoardPanel.qml").exists())
        repo = IMPASTO.parents[1]
        for app in ("gamemode", "steam"):
            self.assertTrue((repo / "apps" / app / "module.toml").is_file(), app)

    def test_bundled_profiles_do_not_bind_arcade_shortcut(self):
        for p in (HOME / ".local/share/impasto/profiles").glob("*.json"):
            profile = json.loads(p.read_text())
            self.assertNotIn("Shell · Open the games", profile["settings"]["keys"])
            self.assertIn("Shell · Turn game mode on or off", profile["settings"]["keys"])

    @unittest.skipUnless(shutil.which("node"), "optional Node.js for exercising QML JavaScript")
    def test_saved_arcade_layout_and_shortcut_filtered_but_game_mode_survives(self):
        controls = (SHELL / "services/ControlsService.qml").read_text()
        settings = (SHELL / "services/SettingsService.qml").read_text()
        shortcut = (SHELL / "services/ShortcutService.qml").read_text()
        catalogue = re.search(r"readonly property var catalogue: (\[.*?^    \])",
                              controls, re.M | re.S).group(1)
        doors = re.search(r"readonly property var doors: (\[.*?^    \])",
                          controls, re.M | re.S).group(1)
        normalise = re.search(r"    function normalise\(list: var\): var \{.*?^    \}",
                              controls, re.M | re.S).group().replace("list: var): var", "list)")
        door_keys = re.search(r"    function doorKeysOf\(key: string\): var \{.*?^    \}",
                             controls, re.M | re.S).group().replace("key: string): var", "key)")
        bar = re.search(r"    function barItems\(side: string\): var \{.*?^    \}",
                        settings, re.M | re.S).group().replace("side: string): var", "side)")
        retired = re.search(r"    function retired\(description: string\): bool \{.*?^    \}",
                            shortcut, re.M | re.S).group().replace("description: string): bool", "description)")
        script = normalise + "\n" + door_keys + "\n" + bar + "\n" + retired + """
const assert = require("node:assert/strict");
const Tr = {t: s => s};
const catalogue = """ + catalogue + """;
const doors = """ + doors + """;
const root = {entry: id => catalogue.find(x => x.id === id) ?? null,
              door: id => doors.find(x => x.id === id) ?? null,
              entryOf: () => ({doors:["games","pet","notes","board"]}),
              stored: x => Array.isArray(x), barDefaults: {}};
const config = {barLeft:["games",{id:"pet",shape:"ring"},{id:"notes",shape:"ring"}, "volume"]};
const note = {id:"tasks",key:"task",col:1,row:2,size:"2x2"};
assert.deepEqual(normalise([{id:"games",col:0,row:0},{id:"pet",col:2,row:2},note]), [note]);
assert.deepEqual(doorKeysOf("shortcut"), []);
assert.deepEqual(barItems("left").map(x => x.id), ["volume"]);
assert.equal(retired("Shell · Open the games"), true);
assert.equal(retired("Shell · Open the pet"), true);
assert.equal(retired("Shell · Open the notes"), true);
assert.equal(retired("Shell · Turn game mode on or off"), false);
"""
        subprocess.run(["node", "-e", script], check=True)


class VirtualPetRemovalTests(unittest.TestCase):
    def test_pet_files_and_runtime_references_removed(self):
        for name in ("services/PetService.qml", "bar/island/PetPanel.qml",
                     "bar/modules/PetModule.qml", "bar/island/controls/PetBlock.qml",
                     "components/PetFace.qml", "components/PetFamily.qml", "components/PetShelf.qml"):
            self.assertFalse((SHELL / name).exists(), name)
        self.assertFalse(any((SHELL / "components/pets").glob("*.qml")))
        pattern = re.compile(r"\bpet\b|\bPet[A-Z]\w*|\bpet[A-Z]\w*")
        for p in HOME.rglob("*"):
            if not p.is_file() or (p.suffix not in {".qml", ".py", ".lua", ".json", ".js"}
                                   and p.name not in {"qmldir", "impasto", "_impasto"}):
                continue
            for line in p.read_text(encoding="utf-8").splitlines():
                if not pattern.search(line):
                    continue
                if p == SHELL / "services/SettingsService.qml":
                    self.assertTrue('"games", "pet", "notes"].includes(entry.id)' in line
                                    or line.strip() == 'property string petStyle: "creature"'
                                    or line.strip().startswith("// Legacy pet appearance preference;"), line)
                elif p == SHELL / "services/ShortcutService.qml":
                    self.assertTrue(line.strip().endswith('"Shell · Open the pet", "Shell · Open the notes", "Shell · Open the task board", "Shell · Hide or show the desktop widgets", "Shell · Arrange the desktop widgets"].includes(description)'))
                elif p == SHELL / "services/ProfileService.qml":
                    self.assertEqual(line.strip(), "// user data (notes, tasks, clipboard, pet).")
                else:
                    self.fail(f"Unexpected pet reference: {p}: {line}")

    def test_bundled_profiles_remove_only_pet_routes(self):
        for p in (HOME / ".local/share/impasto/profiles").glob("*.json"):
            settings = json.loads(p.read_text())["settings"]
            self.assertNotIn("Shell · Open the pet", settings["keys"])
            for name in ("barLeft", "barRight", "desktopWidgets", "centreBlocks"):
                for item in settings.get(name) or []:
                    self.assertNotEqual(item.get("id") if isinstance(item, dict) else item, "pet")
            for key in ("Shell · Open the task board",
                        "Shell · Turn game mode on or off"):
                self.assertIn(key, settings["keys"])

    def test_pet_data_unmanaged_and_appearance_preference_inert(self):
        settings = (SHELL / "services/SettingsService.qml").read_text()
        self.assertIn('property string petStyle: "creature"', settings)
        self.assertNotIn("alias petStyle", settings)
        for p in IMPASTO.rglob("*"):
            if p.is_file() and (p.suffix in {".qml", ".py", ".sh", ".lua", ".json"}
                                or p.name == "setup"):
                self.assertNotIn("pet.json", p.read_text(encoding="utf-8"), str(p))
        profile = (SHELL / "services/ProfileService.qml").read_text()
        self.assertIn("// user data (notes, tasks, clipboard, pet).", profile)
        self.assertNotIn("function withRetiredRows(", (SHELL / "services/DesktopService.qml").read_text())

    def test_retained_dock_notifications_media_and_note_routes(self):
        island = (SHELL / "bar/widgets/DynamicIsland.qml").read_text()
        for name in ("BoardPanel", "MediaPanel"):
            self.assertIn(name + " {", island)
        for name in ("services/TasksService.qml", "dock/Dock.qml",
                     "dock/DockSpectrum.qml", "services/MediaService.qml",
                     "services/NotificationService.qml", "services/CavaService.qml",
                     "components/Spectrum.qml", "services/CompositorService.qml",
                     "services/LauncherService.qml", "theme/Theme.qml"):
            self.assertTrue((SHELL / name).is_file(), name)
        chip = (SHELL / "bar/modules/ChipFace.qml").read_text()
        self.assertIn("ModuleService.glyphOf(root.moduleId)", chip)
        self.assertIn("Behavior on color", chip)
        self.assertIn("sourceComponent: Module {", chip)


class NotesRemovalTests(unittest.TestCase):
    def test_note_only_sources_and_public_routes_removed(self):
        for name in ("services/NotesService.qml", "services/DeckService.qml",
                     "bar/island/NotesPanel.qml", "bar/modules/NotesModule.qml",
                     "components/Sticky.qml", "deck/Deck.qml", "settings/WidgetsSection.qml",
                     "desktop/Face.qml", "desktop/Inspector.qml", "desktop/Tray.qml",
                     "desktop/Widget.qml", "desktop/faces/NoteFace.qml"):
            self.assertFalse((SHELL / name).exists(), name)
        pattern = re.compile(r"\b(?:NotesService|DeckService|NotesPanel|NotesModule|NoteFace|notesBlock|notesPanel|notesModule|widgetsPage|decksExist)\b|DesktopService\.editing")
        for p in SHELL.rglob("*.qml"):
            self.assertNotRegex(p.read_text(), pattern, str(p))
        cli = HOME / ".local/bin/impasto"
        help_text = subprocess.check_output([sys.executable, str(cli), "help"], text=True)
        complete = subprocess.check_output([sys.executable, str(cli), "complete"], text=True).splitlines()
        self.assertNotIn("note", complete)
        self.assertNotIn("widgets", complete)
        self.assertIn("task", complete)
        self.assertIn("--notes", help_text)
        self.assertNotIn("impasto note add", help_text)

    def test_saved_note_data_and_layout_preferences_remain_unmanaged(self):
        settings = (SHELL / "services/SettingsService.qml").read_text()
        for value in ("property var desktopWidgets: []", "property bool notesHandwriting: true",
                      "property bool deckOnEmpty: false", "property bool desktopHidden: false"):
            self.assertIn(value, settings)
        for p in IMPASTO.rglob("*"):
            if p.is_file() and (p.suffix in {".qml", ".py", ".sh", ".lua", ".json"} or p.name == "setup"):
                self.assertNotIn("notes.json", p.read_text(encoding="utf-8"), str(p))
        for p in (HOME / ".local/share/impasto/profiles").glob("*.json"):
            cfg = json.loads(p.read_text())["settings"]
            for key in ("Shell · Open the notes", "Shell · Open the task board", "Shell · Hide or show the desktop widgets",
                        "Shell · Arrange the desktop widgets"):
                self.assertNotIn(key, cfg["keys"])
            self.assertIn("Shell · Open the task board", cfg["keys"])
            for key in ("desktopWidgets", "centreBlocks", "barLeft", "barRight"):
                self.assertNotIn("notes", [v.get("id") if isinstance(v, dict) else v
                                          for v in cfg.get(key) or []])

    @unittest.skipUnless(shutil.which("node"), "optional Node.js for executing QML JavaScript")
    def test_kanban_helpers_and_wallpaper_path_utility(self):
        task = (SHELL / "services/TasksService.qml").read_text()
        desktop = (SHELL / "services/DesktopService.qml").read_text()
        helpers = []
        for source, name, signature, plain in (
            (task, "firstLine", "text: string): string", "text)"),
            (task, "ageOf", "when: real): string", "when)"),
            (desktop, "urlOf", "path: string): string", "path)"),
        ):
            helpers.append(re.search(r"    function " + name + r"\(.*?^    \}",
                                     source, re.M | re.S).group().replace(signature, plain))
        subprocess.run(["node", "-e", "\n".join(helpers) + """
const assert = require("node:assert/strict");
const Tr = {t: s => s, date: (date, format) => format};
const now = Date.now();
assert.equal(firstLine(" \\n  task details \\n second line"), "task details");
assert.equal(firstLine(" \\n  "), "");
assert.equal(ageOf(now - 1000), "just now");
assert.equal(ageOf(now - 3600000), "1 h");
assert.equal(ageOf(now - 8 * 86400000), "d MMM");
assert.equal(urlOf("/home/a b/#x.png"), "file:///home/a%20b/%23x.png");
"""], check=True)

    def test_task_data_calendar_clipboard_and_wallpaper_routes_survive_without_board(self):
        self.assertFalse((SHELL / "bar/island/BoardPanel.qml").exists())
        island = (SHELL / "bar/widgets/DynamicIsland.qml").read_text()
        self.assertNotIn("board:", island)
        self.assertNotIn('requestPanel("board")', island)
        commands = (SHELL / "Commands.qml").read_text()
        self.assertIn('target: "task"', commands)
        self.assertIn("notes: task.body", commands)
        self.assertNotIn('target: "note"', commands)
        self.assertNotIn('target: "widgets"', commands)
        menu = (SHELL / "desktop/Desktop.qml").read_text()
        for route in ('ModuleService.requestPanel("appearance")', 'ModuleService.requestPanel("palette")',
                      "DesktopService.settingsRequested()", "WlrLayer.Bottom", "WlrLayer.Top",
                      "DesktopService.closeMenu()", "PopMenu {"):
            self.assertIn(route, menu)
        calendar = (SHELL / "bar/island/controls/CalendarCard.qml").read_text()
        self.assertIn("AgendaService.subscribe()", calendar)
        self.assertIn("AgendaService.on(", calendar)
        self.assertIn("TasksService.on(", calendar)
        self.assertNotIn('panelRequested("board")', calendar)
        self.assertTrue((SHELL / "services/TimerService.qml").is_file())
        self.assertTrue((SHELL / "services/TasksService.qml").is_file())
        self.assertIn("tasks.json", (SHELL / "services/TasksService.qml").read_text())
        for name in ("services/ClipboardService.qml", "services/AgendaService.qml",
                     "bar/island/controls/CalendarCard.qml",
                     "services/TasksService.qml", "components/EditTray.qml",
                     "components/PopMenu.qml", "dock/DockSpectrum.qml"):
            self.assertTrue((SHELL / name).is_file(), name)


if __name__ == "__main__":
    unittest.main()
