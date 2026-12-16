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
    def test_annotation_geometry(self):
        op={"kind":"redact","a":[0.1,0.2],"b":[0.5,0.5],"weight":3}
        result=d.annotation_command(100,100,[op])
        self.assertIn("rectangle 10,20 50,50",result)
        self.assertIn("#000000",result)
        with self.assertRaises(ValueError):
            d.annotation_command(100,100,[dict(op,a=[-1,0])])
        with self.assertRaises(ValueError):
            d.annotation_command(100,100,[dict(op,kind="text",text="@file")])
    def test_workspace_assignment_plan(self):
        saved=[{"appid":"editor","monitor":"Virtual-1","tags":[2]}]
        clients=[{"id":8,"appid":"editor","monitor":"Virtual-1","tags":[1]}]
        self.assertEqual(d.assignment_plan(saved,clients), ([(8,2,"editor")],[]))
        self.assertEqual(d.assignment_plan(saved,clients+clients)[0],[])
        self.assertEqual(d.assignment_plan(saved,[dict(clients[0],monitor="other")])[0],[])
    def test_layout_order(self):
        self.assertEqual(d.validate_layout_order(["grid","tile"]),["grid","tile"])
        for invalid in ([],["tile","tile"],["unknown"],["grid",1], "grid"):
            with self.assertRaises(ValueError): d.validate_layout_order(invalid)
    def test_custom_workspace_count(self):
        saved=[{"appid":"editor","monitor":"Virtual-1","tags":[10]}]
        clients=[{"id":8,"appid":"editor","monitor":"Virtual-1","tags":[1]}]
        self.assertEqual(d.assignment_plan(saved,clients,{1,10}), ([(8,10,"editor")],[]))
        self.assertEqual(d.assignment_plan(saved,clients,{1,9})[0],[])
        with patch.object(d,"run",return_value='{"all_tags":[{"monitor":"Virtual-1","tags":[{"index":1},{"index":10}]}]}'):
            self.assertEqual(d.available_workspace_indices(),{1,10})
    def test_workspace_monitor_local_tags(self):
        saved=[{"appid":"editor","monitor":"Virtual-1","tags":[10]}]
        clients=[{"id":8,"appid":"editor","monitor":"Virtual-1","tags":[1]}]
        with patch.object(d,"run",return_value='{"all_tags":[{"monitor":"Virtual-1","tags":[{"index":1}]},{"monitor":"Virtual-2","tags":[{"index":10}]}]}'):
            outputs=d.available_workspaces_by_monitor()
        self.assertEqual(outputs,{"Virtual-1":{1},"Virtual-2":{10}})
        self.assertEqual(d.assignment_plan(saved,clients,outputs)[0],[])
        self.assertEqual(d.assignment_plan(saved,clients,{"Virtual-1":{1,10}})[0],[(8,10,"editor")])
        self.assertEqual(d.assignment_plan(saved,clients,{"Virtual-2":{10}})[0],[])
    def test_leader_conflict_expansion(self):
        text="var=system_leader,SUPER+CTRL\nbind=${system_leader},a,spawn,foot\nbind=ctrl+super,A,quit".replace("\\$","$")
        self.assertEqual(d.shortcut_conflicts(text),{"bind:ctrl+super:a":["spawn","quit"]})
        self.assertEqual(d.shortcut_conflicts(text.replace("SUPER+CTRL","ALT")), {})
    def test_conflicts(self):
        self.assertEqual(d.shortcut_conflicts('bind=CTRL+ALT,a,spawn,foot\nbind=alt+ctrl,A,quit'),{'bind:alt+ctrl:a':['spawn','quit']})
    def test_basic_annotation_only(self):
        for kind in ("rect","ellipse","line","pen","highlight","number","blur"):
            with self.assertRaises(ValueError):
                d.annotation_command(100,100,[{"kind":kind,"a":[0,0],"b":[1,1]}])
        for kind in ("arrow","crop","redact","text"):
            self.assertTrue(d.annotation_command(100,100,[{"kind":kind,"a":[0,0],"b":[0.5,0.5],"text":"Test"}]))
    def test_basic_storage(self):
        import shutil
        with patch.object(d.shutil,"disk_usage",return_value=shutil._ntuple_diskusage(2**30,2**29,2**29)):
            rows=d.storage_rows()
            self.assertEqual(len(rows),3)
            self.assertTrue(all("0.5 GiB free" in r["detail"] for r in rows))
    def test_removed_management_actions(self):
        with patch.object(d,"config",return_value={}), patch.object(d,"run") as run:
            for kind in ("package-info","package-search","package-install","package-remove","package-upgrade","storage-scan"):
                with self.assertRaises(ValueError): d.action(kind,[])
            run.assert_not_called()
    def test_global_game_launch(self):
        game={"id":"example","argv":["example-game"],"extraArgs":["obsolete"],"environment":{"OLD":"1"}}
        with patch.object(d,"games",return_value=[game]), patch.object(d,"config",return_value={"gaming":{"gamemode":True}}), patch.object(d,"spawn") as spawn:
            d.action("game",["example"])
            spawn.assert_called_once_with(["gamemoderun","example-game"])
    def test_removed_capture_actions(self):
        with patch.object(d,"config",return_value={}), patch.object(d,"run") as run:
            for kind in ("replay","save"):
                with self.assertRaises(ValueError): d.recording(kind)
            for kind in ("gaming-replay","controller-test","game-settings","game-settings-save"):
                with self.assertRaises(ValueError): d.action(kind,[])
            run.assert_not_called()
    def test_provider_shortcut_no_exec(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp)/"applications"; folder.mkdir()
            (folder/"game.desktop").write_text("[Desktop Entry]\nType=Application\nName=Example\nExec=lutris lutris:rungame/example\n")
            with patch.dict("os.environ",{"XDG_DATA_HOME":tmp}):
                games=d.provider_shortcuts()
                self.assertEqual(games[0]["provider"],"Lutris")
                self.assertEqual(games[0]["argv"],["gio","launch",str(folder/"game.desktop")])
    def test_session_validation(self):
        with patch.object(d,"config",return_value={"profiles":[{"name":"General"},{"name":"Work"}]}):
            result=d.sanitize_session({"baseProfile":"Work","ranks":{"foot":{"count":3,"last":1},"invalid":{"count":-1,"last":1}}})
            self.assertEqual(result,{"baseProfile":"Work","ranks":{"foot":{"count":3,"last":1}}})
            self.assertEqual(d.sanitize_session({"baseProfile":"Deleted"})["baseProfile"],"General")
    def test_png_limits(self):
        import struct
        header=b"\x89PNG\r\n\x1a\n"+struct.pack(">I",13)+b"IHDR"+struct.pack(">II",100,200)+b"\0"*9
        self.assertEqual(d.png_dimensions(header),(100,200))
        with self.assertRaises(ValueError): d.png_dimensions(b"garbage")
    def test_disabled_search(self):
        with patch.object(d,"config",return_value={"search":{"roots":[]}}):
            self.assertEqual(d.files("sample"),[])

if __name__ == "__main__":
    unittest.main()
