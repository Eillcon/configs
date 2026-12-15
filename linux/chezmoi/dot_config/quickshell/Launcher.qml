import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "Calculator.js" as Calculator

FocusScope {
    id: launcher
    required property var theme
    required property var applications
    required property var actions
    property var shortcuts: []
    property var workspaces: []
    property var clipboardEntries: []
    property var ranking: ({})
    property var externalResults: []
    readonly property var externalQuery: /^(file|project|game|symbol|unit|web|command|preset):\s*(.*)$/i.exec(search.text.trim())
    onExternalQueryChanged: { externalResults = []; debounce.restart(); }
    Timer {
        id: debounce; interval: 180
        onTriggered: {
            if (!launcher.externalQuery) return;
            if (provider.running) { restart(); return; }
            provider.request = search.text.trim();
            provider.command = [Quickshell.env("HOME")+"/.local/bin/desktop-tool","search",launcher.externalQuery[1].toLowerCase(),launcher.externalQuery[2]];
            provider.running = true;
        }
    }
    Process {
        id: provider; property string request
        stdout: StdioCollector { id: response }
        onExited: {
            if (request !== search.text.trim()) return;
            try { launcher.externalResults = JSON.parse(response.text).results ?? []; }
            catch (error) { launcher.externalResults = []; }
        }
    }
    signal chosen(var result)
    signal dismissed()
    signal powerRequested(string action)

    readonly property var results: {
        const input = search.text.trim();
        if (externalQuery) return externalResults;
        if (/^clipboard:/i.test(input)) {
            const query = input.slice(10).trim().toLowerCase();
            return clipboardEntries.filter(item => item.text.toLowerCase().includes(query)).map(item => ({label:item.text.slice(0,100),detail:"Copy",copy:item.text}));
        }
        const calculation = /^(?:calc:\s*|=\s*)(.*)$/i.exec(input);
        if (calculation) {
            const value = Calculator.calculate(calculation[1]);
            return value === null ? [] : [{ label: value, detail: qsTr("Copy result"), copy: value }];
        }
        const lower = input.toLowerCase();
        const prefix = /^(app|action|workspace|shortcut):\s*/.exec(lower);
        const query = prefix ? lower.slice(prefix[0].length) : lower;
        const terms = query.split(/\s+/);
        const candidates = prefix?.[1] === "app" ? applications
            : prefix?.[1] === "action" ? actions
            : prefix?.[1] === "workspace" ? workspaces
            : prefix?.[1] === "shortcut" ? shortcuts
            : query ? applications.concat(actions, workspaces, shortcuts) : applications;
        const rank = entry => entry.name === query ? 0
            : entry.name.startsWith(query) ? 1 : entry.name.includes(query) ? 2 : 3;
        const matches = candidates.filter(entry => terms.every(term => entry.words.includes(term)));
        const weight = entry => Math.min(20, ranking[entry.name]?.count ?? 0) + ((ranking[entry.name]?.last ?? 0) > Date.now()-86400000 ? 2 : 0);
        return query ? matches.sort((a, b) => rank(a) - rank(b) || weight(b) - weight(a)) : matches;
    }

    function focusSearch() { search.forceActiveFocus(); }
    function moveSelection(delta) {
        if (!results.length) return;
        list.currentIndex = Math.min(results.length - 1, Math.max(0, list.currentIndex + delta));
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }
    function activate(result) {
        if (result) launcher.chosen(result);
    }

    Keys.onEscapePressed: dismissed()
    ColumnLayout {
        anchors.fill: parent
        spacing: 8
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 34
            color: launcher.theme.surface
            radius: launcher.theme.radius
            border.color: launcher.theme.accent
            border.width: search.activeFocus ? 1 : 0
            TextInput {
                id: search
                objectName: "launcherSearch"
                focus: true
                anchors.fill: parent
                anchors.margins: 7
                color: launcher.theme.foreground
                font.family: launcher.theme.font
                font.pointSize: launcher.theme.size
                clip: true
                selectByMouse: true
                Accessible.name: qsTr("Search applications, actions and shortcuts")
                onTextEdited: {
                    list.currentIndex = launcher.results.length ? 0 : -1;
                    list.positionViewAtBeginning();
                }
                Keys.onTabPressed: power.focusFirst()
                Keys.onDownPressed: launcher.moveSelection(1)
                Keys.onUpPressed: launcher.moveSelection(-1)
                onAccepted: launcher.activate(launcher.results[list.currentIndex])
                Keys.onPressed: event => {
                    if (event.key !== Qt.Key_PageUp && event.key !== Qt.Key_PageDown) return;
                    const page = Math.max(1, Math.floor(list.height / 30));
                    launcher.moveSelection(event.key === Qt.Key_PageUp ? -page : page);
                    event.accepted = true;
                }
            }
            Text {
                anchors.left: search.left
                anchors.verticalCenter: parent.verticalCenter
                visible: !search.text
                text: qsTr("Search apps, actions, file:, game:, symbol:, unit:…")
                color: launcher.theme.muted
                font.family: launcher.theme.font
                font.pointSize: launcher.theme.size
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: launcher.results
            currentIndex: 0
            onCountChanged: if (count && currentIndex < 0) currentIndex = 0
            Text {
                anchors.centerIn: parent
                visible: !list.count
                text: /^(?:calc:|=)/i.test(search.text.trim())
                    ? qsTr("Enter arithmetic, for example = (12 + 4) / 2") : qsTr("No matching results")
                color: launcher.theme.muted
                font.family: launcher.theme.font
                font.pointSize: launcher.theme.size
            }
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                width: list.width
                height: 30
                color: list.currentIndex === index || mouse.containsMouse ? launcher.theme.surface : "transparent"
                Rectangle {
                    width: 3
                    height: parent.height
                    visible: list.currentIndex === row.index
                    color: launcher.theme.accent
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.label
                        elide: Text.ElideRight
                        color: launcher.theme.foreground
                        font.family: launcher.theme.font
                        font.pointSize: launcher.theme.size
                        textFormat: Text.PlainText
                    }
                    Text {
                        visible: !!row.modelData.detail || !!row.modelData.action
                        text: row.modelData.detail ?? qsTr("Action")
                        color: launcher.theme.muted
                        font.family: launcher.theme.font
                        font.pointSize: launcher.theme.size
                    }
                }
                Accessible.role: Accessible.Button
                Accessible.name: modelData.detail ? modelData.label + ", " + modelData.detail : modelData.label
                Accessible.onPressAction: launcher.activate(modelData)
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: launcher.activate(row.modelData)
                }
            }
        }
        PowerActions {
            id: power
            theme: launcher.theme
            Layout.fillWidth: true
            onRequested: action => launcher.powerRequested(action)
            searchInput: search
        }
    }
}
