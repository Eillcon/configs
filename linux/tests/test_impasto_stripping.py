"""Static regression gates for individually approved Impasto removals.

These tests read sources only; they do not deploy or execute the shell.
"""
import ast
import json
import re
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
                'if (!kept || !kept.id || kept.id === "screentime")',
            },
            "services/ShortcutService.qml": {
                'if (description === "" || description === "Shell · Open the screen time" || seen[description])',
                'if (description !== "Shell · Open the screen time" && typeof kept[description] === "string")',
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
        self.assertIn('kept.id === "screentime"', (SHELL / "services/DesktopService.qml").read_text())
        text = (SHELL / "services/ShortcutService.qml").read_text()
        self.assertIn('description === "Shell · Open the screen time"', text)
        self.assertIn('description !== "Shell · Open the screen time"', text)

    def test_qmldir_targets_exist(self):
        for line in (SHELL / "qmldir").read_text().splitlines():
            fields = line.split()
            if fields and fields[-1].endswith(".qml"):
                self.assertTrue((SHELL / fields[-1]).is_file(), line)

    def test_retained_and_unapproved_services_present(self):
        for name in ("StatsService", "AgendaService", "TimerService", "VmService",
                     "CameraService", "MediaService", "LyricsService", "CavaService",
                     "FaceService", "LauncherService", "NotificationService", "ClipboardService"):
            self.assertTrue((SHELL / "services" / (name + ".qml")).is_file(), name)
        self.assertIn("void StatsService.ready", (SHELL / "shell.qml").read_text())

    def test_python_and_json_sources_parse(self):
        for p in HOME.rglob("*.py"):
            ast.parse(p.read_text(encoding="utf-8"), filename=str(p))
        for p in HOME.rglob("*.json"):
            json.loads(p.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
