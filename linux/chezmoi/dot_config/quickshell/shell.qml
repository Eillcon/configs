import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    readonly property string themeDir: configDir + "/themes"
    property var theme: ({ id: "pantheon", wallpaper: "wallpaper.webp", background: "#141414", surface: "#242424", foreground: "#e8e8e8", accent: "#c4c4c4", muted: "#929292", font: "Noto Sans", size: 10, radius: 2, padding: 10 })
    property string menu: ""
    property string query: ""
    property var menuScreen: null
    readonly property int panelHeight: Math.max(30, theme.size * 2 + 10)
    property var tags: ({})
    property string title: ""
    property string pendingPower: ""
    readonly property var catalog: Array.from(DesktopEntries.applications.values).map(app => ({
        app: app,
        name: app.name.toLowerCase(),
        words: [app.name, app.id, app.genericName, ...app.keywords, app.comment].join(" ").toLowerCase()
    })).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var apps: {
        const q = query.trim().toLowerCase();
        const terms = q.split(/\s+/);
        const rank = entry => entry.name === q ? 0 : entry.name.startsWith(q) ? 1 : entry.name.includes(q) ? 2 : 3;
        const matches = catalog.filter(entry => terms.every(term => entry.words.includes(term)));
        if (q) matches.sort((a, b) => rank(a) - rank(b));
        return matches.map(entry => entry.app);
    }

    // Mouse clicks already identify their output. Resolve keyboard requests only
    // on multi-output desktops, without a persistent pointer watcher.
    function openShortcut(name) {
        if (menu === name || Quickshell.screens.length < 2) {
            toggleMenu(name);
            return;
        }
        cursor.pending = name;
        if (!cursor.running) cursor.running = true;
    }
    Process {
        id: cursor
        property string pending
        command: ["mmsg", "get", "cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                let monitor;
                try { monitor = JSON.parse(text).monitor; }
                catch (error) { console.warn("Mango cursor", error); }
                root.toggleMenu(cursor.pending, Quickshell.screens.find(s => s.name === monitor));
            }
        }
    }
    function toggleMenu(name, output) {
        pendingPower = "";
        const same = menu === name && (!output || output === menuScreen);
        menuScreen = output || Quickshell.screens[0];
        menu = same ? "" : name;
        if (menu === "apps") {
            query = "";
            appList.currentIndex = 0;
            appList.positionViewAtBeginning();
        }
    }
    function dispatch(action) {
        Quickshell.execDetached(["mmsg", "dispatch", action]);
    }
    function applyTheme(name) {
        if (themeProc.running) return;
        themeProc.command = [Quickshell.env("HOME") + "/.local/bin/theme", "apply", name];
        themeProc.running = true;
    }
    function launch(app) {
        if (!app) return;
        root.menu = "";
        if (app.runInTerminal) {
            const command = Array.from(app.command).filter(arg => !/^%[fFuU]$/.test(arg));
            Quickshell.execDetached(["foot", "-D", app.workingDirectory || Quickshell.env("HOME"), "--", ...command]);
        }
        else app.execute();
    }
    FileView {
        id: activeTheme
        path: root.themeDir + "/active.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.theme = JSON.parse(text()); } catch (error) { console.warn("Theme: " + error); } }
    }
    Process {
        id: themeProc
        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0) activeTheme.reload();
            else console.warn("Theme apply failed: " + exitCode);
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    IpcHandler {
        target: "desktop"
        function launcher(): void { root.openShortcut("apps"); }
        function notifications(): void { root.openShortcut("notes"); }
        function themes(): void { root.openShortcut("themes"); }
        function controls(): void { root.openShortcut("controls"); }
        function reloadCompositor(): void { root.dispatch("reload_config"); }
    }
    Process {
        command: ["mmsg", "watch", "focusing-client"]
        onExited: code => console.warn("Mango stream ended", command[2], code)
        stderr: SplitParser { onRead: data => console.warn("Mango IPC", data) }
        running: true
        stdout: SplitParser {
            onRead: data => {
                try { root.title = JSON.parse(data).title ?? ""; }
                catch (error) { console.warn("Mango focus", error); }
            }
        }
    }
    Process {
        command: ["mmsg", "watch", "all-tags"]
        onExited: code => console.warn("Mango stream ended", command[2], code)
        stderr: SplitParser { onRead: data => console.warn("Mango IPC", data) }
        running: true
        stdout: SplitParser {
            onRead: data => {
                try {
                    const next = {};
                    for (const output of JSON.parse(data).all_tags)
                        next[output.monitor] = output.tags;
                    root.tags = next;
                } catch (error) { console.warn("Mango tags", error); }
            }
        }
    }
    NotificationHistory { id: notices; reading: root.menu === "notes" }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "theme-wallpaper"
            mask: Region { }
            color: root.theme.background
            Image {
                anchors.fill: parent
                source: "file://" + root.themeDir + "/" + root.theme.id + "/" + root.theme.wallpaper
                fillMode: Image.PreserveAspectCrop
                retainWhileLoading: true
                asynchronous: true
            }
        }
    }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; left: true; right: true }
            id: panel
            readonly property bool compact: width < 68 * root.theme.size
            implicitHeight: root.panelHeight
            WlrLayershell.namespace: "theme-panel"
            color: root.theme.background
            Item {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                RowLayout {
                    id: leftGroup
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    BarButton { theme: root.theme; label: "Apps"; selected: root.menu === "apps"; onClicked: root.toggleMenu("apps", panel.screen) }
                    Repeater {
                        model: 9
                        delegate: BarButton {
                            theme: root.theme
                            required property int index
                            Layout.preferredWidth: panel.compact ? Math.max(19, root.theme.size * 2) : implicitWidth
                            readonly property var tag: root.tags[panel.screen.name]?.[index]
                            selected: tag?.is_active ?? false
                            occupied: (tag?.client_count ?? 0) > 0
                            label: String(index + 1)
                            onClicked: root.dispatch("view," + (index + 1) + ",0")
                        }
                    }
                }
                Text {
                    id: centerClock
                    anchors.centerIn: parent
                    visible: x > leftGroup.width + 4 && x + width < rightGroup.x - 4
                    text: Qt.formatDateTime(clock.date, panel.width < 860 ? "HH:mm" : "ddd d MMM  HH:mm")
                    color: root.theme.foreground
                    font.family: root.theme.font
                    font.pointSize: root.theme.size
                }
                Text {
                    anchors.left: leftGroup.right
                    anchors.right: centerClock.left
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    visible: centerClock.visible && width > 16
                    text: root.title
                    elide: Text.ElideRight
                    clip: true
                    color: root.theme.muted
                    font.family: root.theme.font
                    font.pointSize: root.theme.size
                    textFormat: Text.PlainText
                }
                RowLayout {
                    id: rightGroup
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    BarButton { theme: root.theme; label: panel.compact ? "Theme" : root.theme.id.toUpperCase(); selected: root.menu === "themes"; onClicked: root.toggleMenu("themes", panel.screen) }
                    BarButton { theme: root.theme; label: notices.unread ? "Notes " + notices.unread : "Notes"; selected: root.menu === "notes"; onClicked: root.toggleMenu("notes", panel.screen) }
                    BarButton { theme: root.theme; label: panel.compact ? "Sys" : "System"; selected: root.menu === "controls"; onClicked: root.toggleMenu("controls", panel.screen) }
                    BarButton { theme: root.theme; label: "Power"; selected: root.menu === "power"; onClicked: root.toggleMenu("power", panel.screen) }
                }
            }
        }
    }
    PanelWindow {
        id: overlay
        screen: root.menuScreen ?? Quickshell.screens[0] ?? null
        visible: root.menu !== ""
        anchors { top: true; right: root.menu !== "apps" }
        margins { top: root.panelHeight + 6; right: 6 }
        implicitWidth: minWidth()
        implicitHeight: Math.min((screen?.height ?? 800) - root.panelHeight - 12,
            root.menu === "themes" ? 218 : root.menu === "apps" ? 400 : root.menu === "notes" ? 330 : root.menu === "controls" ? (controls.item?.implicitHeight ?? 130) + root.theme.padding * 2 + 40 : 180)
        function minWidth() { return Math.min(root.menu === "themes" ? 640 : 480, screen ? screen.width - 20 : 480); }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: "theme-menu"
        color: "transparent"
        function focusMenu() {
            if (!visible) return;
            if (root.menu === "apps") search.forceActiveFocus();
            else if (root.menu === "themes") themeTiles.focusTile(Math.max(0, themeTiles.model.indexOf(root.theme.id)));
            else frame.forceActiveFocus();
        }
        onVisibleChanged: if (visible) Qt.callLater(overlay.focusMenu)
        Rectangle {
            id: frame
            anchors.fill: parent
            color: root.theme.background
            border.color: root.theme.accent
            border.width: 1
            radius: root.theme.radius
            focus: true
            Keys.onEscapePressed: root.menu = ""
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.theme.padding
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: ({apps:"Applications", themes:"Themes", controls:"System", notes:"Notifications", power:"Power"})[root.menu] || ""; color: root.theme.accent; font.family: root.theme.font; font.pointSize: root.theme.size + 2 }
                    BarButton { theme: root.theme; label: "Close"; onClicked: root.menu = "" }
                }
                Rectangle {
                    visible: root.menu === "apps"
                    Layout.fillWidth: true
                    implicitHeight: 34
                    color: root.theme.surface
                    radius: root.theme.radius
                    TextInput {
                        id: search
                        anchors.fill: parent
                        anchors.margins: 7
                        color: root.theme.foreground
                        font.family: root.theme.font
                        font.pointSize: root.theme.size
                        text: root.query
                        clip: true
                        onTextEdited: { root.query = text; appList.currentIndex = appList.count ? 0 : -1; }
                        Keys.onDownPressed: appList.currentIndex = Math.min(appList.count - 1, appList.currentIndex + 1)
                        Keys.onUpPressed: appList.currentIndex = Math.max(0, appList.currentIndex - 1)
                        onAccepted: root.launch(root.apps[appList.currentIndex])
                        Keys.onPressed: event => {
                            if (event.key !== Qt.Key_PageUp && event.key !== Qt.Key_PageDown) return;
                            const step = Math.max(1, Math.floor(appList.height / 30));
                            const next = appList.currentIndex + (event.key === Qt.Key_PageUp ? -step : step);
                            appList.currentIndex = Math.min(appList.count - 1, Math.max(0, next));
                            event.accepted = true;
                        }
                        Keys.onEscapePressed: root.menu = ""
                    }
                    Text { anchors.left: search.left; anchors.verticalCenter: search.verticalCenter; visible: !search.text; text: "Search installed applications…"; color: root.theme.muted; font.family: root.theme.font; font.pointSize: root.theme.size }
                }
                ListView {
                    id: appList
                    visible: root.menu === "apps"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: root.apps
                    highlightMoveDuration: 0
                    Text {
                        anchors.centerIn: parent
                        visible: !appList.count
                        text: "No matching applications"
                        font.family: root.theme.font
                        font.pointSize: root.theme.size
                        color: root.theme.muted
                    }
                    currentIndex: 0
                    delegate: Rectangle {
                        id: appRow
                        required property var modelData
                        required property int index
                        width: appList.width
                        height: 30
                        color: appList.currentIndex === index || appMouse.containsMouse ? root.theme.surface : "transparent"
                        Rectangle {
                            width: 3
                            height: parent.height
                            visible: appList.currentIndex === appRow.index
                            color: root.theme.accent
                        }
                        Text {
                            anchors { left: parent.left; right: parent.right; margins: 10; verticalCenter: parent.verticalCenter }
                            text: appRow.modelData.name
                            elide: Text.ElideRight
                            color: root.theme.foreground
                            font.family: root.theme.font
                            font.pointSize: root.theme.size
                            textFormat: Text.PlainText
                        }
                        MouseArea { id: appMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.launch(appRow.modelData) }
                    }
                }
                RowLayout {
                    visible: root.menu === "themes"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8
                    Repeater {
                        id: themeTiles
                        model: ["pantheon", "f40", "iss"]
                        function focusTile(index) {
                            if (count) itemAt((index + count) % count)?.forceActiveFocus();
                        }
                        delegate: Rectangle {
                            id: tile
                            activeFocusOnTab: true
                            required property int index
                            Keys.onLeftPressed: themeTiles.focusTile(index - 1)
                            Keys.onUpPressed: themeTiles.focusTile(index - 1)
                            Keys.onRightPressed: themeTiles.focusTile(index + 1)
                            Keys.onDownPressed: themeTiles.focusTile(index + 1)
                            Keys.onEnterPressed: choose()
                            Keys.onReturnPressed: choose()
                            Keys.onSpacePressed: choose()
                            function choose() { root.applyTheme(modelData); root.menu = ""; }
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: root.theme.surface
                            border.color: activeFocus ? root.theme.foreground : root.theme.id === modelData ? root.theme.accent : root.theme.surface
                            border.width: activeFocus ? 2 : 1
                            radius: root.theme.radius
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 4
                                Image { Layout.fillWidth: true; Layout.fillHeight: true; sourceSize.width: 400; source: "file://" + root.themeDir + "/" + tile.modelData + "/wallpaper.webp"; fillMode: Image.PreserveAspectCrop; clip: true; asynchronous: true }
                                Text { Layout.alignment: Qt.AlignHCenter; text: tile.modelData.toUpperCase(); color: root.theme.id === tile.modelData ? root.theme.accent : root.theme.foreground; font.family: root.theme.font; font.pointSize: root.theme.size }
                            }
                            MouseArea { anchors.fill: parent; onClicked: tile.choose() }
                        }
                    }
                }
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: root.menu === "controls"
                    visible: root.menu === "controls"
                    id: controls
                    sourceComponent: SystemControls { theme: root.theme }
                }
                NotificationList {
                    visible: root.menu === "notes"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    theme: root.theme
                    history: notices
                }
                BarButton {
                    theme: root.theme
                    visible: root.menu === "notes" && notices.entries.length > 0
                    label: "Clear history"
                    onClicked: notices.clear()
                }
                ColumnLayout {
                    visible: root.menu === "power"
                    Layout.fillWidth: true
                    BarButton { theme: root.theme; label: "Lock"; onClicked: { root.menu = ""; Quickshell.execDetached(["hyprlock", "--immediate-render", "--no-fade-in"]); } }
                    RowLayout {
                        BarButton { theme: root.theme; label: "Restart"; onClicked: root.pendingPower = "reboot" }
                        BarButton { theme: root.theme; label: "Shut down"; onClicked: root.pendingPower = "poweroff" }
                    }
                    RowLayout {
                        visible: root.pendingPower !== ""
                        Text { text: "Confirm " + root.pendingPower + "?"; color: root.theme.foreground; font.family: root.theme.font; font.pointSize: root.theme.size }
                        BarButton { theme: root.theme; label: "Confirm"; onClicked: { let action = root.pendingPower; root.pendingPower = ""; root.menu = ""; Quickshell.execDetached(["systemctl", action]); } }
                        BarButton { theme: root.theme; label: "Cancel"; onClicked: root.pendingPower = "" }
                    }
                }
                Item { Layout.fillHeight: true; visible: root.menu === "power" }
            }
        }
        Connections {
            target: root
            function onMenuChanged() { Qt.callLater(overlay.focusMenu); }
        }
    }
}
