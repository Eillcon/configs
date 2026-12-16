.pragma library

function groups(settings) {
    const defaults={left:["clock"],center:["workspaces"],right:["island","tray","status","notes","launcher","title"]};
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

// Only route to existing desktop pages; no implicit arbitrary command execution.
function widgetAction(settings, widget, fallback) {
    const allowed = ["apps","calendar","notes","themes","tray","media","privacy","controls","tool-workspace","tool-settings","tool-system","tool-capture","tool-timer","tool-games","tool-clipboard"];
    const action = settings?.actions?.[widget];
    return allowed.includes(action) ? action : fallback;
}

// A placement key identifies a layer surface whose anchors never change.
function popupPlacement(menu, section, bottom) {
    if (!menu) return "";
    if (["apps","themes","tools","layouts","shortcuts"].includes(menu) || (menu === "controls" && section === "display")) return "center";
    const edge = bottom ? "bottom" : "top";
    if (menu === "calendar") return edge + "-left";
    if (menu === "media" || menu === "privacy") return edge + "-center";
    return edge + "-right";
}

// A surface belongs to both a placement and one output. Use an unambiguous
// value even when an output name contains punctuation.
function popupKey(placement, outputName) {
    return placement && outputName ? JSON.stringify([outputName, placement]) : "";
}
