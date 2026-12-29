"""Transactional theme and preset catalog operations; no automatic Git changes."""
from contextlib import contextmanager
import hashlib
import json
import re
import stat
from appearance.generate import catalog, resolve_appearance, identifier
import deploy

def inventory(root):
    result={}
    digest=hashlib.sha256()
    for group in ("themes","presets"):
        result[group]={}
        for key,path in catalog(root,group,".json").items():
            raw=path.read_bytes()
            digest.update(group.encode()+b"/"+key.encode()+b"\0"+raw+b"\0")
            result[group][key]=json.loads(raw)["name"]
    return {"sha":digest.hexdigest(),**result}

@contextmanager
def change(root,home,request):
    deploy.require(isinstance(request,dict) and set(request)=={"sha","group","operation","id","name"},"Invalid catalog request")
    current=inventory(root)
    deploy.require(request["sha"]==current["sha"],"Theme catalog changed; reopen settings")
    group=request["group"]; operation=request["operation"]; source=identifier(request["id"])
    deploy.require(group in ("themes","presets") and operation in ("duplicate","rename","delete"),"Unsupported catalog action")
    objects=catalog(root,group,".json")
    deploy.require(source in objects,"Selected profile no longer exists")
    original=objects[source]
    raw=original.read_bytes()
    mode=stat.S_IMODE(original.stat().st_mode)
    data=json.loads(raw)
    name=request["name"]
    if operation in ("duplicate","rename"):
        deploy.require(isinstance(name,str) and 0<len(name.strip())<=128 and all(ord(c)>=32 for c in name),"Enter a valid profile name")
        name=name.strip()
        data["name"]=name
    if operation=="duplicate":
        new_id=re.sub(r"[^a-z0-9]+","-",name.lower()).strip("-")
        identifier(new_id)
        deploy.require(new_id not in objects,"A profile with this ID already exists")
        target=original.with_name(new_id+".json")
        deploy.require(not target.exists() and not target.is_symlink(),"Profile path already exists")
        if group=="themes":
            # The original may implicitly use a wallpaper named after its ID.
            data["wallpaper"]=resolve_appearance(root,source)["wallpaperId"]
        deploy.atomic_bytes(target,(json.dumps(data,indent=2,ensure_ascii=False)+"\n").encode(),mode)
    elif operation=="rename":
        target=original
        deploy.atomic_bytes(target,(json.dumps(data,indent=2,ensure_ascii=False)+"\n").encode(),mode)
    else:
        target=original
        state=deploy.read_json(deploy.state_path(home)/"state.json") or {}
        if group=="themes":
            deploy.require(source not in {state.get("theme","f40"),"f40"},"Cannot delete active or fallback theme")
        else:
            deploy.require(source!="minimal","Cannot delete fallback preset")
            for path in catalog(root,"themes",".json").values():
                deploy.require(json.loads(path.read_text()).get("preset","minimal")!=source,"Preset is used by a theme")
        target.unlink()
    try:
        # Even inactive profiles must stay valid.
        for key in catalog(root,"themes",".json"):
            resolve_appearance(root,key)
        yield
    except BaseException:
        if operation=="duplicate": target.unlink(missing_ok=True)
        else: deploy.atomic_bytes(target,raw,mode)
        raise

def manage(root,home,request,runner=deploy.run_chezmoi):
    deploy.execute(home,None,"apply",root=root,runner=runner,source_edit=change(root,home,request))
