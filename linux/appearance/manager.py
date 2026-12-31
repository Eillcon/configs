"""Transactional theme and preset catalog operations; no automatic Git changes."""
from contextlib import contextmanager
import hashlib
import json
import re
import stat
from appearance.generate import catalog, resolve_appearance, identifier, inherited_wallpaper
import deploy


def inventory(root):
    result={}
    sources={}
    digest=hashlib.sha256()
    for group in ("themes","presets"):
        result[group]={}
        sources[group]={}
        for key,path in catalog(root,group,".json").items():
            raw=path.read_bytes()
            digest.update(group.encode()+b"/"+key.encode()+b"\0"+raw+b"\0")
            data=json.loads(raw)
            result[group][key]=data["name"]
            sources[group][key]=data
    details={}
    assets=catalog(root,"wallpapers",".webp")
    for key,data in sources["themes"].items():
        preset=data.get("preset","minimal")
        details[key]={"preset":preset,"wallpaper":data.get("wallpaper",inherited_wallpaper(key,sources["presets"][preset],assets))}
    return {"sha":digest.hexdigest(),**result,"themeDetails":details}


def profile_name(name):
    deploy.require(isinstance(name,str) and 0<len(name.strip())<=128 and all(ord(c)>=32 for c in name),"Enter a valid profile name")
    return name.strip()


def profile_id(name):
    return identifier(re.sub(r"[^a-z0-9]+","-",profile_name(name).lower()).strip("-"))


def configure(root,data,request,required=False):
    fields=set(request)&{"preset","wallpaper"}
    deploy.require(fields=={"preset","wallpaper"} if required else bool(fields),"Choose a preset and wallpaper" if required else "Choose a preset or wallpaper")
    for field,folder,ext in (("preset","presets",".json"),("wallpaper","wallpapers",".webp")):
        if field in fields:
            value=identifier(request[field])
            deploy.require(value in catalog(root,folder,ext),f"Unknown {field}: {value}")
            data[field]=value


@contextmanager
def change(root,home,request,result=None):
    base={"sha","group","operation","id","name"}
    deploy.require(isinstance(request,dict) and base<=set(request)<=base|{"preset","wallpaper"},"Invalid catalog request")
    current=inventory(root)
    deploy.require(request["sha"]==current["sha"],"Theme catalog changed; reopen settings")
    group=request["group"]; operation=request["operation"]
    deploy.require(group in ("themes","presets") and operation in ("create","configure","duplicate","rename","delete"),"Unsupported catalog action")
    deploy.require(set(request)==base or (group=="themes" and operation in ("create","configure")),"Unexpected catalog fields")
    objects=catalog(root,group,".json")
    name=request["name"]
    new=operation in ("create","duplicate")
    if operation=="create":
        deploy.require(request["id"]=="","New profiles do not have a source")
        data={"name":profile_name(name)}
        if group=="themes":
            configure(root,data,request,required=True)
        mode=0o644
    else:
        source=identifier(request["id"])
        deploy.require(source in objects,"Selected profile no longer exists")
        original=objects[source]
        raw=original.read_bytes()
        mode=stat.S_IMODE(original.stat().st_mode)
        data=json.loads(raw)
        if operation in ("duplicate","rename"):
            data["name"]=profile_name(name)
        if operation=="configure":
            deploy.require(group=="themes","Only themes can select a preset and wallpaper")
            configure(root,data,request)
    if new:
        new_id=profile_id(name)
        deploy.require(new_id not in objects,"A profile with this ID already exists")
        target=root/"linux/appearance"/group/(new_id+".json")
        deploy.require(not target.exists() and not target.is_symlink(),"Profile path already exists")
        if operation=="duplicate" and group=="themes":
            # The original may implicitly use a wallpaper named after its ID.
            data["wallpaper"]=resolve_appearance(root,source)["wallpaperId"]
    else:
        target=original
    if operation=="delete":
        state=deploy.read_json(deploy.state_path(home)/"state.json") or {}
        if group=="themes":
            deploy.require(source not in {state.get("theme","f40"),"f40"},"Cannot delete active or fallback theme")
        else:
            deploy.require(source!="minimal","Cannot delete fallback preset")
            for path in catalog(root,"themes",".json").values():
                deploy.require(json.loads(path.read_text()).get("preset","minimal")!=source,"Preset is used by a theme")
        target.unlink()
    else:
        deploy.atomic_bytes(target,(json.dumps(data,indent=2,ensure_ascii=False)+"\n").encode(),mode)
    try:
        # Even inactive profiles must stay valid.
        for key in catalog(root,"themes",".json"):
            resolve_appearance(root,key)
        yield
    except BaseException:
        if new: target.unlink(missing_ok=True)
        else: deploy.atomic_bytes(target,raw,mode)
        raise
    if result is not None:
        result.update(group=group,operation=operation,id=new_id if new else source)


def manage(root,home,request,runner=deploy.run_chezmoi):
    result={}
    deploy.execute(home,None,"apply",root=root,runner=runner,source_edit=change(root,home,request,result))
    return result
