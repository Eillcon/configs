import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: editor
    required property var theme
    required property var rows
    property string selected: ""
    property var colors: ({})
    property var locked: ({})
    property string wallpaper: ""
    property string message: ""
    property string operation: ""
    readonly property var keys: ["background","surface","foreground","accent","muted","error","warning","success","info"]
    readonly property bool valid: keys.every(k => /^#[0-9a-fA-F]{6}$/.test(colors[k] ?? ""))
    function run(kind,args) {
        if (worker.running) return;
        operation = kind;
        worker.command = [Quickshell.env("HOME")+"/.local/bin/desktop-tool","action",kind].concat(args);
        worker.running = true;
    }
    function open(name) { selected = name; locked = ({}); run("palette",[name]); }
    function luminance(color) {
        if (!/^#[0-9a-fA-F]{6}$/.test(color ?? "")) return 0;
        const c = [1,3,5].map(i => parseInt(color.slice(i,i+2),16)/255).map(v => v <= .04045 ? v/12.92 : Math.pow((v+.055)/1.055,2.4));
        return c[0]*.2126+c[1]*.7152+c[2]*.0722;
    }
    function ratio(a,b) { const x=luminance(a), y=luminance(b); return (Math.max(x,y)+.05)/(Math.min(x,y)+.05); }
    Process {
        id: worker
        stdout: StdioCollector { id: output }
        onExited: {
            try {
                const data=JSON.parse(output.text);
                if (data.error) { editor.message=data.error; return; }
                if (editor.operation === "palette") {
                    const p=JSON.parse(data.message);
                    editor.colors=p.colors; editor.wallpaper=p.wallpaper; editor.message="";
                } else if (editor.operation === "palette-extract") {
                    const draft=JSON.parse(data.message), merged=Object.assign({},editor.colors);
                    for(const k of editor.keys) if(!editor.locked[k]) merged[k]=draft[k];
                    editor.colors=merged; editor.message="Preview only — save to apply.";
                } else editor.message=data.message ?? "";
            } catch(e) { editor.message=String(e); }
        }
    }
    component Label: Text {
        Layout.fillWidth: true
        color: editor.theme.foreground; font.family: editor.theme.font; font.pointSize: editor.theme.size
        wrapMode: Text.Wrap
    }
    Flow {
        Layout.fillWidth: true; spacing: 4
        Repeater {
            model: editor.rows
            BarButton { required property var modelData; theme: editor.theme; label: modelData.label; selected: editor.selected === modelData.label; enabled: !worker.running; onClicked: editor.open(modelData.label) }
        }
    }
    Rectangle {
        Layout.fillWidth: true; Layout.preferredHeight: 148
        radius: editor.theme.radius; clip: true; visible: !!editor.selected
        color: editor.valid ? editor.colors.background : editor.theme.background
        Image { anchors.fill: parent; source: editor.wallpaper ? "file://"+editor.wallpaper : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
        Rectangle {
            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
            height: 46; color: editor.valid ? editor.colors.background : editor.theme.background
            RowLayout {
                anchors.fill: parent; anchors.margins: 8
                Rectangle { color: editor.valid ? editor.colors.accent : editor.theme.accent; width: 52; height: 24; radius: 12; Text { anchors.centerIn: parent; text:"1"; color:editor.valid ? editor.colors.background : editor.theme.background } }
                Text { Layout.fillWidth:true; text:"Theme preview"; color:editor.valid ? editor.colors.foreground : editor.theme.foreground; font.family:editor.theme.font }
                Rectangle { width:64; height:24; radius:editor.theme.radius; color:editor.valid ? editor.colors.surface : editor.theme.surface; Text { anchors.centerIn:parent; text:"Apply"; color:editor.valid ? editor.colors.accent : editor.theme.accent } }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true; columns: 4; visible: !!editor.selected
        Repeater {
            model: editor.keys
            RowLayout {
                required property string modelData
                Layout.columnSpan: 2; Layout.fillWidth: true
                Rectangle { width:24; height:24; radius:3; color:/^#[0-9a-fA-F]{6}$/.test(editor.colors[modelData] ?? "") ? editor.colors[modelData] : "transparent"; border.color:editor.theme.muted }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 1
                    Label { text:modelData }
                    C.TextField {
                        Layout.fillWidth:true; text: editor.colors[modelData] ?? ""; color:editor.theme.foreground; font.family:editor.theme.font
                        background:Rectangle { color:editor.theme.surface; radius:editor.theme.radius }
                        onTextEdited: editor.colors=Object.assign({},editor.colors,{[modelData]:text})
                    }
                }
                BarButton { theme:editor.theme; label:editor.locked[modelData] ? "Locked" : "Lock"; selected:!!editor.locked[modelData]; onClicked:editor.locked=Object.assign({},editor.locked,{[modelData]:!editor.locked[modelData]}) }
            }
        }
    }
    Label {
        visible: editor.valid
        text: "Text/background contrast: "+editor.ratio(editor.colors.foreground,editor.colors.background).toFixed(2)+":1"+
            (editor.ratio(editor.colors.foreground,editor.colors.background)<4.5 ? " — consider a lighter foreground or darker background." : "")
    }
    Flow {
        Layout.fillWidth:true; spacing:4; visible:!!editor.selected
        BarButton { theme:editor.theme; label:"Extract accent"; enabled:!worker.running; onClicked:editor.run("palette-extract",[editor.selected,"accent"]) }
        BarButton { theme:editor.theme; label:"Extract palette"; enabled:!worker.running; onClicked:editor.run("palette-extract",[editor.selected,"full"]) }
        BarButton { theme:editor.theme; label:"Reset draft"; enabled:!worker.running; onClicked:editor.open(editor.selected) }
        BarButton { theme:editor.theme; label:"Raw source"; enabled:!worker.running; onClicked:editor.run("theme-open",[editor.selected]) }
        BarButton { theme:editor.theme; label:"Apply existing"; enabled:!worker.running; onClicked:editor.run("theme-apply",[editor.selected]) }
        BarButton { theme:editor.theme; label:"Save & apply"; selected:true; enabled:editor.valid&&!worker.running; onClicked:editor.run("palette-save",[editor.selected,JSON.stringify(editor.colors)]) }
    }
    Label { visible:!!editor.message; text:editor.message; color:editor.theme.accent }
}
