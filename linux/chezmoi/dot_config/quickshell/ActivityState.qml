import QtQuick
import Quickshell
import "ProfileRules.js" as Rules

Scope {
    id: state
    required property var preferences
    property var clipboardEntries: []
    property bool clipboardEnabled: preferences.clipboard.enabled === true
    property string baseProfile: "General"
    property var modifiers: []
    property date now: new Date()
    property var clients: []
    property var focused: null
    readonly property bool automaticGaming: Rules.gameActive(preferences.data.gamingMatch ?? [], clients)
    readonly property bool gaming: automaticGaming || modifiers.some(m => m.name === "Gaming")
    readonly property var profile: preferences.profiles.find(p => p.name === baseProfile) ?? preferences.profiles[0] ?? ({})
    readonly property bool quiet: Rules.resolve(profile.dnd === true, preferences.rules, {now: now, focused: focused, gaming: gaming}) || modifiers.some(m => m.dnd === true)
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
    function remember(text) {
        if (!clipboardEnabled || !text || text.length > 8192) return;
        if ((preferences.clipboard.excludePatterns ?? []).some(p => text.toLowerCase().includes(String(p).toLowerCase()))) return;
        const old = clipboardEntries.find(item => item.text === text);
        const next = [{text, pinned: old?.pinned ?? false}].concat(clipboardEntries.filter(item => item.text !== text));
        const max = Math.max(1, Math.min(100, Number(preferences.clipboard.maxEntries ?? 40)));
        clipboardEntries = next.filter(item => item.pinned).concat(next.filter(item => !item.pinned)).slice(0,max);
    }
    function pin(text) { clipboardEntries = clipboardEntries.map(item => item.text === text ? ({text, pinned: !item.pinned}) : item); }
    function remove(text) { clipboardEntries = clipboardEntries.filter(item => item.text !== text); }
    onClipboardEnabledChanged: if (!clipboardEnabled) clipboardEntries = []
    function toggleGaming() {
        modifiers = modifiers.some(m => m.name === "Gaming") ? modifiers.filter(m => m.name !== "Gaming") : modifiers.concat([{name:"Gaming",dnd:true}]);
    }
}
