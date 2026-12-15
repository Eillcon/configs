import Quickshell
import Quickshell.Io

ShellRoot {
    PersistentProperties {
        id: preferences
        reloadableId: "notification-preferences"
        property bool quiet: false
    }
    NotificationPreview { id: preview; quiet: preferences.quiet }
    NotificationHistory {
        id: history
        reading: false
        onPreviewRequested: entry => preview.offer(entry)
        onEntryRemoved: entry => {
            if (preview.current === entry) preview.clear();
        }
    }
    IpcHandler {
        target: "test"
        function count(): int { return history.entries.length; }
        function latest(): string { return history.entries[0]?.title ?? ""; }
        function banner(): string { return preview.current?.title ?? ""; }
        function quiet(): bool { return preferences.quiet; }
        function setQuiet(): void { preferences.quiet = true; }
    }
}
