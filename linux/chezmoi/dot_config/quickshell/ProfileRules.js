.pragma library

function appId(client) { return String(client?.app_id ?? client?.appid ?? client?.appId ?? ""); }
function gameActive(matches, clients) {
    return Array.isArray(matches) && Array.isArray(clients) && matches.some(id => id && clients.some(c => appId(c) === id));
}
function minute(s) {
    if (!/^([01][0-9]|2[0-3]):[0-5][0-9]$/.test(s)) return -1;
    const p = s.split(":").map(Number); return p[0]*60+p[1];
}
function match(rule, context) {
    const when = rule.when ?? {};
    if (rule.enabled === false || !Object.keys(when).length) return false;
    if (when.appId !== undefined && appId(context.focused) !== when.appId) return false;
    if (when.gaming !== undefined && context.gaming !== when.gaming) return false;
    if (when.fullscreen !== undefined && Boolean(context.focused?.is_fullscreen) !== when.fullscreen) return false;
    if (when.workspace !== undefined && Number(context.focused?.tag ?? context.focused?.workspace) !== when.workspace) return false;
    if (when.from !== undefined || when.until !== undefined) {
        const from = minute(when.from), until = minute(when.until);
        if (from < 0 || until < 0 || from === until) return false;
        const now = context.now.getHours()*60+context.now.getMinutes();
        if (!(from < until ? now >= from && now < until : now >= from || now < until)) return false;
    }
    return Object.keys(when).every(k => ["appId","gaming","fullscreen","workspace","from","until"].includes(k));
}
function resolve(base, rules, context) {
    let value = base || context.gaming;
    for (const rule of (Array.isArray(rules) ? rules.slice() : []).sort((a,b) => Number(a.priority ?? 0)-Number(b.priority ?? 0))) {
        if (match(rule,context) && typeof rule.dnd === "boolean") value = rule.dnd;
    }
    return value;
}
