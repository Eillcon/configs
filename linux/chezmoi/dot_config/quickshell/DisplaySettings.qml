import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: page
    required property var theme
    property var outputs: []
    property string selectedName: ""
    property var pending: null
    property string message: ""
    property int seconds: 0
    readonly property var selected: outputs.find(o => o.name === selectedName) ?? null
    readonly property bool editable: !worker.running && !pending && !!selected
    readonly property var resolutions: selected ? [...new Set(selected.modes.map(m => m.width + " × " + m.height))] : []
    readonly property var currentMode: selected?.modes.find(m => m.token === selected.mode) ?? null
    readonly property string resolution: currentMode ? currentMode.width + " × " + currentMode.height : ""
    readonly property var rates: selected ? selected.modes.filter(m => m.width + " × " + m.height === resolution) : []
    readonly property var scales: [...new Set([0.75, 1, 1.25, 1.5, 1.75, 2, 2.5, 3, selected?.scale ?? 1])].sort((a,b) => a-b)
    readonly property var transforms: ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"]
    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/display-settings"
    property bool dirty: false
    spacing: 8

    function request(action, value) {
        if (worker.running) return;
        const args = [helper, action];
        if (value !== undefined) args.push(action === "apply" ? JSON.stringify(value) : value);
        worker.command = args;
        worker.running = true;
    }
    function receive(text) {
        try {
            const result = JSON.parse(text);
            if (result.error) { message = result.error; return; }
            outputs = result.outputs ?? [];
            if (!outputs.some(o => o.name === selectedName))
                selectedName = (outputs.find(o => o.enabled) ?? outputs[0])?.name ?? "";
            pending = result.pending ?? null;
            message = result.message ?? "";
            dirty = false;
            tick();
        } catch (error) { message = "Display backend returned no valid result: " + error; }
    }
    function tick() {
        seconds = pending ? Math.max(0, Math.ceil(pending.deadline - Date.now() / 1000)) : 0;
    }
    function edit(name, changes) {
        if (!editable) return;
        outputs = outputs.map(o => o.name === name ? Object.assign({}, o, changes) : o);
        dirty = true;
    }
    function chooseResolution(value) {
        const choices = selected.modes.filter(m => m.width + " × " + m.height === value);
        const same = choices.find(m => m.hz === currentMode?.hz);
        const preferred = choices.find(m => m.preferred);
        const mode = same ?? preferred ?? choices[0];
        if (mode) edit(selectedName, { mode: mode.token });
    }
    function apply() {
        request("apply", outputs.map(o => ({name: o.name, description: o.description,
            enabled: o.enabled, mode: o.mode, scale: o.scale, x: o.x, y: o.y, transform: o.transform})));
    }
    function sizeOf(o) {
        const m = o.modes.find(mode => mode.token === o.mode);
        const rotate = ["90", "270", "flipped-90", "flipped-270"].includes(o.transform);
        return { w: (rotate ? m?.height : m?.width) / o.scale || 320,
                 h: (rotate ? m?.width : m?.height) / o.scale || 180 };
    }

    Process {
        id: worker
        stdout: StdioCollector { id: result }
        onExited: page.receive(result.text)
    }
    Timer {
        interval: 1000
        repeat: true
        running: !!page.pending
        onTriggered: {
            page.tick();
            if (page.seconds === 0 && !worker.running) page.request("read");
        }
    }
    Component.onCompleted: request("read")

    component Label: Text {
        Layout.fillWidth: true
        color: page.theme.foreground
        font.family: page.theme.font
        font.pointSize: page.theme.size
        elide: Text.ElideRight
    }
    component Choice: C.ComboBox {
        id: choice
        Layout.preferredWidth: 190
        Layout.maximumWidth: 245
        Layout.minimumWidth: 100
        Layout.fillWidth: true
        font.family: page.theme.font
        font.pointSize: page.theme.size
        palette.window: page.theme.background
        palette.base: page.theme.surface
        palette.button: page.theme.surface
        palette.buttonText: page.theme.foreground
        palette.text: page.theme.foreground
        palette.highlight: page.theme.accent
        palette.highlightedText: page.theme.background
        background: Rectangle {
            implicitHeight: 30
            color: page.theme.surface
            radius: page.theme.radius
            border.width: choice.activeFocus ? 1 : 0
            border.color: page.theme.accent
        }
        contentItem: Text {
            leftPadding: 8
            rightPadding: 20
            text: choice.displayText
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            font: choice.font
            color: page.theme.foreground
        }
        indicator: Text {
            x: choice.width - width - 9
            anchors.verticalCenter: parent.verticalCenter
            text: "⌄"
            color: page.theme.muted
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Label { text: qsTr("Connected displays"); font.bold: true; color: page.theme.accent }
        BarButton { theme: page.theme; label: qsTr("Refresh"); enabled: !worker.running && !page.pending; onClicked: page.request("read") }
    }
    Rectangle {
        id: diagram
        Layout.fillWidth: true
        Layout.preferredHeight: 142
        radius: page.theme.radius
        color: page.theme.surface
        clip: true
        readonly property var active: page.outputs.filter(o => o.enabled)
        readonly property real leftEdge: Math.min(0, ...active.map(o => o.x))
        readonly property real topEdge: Math.min(0, ...active.map(o => o.y))
        readonly property real rightEdge: Math.max(1, ...active.map(o => o.x + page.sizeOf(o).w))
        readonly property real bottomEdge: Math.max(1, ...active.map(o => o.y + page.sizeOf(o).h))
        readonly property real factor: Math.max(0.0001, Math.min((width - 30) / (rightEdge - leftEdge),
                                                               (height - 30) / (bottomEdge - topEdge)))
        readonly property real originX: (width - (rightEdge - leftEdge) * factor) / 2
        readonly property real originY: (height - (bottomEdge - topEdge) * factor) / 2
        Text {
            anchors.centerIn: parent
            visible: diagram.active.length === 0
            text: worker.running ? qsTr("Reading displays…") : qsTr("No enabled displays reported")
            color: page.theme.muted
            font.family: page.theme.font
            font.pointSize: page.theme.size
        }
        Repeater {
            model: diagram.active
            Rectangle {
                id: monitor
                required property var modelData
                required property int index
                property real dx: 0
                property real dy: 0
                x: diagram.originX + (modelData.x - diagram.leftEdge) * diagram.factor + dx
                y: diagram.originY + (modelData.y - diagram.topEdge) * diagram.factor + dy
                width: Math.max(12, page.sizeOf(modelData).w * diagram.factor)
                height: Math.max(12, page.sizeOf(modelData).h * diagram.factor)
                color: modelData.name === page.selectedName ? page.theme.background : page.theme.surface
                border.color: modelData.name === page.selectedName ? page.theme.accent : page.theme.muted
                border.width: modelData.name === page.selectedName ? 2 : 1
                radius: 4
                Text {
                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - 6)
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: monitor.modelData.name
                    color: page.theme.foreground
                    font.family: page.theme.font
                    font.pointSize: page.theme.size
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !page.pending && !worker.running
                    cursorShape: Qt.SizeAllCursor
                    property point start
                    onPressed: mouse => {
                        page.selectedName = monitor.modelData.name;
                        start = mapToItem(diagram, mouse.x, mouse.y);
                    }
                    onPositionChanged: mouse => {
                        if (!pressed || diagram.active.length < 2) return;
                        const pos = mapToItem(diagram, mouse.x, mouse.y);
                        monitor.dx = pos.x - start.x;
                        monitor.dy = pos.y - start.y;
                    }
                    onCanceled: { monitor.dx = 0; monitor.dy = 0; }
                    onReleased: {
                        const x = Math.round(monitor.modelData.x + monitor.dx / diagram.factor);
                        const y = Math.round(monitor.modelData.y + monitor.dy / diagram.factor);
                        const moved = Math.abs(monitor.dx) + Math.abs(monitor.dy) > 2;
                        const name = monitor.modelData.name;
                        monitor.dx = 0; monitor.dy = 0;
                        if (moved) page.edit(name, {x: x, y: y});
                    }
                }
            }
        }
    }
    Label {
        text: qsTr("Drag monitors to arrange them. Changes are staged until Apply.")
        color: page.theme.muted
        visible: diagram.active.length > 1
    }
    RowLayout {
        Layout.fillWidth: true
        Label { text: qsTr("Display") }
        Choice {
            model: page.outputs.map(o => o.name)
            currentIndex: model.indexOf(page.selectedName)
            enabled: !worker.running && !page.pending
            onActivated: page.selectedName = currentText
        }
    }
    Label {
        text: page.selected?.description || ""
        color: page.theme.muted
        visible: text.length > 0
    }
    RowLayout {
        Layout.fillWidth: true
        Label { text: qsTr("Enabled") }
        BarButton {
            theme: page.theme
            label: page.selected?.enabled ? qsTr("On") : qsTr("Off")
            selected: !!page.selected?.enabled
            enabled: page.editable && (page.selected.enabled ? diagram.active.length > 1 : page.selected.modes.length > 0)
            onClicked: page.edit(page.selectedName, {enabled: !page.selected.enabled})
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Label { text: qsTr("Resolution") }
        Choice {
            model: page.resolutions
            currentIndex: page.resolutions.indexOf(page.resolution)
            enabled: page.editable && !!page.selected?.enabled
            onActivated: page.chooseResolution(currentText)
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Label { text: qsTr("Refresh rate") }
        Choice {
            model: page.rates.map(m => m.hz ? m.hz.toFixed(3).replace(/0+$/, "").replace(/\.$/, "") + " Hz" : qsTr("Default"))
            currentIndex: page.rates.findIndex(m => m.token === page.selected?.mode)
            enabled: page.editable && !!page.selected?.enabled
            onActivated: page.edit(page.selectedName, {mode: page.rates[currentIndex].token})
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Label { text: qsTr("Scale") }
        Choice {
            model: page.scales.map(s => (s * 100).toFixed(0) + "%")
            currentIndex: page.scales.indexOf(page.selected?.scale)
            enabled: page.editable && !!page.selected?.enabled
            onActivated: page.edit(page.selectedName, {scale: page.scales[currentIndex]})
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Label { text: qsTr("Orientation") }
        Choice {
            model: [qsTr("Landscape"), "90°", "180°", "270°", qsTr("Mirrored"), qsTr("Mirrored 90°"), qsTr("Mirrored 180°"), qsTr("Mirrored 270°")]
            currentIndex: page.transforms.indexOf(page.selected?.transform)
            enabled: page.editable && !!page.selected?.enabled
            onActivated: page.edit(page.selectedName, {transform: page.transforms[currentIndex]})
        }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: page.outputs.length > 1
        Label { text: qsTr("Position · X / Y") }
        Repeater {
            model: ["x", "y"]
            C.TextField {
                required property string modelData
                Layout.preferredWidth: 90
                font.family: page.theme.font
                font.pointSize: page.theme.size
                color: page.theme.foreground
                background: Rectangle { color: page.theme.surface; radius: page.theme.radius }
                text: String(page.selected?.[modelData] ?? 0)
                validator: IntValidator { bottom: -32768; top: 32768 }
                enabled: page.editable && !!page.selected?.enabled
                onEditingFinished: if (acceptableInput) page.edit(page.selectedName, {[modelData]: Number(text)})
            }
        }
    }
    Label {
        visible: page.selected?.adaptive !== "unknown" && !!page.selected
        text: qsTr("Adaptive sync: ") + (page.selected?.adaptive ?? "")
        color: page.theme.muted
    }
    Text {
        Layout.fillWidth: true
        visible: page.message.length > 0 || !!page.pending
        wrapMode: Text.WordWrap
        text: page.pending ? qsTr("Keep these settings? Reverting in %1 s.").arg(page.seconds) : page.message
        color: page.theme.accent
        font.family: page.theme.font
        font.pointSize: page.theme.size
    }
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        BarButton {
            theme: page.theme
            label: page.pending ? qsTr("Revert") : qsTr("Reset")
            enabled: !worker.running && (!!page.pending || page.dirty)
            onClicked: page.pending ? page.request("revert", page.pending.token) : page.request("read")
        }
        BarButton {
            theme: page.theme
            label: page.pending ? qsTr("Keep changes") : qsTr("Apply changes")
            selected: true
            enabled: !worker.running && (page.pending ? page.seconds > 0 : page.dirty && diagram.active.length > 0)
            onClicked: page.pending ? page.request("keep", page.pending.token) : page.apply()
        }
    }
}
