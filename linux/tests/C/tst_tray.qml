import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell" as Desktop

Item {
    width: 96
    height: 48
    QtObject {
        id: notifier
        property string icon: ""
        property string title: "Test notifier"
        property bool onlyMenu: false
        property bool hasMenu: true
        property int activations: 0
        property int secondaryActivations: 0
        property var menuRequest: null
        property var scrollRequest: null

        function activate() { activations++; }
        function secondaryActivate() { secondaryActivations++; }
        function display(window, x, y) { menuRequest = { window, x, y }; }
        function scroll(delta, horizontal) { scrollRequest = { delta, horizontal }; }
    }
    Desktop.TrayItem {
        id: item
        x: 12
        y: 3
        width: 24
        height: 24
        menuWindow: item.Window.window
        item: notifier
        theme: ({ accent: "#dddddd", background: "#222222", surface: "#333333",
                  foreground: "#ffffff", muted: "#bbbbbb", font: "sans-serif", size: 10, radius: 2 })
    }

    TestCase {
        name: "Tray"
        when: windowShown

        function init() {
            notifier.onlyMenu = false;
            notifier.hasMenu = true;
            notifier.activations = 0;
            notifier.secondaryActivations = 0;
            notifier.menuRequest = null;
            notifier.scrollRequest = null;
        }

        function checkMenu() {
            verify(notifier.menuRequest !== null);
            compare(notifier.menuRequest.window, item.Window.window);
            compare(notifier.menuRequest.x, 24);
            compare(notifier.menuRequest.y, 27);
        }

        function test_mouse() {
            mouseClick(item);
            compare(notifier.activations, 1);
            mouseClick(item, 12, 12, Qt.MiddleButton);
            compare(notifier.secondaryActivations, 1);
            mouseClick(item, 12, 12, Qt.RightButton);
            checkMenu();
            mouseWheel(item, 12, 12, 0, -120);
            compare(notifier.scrollRequest, { delta: -120, horizontal: false });
            mouseWheel(item, 12, 12, 120, 0);
            compare(notifier.scrollRequest, { delta: 120, horizontal: true });
        }

        function test_keyboard() {
            item.forceActiveFocus();
            keyClick(Qt.Key_Space);
            compare(notifier.activations, 1);
            keyClick(Qt.Key_F10, Qt.ShiftModifier);
            checkMenu();
        }

        function test_menu_only() {
            notifier.onlyMenu = true;
            mouseClick(item);
            checkMenu();
            compare(notifier.activations, 0);
            notifier.hasMenu = false;
            notifier.menuRequest = null;
            mouseClick(item);
            compare(notifier.menuRequest, null);
        }
    }
}
