import QtQuick
import QtQuick.Controls.Basic as C
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Networking
import Quickshell.Bluetooth
import "../core"
import "../calculator" as Calc
import "../island" as UI
import "../notifications" as Notices

PanelWindow {
    id: panel
    required property date clock
    required property var notices
    property var capture: null
    readonly property bool showingNotices: notices.output === panel.screen && (notices.historyOpen || notices.current !== null)
    property bool launcherOpen: false
    function closeLauncher() {
        launcherFocusDelay.stop()
        overviewOpening.stop()
        launcherOpen = false
        clipboardMode = false
        overviewMode = false
        keysMode = false
        powerMode = false
        powerConfirm = ""
        launcherSearch.focus = false
    }
    Timer { id: overviewOpening; interval: 250 }
    property bool overviewMode: false
    property bool overviewPreviewReady: false
    Timer {
        id: overviewPreviewDelay
        interval: Math.max(150, island.tokens.animationMs) + 50
        onTriggered: if (panel.overviewMode && panel.launcherOpen) panel.overviewPreviewReady = true
    }
    Timer {
        id: overviewReleaseDelay
        interval: Math.max(150, island.tokens.animationMs) + 50
        onTriggered: if (!panel.overviewMode || !panel.launcherOpen) panel.overviewPreviewReady = false
    }
    onOverviewModeChanged: {
        if (overviewMode) {
            overviewReleaseDelay.stop()
            overviewPreviewReady = false
            overviewPreviewDelay.restart()
        } else {
            overviewPreviewDelay.stop()
            overviewReleaseDelay.restart()
        }
    }
    property int overviewIndex: 0
    property var overviewWindows: []
    function toggleOverview() {
        if (launcherOpen && overviewMode) { closeLauncher(); return }
        closeLauncher()
        if (!closeOperations("launcher")) return
        overviewOpening.restart()
        overviewMode = true
        overviewIndex = Math.max(0, workspaceIds.indexOf(activeWorkspace))
        launcherSearch.text = ""
        launcherOpen = true
        overviewClients.running = true
        launcherFocusDelay.restart()
    }
    function selectOverview(index) {
        const id = workspaceIds[index]
        if (!id) return
        closeLauncher()
        Quickshell.execDetached(["hyprctl","dispatch","hl.dsp.focus({ workspace = " + Number(id) + ", on_current_monitor = true })"])
    }
    Process {
        id: overviewClients
        command: ["hyprctl","-j","clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { panel.overviewWindows = JSON.parse(text) } catch(e) { panel.overviewWindows = [] }
            }
        }
    }
    property bool keysMode: false
    function toggleKeys() {
        if (launcherOpen && keysMode) { closeLauncher(); return }
        if (!closeOperations("launcher")) return
        clipboardMode = false
        powerMode = false
        overviewMode = false
        keysMode = true
        launcherSearch.text = ""
        launcherOpen = true
        launcherFocusDelay.restart()
    }
    property bool powerMode: false
    property string powerConfirm: ""
    function togglePower() {
        if (launcherOpen && powerMode) { closeLauncher(); return }
        if (!closeOperations("launcher")) return
        clipboardMode = false
        keysMode = false
        overviewMode = false
        powerMode = true
        powerConfirm = ""
        launcherSearch.text = ""
        launcherOpen = true
        launcherFocusDelay.restart()
    }
    property bool clipboardMode: false
    property var clipboardEntries: []
    property bool clipboardTerminal: false
    function toggleClipboard() {
        if (launcherOpen && clipboardMode) { launcherOpen=false; return }
        if (clipboardTarget.running) return
        clipboardTarget.running = true
    }
    Process {
        id: clipboardTarget
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                panel.clipboardTerminal = false
                try {
                    const win = JSON.parse(text)
                    const role = String(Settings.roles.terminal ?? "").toLowerCase()
                    const argv = Array.from(Commands.argv("terminal"))
                    const executable = String(argv[0] ?? "").split("/").pop().toLowerCase()
                    const classes = [win.class, win.initialClass].map(v => String(v ?? "").toLowerCase())
                    panel.clipboardTerminal = classes.some(c => c && [role, executable].some(t => t && (c === t || c.endsWith("." + t) || c === t + "client")))
                } catch(e) { console.warn("Clipboard target:", e) }
                panel.openClipboard()
            }
        }
    }
    function openClipboard() {
        if (!closeOperations("launcher")) return
        keysMode=false
        overviewMode=false
        powerMode=false
        clipboardMode=true
        launcherSearch.text=""
        launcherOpen=true
        clipboardList.running=true
        launcherFocusDelay.restart()
    }
    Timer {
        id: launcherFocusDelay
        interval: 100
        onTriggered: if (panel.launcherOpen) { if (panel.overviewMode) overviewGrid.forceActiveFocus(Qt.OtherFocusReason); else launcherSearch.forceActiveFocus(Qt.OtherFocusReason) }
    }
    Process {
        id: clipboardList
        command: ["cliphist","list"]
        stdout: StdioCollector {
            onStreamFinished: panel.clipboardEntries=text.split("\n").filter(line => /^\d+\t/.test(line)).map(line => ({kind:"clipboard", name:line.slice(line.indexOf("\t")+1), payload:line.split("\t")[0]}))
        }
    }
    Process {
        id: clipboardClear
        command: ["cliphist","wipe"]
        onExited: { panel.clipboardEntries=[]; clipboardList.running=true }
    }
    function toggleLauncher() {
        if (launcherOpen && !clipboardMode && !powerMode && !keysMode && !overviewMode) { launcherOpen = false; return }
        overviewMode = false
        keysMode = false
        powerMode = false
        clipboardMode = false
        if (!closeOperations("launcher")) return
        launcherOpen = true
        launcherSearch.text = ""
        Qt.callLater(() => launcherSearch.forceActiveFocus())
    }
    property bool mediaRequested: false
    property bool trayOpen: false
    property var trayMenuStack: []
    property real trayMenuX: 0
    onTrayOpenChanged: if (!trayOpen) trayMenuStack = []
    QsMenuOpener {
        id: trayMenuOpener
        menu: panel.trayMenuStack.length ? panel.trayMenuStack[panel.trayMenuStack.length - 1] : null
    }
    Item {
        id: trayPopup
        readonly property var menuProfile: Settings.componentStyle("island")
        readonly property var tokens: menuProfile.style
        readonly property var colors: menuProfile.colors
        x: Math.max(panel.edge, Math.min(panel.trayMenuX, panel.layoutWidth - width - panel.edge))
        y: Math.max(panel.barHeight, island.height) + panel.gap
        z: 10
        visible: panel.trayMenuStack.length > 0
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: island.tokens.animationMs; easing.type: Motion.curve } }
        width: Math.max(trayPopup.tokens.terminalFontSize * 18, menuColumn.naturalWidth + 2 * trayPopup.tokens.padding)
        height: menuColumn.implicitHeight + 2 * trayPopup.tokens.padding
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(trayPopup.colors.background, island.opacityValue)
            radius: trayPopup.tokens.radius
            border.width: Settings.styleOverride("island","borderWidth") ? trayPopup.tokens.borderWidth : 0
            border.color: trayPopup.colors.border
            Column {
                id: menuColumn
                x: trayPopup.tokens.padding
                y: trayPopup.tokens.padding
                width: parent.width - 2 * trayPopup.tokens.padding
                spacing: Math.max(1, trayPopup.tokens.padding / 4)
                readonly property real naturalWidth: Math.max(0, ...children.map(item => item.naturalWidth ?? 0))
                Rectangle {
                    visible: panel.trayMenuStack.length > 1
                    width: parent.width
                    height: visible ? backLabel.implicitHeight + trayPopup.tokens.padding : 0
                    radius: trayPopup.tokens.radius
                    color: backMouse.containsMouse ? Settings.componentStyle("hover").colors.surfaceHover : "transparent"
                    Text { id: backLabel; anchors.centerIn: parent; text: "‹ Back"; font.family: trayPopup.tokens.fontFamily; font.pixelSize: trayPopup.tokens.terminalFontSize; color: trayPopup.colors.text }
                    MouseArea { id: backMouse; anchors.fill: parent; hoverEnabled: true; onClicked: panel.trayMenuStack = panel.trayMenuStack.slice(0,-1) }
                }
                Repeater {
                    id: menuRepeater
                    model: trayMenuOpener.children
                    Rectangle {
                        id: menuRow
                        required property var modelData
                        required property int index
                        visible: !modelData.isSeparator || index < menuRepeater.count - 1
                        readonly property real naturalWidth: modelData.isSeparator ? 0 : menuLabel.implicitWidth + 3 * trayPopup.tokens.padding
                        width: menuColumn.width
                        height: modelData.isSeparator ? Math.max(1, trayPopup.tokens.borderWidth) : menuLabel.implicitHeight + trayPopup.tokens.padding / 2
                        radius: modelData.isSeparator ? 0 : trayPopup.tokens.radius
                        color: modelData.isSeparator ? trayPopup.colors.border : menuMouse.containsMouse && modelData.enabled ? Settings.componentStyle("hover").colors.surfaceHover : "transparent"
                        Text {
                            id: menuLabel
                            visible: !menuRow.modelData.isSeparator
                            anchors.left: parent.left
                            anchors.leftMargin: trayPopup.tokens.padding
                            anchors.right: parent.right
                            anchors.rightMargin: trayPopup.tokens.padding
                            anchors.verticalCenter: parent.verticalCenter
                            text: (menuRow.modelData.checkState === Qt.Checked ? "✓  " : "") + String(menuRow.modelData.text ?? "").replace(/&(?=[^&])/g, "") + (menuRow.modelData.hasChildren ? "  ›" : "")
                            font.family: trayPopup.tokens.fontFamily
                            font.pixelSize: trayPopup.tokens.terminalFontSize
                            color: menuRow.modelData.enabled ? trayPopup.colors.text : trayPopup.colors.textMuted
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: menuMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !menuRow.modelData.isSeparator && menuRow.modelData.enabled
                            onClicked: {
                                if (menuRow.modelData.hasChildren) panel.trayMenuStack = panel.trayMenuStack.concat([menuRow.modelData])
                                else { menuRow.modelData.triggered(); panel.trayMenuStack = [] }
                            }
                        }
                    }
                }
            }
        }
    }
    Item { id: trayMenuMask; x: trayPopup.x; y: trayPopup.y; width: trayPopup.visible ? trayPopup.width : 0; height: trayPopup.visible ? trayPopup.height : 0 }
    Shortcut { sequence: "Escape"; enabled: trayPopup.visible; onActivated: panel.trayMenuStack = [] }
    property string systemMenu: ""
    property real systemMenuX: 0
    property var wifiNetworks: []
    property bool wifiRadio: false
    property string wifiExpanded: ""
    property string wifiError: ""
    readonly property bool hasWifi: networkDevices.some(d => d.type === DeviceType.Wifi)
    readonly property string wifiScript: "#!/usr/bin/env python3\n\n# ╭──────────────────────────────────────────────────────────────────────────╮\n# │                                                                          │\n# │   N E T W O R K                                                          │\n# │   wifi listing and connection, through nmcli                             │\n# │                                                                          │\n# │   github.com/andreumassanet/impasto                                      │\n# │                                                                          │\n# ╰──────────────────────────────────────────────────────────────────────────╯\n\n\"\"\"Wi-Fi networks in range, and connecting to them.\n\nQuickshell's Networking module reports devices and connection state but not\nsignal strength, so the list comes from nmcli. Terse mode with the fields named\nis used everywhere: nmcli's table output is translated and its column order is\nnot the documented one.\n\"\"\"\n\nimport os\nimport json\nimport shutil\nimport subprocess\nimport sys\n\n\ndef nmcli(*arguments, timeout=25):\n    if not shutil.which(\"nmcli\"):\n        return None\n    try:\n        result = subprocess.run(\n            [\"nmcli\", *arguments], capture_output=True, text=True, timeout=timeout, env={**os.environ, \"LC_ALL\": \"C\"},\n        )\n    except (OSError, subprocess.SubprocessError) as error:\n        sys.stderr.write(f\"nmcli failed: {error}\\n\")\n        return None\n    return result if result.returncode == 0 else None\n\n\ndef split_terse(line):\n    \"\"\"Split a terse row on unescaped colons.\n\n    An SSID may contain a colon, which nmcli escapes as `\\\\:`; splitting\n    naively would tear such a name in half and shift every later field.\n    \"\"\"\n    fields, current, escaped = [], \"\", False\n    for character in line:\n        if escaped:\n            current += character\n            escaped = False\n        elif character == \"\\\\\":\n            escaped = True\n        elif character == \":\":\n            fields.append(current)\n            current = \"\"\n        else:\n            current += character\n    fields.append(current)\n    return fields\n\n\ndef known_networks():\n    result = nmcli(\"-t\", \"-f\", \"NAME,TYPE\", \"connection\", \"show\")\n    if result is None:\n        return set()\n    names = set()\n    for line in result.stdout.splitlines():\n        fields = split_terse(line)\n        if len(fields) >= 2 and \"wireless\" in fields[1]:\n            names.add(fields[0])\n    return names\n\n\ndef networks():\n    result = nmcli(\"-t\", \"-f\", \"IN-USE,SSID,SIGNAL,SECURITY\", \"device\", \"wifi\", \"list\")\n    if result is None:\n        return []\n\n    known = known_networks()\n    best = {}\n    for line in result.stdout.splitlines():\n        fields = split_terse(line)\n        if len(fields) < 4:\n            continue\n        in_use, ssid, signal, security = fields[0], fields[1], fields[2], fields[3]\n        if not ssid:\n            continue\n        try:\n            strength = int(signal)\n        except ValueError:\n            strength = 0\n\n        entry = {\n            \"ssid\": ssid,\n            \"signal\": strength,\n            \"secure\": security.strip() not in (\"\", \"--\"),\n            \"active\": in_use.strip() == \"*\",\n            \"known\": ssid in known,\n        }\n        # A network appears once per band and access point, so the sightings\n        # are merged, keeping the best signal. Flags are ORed: the associated\n        # access point is often the weaker one, and dropping its `*` would\n        # show a connected network as disconnected.\n        if ssid not in best:\n            best[ssid] = entry\n        else:\n            merged = best[ssid]\n            merged[\"signal\"] = max(merged[\"signal\"], strength)\n            merged[\"active\"] = merged[\"active\"] or entry[\"active\"]\n            merged[\"secure\"] = merged[\"secure\"] or entry[\"secure\"]\n\n    return sorted(best.values(), key=lambda n: (not n[\"active\"], -n[\"signal\"]))\n\n\ndef connect(ssid, password=None):\n    arguments = [\"device\", \"wifi\", \"connect\", ssid]\n    if password:\n        arguments += [\"password\", password]\n    # Association plus a DHCP lease can outlast the default timeout, and\n    # killing nmcli does not cancel the activation, it only loses the result.\n    # nmcli itself waits 90 s; 60 is enough without hanging on a wrong password.\n    return nmcli(*arguments, timeout=60) is not None\n\n\ndef main():\n    if len(sys.argv) < 2:\n        sys.stderr.write(\"Usage: network.py list | connect <ssid> [password] | disconnect <ssid> | forget <ssid>\\n\")\n        sys.exit(1)\n\n    action = sys.argv[1]\n    argument = sys.argv[2] if len(sys.argv) >= 3 else None\n\n    if action == \"list\":\n        print(json.dumps(networks()))\n    elif action == \"rescan\":\n        nmcli(\"device\", \"wifi\", \"rescan\")\n        print(json.dumps(networks()))\n    elif action == \"connect\" and argument:\n        password = sys.argv[3] if len(sys.argv) >= 4 else None\n        sys.exit(0 if connect(argument, password) else 1)\n    elif action == \"disconnect\" and argument:\n        sys.exit(0 if nmcli(\"connection\", \"down\", \"id\", argument) is not None else 1)\n    elif action == \"forget\" and argument:\n        sys.exit(0 if nmcli(\"connection\", \"delete\", \"id\", argument) is not None else 1)\n    else:\n        sys.stderr.write(f\"Unknown action: {action}\\n\")\n        sys.exit(1)\n\n\nif __name__ == \"__main__\":\n    main()\n"
    function scanWifi(rescan) {
        if (wifiList.running || !hasWifi) return
        wifiList.command = ["python3", "-c", wifiScript, rescan ? "rescan" : "list"]
        wifiList.running = true
    }
    function wifiAction(action, ssid, password) {
        if (wifiConnect.running) return
        wifiError = ""
        wifiConnect.command = ["python3", "-c", wifiScript, action, ssid].concat(password ? [password] : [])
        wifiConnect.running = true
    }
    onSystemMenuChanged: {
        showUnnamedBluetooth = false
        updateBluetoothDiscovery()
        wifiExpanded = ""
        wifiError = ""
        if (systemMenu === "network" && hasWifi) {
            wifiRadioQuery.running = true
            scanWifi(false)
        }
    }
    Process {
        id: wifiRadioQuery
        command: ["env", "LC_ALL=C", "nmcli", "-t", "-f", "WIFI", "radio", "all"]
        stdout: StdioCollector { onStreamFinished: panel.wifiRadio = text.trim() === "enabled" }
    }
    Process {
        id: wifiToggle
        onExited: { wifiRadioQuery.running = true; wifiSettle.restart() }
    }
    Timer { id: wifiSettle; interval: 1200; onTriggered: panel.scanWifi(false) }
    Process {
        id: wifiList
        stdout: StdioCollector {
            onStreamFinished: {
                try { panel.wifiNetworks = JSON.parse(text) }
                catch (e) { panel.wifiError = "Could not read networks" }
            }
        }
    }
    Process {
        id: wifiConnect
        onExited: (code) => {
            if (code !== 0) panel.wifiError = "Connection operation failed"
            panel.scanWifi(false)
        }
    }

    function toggleSystemMenu(kind, x) {
        if (allowOperation && !allowOperation()) return
        const next = systemMenu === kind ? "" : kind
        closeOperations("")
        systemMenuX = x
        systemMenu = next
    }
    Item {
        id: systemPopup
        readonly property var tokens: island.tokens
        readonly property var colors: island.colors
        property string displayedMenu: ""
        readonly property bool opened: panel.systemMenu !== ""
        onOpenedChanged: if (opened) displayedMenu = panel.systemMenu
        Connections {
            target: panel
            function onSystemMenuChanged() { if (panel.systemMenu !== "") systemPopup.displayedMenu = panel.systemMenu }
        }
        opacity: opened ? 1 : 0
        visible: opened || opacity > 0
        enabled: opened
        Behavior on opacity { NumberAnimation { duration: island.tokens.animationMs; easing.type: Motion.curve } }
        clip: true
        x: Math.max(panel.edge, Math.min(panel.systemMenuX - width / 2, panel.layoutWidth - width - panel.edge))
        y: panel.barHeight + panel.gap
        width: tokens.terminalFontSize * 28
        height: systemColumn.implicitHeight + 2 * tokens.padding
        z: 11
        Rectangle {
            anchors.fill: parent
            radius: systemPopup.tokens.radius
            border.width:Settings.styleOverride("island","borderWidth") ? systemPopup.tokens.borderWidth : 0
            border.color:systemPopup.colors.border
            color: Qt.alpha(systemPopup.colors.background, island.opacityValue)
        }
        Column {
            id: systemColumn
            x: systemPopup.tokens.padding
            y: systemPopup.tokens.padding
            width: parent.width - 2 * systemPopup.tokens.padding
            spacing: Math.max(1, systemPopup.tokens.padding / 2)
            Text {
                text: ({network:"Network", bluetooth:"Bluetooth", volume:"Audio", battery:"Battery"})[systemPopup.displayedMenu] ?? ""
                font.family: systemPopup.tokens.fontFamily
                font.pixelSize: Settings.panel.clockFontPixels
                font.weight: Font.DemiBold
                color: systemPopup.colors.text
            }
            Text {
                visible: systemPopup.displayedMenu !== "volume"
                text: systemPopup.displayedMenu === "network" ? panel.networkLabel : systemPopup.displayedMenu === "bluetooth" ? panel.bluetoothLabel : systemPopup.displayedMenu === "volume" ? (panel.audio?.muted ? "Muted" : panel.volume + "%") : panel.batteryPercent + "%"
                font.family: systemPopup.tokens.fontFamily
                font.pixelSize: systemPopup.tokens.terminalFontSize
                color: systemPopup.colors.textMuted
            }
            component ActionRow: Rectangle {
                required property string label
                signal triggered()
                width: systemColumn.width
                height: visible ? actionText.implicitHeight + systemPopup.tokens.padding : 0
                radius: systemPopup.tokens.radius
                color: actionMouse.containsMouse ? Settings.componentStyle("hover").colors.surfaceHover : systemPopup.colors.surface
                Text { id: actionText; anchors.centerIn: parent; text: parent.label; color: systemPopup.colors.text; font.family: systemPopup.tokens.fontFamily; font.pixelSize: systemPopup.tokens.terminalFontSize }
                MouseArea { id: actionMouse; anchors.fill: parent; hoverEnabled: true; onClicked: parent.triggered() }
            }
            ActionRow {
                visible: systemPopup.displayedMenu === "network" && panel.hasWifi
                label: panel.wifiRadio ? "Disable Wi-Fi" : "Enable Wi-Fi"
                onTriggered: {
                    if (wifiToggle.running) return
                    wifiToggle.command = ["nmcli", "radio", "wifi", panel.wifiRadio ? "off" : "on"]
                    wifiToggle.running = true
                }
            }
            ActionRow {
                visible: systemPopup.displayedMenu === "network" && panel.hasWifi && panel.wifiRadio
                label: wifiList.running ? "Scanning…" : "Rescan"
                onTriggered: panel.scanWifi(true)
            }
            Text {
                visible: systemPopup.displayedMenu === "network"
                text: !panel.hasWifi ? "No Wi-Fi adapter" : !panel.wifiRadio ? "Wi-Fi off" : panel.wifiError || (panel.wifiNetworks.length === 0 ? "No networks found" : "")
                color: systemPopup.colors.textMuted
                font.family: systemPopup.tokens.fontFamily
                font.pixelSize: systemPopup.tokens.terminalFontSize
            }
            ListView {
                visible: systemPopup.displayedMenu === "network" && panel.hasWifi && panel.wifiRadio
                width: systemColumn.width
                height: visible ? Math.min(contentHeight, systemPopup.tokens.terminalFontSize * 24) : 0
                clip: true
                spacing: systemPopup.tokens.padding / 2
                model: panel.wifiNetworks
                delegate: Rectangle {
                    id: wifiRow
                    required property var modelData
                    readonly property bool expanded: panel.wifiExpanded === modelData.ssid
                    width: ListView.view.width
                    height: wifiContents.implicitHeight + systemPopup.tokens.padding
                    radius: systemPopup.tokens.radius
                    color: wifiMouse.containsMouse || modelData.active ? Settings.componentStyle("hover").colors.surfaceHover : systemPopup.colors.surface
                    border.width: modelData.active ? systemPopup.tokens.borderWidth : 0
                    border.color: systemPopup.colors.accent
                    Column {
                        id: wifiContents
                        x: systemPopup.tokens.padding / 2
                        y: x
                        width: parent.width - 2*x
                        spacing: systemPopup.tokens.padding / 2
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: (wifiRow.modelData.signal >= 75 ? "󰤨" : wifiRow.modelData.signal >= 50 ? "󰤥" : wifiRow.modelData.signal >= 25 ? "󰤢" : "󰤟") + "  " + wifiRow.modelData.ssid
                            color: wifiRow.modelData.active ? systemPopup.colors.accent : systemPopup.colors.text
                            font.family: systemPopup.tokens.fontFamily
                            font.pixelSize: systemPopup.tokens.terminalFontSize
                        }
                        Text {
                            id: wifiStatus
                            text: wifiRow.modelData.active ? "Connected · click to disconnect" : wifiRow.modelData.signal + "%" + (wifiRow.modelData.secure ? " · secured" : "") + (wifiRow.modelData.known ? " · saved" : "")
                            color: systemPopup.colors.textMuted
                            font.family: systemPopup.tokens.fontFamily
                            font.pixelSize: systemPopup.tokens.terminalFontSize
                        }
                        C.TextField {
                            id: wifiPassword
                            visible: wifiRow.expanded
                            width: parent.width
                            echoMode: TextInput.Password
                            placeholderText: "Password · Enter to connect"
                            color: systemPopup.colors.text
                            placeholderTextColor: systemPopup.colors.textMuted
                            font.family: systemPopup.tokens.fontFamily
                            font.pixelSize: systemPopup.tokens.terminalFontSize
                            background: Rectangle { radius: systemPopup.tokens.radius; color: systemPopup.colors.background; border.color: systemPopup.colors.accent }
                            onAccepted: {
                                panel.wifiAction("connect", wifiRow.modelData.ssid, text)
                                clear()
                                panel.wifiExpanded = ""
                            }
                            onVisibleChanged: if (!visible) clear()
                        }
                    }
                    MouseArea {
                        id: wifiMouse
                        width: parent.width
                        height: wifiStatus.y + wifiStatus.height + systemPopup.tokens.padding
                        hoverEnabled: true
                        enabled: !wifiConnect.running
                        onClicked: {
                            const n = wifiRow.modelData
                            if (n.active) panel.wifiAction("disconnect", n.ssid, "")
                            else if (n.known || !n.secure) panel.wifiAction("connect", n.ssid, "")
                            else {
                                panel.wifiExpanded = wifiRow.expanded ? "" : n.ssid
                                if (wifiRow.expanded) wifiPassword.forceActiveFocus()
                            }
                        }
                    }
                }
            }
            ActionRow {
                visible: systemPopup.displayedMenu === "bluetooth" && !!panel.adapter
                label: panel.adapter?.enabled ? "Disable Bluetooth" : "Enable Bluetooth"
                onTriggered: if (panel.adapter) panel.adapter.enabled = !panel.adapter.enabled
            }
            Text {
                visible: systemPopup.displayedMenu === "bluetooth" && !!panel.adapter && panel.adapter.enabled
                text: panel.adapter?.discovering ? "Looking for devices…" : "Nearby and paired devices"
                color: systemPopup.colors.textMuted
                font.family: systemPopup.tokens.fontFamily
                font.pixelSize: systemPopup.tokens.terminalFontSize
            }
            ListView {
                visible: systemPopup.displayedMenu === "bluetooth" && !!panel.adapter && panel.adapter.enabled
                width: systemColumn.width
                height: visible ? Math.min(contentHeight, systemPopup.tokens.terminalFontSize * 24) : 0
                clip: true
                spacing: systemPopup.tokens.padding / 2
                model: ScriptModel {
                    values: panel.bluetoothDevices
                    comparisonMode: ObjectComparison.Identity
                }
                delegate: Rectangle {
                    id: btRow
                    required property var modelData
                    property bool requestedPair: false
                    width: ListView.view.width
                    height: systemPopup.tokens.terminalFontSize * 3 + systemPopup.tokens.padding
                    radius: systemPopup.tokens.radius
                    color: btMouse.containsMouse || modelData.connected ? Settings.componentStyle("hover").colors.surfaceHover : systemPopup.colors.surface
                    border.width: modelData.connected ? systemPopup.tokens.borderWidth : 0
                    border.color: systemPopup.colors.accent
                    Column {
                        anchors.left: parent.left
                        anchors.right: forgetDevice.left
                        anchors.margins: systemPopup.tokens.padding / 2
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: panel.bluetoothDeviceIcon(btRow.modelData) + "  " + (btRow.modelData.deviceName ? btRow.modelData.name : btRow.modelData.address)
                            color: btRow.modelData.connected ? systemPopup.colors.accent : systemPopup.colors.text
                            font.family: systemPopup.tokens.fontFamily
                            font.pixelSize: systemPopup.tokens.terminalFontSize
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: (btRow.modelData.pairing ? "Pairing…" : btRow.modelData.connected ? "Connected" : btRow.modelData.paired ? "Paired" : "Available") + (btRow.modelData.batteryAvailable ? " · " + Math.round(btRow.modelData.battery * 100) + "%" : "")
                            color: systemPopup.colors.textMuted
                            font.family: systemPopup.tokens.fontFamily
                            font.pixelSize: systemPopup.tokens.terminalFontSize
                        }
                    }
                    Connections {
                        target: btRow.modelData
                        function onPairedChanged() {
                            if (btRow.requestedPair && btRow.modelData.paired) {
                                btRow.requestedPair = false
                                btRow.modelData.trusted = true
                                btRow.modelData.connected = true
                            }
                        }
                    }
                    MouseArea {
                        id: btMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !btRow.modelData.pairing
                        onClicked: {
                            if (btRow.modelData.paired) btRow.modelData.connected = !btRow.modelData.connected
                            else { btRow.requestedPair = true; btRow.modelData.pair() }
                        }
                    }
                    Text {
                        id: forgetDevice
                        anchors.right: parent.right
                        anchors.rightMargin: systemPopup.tokens.padding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰆴"
                        visible: btRow.modelData.paired
                        color: forgetMouse.containsMouse ? systemPopup.colors.red : systemPopup.colors.textMuted
                        font.family: systemPopup.tokens.fontMono
                        font.pixelSize: systemPopup.tokens.terminalFontSize
                        MouseArea {
                            id: forgetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: btRow.modelData.forget()
                        }
                    }
                }
            }
            ActionRow {
                visible: systemPopup.displayedMenu === "bluetooth" && !!panel.adapter && panel.adapter.enabled && panel.unnamedBluetoothCount > 0
                label: (panel.showUnnamedBluetooth ? "Hide " : "Show ") + panel.unnamedBluetoothCount + " unnamed devices"
                onTriggered: panel.showUnnamedBluetooth = !panel.showUnnamedBluetooth
            }
            Text {
                visible: systemPopup.displayedMenu === "volume"
                text: "Output · " + (panel.audio?.muted ? "Muted" : panel.volume + "%")
                color: systemPopup.colors.textMuted
                font.family: systemPopup.tokens.fontFamily
                font.pixelSize: systemPopup.tokens.terminalFontSize
            }
            Row {
                visible: systemPopup.displayedMenu === "volume" && panel.audioAvailable
                width: systemColumn.width
                spacing: systemPopup.tokens.padding / 2
                Rectangle {
                    id: muteIconvolumeSlider
                    width: systemPopup.tokens.terminalFontSize * 3
                    height: volumeSlider.height
                    radius: Settings.componentStyle("hover").style.radius
                    color: muteMousevolumeSlider.containsMouse ? Settings.componentStyle("hover").colors.surfaceHover : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: panel.audio?.muted ? "󰝟" : "󰕾"
                        color: panel.audio?.muted ? systemPopup.colors.textMuted : systemPopup.colors.accent
                        font.family: systemPopup.tokens.fontMono
                        font.pixelSize: systemPopup.tokens.terminalFontSize * 1.4
                    }
                    MouseArea {
                        id: muteMousevolumeSlider
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: if (panel.audio) panel.audio.muted = !panel.audio.muted
                    }
                }
            C.Slider {
                id: volumeSlider
                visible: systemPopup.displayedMenu === "volume" && panel.audioAvailable
                width: parent.width - muteIconvolumeSlider.width - parent.spacing
                height: visible ? systemPopup.tokens.terminalFontSize * 2 : 0
                from: 0; to: 1
                value: panel.audioAvailable ? Math.min(1, panel.audio.volume) : 0
                onMoved: if (panel.audioAvailable) panel.audio.volume = value
                background: Rectangle {
                    x: volumeSlider.leftPadding; y: volumeSlider.height / 2 - height / 2
                    width: volumeSlider.availableWidth; height: systemPopup.tokens.terminalFontSize / 2
                    radius: height / 2; color: systemPopup.colors.surface
                    Rectangle { width: parent.width * volumeSlider.visualPosition; height: parent.height; radius: parent.radius; color: systemPopup.colors.accent }
                }
                handle: Rectangle {
                    width: systemPopup.tokens.terminalFontSize; height: width; radius: width / 2
                    x: volumeSlider.leftPadding + volumeSlider.visualPosition * (volumeSlider.availableWidth - width)
                    y: volumeSlider.height / 2 - height / 2
                    color: systemPopup.colors.accent
                }
            }
            }
            Text {
                visible: systemPopup.displayedMenu === "volume"
                text: "Output device"
                color: systemPopup.colors.textMuted
                font.family: systemPopup.tokens.fontFamily
                font.pixelSize: systemPopup.tokens.terminalFontSize
            }
            component DeviceRow: Rectangle {
                required property var node
                required property bool selected
                signal chosen()
                width: ListView.view.width
                height: deviceLabel.implicitHeight + systemPopup.tokens.padding
                radius: systemPopup.tokens.radius
                color: deviceMouse.containsMouse || selected ? Settings.componentStyle("hover").colors.surfaceHover : systemPopup.colors.surface
                border.width: selected ? systemPopup.tokens.borderWidth : 0
                border.color: systemPopup.colors.accent
                Text {
                    id: deviceLabel
                    anchors.fill: parent
                    anchors.margins: systemPopup.tokens.padding / 2
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    text: (parent.selected ? "✓  " : "") + (parent.node?.description || parent.node?.nickname || parent.node?.name || "Audio device")
                    color: parent.selected ? systemPopup.colors.accent : systemPopup.colors.text
                    font.family: systemPopup.tokens.fontFamily
                    font.pixelSize: systemPopup.tokens.terminalFontSize
                }
                MouseArea { id: deviceMouse; anchors.fill: parent; hoverEnabled: true; onClicked: parent.chosen() }
            }
            ListView {
                visible: systemPopup.displayedMenu === "volume"
                width: systemColumn.width
                height: visible ? Math.min(contentHeight, systemPopup.tokens.terminalFontSize * 10) : 0
                clip: true
                spacing: systemPopup.tokens.padding / 2
                model: panel.audioOutputs
                delegate: DeviceRow {
                    required property var modelData
                    node: modelData
                    selected: modelData === Pipewire.defaultAudioSink
                    onChosen: if (modelData) Pipewire.preferredDefaultAudioSink = modelData
                }
            }
            Text {
                visible: systemPopup.displayedMenu === "volume"
                text: panel.microphone ? "Microphone · " + (panel.microphone.muted ? "Muted" : Math.round(panel.microphone.volume * 100) + "%") : "No microphone available"
                color: systemPopup.colors.textMuted
                font.family: systemPopup.tokens.fontFamily
                font.pixelSize: systemPopup.tokens.terminalFontSize
            }
            Row {
                visible: systemPopup.displayedMenu === "volume" && !!panel.microphone
                width: systemColumn.width
                spacing: systemPopup.tokens.padding / 2
                Rectangle {
                    id: muteIconmicSlider
                    width: systemPopup.tokens.terminalFontSize * 3
                    height: micSlider.height
                    radius: Settings.componentStyle("hover").style.radius
                    color: muteMousemicSlider.containsMouse ? Settings.componentStyle("hover").colors.surfaceHover : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: panel.microphone?.muted ? "󰍭" : "󰍬"
                        color: panel.microphone?.muted ? systemPopup.colors.textMuted : systemPopup.colors.accent
                        font.family: systemPopup.tokens.fontMono
                        font.pixelSize: systemPopup.tokens.terminalFontSize * 1.4
                    }
                    MouseArea {
                        id: muteMousemicSlider
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: if (panel.microphone) panel.microphone.muted = !panel.microphone.muted
                    }
                }
            C.Slider {
                id: micSlider
                visible: systemPopup.displayedMenu === "volume" && !!panel.microphone
                width: parent.width - muteIconmicSlider.width - parent.spacing
                height: visible ? systemPopup.tokens.terminalFontSize * 2 : 0
                from: 0; to: 1
                value: panel.microphone ? Math.min(1, panel.microphone.volume) : 0
                onMoved: if (panel.microphone) panel.microphone.volume = value
                background: Rectangle {
                    x: micSlider.leftPadding; y: micSlider.height / 2 - height / 2
                    width: micSlider.availableWidth; height: systemPopup.tokens.terminalFontSize / 2
                    radius: height / 2; color: systemPopup.colors.surface
                    Rectangle { width: parent.width * micSlider.visualPosition; height: parent.height; radius: parent.radius; color: systemPopup.colors.accent }
                }
                handle: Rectangle {
                    width: systemPopup.tokens.terminalFontSize; height: width; radius: width / 2
                    x: micSlider.leftPadding + micSlider.visualPosition * (micSlider.availableWidth - width)
                    y: micSlider.height / 2 - height / 2
                    color: systemPopup.colors.accent
                }
            }
            }
            ListView {
                visible: systemPopup.displayedMenu === "volume"
                width: systemColumn.width
                height: visible ? Math.min(contentHeight, systemPopup.tokens.terminalFontSize * 10) : 0
                clip: true
                spacing: systemPopup.tokens.padding / 2
                model: panel.audioInputs
                delegate: DeviceRow {
                    required property var modelData
                    node: modelData
                    selected: modelData === Pipewire.defaultAudioSource
                    onChosen: if (modelData) Pipewire.preferredDefaultAudioSource = modelData
                }
            }
            Text {
                visible: systemPopup.displayedMenu === "volume"
                text: "Applications"
                color: systemPopup.colors.textMuted
                font.family: systemPopup.tokens.fontFamily
                font.pixelSize: systemPopup.tokens.terminalFontSize
            }
            Text {
                visible: systemPopup.displayedMenu === "volume" && panel.audioStreams.length === 0
                text: "No active audio streams"
                color: systemPopup.colors.textMuted
                font.family: systemPopup.tokens.fontFamily
                font.pixelSize: systemPopup.tokens.terminalFontSize
            }
            ListView {
                visible: systemPopup.displayedMenu === "volume"
                width: systemColumn.width
                height: visible ? Math.min(contentHeight, systemPopup.tokens.terminalFontSize * 10) : 0
                clip: true
                spacing: systemPopup.tokens.padding / 2
                model: visible ? panel.audioStreams : []
                delegate: Column {
                    id: streamRow
                    readonly property var metadata: modelData?.properties ?? ({})
                    readonly property string appName: metadata["application.name"] || modelData?.description || modelData?.name || "Application"
                    readonly property string mediaTitle: {
                                const generic = /^(playback|audio|audio stream|application)$/i
                                const direct = [metadata["media.title"], metadata["media.name"]].find(t => t && !generic.test(t))
                                if (direct) return direct
                                const identity = value => String(value || "").toLowerCase().replace(/^org\\.mpris\\.mediaplayer2\\./, "").replace(/[^a-z0-9]/g, "")
                                const keys = [metadata["application.name"], metadata["application.process.binary"], metadata["application.id"]].map(identity).filter(Boolean)
                                const matches = value => keys.some(k => k === identity(value))
                                const peers = panel.audioStreams.filter(n => {
                                    const p = n.properties ?? ({})
                                    return [p["application.name"], p["application.process.binary"], p["application.id"]].some(matches)
                                })
                                const players = Mpris.players.values.filter(p => p.isPlaying && p.trackTitle && [p.identity, p.desktopEntry].some(matches))
                                if (peers.length === 1 && players.length === 1) return players[0].trackTitle
                                if (peers.length > 1) return "Playback " + (peers.indexOf(modelData) + 1) + " · title not matched"
                                return "Media title unavailable"
                            }
                    required property var modelData
                    readonly property var audio: modelData?.ready ? modelData.audio : null
                    width: ListView.view.width
                    spacing: 2
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: streamRow.appName + " · " + Math.round((streamRow.audio?.volume ?? 0)*100) + "%"
                        color: systemPopup.colors.text
                        font.family: systemPopup.tokens.fontFamily
                        font.pixelSize: systemPopup.tokens.terminalFontSize
                    }
                    Text {
                        width: parent.width
                        text: streamRow.mediaTitle && streamRow.mediaTitle !== streamRow.appName ? streamRow.mediaTitle : "Media title unavailable"
                        color: systemPopup.colors.textMuted
                        font.family: systemPopup.tokens.fontFamily
                        font.pixelSize: systemPopup.tokens.terminalFontSize
                        wrapMode: Text.Wrap
                    }
                    Row {
                        width: parent.width
                        spacing: systemPopup.tokens.padding / 2
                        Text {
                            width: systemPopup.tokens.terminalFontSize * 3
                            height: streamSlider.height
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                            text: streamRow.audio?.muted ? "󰝟" : "󰕾"
                            color: systemPopup.colors.accent
                            font.family: systemPopup.tokens.fontMono
                            MouseArea { anchors.fill: parent; enabled: !!streamRow.audio; onClicked: streamRow.audio.muted = !streamRow.audio.muted }
                        }
                        C.Slider {
                            id: streamSlider
                            width: parent.width - systemPopup.tokens.terminalFontSize * 3 - parent.spacing
                            height: systemPopup.tokens.terminalFontSize * 2
                            enabled: !!streamRow.audio
                            from: 0; to: 1
                            value: Math.min(1, streamRow.audio?.volume ?? 0)
                            onMoved: if (streamRow.audio) streamRow.audio.volume = value
                            background: Rectangle {
                                x: streamSlider.leftPadding; y: streamSlider.height / 2 - height / 2
                                width: streamSlider.availableWidth; height: systemPopup.tokens.terminalFontSize / 2
                                radius: height / 2; color: systemPopup.colors.surface
                                Rectangle { width: parent.width * streamSlider.visualPosition; height: parent.height; radius: parent.radius; color: systemPopup.colors.accent }
                            }
                            handle: Rectangle {
                                width: systemPopup.tokens.terminalFontSize; height: width; radius: width / 2
                                x: streamSlider.leftPadding + streamSlider.visualPosition * (streamSlider.availableWidth - width)
                                y: streamSlider.height / 2 - height / 2
                                color: systemPopup.colors.accent
                            }
                        }
                    }
                }
            }
            Text {
                visible: systemPopup.displayedMenu === "battery"
                text: panel.batteryCharging ? "Connected to power" : "On battery"
                font.family: systemPopup.tokens.fontFamily; font.pixelSize: systemPopup.tokens.terminalFontSize; color: systemPopup.colors.text
            }
        }
    }
    Item { id: systemMenuMask; x: systemPopup.x; y: systemPopup.y; width: systemPopup.visible ? systemPopup.width : 0; height: systemPopup.visible ? systemPopup.height : 0 }
    Shortcut { sequence: "Escape"; enabled: systemPopup.visible; onActivated: panel.systemMenu = "" }
    // One transient operation at a time. Future connectivity menus use this entry point.
    signal operationOpened()
    property var allowOperation: null
    function closeOperations(except) {
        if (except && (except !== "notifications" || notices.historyOpen) && allowOperation && !allowOperation()) return false
        if (except !== "notifications" || notices.historyOpen) operationOpened()
        if (except !== "launcher") launcherOpen = false
        if (except !== "system") systemMenu = ""
        if (except !== "tray") trayMenuStack = []
        if (except !== "media") mediaRequested = false
        if (except !== "notifications") notices.minimize()
        return true
    }
    onShowingNoticesChanged: if (showingNotices) closeOperations("notifications")
    required property bool testMode
    readonly property var profile: Settings.componentStyle("panel")
    readonly property var tokens: profile.style
    readonly property var colors: profile.colors
    readonly property bool custom: !!Settings.appearance.components.panel
    readonly property int dateFontPixels: Math.max(1, Math.min(sideHeight-2, Settings.panelStyleOverride("panel","terminalFontSize","dateFontPixels") ? tokens.terminalFontSize : Settings.panel.dateFontPixels))
    readonly property int barHeight: Settings.panel.height
    readonly property real edge: Settings.panel.sideMargin
    readonly property real gap: Settings.panel.spacing
    readonly property real layoutWidth: testMode && screen ? screen.width : width
    readonly property int sideHeight: barHeight - Settings.panel.sideTopInset
    readonly property real expandedWidth: Math.min(Math.max(Settings.panel.islandWidth, 400), Math.max(1, layoutWidth * 0.42))
    property real settingsExpansionWidth: 0
    readonly property real settingsAnchorWidth:island.width
    readonly property real attachedIslandWidth:Math.max(island.width,settingsExpansionWidth)
    readonly property real sideRoom: Math.max(0, (layoutWidth - Math.max(expandedWidth,settingsExpansionWidth)) / 2 - edge - gap)
    // Expose measured item geometry rather than a declaration of intended placement.
    readonly property var geometryStatus: ({
        width: layoutWidth, islandX: island.x, islandWidth: island.width, attachedWidth:attachedIslandWidth,
        leftX: leftZone.x, leftWidth: leftZone.width, rightX: connectivity.x,
        rightWidth: connectivity.width, bellX: bell.x, bellWidth: bell.width, sideY: leftZone.y, sideHeight: workspaceStrip.height, radius: capsuleRadius, border: capsuleBorder, workspacePadding: workspacePadding, opacity: capsuleOpacity, indicator: Settings.panel.workspaceAppearance, accent: colors.accent
    })
    readonly property color ground: Qt.alpha(colors.background, Settings.panelStyleOverride("panel","backgroundOpacity","opacity") ? tokens.backgroundOpacity : Settings.panel.opacity)
    readonly property real capsuleOpacity: ground.a
    readonly property real capsuleBorder: Settings.styleOverride("panel","borderWidth") ? Math.min(sideHeight/2,tokens.borderWidth) : 0
    readonly property real workspacePadding: Settings.panelStyleOverride("panel","padding","workspacePadding") ? 2*tokens.padding : Settings.panel.workspacePadding
    readonly property real trayPadding: Settings.panelStyleOverride("panel","padding","trayPadding") ? tokens.padding : Settings.panel.trayPadding
    readonly property bool explicitPadding:Settings.styleOverride("panel","padding")
    readonly property real capsuleRadius: Settings.styleOverride("panel","radius") ? Math.min(sideHeight / 2, tokens.radius) : sideHeight / 2
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property int activeWorkspace: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 0
    property string currentLayout: ""
    property bool layoutFlash: false
    Timer { id: layoutFlashTimer; interval: 1500; onTriggered: panel.layoutFlash = false }
    Process {
        id: layoutQuery
        command: ["hyprctl", "-j", "workspaces"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const ws = JSON.parse(text).find(w => w.id === panel.activeWorkspace)
                    const next = ws ? (ws.tiledLayout || ws.tiled_layout || "") : ""
                    if (panel.currentLayout && next && next !== panel.currentLayout) {
                        panel.layoutFlash = true
                        layoutFlashTimer.restart()
                    }
                    panel.currentLayout = next
                } catch (e) { panel.currentLayout = "" }
            }
        }
    }
    Timer {
        interval: 500
        running: !panel.testMode
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!layoutQuery.running) layoutQuery.running = true
    }
    onActiveWorkspaceChanged: {
        currentLayout = ""
        layoutFlash = false
        layoutFlashTimer.stop()
        if (!testMode && !layoutQuery.running) layoutQuery.running = true
    }
    readonly property var workspaceIds: Array.from({length: Settings.desktop.workspaceCount}, (_, i) => i+1)
    function workspaceLabel(i) { return Settings.desktop["name" + i] || String(i) }
    function workspaceIndicator(i) { return Settings.panel.workspaceAppearance === "labels" ? workspaceLabel(i) : String(i) }
    function workspaceMark(i) {
        const base = i === activeWorkspace ? Settings.panel.workspaceActiveWidth : Settings.panel.workspaceDot
        return Settings.panel.workspaceAppearance === "dots" ? base :
            Math.max(base, Math.min(8, workspaceIndicator(i).length) * panel.dateFontPixels * 0.65 + 4)
    }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink && sink.ready ? sink.audio : null
    readonly property bool audioAvailable: !!audio && Number.isFinite(audio.volume)
    readonly property int volume: audioAvailable ? Math.round(audio.volume * 100) : 0

    // Native Quickshell APIs provide event-driven state; no nmcli polling.
    readonly property var networkDevices: Networking.devices.values
    readonly property var wired: networkDevices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifi: networkDevices.find(d => d.type === DeviceType.Wifi && d.connected) ?? null
    readonly property var wifiNetwork: wifi ? wifi.networks.values.find(n => n.connected) ?? null : null
    readonly property string networkKind: Networking.backend === NetworkBackendType.None ? "unavailable" : wired ? "wired" : wifi ? "wifi" : "disconnected"
    readonly property string networkLabel: Networking.backend === NetworkBackendType.None ? "Unavailable"
        : wired ? "Wired" : wifi ? (wifiNetwork ? wifiNetwork.name : "Wi-Fi")
        : !Networking.wifiEnabled && networkDevices.some(d => d.type === DeviceType.Wifi) ? "Off" : "Not connected"
    readonly property string networkGlyph: wired ? "󰈁" : wifi ? "󰤨"
        : !Networking.wifiEnabled ? "󰤮" : "󰤯"
    readonly property var adapter: Bluetooth.defaultAdapter
    property bool showUnnamedBluetooth: false
    readonly property var allBluetoothDevices: adapter?.devices?.values ?? []
    readonly property int unnamedBluetoothCount: allBluetoothDevices.filter(d => !d.deviceName && !d.paired && !d.connected && !d.pairing).length
    readonly property var bluetoothDevices: allBluetoothDevices.filter(d => showUnnamedBluetooth || d.deviceName || d.paired || d.connected || d.pairing).sort((a,b) => {
        if (a.connected !== b.connected) return a.connected ? -1 : 1
        if (a.paired !== b.paired) return a.paired ? -1 : 1
        return (a.name ?? "").localeCompare(b.name ?? "")
    })
    property var discoveryAdapter: null
    function updateBluetoothDiscovery() {
        const next = systemMenu === "bluetooth" && adapter?.enabled ? adapter : null
        if (discoveryAdapter && discoveryAdapter !== next) discoveryAdapter.discovering = false
        discoveryAdapter = next
        if (next) next.discovering = true
    }
    onAdapterChanged: updateBluetoothDiscovery()
    Connections {
        target: panel.adapter
        function onEnabledChanged() { panel.updateBluetoothDiscovery() }
    }
    Component.onDestruction: if (discoveryAdapter) discoveryAdapter.discovering = false
    function bluetoothDeviceIcon(d) {
        switch (d.icon) {
        case "audio-headset": case "audio-headphones": return "󰋋"
        case "audio-card": return "󰓃"
        case "input-mouse": return "󰍽"
        case "input-keyboard": return "󰌌"
        case "phone": return "󰄜"
        case "computer": return "󰟀"
        default: return "󰂯"
        }
    }
    readonly property var connectedDevices: adapter ? adapter.devices.values.filter(d => d.connected) : []
    readonly property string bluetoothLabel: !adapter ? "" : !adapter.enabled ? "Off"
        : connectedDevices.length === 0 ? "No devices"
        : connectedDevices.length === 1 ? connectedDevices[0].deviceName || "1 device" : connectedDevices.length + " devices"
    readonly property string bluetoothGlyph: !adapter || !adapter.enabled ? "󰂲"
        : connectedDevices.length > 0 ? "󰂱" : "󰂯"
    // Saved Impasto barRight: notifications | network, bluetooth, volume.
    // No notification service ownership until its actual display is implemented.
    readonly property var battery: UPower.displayDevice
    readonly property bool batteryAvailable: !!battery && battery.ready && battery.isLaptopBattery
    readonly property int batteryPercent: batteryAvailable ? Math.round(battery.percentage * 100) : 0
    readonly property bool batteryCharging: batteryAvailable && (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged || battery.state === UPowerDeviceState.PendingCharge)
    readonly property var batteryIcons: ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
    readonly property var connectivityEntries: [
        {id: "network", glyph: networkGlyph, label: networkLabel, dim: !wired && !wifi},
        ...(adapter ? [{id: "bluetooth", glyph: bluetoothGlyph, label: bluetoothLabel, dim: !adapter.enabled}] : []),
        ...(batteryAvailable ? [{id: "battery", glyph: batteryCharging ? "󰂄" : batteryIcons[Math.max(0, Math.min(10, Math.round(batteryPercent / 10)))],
            label: batteryPercent + "%", dim: false, tint: batteryCharging ? colors.accent : batteryPercent <= 15 ? colors.red : colors.text}] : []),
        ...(audioAvailable ? [{id: "volume", glyph: audio.muted ? "󰝟" : volume === 0 ? "󰕿" : volume < 50 ? "󰖀" : "󰕾",
            label: audio.muted ? "Muted" : volume + "%", dim: audio.muted}] : [])
    ]
    readonly property var connectivityIds: connectivityEntries.map(item => item.id)

    anchors { top: true; left: true; right: true }
    implicitHeight: Math.max(barHeight, 360, island.height, trayPopup.visible ? trayPopup.y + trayPopup.height : 0, systemPopup.visible ? systemPopup.y + systemPopup.height : 0)
    mask: Region {
        item: island
        Region { item: workspaceStrip }
        Region { item: tray }
        Region { item: trayMenuMask }
        Region { item: systemMenuMask }
        Region { item: bell }
        Region { item: connectivity }
    }
    exclusiveZone: testMode ? 0 : barHeight
    visible: !testMode
    color: "transparent"
    WlrLayershell.namespace: "personal-panel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: (showingNotices || launcherOpen || island.mediaOpen || trayPopup.visible || systemPopup.visible) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Grab only explicitly opened history, never unsolicited notification toasts.
    HyprlandFocusGrab {
        active: (panel.notices.historyOpen && panel.notices.output === panel.screen || panel.launcherOpen || island.mediaOpen || trayPopup.visible || systemPopup.visible) && !panel.testMode
        windows: [panel]
        onCleared: { if (panel.overviewMode && panel.launcherOpen && overviewOpening.running) return; panel.closeLauncher(); panel.mediaRequested = false; panel.notices.minimize(); panel.trayMenuStack = []; panel.systemMenu = "" }
    }
    TapHandler {
        parent: panel.contentItem
        enabled: panel.launcherOpen || panel.showingNotices || island.mediaOpen || systemPopup.visible
        gesturePolicy: TapHandler.DragThreshold
        onTapped: (point) => {
            if (systemPopup.visible) {
                const p = point.position
                const inside = (item) => p.x >= item.x && p.x <= item.x + item.width && p.y >= item.y && p.y <= item.y + item.height
                if (!inside(systemPopup) && !inside(connectivity))
                    panel.systemMenu = ""
            }
            if (point.position.x < island.x || point.position.x > island.x + island.width) {
                panel.launcherOpen = false
                panel.mediaRequested = false
                if (!(point.position.x >= bell.x && point.position.x <= bell.x + bell.width && point.position.y >= bell.y && point.position.y <= bell.y + bell.height)) panel.notices.minimize()
            }
        }
    }

    readonly property var audioSource: Pipewire.defaultAudioSource
    readonly property var microphone: audioSource && audioSource.ready ? audioSource.audio : null
    readonly property var audioStreamCandidates: Pipewire.nodes.values.filter(n => n && n.isStream)
    readonly property var audioStreams: audioStreamCandidates.filter(n => n.ready && n.audio && n.properties?.["media.class"] === "Stream/Output/Audio")
    readonly property var audioOutputs: Pipewire.nodes.values.filter(n => n && n.isSink && !n.isStream && n.audio)
    readonly property var audioInputCandidates: Pipewire.nodes.values.filter(n => n && !n.isSink && !n.isStream && n.audio)
    readonly property var audioInputs: audioInputCandidates.filter(n => (n.properties?.["media.class"] ?? "") === "Audio/Source")
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(n => !!n).concat(panel.systemMenu === "volume" ? panel.audioOutputs.concat(panel.audioInputCandidates, panel.audioStreamCandidates) : [])
    }

    // Absolute centring: left and right content may change independently.
    UI.Island {
        id: island
        opacity:panel.settingsExpansionWidth>0 ? 0 : 1
        x: (panel.layoutWidth - width) / 2
        y: 0
        width: expanded ? (panel.overviewMode ? Math.min(panel.layoutWidth * 0.85, 1100) : panel.expandedWidth) : mediaCompact && !panel.testMode ? Math.min(panel.expandedWidth, Math.max(Settings.panel.islandWidth, panel.expandedWidth * 0.85)) : Math.min(Settings.panel.islandWidth, Math.max(1, panel.layoutWidth * 0.42))
        height: panel.launcherOpen ? launcherBody.implicitHeight : mediaOpen ? Math.max(panel.barHeight, 180) : expanded ? Math.max(panel.barHeight, noticeContent.implicitHeight) : panel.barHeight
        launcherOpen: panel.launcherOpen
        expanded: (panel.launcherOpen || panel.showingNotices || mediaOpen) && !panel.testMode
        mediaOpen: panel.mediaRequested && mediaAvailable && !recording && !panel.showingNotices && !panel.testMode
        onMediaAvailableChanged: if (!mediaAvailable) panel.mediaRequested = false
        onRecordingChanged: if (recording) panel.mediaRequested = false
        onToggleMedia: { if (!panel.closeOperations("media")) return; panel.mediaRequested = !panel.mediaRequested }
        clock: panel.clock
        layoutName: panel.layoutFlash ? panel.currentLayout : ""
        recording: panel.capture?.recording ?? false
        elapsedLabel: panel.capture?.elapsedLabel ?? "00:00"
        onStopRecording: if (panel.capture) panel.capture.stopRecording()
        Behavior on width { NumberAnimation { duration: island.tokens.animationMs; easing.type: Motion.curve } }
        Behavior on height { NumberAnimation { duration: island.tokens.animationMs; easing.type: Motion.curve } }
        Item {
            anchors.fill: parent
            clip: true
            visible: panel.launcherOpen
        Column {
            id: launcherBody
            opacity: panel.launcherOpen ? 1 : 0
            enabled: panel.launcherOpen
            Behavior on opacity { NumberAnimation { duration: island.tokens.animationMs; easing.type: Motion.curve } }
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 2 * island.tokens.padding
            spacing: island.tokens.padding
            topPadding: island.tokens.padding
            bottomPadding: island.tokens.padding
            property var launches: ({})
            FileView {
                id: launcherHistory
                path: Quickshell.env("HOME") + "/.local/state/personal-launcher.json"
                watchChanges: true
                onFileChanged: reload()
                onLoaded: { try { launcherBody.launches = JSON.parse(text()) } catch(e) {} }
            }
            function record(entry) {
                const next = Object.assign({}, launches)
                const key = String(entry.id)
                next[key] = (next[key] || 0) + 1
                launches = next
                launcherHistory.setText(JSON.stringify(next))
            }
            readonly property bool calculatorMode: !panel.clipboardMode && (launcherSearch.text.trim().startsWith("=") || (/\d/.test(launcherSearch.text) && /[+*/%()-]/.test(launcherSearch.text) && /^[0-9+*/%(). -]+$/.test(launcherSearch.text)))
            property var calculatorResult: null
            readonly property var calculatorProfile: Settings.componentStyle("calculator")
            readonly property string calculatorColor: calculatorProfile.colors.text
            onCalculatorColorChanged: if (panel.launcherOpen && calculatorMode && !calculatorResult?.curves) scheduleCalculation()
            function scheduleCalculation() {
                calculatorResult = null
                calculationDelay.restart()
            }
            Timer {
                id: calculationDelay
                interval: 180
                onTriggered: {
                    if (!panel.launcherOpen || !launcherBody.calculatorMode) return
                    if (calculatorProcess.running) { restart(); return }
                    calculatorProcess.expression = launcherSearch.text.trim()
                    calculatorProcess.output = ""
                    calculatorProcess.requestColor = launcherBody.calculatorColor
                    console.info("calculator input:", JSON.stringify(calculatorProcess.expression))
                    calculatorProcess.command = ["python3", Quickshell.env("HOME") + "/.config/quickshell/personal/calculator/calculate.py", calculatorProcess.expression.replace(/^=/, "").trim(), launcherBody.calculatorColor]
                    calculatorProcess.running = true
                }
            }
            Process {
                id: calculatorProcess
                property string expression: ""
                property string output: ""
                property string requestColor: ""
                stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("calculator stderr:", text) }
                stdout: StdioCollector { onStreamFinished: calculatorProcess.output = text }
                onExited: (code, status) => {
                    if (expression !== launcherSearch.text.trim() || requestColor !== launcherBody.calculatorColor || !panel.launcherOpen) return
                    try {
                        const result = JSON.parse(output)
                        if (result.error) {
                            console.warn("calculator error:", JSON.stringify(expression), result.error)
                            result.error = "Invalid expression — check syntax"
                        }
                        launcherBody.calculatorResult = result
                    }
                    catch(e) { launcherBody.calculatorResult = {error: "Calculation failed or timed out"} }
                }
            }
            readonly property var results: {
                const raw = launcherSearch.text.trim()
                const q = raw.toLowerCase()
                if (panel.overviewMode) return []
                if (panel.keysMode) {
                    const registry = Settings.shortcuts
                    const groups = {terminal:"Applications",file_manager:"Applications",browser:"Applications"}
                    const entries = Object.keys(registry.native).filter(k => registry.native[k].key).map(k => ({
                        kind:"key",action:k,chord:registry.native[k].key,name:registry.native[k].description || k,
                        genericName:registry.native[k].key,
                        group:groups[k] || (/workspace|send_|monitor/.test(k) ? "Workspaces" : /volume|mute|brightness|display_power|Track|playPause/.test(k) ? "System" : "Windows")
                    }))
                    const labels = {launcher:"Application launcher",clipboard:"Clipboard history",capture:"Screenshot",record:"Screen recording",appearance:"Theme selector",session:"Power menu",keys:"Shortcut reference",overview:"Workspace overview",settings:"Settings",notifications:"Notification history"}
                    for (const e of registry.shortcuts) {
                        if (labels[e.action] && e.key) entries.push({kind:"key",action:e.action,chord:e.key,name:labels[e.action],genericName:e.key,group:"Widgets"})
                    }
                    return entries.filter(e => (e.name+" "+e.genericName+" "+e.group).toLowerCase().includes(q)).map(e => ({kind:e.kind,action:e.action,chord:e.chord,name:e.name,genericName:e.group+" · "+e.genericName}))
                }
                if (panel.powerMode) return [
                    {kind:"power",name:"Suspend",payload:"suspend"},
                    {kind:"power",name:"Log out",payload:"logout"},
                    {kind:"power",name:"Restart",payload:"reboot"},
                    {kind:"power",name:"Shut down",payload:"poweroff"}
                ].filter(e => e.name.toLowerCase().includes(q)).map(e => ({kind:e.kind,payload:e.payload,name:panel.powerConfirm === e.payload ? "Confirm: " + e.name : e.name}))
                if (panel.clipboardMode) return panel.clipboardEntries.filter(e => e.name.toLowerCase().includes(q))
                if (calculatorMode) {
                    const result = calculatorResult
                    if (!result) return [{kind:"calcStatus", name:"Calculating…"}]
                    if (result.error) return [{kind:"calcStatus", name:result.error}]
                    if (result.curves) return []
                    return [{kind:"calc", name:result.exact, payload:result.exact, decimal:result.decimal, latex:result.latex, image:result.image}]
                }
                if (raw.startsWith(">")) return raw.slice(1).trim() ? [{kind:"run", name:"Run " + raw.slice(1).trim(), icon:"utilities-terminal", payload:raw.slice(1).trim()}] : []
                if (raw.startsWith("?")) return raw.slice(1).trim() ? [{kind:"web", name:"Search web: " + raw.slice(1).trim(), icon:"web-browser", payload:raw.slice(1).trim()}] : []
                function score(e) {
                    const n = e.name.toLowerCase()
                    if (!q || n.startsWith(q)) return 0
                    if (n.includes(q)) return 1
                    if ((e.genericName ?? "").toLowerCase().includes(q)) return 2
                    let i = 0
                    for (const c of n) if (c === q[i]) i++
                    return i === q.length ? 3 : 99
                }
                return DesktopEntries.applications.values.filter(e => score(e) < 99).sort((a,b) => score(a)-score(b) || (launches[b.id] || 0) - (launches[a.id] || 0) || a.name.localeCompare(b.name))
            }
            function launch(entry) {
                if (!entry) return
                if (entry.kind === "key") {
                    const actions = {overview:["overview","toggle"],launcher:["launcher","toggle"],clipboard:["clipboard","toggle"],capture:["capture","open"],record:["capture","record"],appearance:["appearance","toggle"],session:["session","toggle"],settings:["settings","toggle"],notifications:["notifications","toggle"]}
                    panel.closeLauncher()
                    if (entry.action === "keys") return
                    if (actions[entry.action]) {
                        Quickshell.execDetached(["qs","ipc","-c","personal","call"].concat(actions[entry.action]))
                        return
                    }
                    if (["terminal","browser","file_manager"].includes(entry.action)) {
                        Quickshell.execDetached(Array.from(Commands.argv(entry.action)))
                        return
                    }
                    const parts = entry.chord.split("+").map(x => x.trim())
                    const key = parts.pop()
                    if (/^mouse/i.test(key)) return
                    const mods = parts.map(x => x.toUpperCase() === "SUPER" ? "logo" : x.toLowerCase())
                    const argv = ["wtype"]
                    for (const mod of mods) argv.push("-M",mod)
                    argv.push("-k",key.length === 1 ? key.toLowerCase() : key)
                    for (const mod of mods.reverse()) argv.push("-m",mod)
                    Quickshell.execDetached(["sh","-c",'sleep 0.03; exec "$@"',"shortcut"].concat(argv))
                    return
                }
                if (entry.kind === "power") {
                    if (panel.powerConfirm !== entry.payload) {
                        const selectedIndex = launcherList.currentIndex
                        panel.powerConfirm = entry.payload
                        launcherList.currentIndex = selectedIndex
                        Qt.callLater(() => { launcherList.currentIndex = selectedIndex; launcherList.positionViewAtIndex(selectedIndex, ListView.Contain) })
                        return
                    }
                    panel.closeLauncher()
                    if (!panel.testMode && ["logout","suspend","reboot","poweroff"].includes(entry.payload))
                        Quickshell.execDetached(["python3",Quickshell.env("HOME")+"/configs/linux/settings/power.py",entry.payload])
                    return
                }
                if (entry.kind === "clipboard") {
                    panel.launcherOpen=false
                    Quickshell.execDetached(["sh","-c",'cliphist decode "$1" | wl-copy && sleep 0.03 && if [ "$2" = terminal ]; then wtype -M ctrl -M shift -k v -m shift -m ctrl; else wtype -M ctrl -k v -m ctrl; fi',"clipboard",entry.payload,panel.clipboardTerminal ? "terminal" : "normal"])
                    return
                }
                if (entry.kind === "calcStatus") return
                if (entry.kind === "calc") {
                    Quickshell.execDetached(["wl-copy", entry.payload])
                    panel.launcherOpen = false
                    return
                }
                if (entry.kind === "run") {
                    Quickshell.execDetached(Array.from(Commands.argv("shell")).concat(["-c", entry.payload]))
                    panel.launcherOpen = false
                    return
                }
                if (entry.kind === "web") {
                    Quickshell.execDetached(Array.from(Commands.argv("browser")).concat(["https://www.google.com/search?q=" + encodeURIComponent(entry.payload)]))
                    panel.launcherOpen = false
                    return
                }
                record(entry)
                const id = String(entry.id ?? "").replace(/\.desktop$/, "").toLowerCase()
                const name = String(entry.name ?? "").toLowerCase()
                const roles = ["file_manager", "terminal", "browser", "editor"]
                const role = roles.find(r => String(Settings.roles[r] ?? "").toLowerCase() === id || String(Settings.roles[r] ?? "").toLowerCase() === name)
                if (role && Commands.argv(role).length) Quickshell.execDetached(Array.from(Commands.argv(role)))
                else if (entry.runInTerminal) Quickshell.execDetached(Array.from(Commands.argv("terminal")).concat(Array.from(entry.command)))
                else entry.execute()
                panel.launcherOpen = false
            }
            TextInput {
                id: launcherSearch
                width: parent.width
                height: panel.overviewMode ? 1 : panel.powerMode ? 0 : island.tokens.terminalFontSize * 3
                opacity: (panel.powerMode || panel.overviewMode) ? 0 : 1
                readOnly: panel.powerMode || panel.overviewMode
                verticalAlignment: TextInput.AlignVCenter
                color: island.colors.text
                font.family: island.tokens.fontFamily
                font.pixelSize: island.tokens.terminalFontSize * 1.5
                selectionColor: island.colors.accent
                clip: true
                selectByMouse: true
                Text { anchors.verticalCenter: parent.verticalCenter; visible: !launcherSearch.text; text: panel.keysMode ? "Search shortcuts…" : panel.powerMode ? "Power menu" : panel.clipboardMode ? "Search clipboard…" : "Search applications…"; color: island.colors.textMuted; font: launcherSearch.font }
                onTextChanged: { launcherList.currentIndex = 0; launcherList.positionViewAtBeginning(); launcherBody.scheduleCalculation() }
                Keys.onReleased: event => {
                    if (event.key === Qt.Key_Escape) {
                        event.accepted = true
                        panel.closeLauncher()
                    }
                }
                Keys.priority: Keys.BeforeItem
                Keys.onPressed: event => {
                    if (panel.overviewMode && event.key !== Qt.Key_Escape) {
                        const k = event.key
                        if (k === Qt.Key_Return || k === Qt.Key_Enter) panel.selectOverview(panel.overviewIndex)
                        else if (k >= Qt.Key_0 && k <= Qt.Key_9) panel.selectOverview(k === Qt.Key_0 ? 9 : k - Qt.Key_1)
                        else if ([Qt.Key_Left,Qt.Key_Right,Qt.Key_Up,Qt.Key_Down].includes(k)) panel.overviewIndex = (panel.overviewIndex + (k === Qt.Key_Left ? -1 : k === Qt.Key_Right ? 1 : k === Qt.Key_Up ? -5 : 5) + 10) % 10
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Escape) {
                        event.accepted = true
                        panel.closeLauncher()
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        event.accepted = true
                        const entry = launcherBody.results[Math.max(0, launcherList.currentIndex)]
                        if ((event.modifiers & Qt.ShiftModifier) && entry?.kind === "calc") {
                            Quickshell.execDetached(["wl-copy", entry.latex])
                            panel.launcherOpen = false
                        } else launcherBody.launch(entry)
                    } else if (event.key === Qt.Key_Delete && panel.clipboardMode && (event.modifiers & Qt.ControlModifier)) {
                        event.accepted = true
                        clipboardClear.running = true
                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                        event.accepted = true
                        if (launcherList.count) {
                            launcherList.currentIndex = (launcherList.currentIndex + (event.key === Qt.Key_Down ? 1 : -1) + launcherList.count) % launcherList.count
                            launcherList.positionViewAtIndex(launcherList.currentIndex, ListView.Contain)
                        }
                    }
                }
            }
            Rectangle { visible: !panel.powerMode && !panel.overviewMode; width: parent.width; height: visible ? island.tokens.borderWidth : 0; color: island.colors.border }
            Grid {
                id: overviewGrid
                Keys.onReleased: event => {
                    if (event.key === Qt.Key_Escape) {
                        event.accepted = true
                        panel.closeLauncher()
                    }
                }
                focus: panel.overviewMode && panel.launcherOpen
                Keys.priority: Keys.BeforeItem
                Keys.onPressed: event => {
                    const k = event.key
                    if (k === Qt.Key_Escape) panel.closeLauncher()
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) panel.selectOverview(panel.overviewIndex)
                    else if (k >= Qt.Key_0 && k <= Qt.Key_9) panel.selectOverview(k === Qt.Key_0 ? 9 : k - Qt.Key_1)
                    else if ([Qt.Key_Left,Qt.Key_Right,Qt.Key_Up,Qt.Key_Down].includes(k)) panel.overviewIndex = (panel.overviewIndex + (k === Qt.Key_Left ? -1 : k === Qt.Key_Right ? 1 : k === Qt.Key_Up ? -5 : 5) + 10) % 10
                    else return
                    event.accepted = true
                }
                visible: panel.overviewMode
                width: parent.width
                height: visible ? implicitHeight : 0
                columns: 5
                spacing: island.tokens.padding
                Repeater {
                    model: panel.overviewMode ? panel.workspaceIds : []
                    delegate: Rectangle {
                        id: overviewCard
                        required property int modelData
                        required property int index
                        width: (Math.min(panel.layoutWidth * 0.85, 1100) - 6 * island.tokens.padding) / 5
                        height: width * 0.72
                        radius: island.tokens.radius
                        color: panel.overviewIndex === index ? Settings.componentStyle("hover").colors.surfaceHover : island.colors.background
                        border.width: island.tokens.borderWidth
                        border.color: modelData === panel.activeWorkspace ? island.colors.accent : island.colors.border
                        Text {
                            id: overviewLabel
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: 5
                            text: panel.workspaceLabel(overviewCard.modelData)
                            width: parent.width - 10
                            elide: Text.ElideRight
                            color: island.colors.text
                            font.family: island.tokens.fontFamily
                            font.pixelSize: island.tokens.terminalFontSize
                        }
                        Item {
                            id: overviewCanvas
                            anchors.top: overviewLabel.bottom
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 5
                            clip: true
                            Repeater {
                                model: panel.overviewWindows.filter(w => w.workspace?.id === overviewCard.modelData && w.mapped !== false)
                                delegate: Rectangle {
                                    required property var modelData
                                    x: Math.max(0, modelData.at[0] / Math.max(1,panel.screen.width) * overviewCanvas.width)
                                    y: Math.max(0, modelData.at[1] / Math.max(1,panel.screen.height) * overviewCanvas.height)
                                    width: Math.max(4, modelData.size[0] / Math.max(1,panel.screen.width) * overviewCanvas.width)
                                    height: Math.max(4, modelData.size[1] / Math.max(1,panel.screen.height) * overviewCanvas.height)
                                    radius: island.tokens.radius
                                    color: Qt.alpha(island.colors.accent, 0.18)
                                    border.color: island.colors.border
                                    clip: true
                                    ScreencopyView {
                                        id: windowPreview
                                        anchors.fill: parent
                                        captureSource: panel.overviewPreviewReady ? (Hyprland.toplevels.values.find(t => String(t.address).replace(/^0x/, "") === String(modelData.address).replace(/^0x/, ""))?.wayland ?? null) : null
                                        opacity: panel.overviewPreviewReady ? 1 : 0
                                        Behavior on opacity { NumberAnimation { duration: island.tokens.animationMs; easing.type: Motion.curve } }
                                        live: false
                                        paintCursor: false
                                    }
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        height: titleText.implicitHeight + 4
                                        color: Qt.alpha(island.colors.background, 0.85)
                                        Text {
                                            id: titleText
                                            anchors.fill: parent
                                            anchors.leftMargin: 2
                                            verticalAlignment: Text.AlignVCenter
                                            horizontalAlignment: Text.AlignLeft
                                            text: modelData.title || modelData.class
                                            elide: Text.ElideRight
                                            color: island.colors.text
                                            font.pixelSize: Math.max(8,island.tokens.terminalFontSize-2)
                                            font.family: island.tokens.fontFamily
                                        }
                                    }
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            z: 10
                            hoverEnabled: true
                            onEntered: panel.overviewIndex = overviewCard.index
                            onClicked: panel.selectOverview(overviewCard.index)
                        }
                    }
                }
            }
            ListView {
                id: launcherList
                width: parent.width
                height: launcherBody.calculatorMode && launcherBody.calculatorResult?.image ? island.tokens.terminalFontSize * 9 : Math.min(7, count) * island.tokens.terminalFontSize * 4
                visible: count > 0
                clip: true
                model: launcherBody.results
                currentIndex: 0
                delegate: Rectangle {
                    id: appRow
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: modelData.kind === "calc" && modelData.image ? island.tokens.terminalFontSize * 9 : island.tokens.terminalFontSize * 4
                    radius: island.tokens.radius
                    color: ListView.isCurrentItem ? Settings.componentStyle("hover").colors.surfaceHover : "transparent"
                    Row {
                        anchors.fill: parent
                        anchors.margins: island.tokens.padding / 2
                        spacing: island.tokens.padding
                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: island.tokens.terminalFontSize * 2.6
                            height: width
                            Image {
                                id: launcherIcon
                                anchors.fill: parent
                                source: appRow.modelData.kind ? "" : Icons.path(appRow.modelData.icon || "", panel.tokens.iconTheme)
                                visible: status === Image.Ready
                                fillMode: Image.PreserveAspectFit
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: !launcherIcon.visible
                                text: ({calc:"󰃬", calcStatus:"󰃬", clipboard:"󰅌", power:"󰐥", key:"󰌌", run:"󰆍", web:"󰖟"})[appRow.modelData.kind] ?? "󰀻"
                                font.family: island.tokens.fontMono
                                font.pixelSize: parent.width * 0.8
                                color: island.colors.accent
                            }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - island.tokens.terminalFontSize * 2.6 - parent.spacing
                            spacing: 2
                            Image {
                                id: mathImage
                                width: parent.width
                                height: visible ? island.tokens.terminalFontSize * 5 : 0
                                source: appRow.modelData.image ?? ""
                                visible: status === Image.Ready
                                fillMode: Image.PreserveAspectFit
                                horizontalAlignment: Image.AlignLeft
                            }
                            Text {
                                visible: !mathImage.visible
                                width: parent.width
                                elide: Text.ElideRight
                                text: appRow.modelData.name
                                color: island.colors.text
                                font.family: island.tokens.fontFamily
                                font.pixelSize: island.tokens.terminalFontSize * 1.2
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: ({calc:appRow.modelData.decimal ? "≈ " + appRow.modelData.decimal + " · Shift+Enter: LaTeX" : "Enter: copy · Shift+Enter: LaTeX", calcStatus:"", clipboard:"Enter: paste", power:"Select twice to confirm", run:"Execute command", web:"Search in browser"})[appRow.modelData.kind] ?? appRow.modelData.genericName ?? ""
                                visible: text.length > 0 && text !== appRow.modelData.name
                                color: island.colors.textMuted
                                font.family: island.tokens.fontFamily
                                font.pixelSize: island.tokens.terminalFontSize
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: launcherList.currentIndex = appRow.index
                        onClicked: launcherBody.launch(appRow.modelData)
                    }
                }
            }
            Text { visible: panel.clipboardMode; text: "Ctrl+Delete: clear history"; color: island.colors.textMuted; font.family: island.tokens.fontFamily; font.pixelSize: island.tokens.terminalFontSize }
            Calc.Plot {
                width: parent.width
                height: visible ? 240 : 0
                visible: !panel.clipboardMode && launcherBody.calculatorMode && !!launcherBody.calculatorResult?.curves
                curves: launcherBody.calculatorResult?.curves ?? []
                colors: launcherBody.calculatorProfile.colors
            }
            Text { visible: !panel.overviewMode && launcherList.count === 0 && !launcherBody.calculatorResult?.curves; text: "No results"; color: island.colors.textMuted; font.family: island.tokens.fontFamily; font.pixelSize: island.tokens.terminalFontSize }
        }
        }
        Notices.Popup {
            id: noticeContent
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(Math.max(Settings.panel.islandWidth, 400), Math.max(1, panel.layoutWidth * 0.42))
            height: parent.height
            clip: true
            service: panel.notices
            shown: island.expanded && panel.showingNotices
        }
    }

    Row {
        id: leftZone
        // Impasto Bar.qml grouped placement: against the island, not the screen edge.
        x: island.x - (panel.attachedIslandWidth-island.width)/2 - panel.gap - width
        y: Settings.panel.sideTopInset
        width: workspaceStrip.width + (tray.visible ? tray.width + spacing : 0)
        height: panel.sideHeight
        spacing: panel.gap
        Rectangle {
            id: workspaceStrip
            readonly property int count: panel.workspaceIds.length
            readonly property real naturalWidth: Math.max(0, panel.workspaceIds.reduce((total, i) => total + panel.workspaceMark(i), 0) +
                Math.max(0, count - 1) * Settings.panel.workspaceSpacing + panel.workspacePadding)
            readonly property real fit: Math.min(1, width / Math.max(1, naturalWidth))
            height: panel.sideHeight
            width: Math.min(panel.sideRoom, naturalWidth)
            visible: width > 0
            radius: panel.capsuleRadius
            border.width:panel.capsuleBorder; border.color:panel.colors.border
            color: panel.ground
            Behavior on color { ColorAnimation { duration:panel.tokens.animationMs } }
            Row {
                anchors.centerIn: parent
                Repeater {
                    model: panel.workspaceIds
                    Item {
                        id: slot
                        required property int modelData
                        readonly property bool active: panel.activeWorkspace === modelData
                        readonly property var workspace: Hyprland.workspaces.values.find(w => w.id === modelData)
                        readonly property bool occupied: !!workspace && workspace.toplevels.values.length > 0
                        readonly property real mark: panel.workspaceMark(modelData)
                        width: (mark + (modelData===panel.workspaceIds[panel.workspaceIds.length-1] ? 0 : Settings.panel.workspaceSpacing)) * workspaceStrip.fit
                        height: panel.sideHeight
                        Rectangle {
                            visible: Settings.panel.workspaceAppearance === "dots"
                            anchors.centerIn: parent
                            width: slot.mark * workspaceStrip.fit
                            height: Math.min(width, Settings.panel.workspaceDot * workspaceStrip.fit)
                            radius: Math.min(width, height) / 2
                            color: slot.active || slot.occupied || mouse.containsMouse ? panel.colors.accent
                                : panel.colors.textMuted
                            opacity: slot.active || mouse.containsMouse ? 1 : slot.occupied ? 0.55 : 1
                        }
                        Text {
                            visible: Settings.panel.workspaceAppearance !== "dots"
                            anchors.centerIn: parent
                            width: slot.mark * workspaceStrip.fit
                            text: panel.workspaceIndicator(slot.modelData)
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font.family: panel.tokens.fontFamily
                            font.pixelSize: panel.dateFontPixels
                            font.bold: slot.active
                            color: slot.active || slot.occupied || mouse.containsMouse ? panel.colors.accent : panel.colors.textMuted
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (slot.workspace) slot.workspace.activate()
                                else Quickshell.execDetached(["hyprctl","dispatch","hl.dsp.focus({ workspace = " + Number(slot.modelData) + ", on_current_monitor = true })"])
                            }
                        }
                    }
                }
            }
        }
        Rectangle {
            id: tray
            height: panel.sideHeight
            width: Math.min(Math.max(0,panel.sideRoom-workspaceStrip.width-panel.gap), (trayRow.slot * (1 + (panel.trayOpen ? trayRow.visibleCount : 0))) + 2 * panel.trayPadding)
            visible: trayRepeater.count > 0 && width>=trayRow.slot
            radius: panel.capsuleRadius
            border.width:panel.capsuleBorder; border.color:panel.colors.border
            color: panel.ground
            Behavior on color { ColorAnimation { duration:panel.tokens.animationMs } }
            Row {
                id: trayRow
                anchors.centerIn: parent
                spacing: 0
                readonly property int slot: Math.max(1, panel.barHeight - 6)
                readonly property int mark: Math.round(panel.barHeight * 0.44)
                readonly property int visibleCount: Math.min(trayRepeater.count, Math.max(0, Math.floor((panel.sideRoom - workspaceStrip.width - panel.gap - 2 * panel.trayPadding - slot) / slot)))
                Item {
                    width: trayRow.slot
                    height: trayRow.slot
                    Text {
                        anchors.centerIn: parent
                        text: panel.trayOpen ? "󰅃" : "󰅀"
                        font.family: panel.tokens.fontMono
                        font.pixelSize: trayRow.mark
                        color: panel.colors.text
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (!panel.closeOperations("tray")) return; panel.trayOpen = !panel.trayOpen }
                    }
                }
                Repeater {
                    id: trayRepeater
                    model: panel.testMode ? [] : SystemTray.items
                    Item {
                        required property var modelData
                        required property int index
                        visible: panel.trayOpen && index < trayRow.visibleCount
                        width: trayRow.slot
                        height: trayRow.slot
                        Image {
                            anchors.centerIn: parent
                            width: trayRow.mark
                            height: trayRow.mark
                            source: parent.visible ? modelData.icon : ""
                            fillMode: Image.PreserveAspectFit
                        }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: mouse => {
                                if ((mouse.button === Qt.RightButton || mouse.button === Qt.LeftButton) && modelData.hasMenu) {
                                    const pt = mapToItem(panel.contentItem, 0, height)
                                    panel.trayMenuX = Math.round(pt.x)
                                    if (!panel.closeOperations("tray")) return
                                    panel.trayMenuStack = [modelData.menu]
                                } else if (mouse.button === Qt.MiddleButton) modelData.secondaryActivate()
                                else if (mouse.button === Qt.LeftButton) modelData.activate()
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: bell
        visible:width>0
        clip:true
        x: island.x + (island.width+panel.attachedIslandWidth)/2 + panel.gap
        y: Settings.panel.sideTopInset
        height: panel.sideHeight
        width: Math.min(panel.sideRoom, bellText.implicitWidth + (panel.explicitPadding ? 2*panel.tokens.padding : 22))
        radius: panel.capsuleRadius
        border.width:panel.capsuleBorder; border.color:panel.colors.border
        color: panel.ground
        Behavior on color { ColorAnimation { duration:panel.tokens.animationMs } }
        Text {
            id: bellText
            anchors.centerIn: parent
            text: (panel.notices.dnd ? "󰂛" : "󰂚") + " " + panel.notices.history.length
            font.family: panel.tokens.fontMono
            font.pixelSize: panel.dateFontPixels
            color: panel.colors.text
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    if (panel.allowOperation && !panel.allowOperation()) return
                    panel.closeOperations("")
                    panel.notices.dnd = !panel.notices.dnd
                } else {
                    if (panel.allowOperation && !panel.allowOperation()) return
                    if (!panel.closeOperations("notifications")) return
                    panel.notices.toggleHistory(panel.screen)
                }
            }
        }
    }
    Rectangle {
        id: connectivity
        x: bell.x + bell.width + panel.gap
        y: Settings.panel.sideTopInset
        height: panel.sideHeight
        readonly property int groupPad: panel.connectivityEntries.length > 1 ? 4 : 0
        readonly property real chipLimit: Math.max(0, (panel.sideRoom - bell.width - panel.gap - 2 * groupPad) / Math.max(1, panel.connectivityEntries.length))
        width: Math.min(Math.max(0, panel.sideRoom - bell.width - panel.gap), statusRow.implicitWidth + 2 * groupPad)
        visible: width > 0 && chipLimit >= 12
        color: panel.ground
        Behavior on color { ColorAnimation { duration:panel.tokens.animationMs } }
        radius: panel.capsuleRadius
        border.width:panel.capsuleBorder; border.color:panel.colors.border
        clip: true
        Row {
            id: statusRow
            anchors.centerIn: parent
            spacing: 0
            Repeater {
                model: panel.connectivityEntries
                Item {
                    id: chip
                    required property var modelData
                    readonly property int pad: panel.explicitPadding ? panel.tokens.padding : panel.connectivityEntries.length > 1 ? 8 : 11
                    readonly property real fitPad: Math.min(pad, Math.max(0, (connectivity.chipLimit - mark.implicitWidth) / 2))
                    readonly property real figureWidth: Math.max(0, Math.min(figure.implicitWidth,
                        connectivity.chipLimit - 2 * fitPad - mark.implicitWidth - 5))
                    width: Math.min(connectivity.chipLimit, 2 * fitPad + mark.implicitWidth +
                        (figureWidth > 0 ? 5 + figureWidth : 0))
                    height: panel.sideHeight
                    Accessible.name: modelData.id + ": " + modelData.label
                    Accessible.role: Accessible.Button
                    Text {
                        id: mark
                        x: chip.fitPad
                        anchors.verticalCenter: parent.verticalCenter
                        text: chip.modelData.glyph
                        font.family: panel.tokens.fontMono
                        font.pixelSize: Math.round(panel.barHeight * 0.44)
                        color: chip.modelData.tint ?? (chip.modelData.dim ? panel.colors.textMuted : panel.colors.text)
                    }
                    Text {
                        id: figure
                        x: mark.x + mark.implicitWidth + 5
                        anchors.verticalCenter: parent.verticalCenter
                        visible: chip.figureWidth > 0
                        width: chip.figureWidth
                        elide: Text.ElideRight
                        text: chip.modelData.label
                        font.family: panel.tokens.fontFamily
                        font.pixelSize: panel.dateFontPixels
                        font.weight: Font.DemiBold
                        color: panel.colors.text
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton && chip.modelData.id === "volume" && panel.audioAvailable) {
                                if (panel.allowOperation && !panel.allowOperation()) return
                                panel.closeOperations("")
                                panel.audio.muted = !panel.audio.muted
                            } else if (mouse.button === Qt.LeftButton) {
                                const pt = mapToItem(panel.contentItem, width / 2, height)
                                panel.toggleSystemMenu(chip.modelData.id, pt.x)
                            }
                        }
                    }
                }
            }
        }
    }
}
