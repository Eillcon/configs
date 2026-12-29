"""Read, validate, diff and apply desktop behavior and shortcut source changes."""
import argparse
from contextlib import contextmanager
import copy
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import stat
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "linux/tools"))
sys.path.insert(0, str(ROOT / "linux"))
import deploy
from targets import regular_source
from resolve import require, load_modules, resolve
from shortcuts import validate as validate_shortcuts, chord, unique_pairs
from settings.desktop import validate, FIELDS, LAYOUTS

IMPLEMENTED = {"overview","keys","session","clipboard","capture","record","appearance","settings","notifications"}
PROTECTED = {"drag","drag_resize","previous_workspace_wheel","next_workspace_wheel","exit","terminal"}

def files(root):
    return {key: regular_source(root, path) for key,path in
            (("desktop","linux/desktop.json"),("shortcuts","linux/shortcuts.json"))}

def load(root):
    paths = files(root)
    raw = {key: path.read_bytes() for key,path in paths.items()}
    sha = hashlib.sha256(b"\0".join(raw.values())).hexdigest()
    return paths, raw, sha, json.loads(raw["desktop"], object_pairs_hook=unique_pairs), validate_shortcuts(raw["shortcuts"])

def bindings(registry):
    result = []
    for key, entry in registry["native"].items():
        result.append({"id":"native:"+key,"label":entry["description"],"key":entry["key"],
                       "editable": key not in PROTECTED and not key.startswith(("workspace_","send_follow_","send_stay_")),"category":"Native"})
    for i, entry in enumerate(registry["shortcuts"]):
        result.append({"id":f"shell:{i}","label":entry["action"],"key":entry["key"],
                       "editable": entry["action"] in IMPLEMENTED and entry["action"] != "settings" and not entry.get("trigger"),
                       "category":"Shell" if entry["action"] in IMPLEMENTED or entry["action"]=="launcher" else "Reserved"})
    return result

def snapshot(root, home):
    _, _, sha, source, registry = load(root)
    values = validate(source)
    state = deploy.read_json(deploy.state_path(home) / "state.json") or {}
    profile = state.get("profile")
    roles = resolve(root, profile)["roles"] if profile else {}
    modules = load_modules(root)
    choices = {role: [m for m, spec in modules.items() if role in spec["roles"]] for role in roles}
    return {"sha":sha, "source":source, "values":values, "bindings":bindings(registry),
            "layouts":registry["layouts"],"roles":roles,"roleOptions":choices,
            "systemInfo": system_info(home)}

def system_info(home):
    result = {"Kernel":platform.release(),"Architecture":platform.machine()}
    try:
        result["CPU"] = next(line.split(":",1)[1].strip() for line in Path("/proc/cpuinfo").read_text().splitlines() if line.startswith("model name"))
        mem = next(line.split()[1] for line in Path("/proc/meminfo").read_text().splitlines() if line.startswith("MemTotal:"))
        result["Memory"] = f"{int(mem)/1024**2:.1f} GiB"
    except (OSError, StopIteration, ValueError):
        pass
    disk = shutil.disk_usage(home)
    result["Home storage"] = f"{disk.free/1024**3:.1f} GiB free / {disk.total/1024**3:.1f} GiB"
    try:
        os_release=platform.freedesktop_os_release()
        result["Distribution"]=os_release.get("PRETTY_NAME","Linux")
    except OSError:
        pass
    return result

def prepare(root, request):
    paths, raw, sha, source, registry = load(root)
    require(isinstance(request, dict) and set(request)=={"sha","changes"}, "Invalid request")
    require(request["sha"]==sha, "Configuration changed; reopen settings")
    changes=request["changes"]
    require(isinstance(changes, dict) and set(changes)<={"desktop","bindings","defaultLayout"}, "Invalid changes")
    source=copy.deepcopy(source)
    registry=copy.deepcopy(registry)
    fields=changes.get("desktop",{})
    require(isinstance(fields,dict), "Invalid desktop edits")
    for key,value in fields.items():
        require(key in {item["key"] for item in FIELDS} - {"workspaceAppearance"},"Unknown or theme-owned desktop setting")
        if value is None: source.pop(key,None)
        else: source[key]=value
    values=validate(source)
    editable={entry["id"] for entry in bindings(registry) if entry["editable"]}
    edits=changes.get("bindings",{})
    require(isinstance(edits,dict) and set(edits)<=editable,"Binding is reserved or protected")
    for key,value in edits.items():
        normalized=" + ".join(chord(value).split("+"))
        group,id=key.split(":",1)
        # Preserve the supported spelling; QML capture supplies uppercase canonical keys.
        if group=="native": registry["native"][id]["key"]=normalized
        else: registry["shortcuts"][int(id)]["key"]=normalized
    if "defaultLayout" in changes:
        layout=changes["defaultLayout"]
        require(layout in LAYOUTS,"Invalid default layout")
        registry["layouts"]=[layout]+[x for x in registry["layouts"] if x!=layout]
    validate_shortcuts(json.dumps(registry))
    return paths,raw,source,registry,values

def guard_workspace_count(previous,new, query=None):
    if new>=previous: return
    query=query or (lambda command: json.loads(subprocess.check_output(["hyprctl","-j",command],text=True,timeout=5)))
    for w in query("workspaces"):
        if int(w["id"])>new and int(w.get("windows",0))>0:
            raise ValueError("Move windows out of workspaces above the new count first")
    for m in query("monitors"):
        if int(m.get("activeWorkspace",{}).get("id",0))>new:
            raise ValueError("Switch monitors to a workspace within the new count first")

def diff(root, request):
    _,raw,source,registry,values=prepare(root,request)
    old=validate(json.loads(raw["desktop"]))
    before=validate_shortcuts(raw["shortcuts"])
    changes=[{"label":key,"before":old[key],"after":value} for key,value in values.items() if old[key]!=value]
    old_bind={v["id"]:v for v in bindings(before)}
    changes.extend({"label":v["label"],"before":old_bind[v["id"]]["key"],"after":v["key"]} for v in bindings(registry) if old_bind[v["id"]]["key"]!=v["key"])
    if registry["layouts"]!=before["layouts"]:
        changes.append({"label":"Default layout","before":before["layouts"],"after":registry["layouts"]})
    return changes

@contextmanager
def edit(root, request, check_live):
    paths,raw,source,registry,values=prepare(root,request)
    if check_live: guard_workspace_count(validate(json.loads(raw["desktop"]))["workspaceCount"],values["workspaceCount"])
    modified=[]
    try:
        for key,value in (("desktop",source),("shortcuts",registry)):
            if value==json.loads(raw[key]): continue
            p=paths[key]
            mode=stat.S_IMODE(p.stat().st_mode)
            deploy.atomic_bytes(p,(json.dumps(value,ensure_ascii=False,indent=2)+"\n").encode(),mode)
            modified.append((key,mode))
        yield
    except BaseException:
        for key,mode in reversed(modified):
            deploy.atomic_bytes(paths[key],raw[key],mode)
        raise

def save(root,home,request,runner=deploy.run_chezmoi,check_live=True):
    deploy.execute(home,None,"apply",root=root,runner=runner,source_edit=edit(root,request,check_live))
    return snapshot(root,home)

def main():
    p=argparse.ArgumentParser()
    p.add_argument("action",choices=["read","diff","save"])
    p.add_argument("request",nargs="?")
    args=p.parse_args()
    try:
        home=deploy.safe_live_home()
        if args.action=="read": result=snapshot(ROOT,home)
        elif args.action=="diff": result={"diff":diff(ROOT,json.loads(args.request))}
        else: result=save(ROOT,home,json.loads(args.request))
        print(json.dumps(result,ensure_ascii=True))
    except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as exc:
        print(json.dumps({"error":str(exc)}))
        return 1
    return 0
if __name__=="__main__": sys.exit(main())
