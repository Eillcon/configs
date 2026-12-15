.pragma library

function groups(settings) {
    const defaults={left:["launcher","workspaces","title"],center:["island"],right:["tray","status","notes"]};
    const source=settings?.groups;
    if (!source || !["left","center","right"].every(zone=>Array.isArray(source[zone]))) return defaults;
    const used=new Set(), allowed=defaults.left.concat(defaults.center,defaults.right);
    const out={};
    for (const zone of ["left","center","right"]) {
        out[zone]=source[zone].filter(id=>{
            if (!allowed.includes(id)||used.has(id)) return false;
            used.add(id);return true;
        });
    }
    return out;
}
