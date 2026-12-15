import QtQuick
import Quickshell.Services.Notifications

NotificationServer {
    id: history
    bodySupported: true
    actionsSupported: true
    keepOnReload: true
    property var entries: []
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
    }
    function clear() {
        for (const entry of entries.slice()) remove(entry);
    }
    onNotification: n => {
        n.tracked = true;
        let entry = entries.find(item => item.live === n);
        if (!entry) entry = record.createObject(history, { live: n });
        entry.update();
        entries = [entry].concat(entries.filter(item => item !== entry));
        if (entries.length > 30) remove(entries[entries.length - 1]);
        entry.unread = !reading;
        if (!reading) previewRequested(entry);
    }
    property Component record: Component {
        QtObject {
            id: item
            required property var live
            property string title
            property string body
            property bool ephemeral
            property bool unread: false
            function update() {
                if (!live) return;
                unread = !history.reading;
                title = [live.appName, live.summary].filter(Boolean).join("  ·  ");
                body = live.body;
                ephemeral = live.transient;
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
