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

function panelWidth(screenWidth, percent) {
    const w = Math.max(1, Math.floor(screenWidth));
    const p = Number(percent ?? 100);
    return Math.min(w, Math.max(Math.min(w, 420), Math.round(w * Math.max(40, Math.min(100, Number.isFinite(p) ? p : 100)) / 100)));
}

function hideDelay(value) {
    const ms = Number(value ?? 350);
    return Math.round(Math.max(0, Math.min(3000, Number.isFinite(ms) ? ms : 350)));
}
