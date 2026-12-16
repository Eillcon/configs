import QtQuick
import Quickshell
import Quickshell.Io
import "ProfileRules.js" as Rules

Scope {
    id: state
    required property var preferences
    property var clipboardEntries: []
    property bool clipboardEnabled: preferences.clipboard.enabled === true
    required property var session
    readonly property string baseProfile: session.baseProfile
    function selectProfile(name) { session.baseProfile = name; }
    property var modifiers: []
    property date now: new Date()
    property var clients: []
    property var focused: null
    readonly property bool automaticGaming: Rules.gameActive(preferences.data.gamingMatch ?? [], clients)
    readonly property bool manualGaming: modifiers.some(m => m.name === "Gaming")
    readonly property bool gaming: automaticGaming || manualGaming
    readonly property var gamingDefinition: Rules.gamingModifier(preferences.data.modifiers)
    readonly property var profile: preferences.profiles.find(p => p.name === baseProfile) ?? preferences.profiles[0] ?? ({})
    property string networkStatus:"unavailable"
    property string bluetoothStatus:"unavailable"
    readonly property var context:({now:now,focused:focused,gaming:gaming,network:networkStatus,bluetooth:bluetoothStatus,timer:remaining>0&&!paused})
    readonly property var configuredRules:preferences.rules
    property var ruleStates:[]
    property var eligibleRules:[]
    property bool rulesReady:false
    function refreshRules(reset=false){
        if(!rulesReady)return;
        if(reset)ruleStates=[];
        const result=Rules.schedule(configuredRules,context,ruleStates,Date.now());
        ruleStates=result.states;eligibleRules=result.eligible;
        ruleDeadline.stop();
        if(result.next){ruleDeadline.interval=Math.max(1,result.next-Date.now());ruleDeadline.start();}
    }
    onContextChanged:refreshRules()
    onConfiguredRulesChanged:refreshRules(true)
    Component.onCompleted:{rulesReady=true;refreshRules(true)}
    Timer {id:ruleDeadline;onTriggered:state.refreshRules()}
    readonly property var effects:Rules.resolveEffects(profile,eligibleRules,context,modifiers,automaticGaming?gamingDefinition:null)
    readonly property bool quiet:effects.dnd
    property var effectHistory:[]
    property string lastEffects:""
    onEffectsChanged:{
        const value=JSON.stringify(effects);
        if(lastEffects&&lastEffects!==value)effectHistory=[{at:new Date().toISOString(),state:value}].concat(effectHistory).slice(0,50);
        lastEffects=value;
    }
    function toggleModifier(name) {
        const definition=(preferences.data.modifiers??[]).find(m=>m.name===name);
        if(!definition)return;
        modifiers=modifiers.some(m=>m.name===name)?modifiers.filter(m=>m.name!==name):modifiers.concat([definition]);
    }
    property int remaining: 0
    property double deadline: 0
    property bool paused: false
    signal timerFinished()
    function startTimer(minutes) {
        if (!Number.isFinite(minutes) || minutes < 1 || minutes > 240) return;
        remaining = Math.round(minutes * 60); deadline = Date.now() + remaining * 1000; paused = false;
    }
    function pauseTimer() { if (remaining > 0) paused = !paused; if (!paused && remaining) deadline = Date.now() + remaining * 1000; }
    function cancelTimer() { remaining = 0; deadline = 0; paused = false; }
    function timerLabel() { return Math.floor(remaining / 60) + ":" + String(remaining % 60).padStart(2, "0"); }
    Timer {
        interval: 1000
        repeat: true
        running: state.remaining > 0 && !state.paused
        onTriggered: {
            state.remaining = Math.max(0, Math.ceil((state.deadline - Date.now()) / 1000));
            if (!state.remaining) state.timerFinished();
        }
    }
    property bool automaticClipboard: preferences.clipboard.automatic === true
    property string clipboardWarning: ""
    readonly property string helper: Quickshell.env("HOME")+"/.local/bin/desktop-tool"
    function acceptEvent(data) {
        if (!clipboardEnabled || !automaticClipboard) return;
        try {
            const event=JSON.parse(data);
            if(event.kind==="text") remember(event.text);
            else if(event.kind==="image" && preferences.clipboard.images===true && event.data)
                addEntry({id:event.id,kind:"image",text:event.text,data:event.data});
        } catch(e) { }
    }
    Process {
        id:textWatch
        command:["wl-paste","--no-newline","--type","text","--watch",state.helper,"clipboard-event","text"]
        running:state.clipboardEnabled&&state.automaticClipboard
        stdout:SplitParser {onRead:data=>state.acceptEvent(data)}
        onExited: if(state.clipboardEnabled&&state.automaticClipboard) state.clipboardWarning="Text clipboard watcher stopped; check data-control support."
    }
    Process {
        id:imageWatch
        command:["wl-paste","--no-newline","--type","image/png","--watch",state.helper,"clipboard-event","image"]
        running:state.clipboardEnabled&&state.automaticClipboard&&state.preferences.clipboard.images===true
        stdout:SplitParser {onRead:data=>state.acceptEvent(data)}
        onExited: if(state.clipboardEnabled&&state.automaticClipboard&&state.preferences.clipboard.images===true) state.clipboardWarning="Image clipboard watcher stopped."
    }
    Process {
        id:imageCopy
        property string payload:""
        command:[state.helper,"action","clipboard-copy-image"]
        stdinEnabled:true
        onStarted:write(payload+"\n")
        onExited:(code,status)=>{payload="";if(code!==0)state.clipboardWarning="Image copy failed."}
    }
    function addEntry(entry) {
        const old=clipboardEntries.find(item=>item.id===entry.id);
        entry.pinned=old?.pinned??false;
        const next=[entry].concat(clipboardEntries.filter(item=>item.id!==entry.id));
        const max=Math.max(1,Math.min(100,Number(preferences.clipboard.maxEntries??40)));
        let images=0;
        clipboardEntries=next.filter(item=>item.pinned).concat(next.filter(item=>!item.pinned)).filter(item=>item.kind!=="image"||++images<=4).slice(0,max);
    }
    function copyEntry(id) {
        const entry=clipboardEntries.find(item=>item.id===id);
        if(!entry)return;
        if(entry.kind==="image") {
            if(imageCopy.running)return;
            imageCopy.payload=entry.data;imageCopy.running=true;
        } else Quickshell.clipboardText=entry.text;
    }
    function remember(text) {
        if (!clipboardEnabled || !text || text.length > 8192) return;
        if ((preferences.clipboard.excludePatterns ?? []).some(p => text.toLowerCase().includes(String(p).toLowerCase()))) return;
        addEntry({id:"text:"+text,kind:"text",text:text});
    }
    function pin(id) { clipboardEntries = clipboardEntries.map(item => item.id === id ? Object.assign({},item,{pinned:!item.pinned}) : item); }
    function remove(id) { clipboardEntries = clipboardEntries.filter(item => item.id !== id); }
    onClipboardEnabledChanged: if (!clipboardEnabled) clipboardEntries = []
    function toggleGaming() {
        modifiers = manualGaming ? modifiers.filter(m => m.name !== "Gaming") : modifiers.concat([gamingDefinition]);
    }
}
