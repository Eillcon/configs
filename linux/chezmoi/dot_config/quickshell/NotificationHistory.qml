import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

NotificationServer {
    id: history
    bodySupported: true
    actionsSupported: true
    keepOnReload: true
    property var entries: []
    property bool retain: false
    property int retentionLimit: 100
    property int retentionDays: 7
    property var excludedApps: []
    property var excludedPatterns: []
    property bool initialized: false
    property bool storeReady: false
    readonly property int capacity: retain ? Math.max(30,Math.min(500,retentionLimit)) : 30
    readonly property string helper: Quickshell.env("HOME")+"/.local/bin/desktop-tool"
    function allowed(entry) {
        return !entry.ephemeral && !excludedApps.some(a => String(a).toLowerCase()===entry.app.toLowerCase()) && !excludedPatterns.some(p => p && (entry.title+" "+entry.body).toLowerCase().includes(String(p).toLowerCase()));
    }
    function scheduleStore() { if (retain && storeReady) saveLater.restart(); }
    function startStore() {
        if (retain && !reader.running) { storeReady=false; reader.running=true; }
        else if (!retain) { storeReady=false; saveLater.stop(); }
    }
    Component.onCompleted: { initialized=true; startStore(); }
    onRetainChanged: if (initialized) startStore()
    onRetentionLimitChanged: scheduleStore()
    onRetentionDaysChanged: scheduleStore()
    onExcludedAppsChanged: scheduleStore()
    onExcludedPatternsChanged: scheduleStore()
    property Timer saveLater: Timer {
        interval: 750
        onTriggered: {
            if (!history.retain || !history.storeReady) return;
            if (writer.running) { restart(); return; }
            writer.payload=JSON.stringify(history.entries.filter(e=>history.allowed(e)).map(e=>({app:e.app,title:e.title,body:e.body,timestamp:e.timestamp,ephemeral:e.ephemeral})).slice(0,history.capacity));
            writer.running=true;
        }
    }
    property Process reader: Process {
        command:[history.helper,"action","history","load"]
        stdout:StdioCollector { id: stored }
        onExited: {
            if (!history.retain) return;
            try {
                const data=JSON.parse(stored.text);
                if (data.error) { console.warn("Notification retention: "+data.error); return; }
                const saved=JSON.parse(data.message);
                const records=[];
                for (const item of saved) {
                    if (!history.entries.some(e=>e.title===item.title&&e.body===item.body))
                        records.push(history.record.createObject(history,{live:null,app:item.app,title:item.title,body:item.body,timestamp:item.timestamp,unread:false}));
                }
                history.entries=history.entries.concat(records).slice(0,history.capacity);
                history.storeReady=true;
                history.scheduleStore();
            } catch(error) { console.warn("Notification retention: "+error); }
        }
    }
    property Process writer: Process {
        property string payload
        command:[history.helper,"action","history","save"]
        stdinEnabled:true
        onStarted: write(payload+"\n")
        stdout:StdioCollector { id: written }
        onExited: {
            try { const r=JSON.parse(written.text); if (r.error) console.warn("Notification retention: "+r.error); }
            catch(error) { console.warn("Notification retention: "+error); }
        }
    }
    readonly property int unread: entries.filter(entry => entry.unread).length
    required property bool reading
    signal previewRequested(var entry)
    signal entryRemoved(var entry)
    onReadingChanged: if (reading) entries.forEach(entry => entry.unread = false)

    function remove(entry) {
        if (!entries.includes(entry)) return;
        entries = entries.filter(item => item !== entry);
        entryRemoved(entry);
        if (entry.live) entry.live.dismiss();
        entry.destroy();
        scheduleStore();
    }
    function clear() {
        for (const entry of entries.slice()) remove(entry);
        if (!retain) Quickshell.execDetached([helper,"action","history","clear"]);
        else scheduleStore();
    }
    onNotification: n => {
        n.tracked = true;
        let entry = entries.find(item => item.live === n);
        if (!entry) entry = record.createObject(history, { live: n });
        entry.update();
        entries = [entry].concat(entries.filter(item => item !== entry));
        while (entries.length > capacity) remove(entries[entries.length - 1]);
        scheduleStore();
        entry.unread = !reading;
        if (!reading) previewRequested(entry);
    }
    property Component record: Component {
        QtObject {
            id: item
            required property var live
            property string app: ""
            property double timestamp: Date.now()
            property string title
            property string body
            property bool ephemeral
            property bool unread: false
            function update() {
                if (!live) return;
                unread = !history.reading;
                app = live.appName || "";
                title = [live.appName, live.summary].filter(Boolean).join("  ·  ");
                body = live.body;
                ephemeral = live.transient;
                history.scheduleStore();
                expiry.stop();
                if (live.expireTimeout > 0 || (live.expireTimeout < 0 && live.urgency !== NotificationUrgency.Critical)) {
                    expiry.interval = live.expireTimeout > 0 ? live.expireTimeout : 6000;
                    expiry.start();
                }
            }
            property Timer expiry: Timer { onTriggered: if (item.live) item.live.expire() }
            property Connections events: Connections {
                target: item.live
                function onSummaryChanged() { item.update(); }
                function onBodyChanged() { item.update(); }
                function onAppNameChanged() { item.update(); }
                function onExpireTimeoutChanged() { item.update(); }
                function onUrgencyChanged() { item.update(); }
                function onTransientChanged() { item.update(); }
                function onClosed(reason) {
                    item.expiry.stop();
                    item.live = null;
                    if (item.ephemeral || reason !== NotificationCloseReason.Expired)
                        history.remove(item);
                }
            }
        }
    }
}
