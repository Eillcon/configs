import tempfile
import unittest
from pathlib import Path
from test_deploy import ROOT
from appearance.generate import RANGES, PANEL_RANGES
from settings.metadata import appearance_metadata
from display_trial import DisplayTrial


class SettingsTests(unittest.TestCase):
    def test_metadata_matches_resolver_ranges(self):
        metadata = appearance_metadata()
        for group, ranges in (("style", RANGES), ("panel", PANEL_RANGES)):
            fields = {x["key"]: x for x in metadata[group]}
            for key, (low, high) in ranges.items():
                self.assertEqual((fields[key]["minimum"], fields[key]["maximum"]), (low, high))
                self.assertEqual(fields[key]["kind"], "integer")
        self.assertTrue(all(x["description"] for group in metadata.values() for x in group))
        style={x["key"]:x for x in metadata["style"]}
        self.assertIn("hyprland",style["windowRadius"]["scopes"])
        self.assertNotIn("panel",style["windowRadius"]["scopes"])
        self.assertIn("panel",style["padding"]["scopes"])
        self.assertIn("island",style["iconTheme"]["scopes"])


class DisplayTrialTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.now = 10
        self.trial = DisplayTrial(Path(temp.name) / "state", clock=lambda: self.now)
        self.live = {"mode": "old"}
        self.persisted = None
        self.armed = None

    def apply(self, value):
        self.live = value

    def persist(self, value):
        self.persisted = value

    def arm(self, token):
        self.assertTrue(self.trial.path.exists())
        self.assertEqual(self.live, {"mode": "old"})
        self.armed = token

    def begin(self):
        return self.trial.begin(self.live, {"mode": "new"}, self.apply, self.apply,
                                arm_watchdog=self.arm, seconds=15)

    def test_cancel_and_stale_token(self):
        token = self.begin()
        self.assertEqual(self.armed, token)
        self.assertFalse(self.trial.cancel("stale", self.apply))
        self.assertEqual(self.live, {"mode": "new"})
        self.assertTrue(self.trial.cancel(token, self.apply))
        self.assertEqual(self.live, {"mode": "old"})
        self.assertFalse(self.trial.path.exists())

    def test_confirm(self):
        token = self.begin()
        self.assertTrue(self.trial.confirm(token, self.persist, self.apply))
        self.assertEqual(self.persisted, self.live)
        self.assertFalse(self.trial.path.exists())

    def test_expire_and_late_confirmation(self):
        token = self.begin()
        self.now += 15
        self.assertFalse(self.trial.confirm(token, self.persist, self.apply))
        self.assertIsNone(self.persisted)
        self.assertEqual(self.live, {"mode": "old"})
        self.begin()
        self.now += 15
        self.assertTrue(self.trial.expire(self.apply))
        self.assertEqual(self.live, {"mode": "old"})

    def test_failed_restore_retains_journal(self):
        token = self.begin()
        def fail(_):
            raise RuntimeError("restore failed")
        with self.assertRaises(RuntimeError):
            self.trial.cancel(token, fail)
        self.assertTrue(self.trial.path.exists())
        self.assertTrue(self.trial.cancel(token, self.apply))

    def test_failed_persist_rolls_back(self):
        token = self.begin()
        def fail(_):
            raise RuntimeError("persist failed")
        with self.assertRaises(RuntimeError):
            self.trial.confirm(token, fail, self.apply)
        self.assertEqual(self.live, {"mode": "old"})
        self.assertFalse(self.trial.path.exists())

    def test_watchdog_expiry(self):
        token = self.begin()
        self.trial.watch(token, self.apply, sleep=lambda _: setattr(self, "now", 25))
        self.assertEqual(self.live, {"mode": "old"})
        self.assertFalse(self.trial.path.exists())


class DesktopEditorTests(unittest.TestCase):
    def setUp(self):
        import shutil, deploy
        from test_deploy import simulated_runner
        temp=tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root=Path(temp.name)/"repo"
        self.home=Path(temp.name)/"home"
        self.home.mkdir()
        for folder in ("linux","apps","hardware"):
            shutil.copytree(ROOT/folder,self.root/folder)
        deploy.execute(self.home,"vm","apply",root=self.root,runner=simulated_runner)
        self.runner=simulated_runner
    def request(self, changes):
        from settings.editor import snapshot
        return {"sha":snapshot(self.root,self.home)["sha"],"changes":changes}
    def test_desktop_diff_and_apply(self):
        from settings.editor import diff, save
        from targets import collect
        from resolve import resolve
        request=self.request({"desktop":{"workspaceCount":5,"repeatRate":60,"name1":"Work","layout1":"master","resizeIncrement":50},"defaultLayout":"scrolling"})
        original=(self.root/"linux/desktop.json").read_bytes()
        self.assertEqual(len(diff(self.root,request)),6)
        self.assertEqual((self.root/"linux/desktop.json").read_bytes(),original)
        result=save(self.root,self.home,request,self.runner,check_live=False)
        self.assertEqual(result["values"]["workspaceCount"],5)
        self.assertEqual(result["layouts"][0],"scrolling")
        generated,_=collect(self.root,resolve(self.root,"vm"))
        self.assertIn(b'["workspaceCount"] = 5',generated[".config/hypr/desktop.lua"][1])
        self.assertIn(b'["repeatRate"] = 60',generated[".config/hypr/desktop.lua"][1])
        self.assertIn(b'"name1": "Work"',generated[".config/quickshell/personal/core/Settings.qml"][1])
        with self.assertRaisesRegex(ValueError,"Configuration changed"): save(self.root,self.home,request,self.runner,check_live=False)
    def test_source_rollback_and_conflicts(self):
        from settings.editor import save,diff
        desktop=self.root/"linux/desktop.json"; shortcuts=self.root/"linux/shortcuts.json"
        old=(desktop.read_bytes(),shortcuts.read_bytes())
        req=self.request({"desktop":{"workspaceCount":7},"bindings":{"native:close":"CTRL+F12"}})
        def fail(home,targets,action,executable):
            self.runner(home,targets,action,executable)
            raise RuntimeError("injected failure")
        with self.assertRaises(RuntimeError): save(self.root,self.home,req,fail,check_live=False)
        self.assertEqual((desktop.read_bytes(),shortcuts.read_bytes()),old)
        for edits in ({"desktop":{"workspaceCount":0}},{"bindings":{"native:close":"SUPER+I"}},{"bindings":{"native:terminal":"CTRL+F12"}}):
            with self.assertRaises(ValueError): diff(self.root,self.request(edits))
    def test_workspace_reduction_guards(self):
        from settings.editor import guard_workspace_count
        with self.assertRaisesRegex(ValueError,"Move windows"):
            guard_workspace_count(10,5,lambda _: [{"id":8,"windows":1}])
        with self.assertRaisesRegex(ValueError,"Switch monitors"):
            guard_workspace_count(10,5,lambda k: [] if k=="workspaces" else [{"activeWorkspace":{"id":7}}])
        guard_workspace_count(10,5,lambda k: [{"id":8,"windows":0}] if k=="workspaces" else [{"activeWorkspace":{"id":2}}])
    def test_catalog_and_power(self):
        from settings.catalog import theme_options
        from settings.power import run
        from types import SimpleNamespace
        icons=self.home/".icons"
        (icons/"TestCursor"/"cursors").mkdir(parents=True)
        (icons/"TestIcon"/"24x24").mkdir(parents=True)
        (icons/"TestIcon"/"index.theme").touch()
        (icons/"TestCursor"/"index.theme").touch()
        self.assertEqual(theme_options(self.home,{"XDG_DATA_DIRS":str(self.home/"empty")}),{"cursorTheme":["TestCursor"],"iconTheme":["TestIcon"]})
        commands=[]
        def fake(argv,**kwargs):
            commands.append(argv)
            return SimpleNamespace(returncode=0)
        run("logout",fake)
        self.assertEqual(commands,[["systemctl","--user","is-active","--quiet","wayland-wm@hyprland.desktop.service"],["uwsm","stop"]])
        commands.clear()
        def inactive(argv,**kwargs):
            commands.append(argv)
            return SimpleNamespace(returncode=3 if argv[0]=="systemctl" else 0)
        run("logout",inactive)
        self.assertEqual(commands[-1],["hyprctl","dispatch","hl.dsp.exit()"])
        with self.assertRaises(ValueError): run("other",fake)
    def test_theme_catalog_and_wallpaper(self):
        from appearance.manager import inventory,manage
        from appearance import editor
        from appearance.generate import resolve_appearance
        def action(operation,group,item,name=""):
            return {"sha":inventory(self.root)["sha"],"group":group,"operation":operation,"id":item,"name":name}
        manage(self.root,self.home,action("duplicate","themes","f40","Test Theme"),self.runner)
        result=resolve_appearance(self.root,"test-theme")
        self.assertEqual(result["wallpaperId"],"f40")
        manage(self.root,self.home,action("rename","themes","test-theme","Renamed"),self.runner)
        self.assertEqual(inventory(self.root)["themes"]["test-theme"],"Renamed")
        with self.assertRaises(ValueError):
            manage(self.root,self.home,action("delete","themes","f40"),self.runner)
        manage(self.root,self.home,action("delete","themes","test-theme"),self.runner)
        self.assertNotIn("test-theme",inventory(self.root)["themes"])
        manage(self.root,self.home,action("duplicate","presets","minimal","Test Preset"),self.runner)
        manage(self.root,self.home,action("delete","presets","test-preset"),self.runner)
        self.assertNotIn("test-preset",inventory(self.root)["presets"])
        source=editor.candidate({},[{"group":"wallpaper","key":"wallpaper","component":"","value":"iss"}])
        self.assertEqual(source,{"wallpaper":"iss"})

    def test_create_and_configure_profiles(self):
        import json
        from appearance.manager import inventory, manage
        from appearance.generate import resolve_appearance, DEFAULT_COLORS
        from appearance import editor
        folder=self.root/"linux/appearance"
        before={p: p.read_bytes() for p in folder.glob("*/*.json")}
        def request(operation,group,item="",name="",**fields):
            return {"sha":inventory(self.root)["sha"],"group":group,"operation":operation,
                    "id":item,"name":name,**fields}
        def run(operation,group,item="",name="",**fields):
            return manage(self.root,self.home,request(operation,group,item,name,**fields),self.runner)
        self.assertEqual(run("create","presets",name="Fresh preset")["id"],"fresh-preset")
        new_preset=folder/"presets/fresh-preset.json"
        self.assertEqual(json.loads(new_preset.read_text()),{"name":"Fresh preset"})
        self.assertEqual(run("create","themes",name="New theme",preset="fresh-preset",wallpaper="iss")["id"],"new-theme")
        source=folder/"themes/new-theme.json"
        self.assertEqual(json.loads(source.read_text()),{"name":"New theme","preset":"fresh-preset","wallpaper":"iss"})
        self.assertEqual(resolve_appearance(self.root,"new-theme")["colors"],DEFAULT_COLORS)
        self.assertEqual(inventory(self.root)["themeDetails"]["new-theme"],{"preset":"fresh-preset","wallpaper":"iss"})
        state=editor.session(self.root,self.home)[0]
        self.assertEqual(state["theme"],"f40")
        for path,raw in before.items():
            self.assertEqual(path.read_bytes(),raw)
        # Existing and newly created themes can change only their own wallpaper/preset.
        run("configure","themes","new-theme",wallpaper="pantheon")
        run("configure","themes","new-theme",preset="minimal")
        self.assertEqual(inventory(self.root)["themeDetails"]["new-theme"],{"preset":"minimal","wallpaper":"pantheon"})
        self.assertEqual(resolve_appearance(self.root,"new-theme")["wallpaperId"],"pantheon")
        for path,raw in before.items():
            self.assertEqual(path.read_bytes(),raw)
        baseline=source.read_bytes()
        for bad in (request("configure","themes","new-theme",preset="missing"),request("configure","themes","new-theme",wallpaper="../bad"),
                    request("create","themes",name="New theme",preset="minimal",wallpaper="iss"),
                    request("create","themes",name="Invalid",preset="minimal"),dict(request("configure","themes","new-theme",wallpaper="iss"),sha="stale")):
            with self.assertRaises(ValueError):
                manage(self.root,self.home,bad,self.runner)
            self.assertEqual(source.read_bytes(),baseline)
        def fail(home,targets,action,executable):
            self.runner(home,targets,action,executable)
            raise RuntimeError("injected failure")
        with self.assertRaises(RuntimeError):
            manage(self.root,self.home,request("configure","themes","new-theme",wallpaper="iss"),fail)
        self.assertEqual(source.read_bytes(),baseline)
        with self.assertRaises(RuntimeError):
            manage(self.root,self.home,request("create","presets",name="Rollback preset"),fail)
        self.assertFalse((folder/"presets/rollback-preset.json").exists())
        # Configure the active theme and verify actual generated deployment changes.
        run("configure","themes","f40",preset="fresh-preset",wallpaper="iss")
        active=json.loads((self.home/".config/personal-desktop/appearance/active.json").read_text())
        self.assertEqual(active["wallpaperId"],"iss")
        self.assertEqual(editor.session(self.root,self.home)[0]["theme"],"f40")
        self.assertEqual(inventory(self.root)["themeDetails"]["f40"]["preset"],"fresh-preset")

    def test_inactive_profile_edits_do_not_switch_desktop(self):
        import json
        from appearance import editor
        from appearance.manager import manage, inventory
        from appearance.generate import resolve_appearance
        from settings import transaction
        folder=self.root/"linux/appearance"
        active=(folder/"themes/f40.json").read_bytes()
        baseline=resolve_appearance(self.root,"f40")
        manage(self.root,self.home,{"sha":inventory(self.root)["sha"],"group":"presets","operation":"create","id":"","name":"Unused"},self.runner)
        state,_,source,sha,_,resolved=editor.prepare(self.root,self.home)
        snapshot=editor.response(self.root,state,source,sha,resolved)
        self.assertIn("iss",snapshot["themeProfiles"])
        self.assertIn("unused",snapshot["presetProfiles"])
        selected=snapshot["themeProfiles"]["iss"]
        preset=snapshot["presetProfiles"]["unused"]
        req={"activeTheme":"f40","theme":"iss","sha":selected["sha"],
             "changes":[{"group":"style","key":"padding","component":"","value":7}],
             "preset":{"id":"unused","sha":preset["sha"],"changes":[{"group":"colors","key":"accent","component":"","value":"#123456"}]}}
        self.assertEqual(editor.prepare(self.root,self.home,req)[-1],baseline)
        result=transaction.save(self.root,self.home,{"appearance":req},self.runner,check_live=False)
        self.assertEqual(result["appearance"],baseline)
        self.assertEqual(result["appearanceSnapshot"]["themeProfiles"]["iss"]["appearance"]["style"]["padding"],7)
        self.assertEqual(result["appearanceSnapshot"]["presetProfiles"]["unused"]["appearance"]["colors"]["accent"],"#123456")
        self.assertEqual(editor.session(self.root,self.home)[0]["theme"],"f40")
        self.assertEqual((folder/"themes/f40.json").read_bytes(),active)
        with self.assertRaises(ValueError):
            transaction.save(self.root,self.home,{"appearance":req},self.runner,check_live=False)
        self.assertEqual(json.loads((folder/"presets/unused.json").read_text())["colors"]["accent"],"#123456")

    def test_combined_apply_and_rollback(self):
        from appearance import editor
        from settings import transaction
        from appearance.generate import resolve_appearance
        import json
        appearance_file = self.root / "linux/appearance/themes/f40.json"
        desktop_file = self.root / "linux/desktop.json"
        before = (appearance_file.read_bytes(), desktop_file.read_bytes())
        state, _, _, sha = editor.session(self.root,self.home)
        request = {
            "appearance":{"theme":state["theme"],"sha":sha,"changes":[
                {"group":"colors","key":"text","component":"","value":"#000000"},
                {"group":"colors","key":"background","component":"","value":"#000000"},
                {"group":"colors","key":"accent","component":"settings","value":"#ffffff"}]},
            "desktop":self.request({"desktop":{"workspaceCount":5}})
        }
        def fail(home,targets,action,executable):
            self.runner(home,targets,action,executable)
            raise RuntimeError("injected combined deployment failure")
        with self.assertRaises(RuntimeError):
            transaction.save(self.root,self.home,request,fail,check_live=False)
        self.assertEqual((appearance_file.read_bytes(),desktop_file.read_bytes()),before)
        broken = dict(request,desktop=self.request({"desktop":{"workspaceCount":0}}))
        with self.assertRaises(ValueError):
            transaction.save(self.root,self.home,broken,self.runner,check_live=False)
        self.assertEqual((appearance_file.read_bytes(),desktop_file.read_bytes()),before)
        result = transaction.save(self.root,self.home,request,self.runner,check_live=False)
        self.assertEqual(result["appearance"]["colors"]["text"],"#000000")
        self.assertEqual(resolve_appearance(self.root)["colors"]["background"],"#000000")
        self.assertEqual(json.loads(desktop_file.read_text())["workspaceCount"],5)
        with self.assertRaises(ValueError):
            transaction.save(self.root,self.home,request,self.runner,check_live=False)

    def test_live_preview_adapter_commands(self):
        from appearance.generate import resolve_appearance
        from appearance.live_preview import apply, lua_config
        from types import SimpleNamespace
        import copy
        original = resolve_appearance(self.root)
        edited = copy.deepcopy(original)
        # Use an explicit compositor component to ensure scope inheritance works.
        edited["components"]["hyprland"] = {"style":dict(original["style"],gapInner=17,windowRadius=23),"colors":dict(original["colors"],accent="#000000")}
        self.assertIn("gaps_in=17",lua_config(edited))
        self.assertIn("rounding=23",lua_config(edited))
        self.assertIn("rgba(000000ff)",lua_config(edited))
        commands=[]
        def runner(argv,**kwargs):
            commands.append(argv)
            return SimpleNamespace(stdout="ok")
        self.assertEqual(apply(self.root,self.home,edited,original,runner),"")
        self.assertEqual(len(commands),1)
        self.assertEqual(commands[0][:2],["hyprctl","eval"])
        commands.clear()
        self.assertEqual(apply(self.root,self.home,original,edited,runner),"")
        self.assertIn(lua_config(original,edited),commands[0])
        self.assertNotIn("gaps_out",commands[0][-1])
        self.assertNotIn("hl.env",commands[0][-1])
        commands.clear()
        self.assertEqual(apply(self.root,self.home,original,original,runner),"")
        self.assertEqual(commands,[])

    def test_live_hyprcursor_and_icon_theme(self):
        import copy
        import importlib.util
        from appearance.generate import resolve_appearance
        from appearance.live_preview import apply
        from settings.catalog import theme_options
        from types import SimpleNamespace
        iconroot=self.home/".icons"
        for name in ("CursorA","CursorB"):
            directory=iconroot/name
            directory.mkdir(parents=True)
            (directory/"manifest.hl").write_text("name = "+name+"\n")
        self.assertTrue({"CursorA","CursorB"}<=set(theme_options(self.home,{"XDG_DATA_DIRS":str(self.home/"empty")})["cursorTheme"]))
        original=resolve_appearance(self.root)
        original["style"]["cursorTheme"]="CursorA"
        changed=copy.deepcopy(original)
        changed["style"].update(cursorTheme="CursorB",cursorSize=32)
        calls=[]
        def runner(argv,**kwargs):
            calls.append(argv)
            return SimpleNamespace(stdout="ok")
        apply(self.root,self.home,changed,original,runner,overlay=True)
        self.assertIn(["hyprctl","setcursor","CursorB","32"],calls)
        calls.clear()
        apply(self.root,self.home,original,changed,runner,restore=True)
        self.assertIn(["hyprctl","setcursor","CursorA",str(original["style"]["cursorSize"])],calls)
        # Legacy XCursor -> Hyprcursor is not previewed via setcursor because
        # the previous server-side theme could not be restored.
        calls.clear()
        legacy=copy.deepcopy(original); legacy["style"]["cursorTheme"]="Legacy"
        apply(self.root,self.home,changed,legacy,runner,overlay=True)
        self.assertFalse(any(c[:2]==["hyprctl","setcursor"] for c in calls))
        # Local themed icons win over inherited icons and size selection is deterministic.
        spec=importlib.util.spec_from_file_location("icon_theme",ROOT/"linux/quickshell/scripts/icon-theme.py")
        module=importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
        for theme,parent in (("Selected","Parent"),("Parent","")):
            folder=iconroot/theme
            for size in (16,32):
                (folder/f"{size}x{size}").mkdir(parents=True)
            (folder/"index.theme").write_text("[Icon Theme]\nDirectories=16x16,32x32\nInherits="+parent+"\n[16x16]\nSize=16\nType=Fixed\n[32x32]\nSize=32\nType=Fixed\n")
        for theme,size,name in (("Selected",16,"app"),("Selected",32,"app"),("Parent",32,"app"),("Parent",32,"fallback")):
            (iconroot/theme/f"{size}x{size}"/(name+".png")).touch()
        icons=module.resolve_theme("Selected",[iconroot])
        self.assertEqual(icons["app"],(iconroot/"Selected/32x32/app.png").as_uri())
        self.assertEqual(icons["fallback"],(iconroot/"Parent/32x32/fallback.png").as_uri())

    def test_live_xcursor_size_and_restore(self):
        import copy
        from unittest.mock import patch
        from types import SimpleNamespace
        from appearance.generate import resolve_appearance
        from appearance.live_preview import apply, cursor_commands, lua_config
        from settings.catalog import is_xcursor
        original=resolve_appearance(self.root)
        theme=original["style"]["cursorTheme"]
        (self.home/".icons"/theme/"cursors").mkdir(parents=True)
        self.assertTrue(is_xcursor(self.home,theme))
        changed=copy.deepcopy(original)
        changed["style"]["cursorSize"]=48
        self.assertIn("XCURSOR_SIZE",lua_config(changed,original))
        self.assertIn("HYPRCURSOR_SIZE",lua_config(changed,original))
        calls=[]
        def runner(argv,**kwargs):
            calls.append(argv)
            return SimpleNamespace(stdout="ok",stderr="")
        with patch("appearance.live_preview.shutil.which",return_value="/usr/bin/gsettings"):
            self.assertEqual(apply(self.root,self.home,changed,original,runner,overlay=True),"")
            self.assertIn(["hyprctl","setcursor",theme,"48"],calls)
            self.assertIn(["gsettings","set","org.gnome.desktop.interface","cursor-size","48"],calls)
            self.assertFalse(any(c[:2]==["hyprctl","reload"] for c in calls))
            calls.clear()
            self.assertEqual(apply(self.root,self.home,original,changed,runner,restore=True),"")
            size=str(original["style"]["cursorSize"])
            self.assertIn(["hyprctl","setcursor",theme,size],calls)
            self.assertIn(["gsettings","set","org.gnome.desktop.interface","cursor-size",size],calls)
            self.assertEqual(cursor_commands(self.home,original,original),[])
            self.assertIn(["hyprctl","setcursor",theme,size],cursor_commands(self.home,original))

    def test_workspace_indicator_is_theme_scoped(self):
        from appearance import editor
        from appearance.generate import resolve_appearance
        from appearance.manager import inventory, manage
        from settings import transaction
        from targets import collect
        from resolve import resolve
        import json
        # Existing global settings from older installations remain an inherited default.
        desktop_file = self.root / "linux/desktop.json"
        desktop_file.write_text(json.dumps({"workspaceAppearance":"labels"}))
        manage(self.root,self.home,{"sha":inventory(self.root)["sha"],"group":"themes",
                "operation":"duplicate","id":"f40","name":"Test Theme"},self.runner)
        import deploy
        deploy.execute(self.home,None,"apply",root=self.root,runner=self.runner,theme="test-theme")
        original_global = desktop_file.read_bytes()
        original_f40 = (self.root/"linux/appearance/themes/f40.json").read_bytes()
        state, _, _, sha = editor.session(self.root,self.home)
        change={"group":"panel","key":"workspaceAppearance","component":"","value":"numbers"}
        req={"theme":state["theme"],"sha":sha,"changes":[change]}
        self.assertEqual(editor.prepare(self.root,self.home,req)[-1]["panel"]["workspaceAppearance"],"numbers")
        result=transaction.save(self.root,self.home,{"appearance":req},self.runner,check_live=False)
        self.assertEqual(result["appearance"]["panel"]["workspaceAppearance"],"numbers")
        self.assertEqual(desktop_file.read_bytes(),original_global)
        self.assertEqual((self.root/"linux/appearance/themes/f40.json").read_bytes(),original_f40)
        self.assertEqual(resolve_appearance(self.root,"f40")["panel"]["workspaceAppearance"],"labels")
        self.assertEqual(resolve_appearance(self.root,"test-theme")["panel"]["workspaceAppearance"],"numbers")
        targets,_=collect(self.root,resolve(self.root,"vm"),"test-theme")
        from test_quickshell import property_data, SETTINGS
        self.assertEqual(property_data(targets[SETTINGS][1],"themeCatalog")["f40"]["panel"]["workspaceAppearance"],"labels")
        self.assertNotIn("workspaceAppearance",{f["key"] for f in property_data(targets[SETTINGS][1],"desktopMetadata")})
        _, _, _, sha=editor.session(self.root,self.home)
        reset=dict(req,sha=sha,changes=[dict(change,value=None)])
        self.assertEqual(editor.save(self.root,self.home,reset,self.runner)["appearance"]["panel"]["workspaceAppearance"],"labels")
        from settings.editor import diff
        with self.assertRaisesRegex(ValueError,"theme-owned"):
            diff(self.root,self.request({"desktop":{"workspaceAppearance":"dots"}}))

    def test_preset_and_theme_edit_transaction(self):
        from appearance import editor
        from appearance.generate import resolve_appearance
        from settings import transaction
        import json
        theme=self.root/"linux/appearance/themes/f40.json"
        other=self.root/"linux/appearance/themes/iss.json"
        preset=self.root/"linux/appearance/presets/minimal.json"
        old=[p.read_bytes() for p in (theme,other,preset)]
        state, _, _, sha=editor.session(self.root,self.home)
        _, _, preset_source, preset_sha=editor.preset_session(self.root,json.loads(old[0]))
        def change(group,key,value):
            return {"group":group,"key":key,"component":"","value":value}
        request={"theme":state["theme"],"sha":sha,"changes":[change("style","padding",11)],
                 "preset":{"id":"minimal","sha":preset_sha,"changes":[change("style","padding",7),change("panel","workspaceAppearance","numbers")]}}
        preview=editor.prepare(self.root,self.home,request)[-1]
        self.assertEqual(preview["style"]["padding"],11)
        self.assertEqual(preview["panel"]["workspaceAppearance"],"numbers")
        self.assertEqual([p.read_bytes() for p in (theme,other,preset)],old)
        def fail(home,targets,action,executable):
            self.runner(home,targets,action,executable)
            raise RuntimeError("injected failure")
        with self.assertRaises(RuntimeError):
            transaction.save(self.root,self.home,{"appearance":request},fail,check_live=False)
        self.assertEqual([p.read_bytes() for p in (theme,other,preset)],old)
        transaction.save(self.root,self.home,{"appearance":request},self.runner,check_live=False)
        self.assertEqual(resolve_appearance(self.root,"f40")["style"]["padding"],11)
        self.assertEqual(resolve_appearance(self.root,"iss")["style"]["padding"],7)
        self.assertEqual(resolve_appearance(self.root,"iss")["panel"]["workspaceAppearance"],"numbers")
        self.assertEqual(other.read_bytes(),old[1])
        with self.assertRaises(ValueError):
            editor.save(self.root,self.home,request,self.runner)
        selected=editor.select(self.root,self.home,"iss",self.runner)
        self.assertEqual(selected["theme"],"iss")
        self.assertEqual(selected["appearance"]["style"]["padding"],7)
        self.assertEqual(selected["preset"]["source"]["style"]["padding"],7)
