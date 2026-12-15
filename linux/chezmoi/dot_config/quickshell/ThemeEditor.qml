import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io
import "StyleDraft.js" as Style

ColumnLayout {
    id: editor
    required property var theme
    required property var rows
    signal refreshRequested()
    property bool archivePending: false
    property bool styleOpen: false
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
    function styleValue(section,key,fallback){return Style.get(styleDraft.text,section,key,fallback)}
    function styleEdit(section,key,value){try{styleDraft.text=Style.set(styleDraft.text,section,key,value);message="Style draft updated; preview only."}catch(e){message=String(e)}}
    function open(name) { archivePending=false; selected = name; locked = ({}); run("palette",[name]); }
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
                } else if (editor.operation==="theme-style") {styleDraft.text=data.message;editor.styleOpen=true;editor.message="";}
                else {
                    editor.message=data.message??"";
                    if(["theme-create","theme-import","theme-archive"].includes(editor.operation)){editor.selected="";editor.colors=({});editor.archivePending=false;editor.refreshRequested();}
                }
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
    Label { text:"Manage theme files"; color:editor.theme.accent; font.bold:true }
    RowLayout {
        C.TextField {id:newName; Layout.fillWidth:true; placeholderText:"New theme ID"}
        C.TextField {id:asset; Layout.fillWidth:true; placeholderText:"Wallpaper file / import folder / export folder"}
    }
    Flow {
        Layout.fillWidth:true; spacing:4
        BarButton {theme:editor.theme;label:"Create from selected";enabled:!!editor.selected&&!!newName.text&&!!asset.text&&!worker.running;onClicked:editor.run("theme-create",[newName.text,editor.selected,asset.text])}
        BarButton {theme:editor.theme;label:"Import";enabled:!!newName.text&&!!asset.text&&!worker.running;onClicked:editor.run("theme-import",[newName.text,asset.text])}
        BarButton {theme:editor.theme;label:"Export selected";enabled:!!editor.selected&&!!asset.text&&!worker.running;onClicked:editor.run("theme-export",[editor.selected,asset.text])}
        BarButton {theme:editor.theme;label:"Archive selected";enabled:!!editor.selected&&editor.selected!==editor.theme.id&&!worker.running;onClicked:editor.archivePending=true}
        BarButton {theme:editor.theme;label:"Export selected app themes";enabled:!!editor.selected&&!!asset.text&&!worker.running;onClicked:editor.run("theme-app-export",[editor.selected,asset.text])}
        BarButton {theme:editor.theme;label:"Edit shared style";enabled:!worker.running;onClicked:editor.run("theme-style",[])}
    }
    RowLayout {
        visible:editor.archivePending
        Label {text:"Archive "+editor.selected+"? Source and deployed files will be preserved in private recovery storage."}
        BarButton {theme:editor.theme;label:"Cancel";onClicked:editor.archivePending=false}
        BarButton {theme:editor.theme;label:"Archive";enabled:!!editor.selected&&!worker.running;onClicked:editor.run("theme-archive",[editor.selected])}
    }
    ColumnLayout {
        Layout.fillWidth:true; visible:editor.styleOpen
        Label {text:"Shared style TOML · typography, geometry, effects, animation. Changes are validated by the native engine before applying."}
        RowLayout {
            Layout.fillWidth:true;spacing:12
            Rectangle {
                Layout.fillWidth:true;Layout.preferredHeight:135
                radius:editor.styleValue("geometry","corner_radius",8)
                color:editor.valid?editor.colors.background:editor.theme.background
                border.color:editor.valid?editor.colors.muted:editor.theme.muted
                ColumnLayout {
                    anchors.fill:parent;anchors.margins:10
                    Text {text:"Terminal preview";color:editor.valid?editor.colors.muted:editor.theme.muted;font.family:editor.theme.font}
                    Text {text:"~/Projects/configs  ›";color:editor.valid?editor.colors.accent:editor.theme.accent;font.family:editor.styleValue("typography","monospace_font","monospace");font.pointSize:editor.styleValue("typography","terminal_size",10)}
                    Text {text:"$ theme current\n"+(editor.selected||editor.theme.id);color:editor.valid?editor.colors.foreground:editor.theme.foreground;font.family:editor.styleValue("typography","monospace_font","monospace");font.pointSize:editor.styleValue("typography","terminal_size",10)}
                    Item {Layout.fillHeight:true}
                }
            }
            Rectangle {
                Layout.fillWidth:true;Layout.preferredHeight:135
                radius:editor.styleValue("geometry","corner_radius",8)
                color:editor.valid?editor.colors.surface:editor.theme.surface
                ColumnLayout {
                    anchors.fill:parent;anchors.margins:12;spacing:8
                    Text {text:"Quick settings";color:editor.valid?editor.colors.foreground:editor.theme.foreground;font.bold:true;font.family:editor.styleValue("typography","interface_font",editor.theme.font);font.pointSize:editor.styleValue("typography","interface_size",10)+1}
                    Rectangle {Layout.fillWidth:true;height:6;radius:3;color:editor.valid?editor.colors.background:editor.theme.background;Rectangle{height:parent.height;width:parent.width*.65;radius:3;color:editor.valid?editor.colors.accent:editor.theme.accent}}
                    Text {text:"Audio · Display · Network";color:editor.valid?editor.colors.muted:editor.theme.muted;font.family:editor.styleValue("typography","interface_font",editor.theme.font);font.pointSize:editor.styleValue("typography","interface_size",10)}
                    Item{Layout.fillHeight:true}
                }
            }
        }
        GridLayout {
            Layout.fillWidth:true;columns:2
            Repeater {
                model:[["typography","interface_size","Interface font size",7,32],["typography","terminal_size","Terminal font size",7,48],["typography","editor_size","Editor font size",7,48],["geometry","corner_radius","Corner radius",0,48],["geometry","gap","Window gaps",0,48],["geometry","padding","Padding",0,48],["geometry","border_width","Border width",0,12],["animations","duration_ms","Animation duration (ms)",0,1500]]
                RowLayout {
                    required property var modelData
                    Layout.fillWidth:true
                    Label {text:modelData[2]}
                    C.SpinBox {from:modelData[3];to:modelData[4];value:editor.styleValue(modelData[0],modelData[1],from);onValueModified:editor.styleEdit(modelData[0],modelData[1],value)}
                }
            }
        }
        RowLayout {
            Label {text:"Background opacity"}
            C.Slider {Layout.fillWidth:true;from:0;to:1;value:editor.styleValue("effects","background_opacity",.8);onMoved:editor.styleEdit("effects","background_opacity",Math.round(value*100)/100)}
            C.CheckBox {text:"Blur";checked:editor.styleValue("effects","blur",true);onToggled:editor.styleEdit("effects","blur",checked)}
            C.CheckBox {text:"Animations";checked:editor.styleValue("animations","enabled",true);onToggled:editor.styleEdit("animations","enabled",checked)}
        }
        C.ScrollView {
            Layout.fillWidth:true; Layout.preferredHeight:260
            C.TextArea {id:styleDraft; color:editor.theme.foreground; font.family:"monospace"; font.pointSize:editor.theme.size; wrapMode:TextEdit.NoWrap; background:Rectangle{color:editor.theme.surface;radius:editor.theme.radius}}
        }
        RowLayout {
            BarButton {theme:editor.theme;label:"Reset draft";onClicked:editor.run("theme-style",[])}
            BarButton {theme:editor.theme;label:"Close style";onClicked:editor.styleOpen=false}
            BarButton {theme:editor.theme;label:"Validate & apply style";selected:true;enabled:!worker.running;onClicked:editor.run("theme-style-save",[styleDraft.text])}
        }
    }
    Label { visible:!!editor.message; text:editor.message; color:editor.theme.accent }
}
