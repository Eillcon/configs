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
    if (when.workspace !== undefined && !(Array.isArray(context.focused?.tags) ? context.focused.tags.includes(when.workspace) : Number(context.focused?.tag ?? context.focused?.workspace)===when.workspace)) return false;
    if (when.network !== undefined && context.network!==when.network) return false;
    if (when.bluetooth !== undefined && context.bluetooth!==when.bluetooth) return false;
    if (when.timer !== undefined && context.timer!==when.timer) return false;
    if (when.from !== undefined || when.until !== undefined) {
        const from = minute(when.from), until = minute(when.until);
        if (from < 0 || until < 0 || from === until) return false;
        const now = context.now.getHours()*60+context.now.getMinutes();
        if (!(from < until ? now >= from && now < until : now >= from || now < until)) return false;
    }
    return Object.keys(when).every(k => ["appId","gaming","fullscreen","workspace","from","until","network","bluetooth","timer"].includes(k));
}
function resolveEffects(base,rules,context,modifiers,automaticModifier) {
    const values={dnd:base?.dnd===true||context.gaming,panelVisible:true,activitiesVisible:true,theme:""};
    const apply=item=>{
        for (const key of ["dnd","panelVisible","activitiesVisible"]) {
            const value=item?.effects?.[key]??item?.[key];
            if(typeof value==="boolean")values[key]=value;
        }
        const theme=item?.effects?.theme??item?.theme;
        if(typeof theme==="string"&&(!theme||/^[A-Za-z0-9_-]+$/.test(theme)))values.theme=theme;
    };
    apply(base);
    if(context.gaming)values.dnd=true;
    // Automatic effects are temporary and lower priority than explicit rules and manual modifiers.
    if(context.gaming && automaticModifier)apply(automaticModifier);
    for(const rule of (Array.isArray(rules)?rules.slice():[]).sort((a,b)=>Number(a.priority??0)-Number(b.priority??0)))
        if(match(rule,context))apply(rule);
    for(const modifier of (Array.isArray(modifiers)?modifiers.slice():[]).sort((a,b)=>Number(a.priority??0)-Number(b.priority??0)))apply(modifier);
    return values;
}
function resolve(base,rules,context) { return resolveEffects({dnd:base},rules,context,[]).dnd; }

function schedule(rules,context,previous,now) {
    const states=[],eligible=[];
    let next=0;
    (Array.isArray(rules)?rules:[]).forEach((rule,i)=>{
        const old=previous[i]??{matched:false,active:false,since:0,lastOff:0};
        const matched=match(rule,context);
        const state={matched,active:false,since:old.since,lastOff:old.lastOff};
        if(!matched){
            if(old.active)state.lastOff=now;
            state.since=0;
        } else {
            if(!old.matched)state.since=now;
            const delay=Math.max(0,Math.min(86400000,Number(rule.delayMs??0)||0));
            const cooldown=Math.max(0,Math.min(86400000,Number(rule.cooldownMs??0)||0));
            const due=Math.max(state.since+delay,state.lastOff?state.lastOff+cooldown:0);
            state.active=old.active||due<=now;
            if(state.active)eligible.push(rule);
            else if(!next||due<next)next=due;
        }
        states.push(state);
    });
    return {states,eligible,next};
}

function gamingModifier(definitions) {
    return (Array.isArray(definitions) ? definitions : []).find(m=>m?.name==="Gaming") ?? {name:"Gaming",dnd:true};
}
