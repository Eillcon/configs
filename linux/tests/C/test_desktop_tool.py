import importlib.machinery
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

src = Path(__file__).resolve().parents[2] / "chezmoi/dot_local/bin/executable_desktop-tool"
loader = importlib.machinery.SourceFileLoader("desktop_tool", str(src))
spec = importlib.util.spec_from_loader(loader.name, loader)
d = importlib.util.module_from_spec(spec)
loader.exec_module(d)

class DesktopTests(unittest.TestCase):
    def test_units(self):
        self.assertEqual(d.convert("2 km to m")[0]["copy"], "2000 m")
        self.assertEqual(d.convert("1 kg to m"), [])
        self.assertEqual(d.convert("garbage"), [])
    def test_symbols(self):
        self.assertEqual(d.search("symbol","omega")[0]["copy"],"Ω")
    def test_paths(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            root = base / "projects"
            root.mkdir()
            (root / "sample.py").write_text("x")
            (root / ".ssh").mkdir()
            (root / ".ssh" / "sample-secret").write_text("private")
            with patch.object(d,"config",return_value={"search":{"roots":[str(root)],"excluded":[".ssh"]}}):
                self.assertEqual(len(d.files("sample")),1)
                self.assertEqual(d.rooted(root/"sample.py",[root]),root/"sample.py")
                with self.assertRaises(ValueError): d.rooted(base,[root])
    def test_no_implicit_command(self):
        with patch.object(d,"config",return_value={"commands":[]}):
            with self.assertRaises(ValueError): d.action("command",["not-configured"])
    def test_notification_filter(self):
        opts={"days":7,"maxEntries":2,"excludedApps":["Private"],"excludedPatterns":["password"]}
        items=[{"app":"Private","title":"Hidden","timestamp":999999}, {"app":"App","title":"password","timestamp":999999}, {"app":"App","title":"OK","timestamp":999999}, {"app":"App","title":"Transient","ephemeral":True,"timestamp":999999}]
        self.assertEqual([i["title"] for i in d.filter_notifications(items,opts,now=1000000)],["OK"])
    def test_conflicts(self):
        self.assertEqual(d.shortcut_conflicts('bind=CTRL+ALT,a,spawn,foot\nbind=alt+ctrl,A,quit'),{'bind:alt+ctrl:a':['spawn','quit']})
    def test_disabled_search(self):
        with patch.object(d,"config",return_value={"search":{"roots":[]}}):
            self.assertEqual(d.files("sample"),[])

if __name__ == "__main__":
    unittest.main()
