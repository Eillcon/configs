import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "Shortcuts.js" as Shortcuts

ShellRoot {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    readonly property string themeDir: configDir + "/themes"
    property var theme: ({ id: "pantheon", wallpaper: "wallpaper.webp", background: "#141414", surface: "#242424", foreground: "#e8e8e8", accent: "#c4c4c4", muted: "#929292", font: "Noto Sans", size: 10, radius: 2, padding: 10 })
    property string menu: ""
    property var menuScreen: null
    property string controlSection: "audio"
    property string toolPage: "system"
    DesktopPreferences { id: prefs }
    ControllerState { id: controllers; enabled: (root.menu === "tools" && root.toolPage === "controller") || (prefs.data.controller?.background === true && Quickshell.screens.some(s=>!mango.fullscreenOutputs.has(s.name))) }
    DesktopSession { id: desktopSession }
    ActivityState { id: desktopActivity; session: desktopSession; preferences: prefs; now: clock.date; clients: mango.allClients; focused: mango.focusedClient; onTimerFinished: Quickshell.execDetached(["notify-send","Pomodoro","Focus session complete"]) }
    function openTools(page) { toolPage = page; menu = "tools"; }
    readonly property int panelHeight: Math.max(24, Math.min(64, Number(prefs.panel.height ?? 30)))
    readonly property var catalog: Array.from(DesktopEntries.applications.values).map(app => ({
        app: app,
        label: app.name,
        name: app.name.toLowerCase(),
        words: [app.name, app.id, app.genericName, ...app.keywords, app.comment].join(" ").toLowerCase()
    })).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var launcherActions: [
        { action: "controls", label: "System controls", name: "system controls", words: "system controls settings audio network bluetooth" },
        { action: "display", label: "Display settings", name: "display settings", words: "display settings monitor resolution refresh rate scale orientation" },
        { action: "notes", label: "Notifications", name: "notifications", words: "notifications history" },
        { action: "themes", label: "Choose a theme", name: "choose a theme", words: "choose a theme wallpaper appearance" },
        { action: "calendar", label: "Calendar", name: "calendar", words: "calendar date day month today" },
        { action: "tool-workspace", label: "Workspace layouts and presets", name: "workspace layouts and presets", words: "workspace layouts and presets" },
        { action: "tool-media", label: "Media player", name: "media player", words: "media player" },
        { action: "tool-mixer", label: "Application audio mixer", name: "application audio mixer", words: "application audio mixer" },
        { action: "tool-clipboard", label: "Clipboard history", name: "clipboard history", words: "clipboard history" },
        { action: "tool-capture", label: "Screenshot capture OCR annotation colour picker", name: "screenshot capture ocr annotation colour picker", words: "screenshot capture ocr annotation colour picker" },
        { action: "tool-timer", label: "Pomodoro timer", name: "pomodoro timer", words: "pomodoro timer" },
        { action: "tool-profiles", label: "Functional profiles", name: "functional profiles", words: "functional profiles" },
        { action: "tool-games", label: "Game library", name: "game library", words: "game library" },
        { action: "tool-controller", label: "Controller testing", name: "controller testing", words: "controller testing" },
        { action: "tool-phone", label: "Phone integration", name: "phone integration", words: "phone integration" },
        { action: "tool-system", label: "System diagnostics resources", name: "system diagnostics resources", words: "system diagnostics resources" },
        { action: "tool-packages", label: "Package management", name: "package management", words: "package management" },
        { action: "tool-storage", label: "Storage analysis", name: "storage analysis", words: "storage large files disk cache shader prefixes" },
        { action: "tool-recovery", label: "Configuration recovery", name: "configuration recovery", words: "configuration recovery checkpoint git diff snapshots backup" },
        { action: "tool-theme", label: "Visual theme editor", name: "visual theme editor", words: "visual theme editor wallpaper extraction colours palette" },
        { action: "tool-settings", label: "Automation and preferences", name: "automation and preferences", words: "automation preferences rule editor shortcuts configuration" },
        { action: "tool-shortcuts", label:"Shortcut editor", name:"shortcut editor", words:"shortcut editor keybindings conflict raw config" },
        { action: "tool-recording", label: "Recording and instant replay", name: "recording and instant replay", words: "recording instant replay screen capture video clips" }
    ]

    // Mouse clicks already identify their output. Resolve keyboard requests only
    // on multi-output desktops, without a persistent pointer watcher.
    function openShortcut(name) {
        if (!mango.available || menu === name || Quickshell.screens.length < 2) {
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
        const same = menu === name && (!output || output === menuScreen);
        menuScreen = output || Quickshell.screens[0];
        menu = same ? "" : name;
    }
    function runPower(action) {
        switch (action) {
        case "lock":
            Quickshell.execDetached(["hyprlock", "--immediate-render", "--no-fade-in"]);
            break;
        case "logout":
            dispatch("quit");
            break;
        case "sleep":
            Quickshell.execDetached(["systemctl", "suspend"]);
            break;
        case "reboot":
        case "poweroff":
            Quickshell.execDetached(["systemctl", action]);
            break;
        default:
            return;
        }
        menu = "";
    }
    function openControls(section, output) {
        if (menu === "controls" && menuScreen === output && controlSection !== section) {
            controlSection = section;
            Qt.callLater(overlay.focusMenu);
            return;
        }
        controlSection = section;
        toggleMenu("controls", output);
    }
    function dispatch(action) {
        if (mango.available) Quickshell.execDetached(["mmsg", "dispatch", action]);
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
        function setDoNotDisturb(enabled: bool): void { notificationPreferences.quiet = enabled; notificationPreferences.overrideActive = true; }
        function doNotDisturb(): bool { return notificationPreview.quiet; }
        function themes(): void { root.openShortcut("themes"); }
        function controls(): void {
            if (root.menu !== "controls") root.controlSection = "audio";
            root.openShortcut("controls");
        }
        function network(): void { root.controlSection = "network"; root.openShortcut("controls"); }
        function bluetooth(): void { root.controlSection = "bluetooth"; root.openShortcut("controls"); }
        function tools(): void { root.toolPage = "system"; root.openShortcut("tools"); }
        function display(): void { root.controlSection = "display"; root.openShortcut("controls"); }
        function calendar(): void { root.openShortcut("calendar"); }
        function tray(): void { root.openShortcut("tray"); }
        function reloadCompositor(): void { root.dispatch("reload_config"); }
    }
    MangoState { id: mango; permanentCount: Math.max(1, Math.min(9, Number(prefs.panel.permanentWorkspaces ?? 4))); available: !!Quickshell.env("MANGO_INSTANCE_SIGNATURE") }
    SystemState { id: systemState }
    NotificationHistory {
        id: notices
        reading: root.menu === "notes"
        retain: prefs.data.notifications?.retain === true
        retentionLimit: Number(prefs.data.notifications?.maxEntries ?? 100)
        retentionDays: Number(prefs.data.notifications?.days ?? 7)
        excludedApps: prefs.data.notifications?.excludedApps ?? []
        excludedPatterns: prefs.data.notifications?.excludedPatterns ?? []
        onPreviewRequested: entry => {
            root.previewScreen = Quickshell.screens.find(screen => screen.name === mango.focusedClient?.monitor)
                ?? Quickshell.screens[0] ?? null;
            notificationPreview.offer(entry);
        }
        onEntryRemoved: entry => {
            if (notificationPreview.current === entry) notificationPreview.clear();
        }
    }
    PersistentProperties {
        id: notificationPreferences
        reloadableId: "notification-preferences"
        property bool quiet: false
        property bool overrideActive: false
    }
    property var previewScreen: null
    NotificationPreview {
        id: notificationPreview
        quiet: notificationPreferences.overrideActive ? notificationPreferences.quiet : desktopActivity.quiet
        allowed: (!mango.available || mango.clientsReady) && !!root.previewScreen && root.menu === "" && !mango.fullscreenOutputs.has(root.previewScreen.name)
    }

    PanelWindow {
        id: bannerWindow
        screen: root.previewScreen
        visible: notificationPreview.current !== null
        anchors.top: true
        margins.top: root.panelHeight + 6
        implicitWidth: Math.max(1, Math.min(375, (screen?.width ?? 395) - 20))
        implicitHeight: banner.implicitHeight
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "notification-banner"

        NotificationBanner {
            id: banner
            anchors.fill: parent
            theme: root.theme
            entry: notificationPreview.current
            onOpenRequested: root.toggleMenu("notes", bannerWindow.screen)
            onHideRequested: notificationPreview.clear()
        }
    }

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
            Loader {
                active: prefs.data.controller?.background === true && !!controllers.dualsense && !mango.fullscreenOutputs.has(modelData.name)
                anchors.bottom: parent.bottom
                anchors.right: (prefs.data.controller?.position ?? "bottom-right") === "bottom-right" ? parent.right : undefined
                anchors.left: prefs.data.controller?.position === "bottom-left" ? parent.left : undefined
                anchors.margins: Number(prefs.data.controller?.margin ?? 24)
                width: Math.max(100,Math.min(500,Number(prefs.data.controller?.width ?? 230)))
                height: width*170/300
                opacity: Math.max(.05,Math.min(1,Number(prefs.data.controller?.opacity ?? .55)))
                sourceComponent: ControllerView { theme: root.theme; snapshot: controllers.dualsense; settings: prefs.data.controller ?? ({}); background:true }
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
            visible: prefs.panel.hideFullscreen === false || !mango.fullscreenOutputs.has(modelData.name)
            readonly property bool compact: width < 68 * root.theme.size
            readonly property bool narrow: width < 50 * root.theme.size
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
                    BarButton { theme: root.theme; visible: prefs.panel.showLauncher !== false; label: "▦"; Accessible.name: qsTr("Applications"); selected: root.menu === "apps"; onClicked: root.toggleMenu("apps", panel.screen) }
                    Repeater {
                        model: mango.visibleTags(panel.modelData.name)
                        delegate: BarButton {
                            required property var modelData
                            theme: root.theme
                            pill: true
                            selected: modelData.is_active ?? false
                            occupied: (modelData.client_count ?? 0) > 0
                            label: String(modelData.index)
                            onClicked: root.dispatch("view," + modelData.index + ",0")
                        }
                    }
                }
                BarButton {
                    id: centerClock
                    anchors.centerIn: parent
                    visible: x > leftGroup.width + 4 && x + width < rightGroup.x - 4
                    theme: root.theme
                    label: Qt.formatDateTime(clock.date, panel.width < 860 ? "HH:mm" : "ddd d MMM  HH:mm")
                    selected: root.menu === "calendar" && root.menuScreen === panel.screen
                    Accessible.name: qsTr("Calendar, %1").arg(label)
                    onClicked: root.toggleMenu("calendar", panel.screen)
                }
                Text {
                    anchors.left: leftGroup.right
                    anchors.right: centerClock.left
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    visible: prefs.panel.showTitle !== false && centerClock.visible && width > 16
                    text: mango.focusedClient?.monitor === panel.modelData.name ? (mango.focusedClient.title ?? "") : ""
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
                    BarButton { theme: root.theme; visible: prefs.panel.showActivities !== false && desktopActivity.remaining > 0 && !panel.narrow; label: desktopActivity.timerLabel(); pill: true; selected: true; onClicked: { root.menuScreen = panel.screen; root.openTools("timer"); } }
                    BarButton { theme: root.theme; visible: prefs.panel.showActivities !== false && desktopActivity.gaming && !panel.narrow; label: "Gaming"; pill: true; selected: true; onClicked: { root.menuScreen = panel.screen; root.openTools("profiles"); } }
                    Tray {
                        visible: prefs.panel.showTray !== false
                        theme: root.theme
                        menuWindow: panel
                        showEmptyButton: true
                        inlineLimit: panel.compact ? 1 : 3
                        emptySelected: root.menu === "tray" && root.menuScreen === panel.screen
                        onEmptyClicked: root.toggleMenu("tray", panel.screen)
                    }
                    PanelStatus {
                        visible: prefs.panel.showStatus !== false
                        theme: root.theme
                        system: systemState
                        compact: panel.compact
                        onRequested: section => root.openControls(section, panel.screen)
                    }
                    BarButton {
                        theme: root.theme
                        visible: prefs.panel.showNotes !== false && !panel.narrow
                        label: notificationPreview.quiet ? (notices.unread ? "DND " + notices.unread : "DND")
                            : notices.unread ? "Notes " + notices.unread : "Notes"
                        selected: root.menu === "notes"
                        onClicked: root.toggleMenu("notes", panel.screen)
                    }
                }
            }
        }
    }
    PanelWindow {
        id: overlay
        screen: root.menuScreen ?? Quickshell.screens[0] ?? null
        visible: root.menu !== ""
        readonly property bool launcherOpen: root.menu === "apps"
        readonly property bool calendarOpen: root.menu === "calendar"
        readonly property bool clickAway: launcherOpen || calendarOpen
        readonly property int popupHeight: Math.max(1, Math.min((screen?.height ?? 800) - root.panelHeight - 12,
            root.menu === "themes" ? 218 : launcherOpen ? 400 : calendarOpen ? 276 : root.menu === "notes" ? 330
            : root.menu === "controls" ? Math.max(118, Math.min(root.controlSection === "display" ? 660 : 292, (controls.item?.implicitHeight ?? 100) + root.theme.padding * 2 + 34))
            : root.menu === "tools" ? 650 : root.menu === "tray" ? 118 : 180))
        anchors { top: true; right: true; left: overlay.clickAway; bottom: overlay.clickAway }
        margins { top: overlay.clickAway ? 0 : root.panelHeight + 6; right: overlay.clickAway ? 0 : 6 }
        implicitWidth: minWidth()
        implicitHeight: popupHeight
        function minWidth() {
            const preferred = root.menu === "themes" ? 640 : calendarOpen ? 344 : root.menu === "tray" ? 300 : root.menu === "tools" ? 760 : root.menu === "controls" && root.controlSection === "display" ? 610 : 480;
            return Math.max(1, Math.min(preferred, (screen?.width ?? preferred + 20) - 20));
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: "theme-menu"
        color: "transparent"
        function focusMenu() {
            if (!visible) return;
            if (launcherOpen) launcher.item?.focusSearch();
            else if (calendarOpen) calendar.item?.forceActiveFocus();
            else if (root.menu === "power") powerMenu.item?.focusFirst();
            else if (root.menu === "controls") controls.item?.focusSection();
            else if (root.menu === "notes") notificationList.item?.focusSearch();
            else if (root.menu === "themes") themeTiles.focusTile(Math.max(0, themeTiles.model.indexOf(root.theme.id)));
            else frame.forceActiveFocus();
        }
        onVisibleChanged: if (visible) Qt.callLater(overlay.focusMenu)
        MouseArea {
            anchors.fill: parent
            enabled: overlay.clickAway
            onClicked: root.menu = ""
        }
        Rectangle {
            id: frame
            width: overlay.clickAway ? overlay.minWidth() : parent.width
            height: overlay.clickAway ? Math.min(parent.height, overlay.popupHeight) : parent.height
            x: overlay.clickAway ? (parent.width - width) / 2 : 0
            y: overlay.launcherOpen ? Math.max(0, (parent.height - height) / 2)
                : overlay.calendarOpen ? root.panelHeight + 6 : 0
            color: root.theme.background
            border.color: root.theme.accent
            border.width: 1
            radius: root.theme.radius
            focus: true
            Keys.onEscapePressed: root.menu = ""
            MouseArea { anchors.fill: parent; enabled: overlay.clickAway }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.theme.padding
                spacing: 8
                RowLayout {
                    visible: !overlay.clickAway
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: ({ themes:"Themes", controls:"System", notes:"Notifications", power:"Power", tray:"System tray", tools:"Desktop tools"})[root.menu] || ""; color: root.theme.accent; font.family: root.theme.font; font.pointSize: root.theme.size + 2 }
                    BarButton { theme: root.theme; label: "Close"; onClicked: root.menu = "" }
                }
                Loader {
                    active: root.menu === "tray"
                    visible: active
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: ColumnLayout {
                        Flickable {
                            Layout.fillWidth: true
                            implicitHeight: popupTray.implicitHeight
                            visible: popupTray.activeItems.length > 0
                            clip: true
                            contentWidth: popupTray.implicitWidth
                            contentHeight: height
                            boundsBehavior: Flickable.StopAtBounds
                            Tray { id: popupTray; theme: root.theme; menuWindow: overlay }
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: popupTray.activeItems.length === 0
                            text: qsTr("No active tray icons. Icons appear when an application publishes one.")
                            wrapMode: Text.WordWrap
                            color: root.theme.muted
                            font.family: root.theme.font
                            font.pointSize: root.theme.size
                        }
                        Item { Layout.fillHeight: true }
                    }
                }
                Loader {
                    id: launcher
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: active
                    active: overlay.launcherOpen
                    onLoaded: Qt.callLater(overlay.focusMenu)
                    sourceComponent: Launcher {
                        id: launcherView
                        theme: root.theme
                        applications: root.catalog
                        actions: root.launcherActions
                        clipboardEntries: desktopActivity.clipboardEntries
                        ranking: desktopSession.ranks
                        onSearchRequested: (kind, query, request) => searchProvider.submit(kind, query, request)
                        Process {
                            id: searchProvider
                            property string inFlight: ""
                            property var queued: null
                            function submit(kind, query, request) {
                                if (running) { queued = {kind, query, request}; return; }
                                queued = null;
                                inFlight = request;
                                command = [Quickshell.env("HOME") + "/.local/bin/desktop-tool", "search", kind, query];
                                running = true;
                            }
                            stdout: StdioCollector { id: searchResponse }
                            onExited: {
                                let results = [];
                                try { results = JSON.parse(searchResponse.text).results ?? []; }
                                catch (error) { console.warn("Launcher search: " + error); }
                                launcherView.acceptSearchResults(inFlight, results);
                                const next = queued;
                                queued = null;
                                if (next && next.request === launcherView.externalRequest)
                                    Qt.callLater(() => searchProvider.submit(next.kind, next.query, next.request));
                            }
                        }
                        shortcuts: bindings.entries
                        workspaces: {
                            const tags = mango.tagsByOutput[overlay.screen?.name] ?? [];
                            return tags.map(tag => {
                                const label = qsTr("Workspace %1").arg(tag.index);
                                return {
                                    label, name: label.toLowerCase(), words: label.toLowerCase(),
                                    workspace: tag.index,
                                    detail: tag.is_active ? qsTr("Active") : tag.client_count ? qsTr("Occupied") : qsTr("Empty")
                                };
                            });
                        }
                        FileView {
                            id: bindings
                            path: root.configDir + "/mango/config.conf"
                            watchChanges: true
                            property var entries: []
                            onFileChanged: reload()
                            onLoaded: entries = Shortcuts.readBindings(text())
                        }
                        onChosen: result => {
                            if (result.name && !result.external && !result.copy) {
                                const ranks = Object.assign({}, desktopSession.ranks);
                                ranks[result.name] = {count: (ranks[result.name]?.count ?? 0) + 1, last: Date.now()};
                                desktopSession.ranks = ranks;
                            }
                            if (result.app) root.launch(result.app);
                            else if (typeof result.copy === "string") {
                                Quickshell.clipboardText = result.copy;
                                root.menu = "";
                            } else if (typeof result.clipboardImage === "string") {
                                desktopActivity.copyEntry(result.clipboardImage);
                                root.menu = "";
                            } else if (Number.isInteger(result.workspace) && result.workspace > 0) {
                                root.dispatch("view," + result.workspace + ",0");
                                root.menu = "";
                            } else if (result.action === "controls") root.openControls("audio", root.menuScreen);
                            else if (result.action === "display") root.openControls("display", root.menuScreen);
                            else if (result.action?.startsWith("tool-")) root.openTools(result.action.slice(5));
                            else if (result.external) {
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/desktop-tool", "action", result.external].concat(result.args ?? []));
                                root.menu = "";
                            }
                            else root.toggleMenu(result.action, root.menuScreen);
                        }
                        onDismissed: root.menu = ""
                        onPowerRequested: action => root.runPower(action)
                    }
                }
                Loader {
                    active: root.menu === "tools"
                    visible: active
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: DesktopTools { theme: root.theme; activity: desktopActivity; preferences: prefs; controller: controllers; page: root.toolPage; onResetRanking: desktopSession.ranks = ({}); onNavigate: page => root.toolPage = page; onDismiss: root.menu = "" }
                }
                Loader {
                    id: calendar
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: active
                    active: overlay.calendarOpen
                    onLoaded: Qt.callLater(overlay.focusMenu)
                    sourceComponent: CalendarPopup { theme: root.theme; today: clock.date }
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
                                Image {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    sourceSize.width: 400
                                    source: root.menu === "themes" ? "file://" + root.themeDir + "/" + tile.modelData + "/wallpaper.webp" : ""
                                    cache: false
                                    fillMode: Image.PreserveAspectCrop
                                    clip: true
                                    asynchronous: true
                                }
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
                    onLoaded: Qt.callLater(overlay.focusMenu)
                    sourceComponent: SystemControls {
                        theme: root.theme
                        displayComponent: Component { DisplaySettings { theme: root.theme } }
                        system: systemState
                        section: root.controlSection
                        onSectionRequested: section => root.controlSection = section
                        onMenuRequested: name => root.toggleMenu(name, root.menuScreen)
                    }
                }
                BarButton {
                    theme: root.theme
                    visible: root.menu === "notes"
                    label: notificationPreview.quiet ? qsTr("Do Not Disturb on") : qsTr("Do Not Disturb off")
                    selected: notificationPreview.quiet
                    onClicked: { notificationPreferences.quiet = !notificationPreview.quiet; notificationPreferences.overrideActive = true; }
                }
                BarButton { theme: root.theme; visible: root.menu === "notes" && notificationPreferences.overrideActive; label: "Use profile DND"; onClicked: notificationPreferences.overrideActive = false }
                Loader {
                    id: notificationList
                    active: root.menu === "notes"
                    visible: active
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    onLoaded: Qt.callLater(overlay.focusMenu)
                    sourceComponent: NotificationList { theme: root.theme; history: notices }
                }
                BarButton {
                    theme: root.theme
                    visible: root.menu === "notes" && notices.entries.length > 0
                    label: "Clear history"
                    onClicked: notices.clear()
                }
                Loader {
                    id: powerMenu
                    active: root.menu === "power"
                    visible: active
                    Layout.fillWidth: true
                    onLoaded: Qt.callLater(overlay.focusMenu)
                    sourceComponent: PowerActions {
                        theme: root.theme
                        onRequested: action => root.runPower(action)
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
