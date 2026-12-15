import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell" as Desktop

Item {
    width: 400
    height: 300
    QtObject {
        id: action
        property string text: "Open file"
        property int calls: 0
        function invoke() { calls++; }
    }
    QtObject {
        id: history
        property var entries: []
        function remove(entry) {
            entries = entries.filter(item => item !== entry);
        }
    }
    Desktop.NotificationList {
        id: centre
        anchors.fill: parent
        theme: ({ accent: "#dddddd", background: "#222222", surface: "#333333",
                  foreground: "#ffffff", muted: "#bbbbbb", font: "sans-serif", size: 10, radius: 2, padding: 10 })
        history: history
    }
    TestCase {
        name: "NotificationList"
        when: windowShown
        readonly property var search: findChild(centre, "notificationSearch")
        QtObject {
            id: entry1
            property string title: "Files · Copy complete"
            property string body: "Budget spreadsheet"
            property var live: ({ actions: [action] })
        }
        QtObject {
            id: entry2
            property string title: "Audio"
            property string body: "Device connected"
            property var live: null
        }

        function init() {
            history.entries = [entry1, entry2];
            action.calls = 0;
            centre.focusSearch();
            tryCompare(search, "activeFocus", true);
            keyClick(Qt.Key_A, Qt.ControlModifier);
            keyClick(Qt.Key_Backspace);
        }

        function test_search_and_invoke() {
            for (const key of "files budget") keyClick(key);
            compare(centre.results.length, 1);
            compare(centre.results[0].title, entry1.title);
            keyClick(Qt.Key_Return);
            compare(centre.Window.window.activeFocusItem.label, "Open file");
            keyClick(Qt.Key_Return);
            compare(action.calls, 1);
            keyClick(Qt.Key_Right);
            compare(centre.Window.window.activeFocusItem.label, "Dismiss");
            keyClick(Qt.Key_Return);
            tryCompare(search, "activeFocus", true);
            compare(history.entries.length, 1);
            compare(centre.results.length, 0);
        }

        function test_card_navigation() {
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Return);
            compare(centre.Window.window.activeFocusItem.label, "Dismiss");
            keyClick(Qt.Key_Up);
            compare(centre.Window.window.activeFocusItem.label, "Open file");
            compare(action.calls, 0);
        }
    }
}
