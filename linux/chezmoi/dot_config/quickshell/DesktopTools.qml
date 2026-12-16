import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: tools
    required property var theme
    required property var activity
    required property var preferences
    required property var controller
    required property string page
    signal dismiss()
    signal navigate(string page)
    signal resetRanking()
    signal recordingChanged()
    property string inFlightAction:""
    property string captureSelection:""
    property bool annotationOpen:false
    property string selectedGame:""
    property bool ready: false
    property var rows: []
    property string message: ""
    property string filter: ""
    property string pendingAction: ""
    property string pendingPackage: ""
    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/desktop-tool"
    readonly property var sections: [
        {id:"workspace",name:"Workspaces"}, {id:"media",name:"Media"}, {id:"mixer",name:"Mixer"}, {id:"energy",name:"Power & brightness"},
        {id:"clipboard",name:"Clipboard"}, {id:"capture",name:"Capture"}, {id:"timer",name:"Pomodoro"},
        {id:"profiles",name:"Profiles"}, {id:"games",name:"Games"}, {id:"controller",name:"Controller"},
        {id:"phone",name:"Phone"}, {id:"system",name:"Diagnostics"}, {id:"packages",name:"Packages"}, {id:"storage",name:"Storage"}, {id:"recovery",name:"Recovery"},
        {id:"theme",name:"Theme editor"}, {id:"settings",name:"Automation / preferences"}, {id:"shortcuts",name:"Shortcuts"}, {id:"recording",name:"Recording"}
    ]
    readonly property bool externalPage: ["workspace","capture","games","phone","system","packages","theme","storage","recovery"].includes(page)
    function request(op, kind, args) {
        if (worker.running) return;
        inFlightAction=kind;
        worker.command = [helper, op, kind].concat(args ?? []);
        worker.running = true;
    }
    function refresh() { if (externalPage) request("list",page,page === "packages" ? [filter] : []); }
    function action(kind,args) {
        if (["capture","overview"].includes(kind)) {
            Quickshell.execDetached([helper,"action",kind].concat(args ?? []));
            dismiss();
        } else request("action",kind,args);
    }
    function reset() {
        rows = []; filter = ""; message = ""; pendingAction = ""; pendingPackage = "";annotationOpen=false;captureSelection="";selectedGame="";
        if (worker.running) { worker.running = false; Qt.callLater(refresh); }
        else refresh();
    }
    onPageChanged: if (ready) reset()
    Component.onCompleted: { ready = true; refresh(); }
    Process {
        id: worker
        stdout: StdioCollector { id: output }
        onExited: {
            try {
                const result = JSON.parse(output.text);
                if (result.rows) rows = result.rows;
                message = result.error ?? result.message ?? "";
            } catch(error) { message = qsTr("No valid response from desktop backend"); }
            if(tools.inFlightAction==="recording")tools.recordingChanged();
        }
    }
    component Label: Text {
        Layout.fillWidth: true
        color: tools.theme.foreground; font.family: tools.theme.font; font.pointSize: tools.theme.size
        wrapMode: Text.Wrap; textFormat: Text.PlainText
    }
    component Input: C.TextField {
        Layout.fillWidth: true
        font.family: tools.theme.font; font.pointSize: tools.theme.size
        color: tools.theme.foreground; placeholderTextColor: tools.theme.muted
        background: Rectangle { color: tools.theme.surface; radius: tools.theme.radius; border.color: tools.theme.accent; border.width: parent.activeFocus ? 1 : 0 }
    }
    RowLayout {
        Layout.fillWidth:true;Layout.fillHeight:true;spacing:16
        Rectangle {
            Layout.preferredWidth:tools.width>=650?190:125
            Layout.fillHeight:true
            radius:10;color:tools.theme.surface
            Flickable {
                anchors.fill:parent;anchors.margins:8;clip:true;contentWidth:width;contentHeight:navigation.implicitHeight
                ColumnLayout {
                    id:navigation;width:parent.width;spacing:4
                    Repeater {
                        model:tools.sections
                        Rectangle {
                            required property var modelData
                            Layout.fillWidth:true;implicitHeight:31;radius:6
                            color:tools.page===modelData.id?tools.theme.accent:pointer.containsMouse?tools.theme.background:"transparent"
                            activeFocusOnTab:true
                            border.width:activeFocus?1:0;border.color:tools.theme.foreground
                            Accessible.role:Accessible.Button;Accessible.name:modelData.name
                            Accessible.onPressAction:tools.navigate(modelData.id)
                            Keys.onReturnPressed:tools.navigate(modelData.id)
                            Keys.onSpacePressed:tools.navigate(modelData.id)
                            Text {anchors.fill:parent;anchors.leftMargin:9;anchors.rightMargin:5;verticalAlignment:Text.AlignVCenter;text:modelData.name;elide:Text.ElideRight;color:tools.page===modelData.id?tools.theme.background:tools.theme.foreground;font.family:tools.theme.font;font.pointSize:tools.theme.size}
                            MouseArea {id:pointer;anchors.fill:parent;hoverEnabled:true;onClicked:tools.navigate(modelData.id)}
                        }
                    }
                }
            }
        }
    Flickable {
        Layout.fillWidth: true; Layout.fillHeight: true; clip: true
        contentWidth: width; contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: body; width: parent.width; spacing: 12
            Label {text:tools.sections.find(section=>section.id===tools.page)?.name??"";font.pointSize:tools.theme.size+6;font.bold:true}
            Rectangle {Layout.fillWidth:true;Layout.preferredHeight:1;color:tools.theme.surface}
            Loader {Layout.fillWidth:true;active:tools.page==="energy";visible:active;sourceComponent:EnergyPage{theme:tools.theme}}
            Loader {
                Layout.fillWidth: true
                active: tools.page === "theme"
                visible: active
                sourceComponent: ThemeEditor { theme: tools.theme; rows: tools.rows; onRefreshRequested: tools.refresh() }
            }
            Loader {
                Layout.fillWidth:true
                active:tools.page === "controller"
                visible:active
                sourceComponent:ControllerPage { theme:tools.theme; controller:tools.controller; settings:tools.preferences.data.controller??({}) }
            }
            Loader {
                Layout.fillWidth:true
                active:tools.page === "shortcuts"
                visible:active
                sourceComponent:ShortcutEditor { theme:tools.theme }
            }
            Loader {
                Layout.fillWidth: true
                active: tools.page === "settings"
                visible: active
                sourceComponent: PreferencesEditor { theme: tools.theme; preferences: tools.preferences; onResetRanking: tools.resetRanking() }
            }
            ColumnLayout {
                Layout.fillWidth: true; visible: tools.page === "recording"
                Label { text: "Recording and replay use GPU Screen Recorder and the Wayland portal. Nothing starts automatically; select a source after pressing Record or Replay. Audio is disabled by default." }
                Flow {
                    Layout.fillWidth: true; spacing: 4
                    BarButton { theme: tools.theme; label: "Record"; enabled: !worker.running; onClicked: tools.action("recording",["record"]) }
                    BarButton { theme: tools.theme; label: "Start replay buffer"; enabled: !worker.running; onClicked: tools.action("recording",["replay"]) }
                    BarButton { theme: tools.theme; label: "Save replay"; enabled: !worker.running; onClicked: tools.action("recording",["save"]) }
                    BarButton { theme: tools.theme; label: "Stop"; enabled: !worker.running; onClicked: tools.action("recording",["stop"]) }
                    BarButton { theme: tools.theme; label: "Status"; enabled: !worker.running; onClicked: tools.action("recording",["status"]) }
                }
            }
            Loader {
                Layout.fillWidth: true
                active: tools.page === "media" || tools.page === "mixer"
                visible: active
                sourceComponent: tools.page === "media" ? mediaPage : mixerPage
            }
            Component { id: mediaPage; MediaPage { theme: tools.theme } }
            Component { id: mixerPage; MixerPage { theme: tools.theme } }
            ColumnLayout {
                visible: tools.page === "timer"; Layout.fillWidth: true
                Label { text: tools.activity.remaining ? tools.activity.timerLabel() : qsTr("Start a focus session"); color: tools.theme.accent; font.pointSize: tools.theme.size + 8 }
                RowLayout {
                    Repeater {
                        model: [5,15,25,45,60]
                        BarButton { required property int modelData; theme: tools.theme; label: modelData+" min"; onClicked: tools.activity.startTimer(modelData) }
                    }
                }
                RowLayout {
                    BarButton { theme: tools.theme; label: tools.activity.paused ? "Resume" : "Pause"; enabled: tools.activity.remaining > 0; onClicked: tools.activity.pauseTimer() }
                    BarButton { theme: tools.theme; label: "Cancel"; enabled: tools.activity.remaining > 0; onClicked: tools.activity.cancelTimer() }
                }
            }
            ColumnLayout {
                visible: tools.page === "clipboard"; Layout.fillWidth: true
                Label { text: qsTr("Session-only history. Automatic capture is optional; sensitive MIME hints and exclusion patterns are respected but cannot identify every secret.") }
                RowLayout {
                    BarButton { theme: tools.theme; label: tools.activity.clipboardEnabled ? "Disable history" : "Enable history"; onClicked: tools.activity.clipboardEnabled = !tools.activity.clipboardEnabled }
                    BarButton { theme:tools.theme; label:tools.activity.automaticClipboard?"Auto capture on":"Auto capture off"; enabled:tools.activity.clipboardEnabled; onClicked:tools.activity.automaticClipboard=!tools.activity.automaticClipboard }
                    BarButton { theme: tools.theme; label: "Remember current"; enabled: tools.activity.clipboardEnabled; onClicked: tools.activity.remember(Quickshell.clipboardText) }
                    BarButton { theme: tools.theme; label: "Clear"; onClicked: tools.activity.clipboardEntries = [] }
                }
                Label { visible:!!tools.activity.clipboardWarning; text:tools.activity.clipboardWarning; color:tools.theme.accent }
                Input { id: clipSearch; placeholderText: "Search clipboard (images by dimensions)" }
                Repeater {
                    model: tools.activity.clipboardEntries.filter(item => item.text.toLowerCase().includes(clipSearch.text.toLowerCase()))
                    RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Image { visible:modelData.kind==="image"; Layout.preferredWidth:72; Layout.preferredHeight:48; source:visible?"data:image/png;base64,"+modelData.data:""; fillMode:Image.PreserveAspectFit; sourceSize.width:144; sourceSize.height:96 }
                        Label { text: modelData.text.slice(0,160); maximumLineCount: 2; elide: Text.ElideRight }
                        BarButton { theme: tools.theme; label: "Copy"; onClicked: tools.activity.copyEntry(modelData.id) }
                        BarButton { theme: tools.theme; label: modelData.pinned ? "Unpin" : "Pin"; onClicked: tools.activity.pin(modelData.id) }
                        BarButton { theme: tools.theme; label: "Delete"; onClicked: tools.activity.remove(modelData.id) }
                    }
                }
            }
            ColumnLayout {
                visible: tools.page === "profiles"; Layout.fillWidth: true
                Label { text: qsTr("Base profile · ") + tools.activity.baseProfile }
                Flow {
                    Layout.fillWidth: true; spacing: 4
                    Repeater {
                        model: tools.preferences.profiles
                        BarButton { required property var modelData; theme: tools.theme; label: modelData.name; selected: tools.activity.baseProfile === modelData.name; onClicked: tools.activity.selectProfile(modelData.name) }
                    }
                }
                Flow {
                    Layout.fillWidth:true;spacing:4
                    Repeater {model:tools.preferences.data.modifiers??[];BarButton {required property var modelData;theme:tools.theme;label:modelData.name;selected:tools.activity.modifiers.some(m=>m.name===modelData.name);onClicked:tools.activity.toggleModifier(modelData.name)}}
                }
                Label {text:"Effective state: "+JSON.stringify(tools.activity.effects);color:tools.theme.muted}
                Repeater {model:tools.page==="profiles"?tools.activity.effectHistory.slice(0,8):[];Label {required property var modelData;text:modelData.at+" · "+modelData.state;color:tools.theme.muted}}
                BarButton { theme: tools.theme; label: "Manual gaming · " + (tools.activity.manualGaming ? "On" : "Off"); selected: tools.activity.manualGaming; onClicked: tools.activity.toggleGaming() }
                Label { text: tools.activity.automaticGaming ? "Automatic gaming active (matching game window)" : "Automatic gaming inactive"; color: tools.theme.muted }
                Label { text: qsTr("Gaming can also be activated by exact configured application IDs. Profile rules can use the current application, workspace, time and fullscreen state. Manual DND overrides take precedence.") }
                BarButton { theme: tools.theme; label: "Edit profile definitions"; onClicked: tools.action("open-config") }
            }
            Flow {
                Layout.fillWidth: true; spacing: 4; visible: tools.page === "workspace"
                Repeater {
                    model: ["monocle","tile","scroller","dwindle","spiral","deck","grid","center_tile","vertical_tile","vertical_scroller"]
                    BarButton { required property string modelData; theme: tools.theme; label: modelData; onClicked: tools.action("layout",[modelData]) }
                }
                BarButton { theme: tools.theme; label: "Workspace overview"; onClicked: tools.action("overview",["toggleworkspaceoverview,all"]) }
                BarButton { theme: tools.theme; label: "Window overview"; onClicked: { Quickshell.execDetached(["mmsg","dispatch","toggleoverview"]); tools.dismiss(); } }
                BarButton { theme: tools.theme; label: "Save assignments"; onClicked: tools.action("workspace-save") }
                BarButton { theme: tools.theme; label: "Saved assignments"; onClicked: tools.action("workspace-inspect") }
                BarButton { theme:tools.theme;label:"Preview restore";onClicked:tools.action("workspace-restore-preview") }
                BarButton { theme:tools.theme;label:"Restore matching windows";onClicked:tools.pendingAction="workspace-restore" }
            }
            RowLayout {
                visible:tools.page==="workspace"&&tools.pendingAction==="workspace-restore"
                Label {text:"Move unambiguous existing windows to saved workspaces? Missing or duplicate applications are skipped."}
                BarButton {theme:tools.theme;label:"Cancel";onClicked:tools.pendingAction=""}
                BarButton {theme:tools.theme;label:"Restore";onClicked:{tools.pendingAction="";tools.action("workspace-restore")}}
            }
            Flow {
                Layout.fillWidth: true; spacing: 4; visible: tools.page === "capture"
                BarButton { theme: tools.theme; label: "Region"; onClicked: tools.action("capture",["region"]) }
                BarButton { theme: tools.theme; label: "All screens"; onClicked: tools.action("capture",["screen"]) }
                BarButton { theme: tools.theme; label: "Focused output"; enabled: !!tools.activity.focused?.monitor; onClicked: tools.action("capture",["output",tools.activity.focused.monitor]) }
                BarButton { theme: tools.theme; label: "Window region"; enabled: !!tools.activity.focused && tools.activity.focused.width > 0 && tools.activity.focused.height > 0; onClicked: { const c=tools.activity.focused; tools.action("capture",["window",c.x+","+c.y+" "+c.width+"x"+c.height]); } }
                BarButton { theme: tools.theme; label: "Annotate latest"; enabled:tools.rows.length>0; onClicked:{tools.captureSelection=tools.rows[0].args[0];tools.annotationOpen=true} }
                BarButton { theme: tools.theme; label: "OCR latest"; onClicked: tools.action("ocr") }
                BarButton { theme: tools.theme; label: "Colour picker"; onClicked: tools.action("colour") }
            }
            ColumnLayout {
                Layout.fillWidth:true;visible:tools.page==="capture"&&!!tools.captureSelection
                Image {Layout.fillWidth:true;Layout.preferredHeight:220;visible:!tools.annotationOpen;source:parent.visible&&visible?"file://"+tools.captureSelection:"";sourceSize.width:640;sourceSize.height:360;fillMode:Image.PreserveAspectFit;asynchronous:true}
                RowLayout {
                    Input {id:ocrLanguage;text:tools.preferences.data.capture?.ocrLanguage??"eng";placeholderText:"OCR language"}
                    BarButton {theme:tools.theme;label:"Open";onClicked:tools.action("capture-open",[tools.captureSelection])}
                    BarButton {theme:tools.theme;label:"Annotate";onClicked:tools.annotationOpen=true}
                    BarButton {theme:tools.theme;label:"OCR";onClicked:tools.action("ocr",[tools.captureSelection,ocrLanguage.text])}
                    BarButton {theme:tools.theme;label:"Copy";onClicked:tools.action("capture-copy",[tools.captureSelection])}
                }
            }
            Loader {
                Layout.fillWidth:true
                active:tools.page==="capture"&&tools.annotationOpen&&!!tools.captureSelection
                visible:active
                sourceComponent:AnnotationEditor {theme:tools.theme;path:tools.captureSelection;onCloseRequested:tools.annotationOpen=false;onSaved:tools.refresh()}
            }
            Flow {
                Layout.fillWidth: true; spacing: 4; visible: tools.page === "system"
                BarButton { theme: tools.theme; label: "Warnings"; onClicked: tools.action("logs") }
                BarButton { theme: tools.theme; label: "Failed services"; onClicked: tools.action("services") }
                Repeater {
                    model:["hardware","network","processes","startup","kernel","filesystem","cpu","snapshots"]
                    BarButton { required property string modelData; theme:tools.theme; label:modelData; onClicked:tools.action("diagnostic-report",[modelData]) }
                }
            }
            ColumnLayout {
                visible: tools.page === "packages"; Layout.fillWidth: true
                RowLayout {
                    BarButton{theme:tools.theme;label:"Check timer";onClicked:tools.action("update-timer",["status"])}
                    BarButton{theme:tools.theme;label:"Enable weekly update checks";onClicked:tools.action("update-timer",["enable"])}
                    BarButton{theme:tools.theme;label:"Disable checks";onClicked:tools.action("update-timer",["disable"])}
                }
                Input { placeholderText: "Package name"; onTextChanged: tools.filter = text; onAccepted: tools.refresh() }
                RowLayout {
                    BarButton { theme: tools.theme; label: "Search installed"; onClicked: tools.refresh() }
                    BarButton { theme: tools.theme; label: "Package information"; enabled: tools.filter.length > 0; onClicked: tools.action("package-info",[tools.filter]) }
                    BarButton { theme: tools.theme; label: "Check updates"; onClicked: tools.action("updates") }
                }
                Flow {
                    Layout.fillWidth:true; spacing:4
                    Repeater {
                        model:[{name:"Search repositories",kind:"package-search",argument:true},{name:"Installed details",kind:"package-installed-info",argument:true},{name:"Dependencies",kind:"package-dependencies",argument:true},{name:"Explicit packages",kind:"package-explicit"},{name:"History",kind:"package-history"},{name:"Orphans",kind:"package-orphans"},{name:"Cache preview",kind:"package-cache-preview"}]
                        BarButton { required property var modelData; theme:tools.theme; label:modelData.name; enabled:!worker.running&&(!modelData.argument||tools.filter.length>0); onClicked:tools.action(modelData.kind,modelData.argument?[tools.filter]:[]) }
                    }
                    Repeater {
                        model:[{name:"Install",kind:"package-install"},{name:"Remove",kind:"package-remove"},{name:"Full upgrade",kind:"package-upgrade"}]
                        BarButton { required property var modelData; theme:tools.theme; label:modelData.name; enabled:!worker.running&&(modelData.kind==="package-upgrade"||tools.filter.length>0); onClicked:{tools.pendingPackage=tools.filter;tools.pendingAction=modelData.kind;} }
                    }
                }
                Label { visible:!!tools.pendingAction; text:tools.pendingAction==="package-upgrade"?"Review Arch/CachyOS notices, stop critical work and verify a root Snapper configuration. Continue to native full-upgrade confirmation?":tools.pendingAction+" "+tools.pendingPackage+"? Review the native transaction before confirming." }
                RowLayout {
                    visible:!!tools.pendingAction
                    BarButton { theme:tools.theme; label:"Cancel"; onClicked:tools.pendingAction="" }
                    BarButton { theme:tools.theme; label:"Open terminal"; enabled:!worker.running; onClicked:{const kind=tools.pendingAction; const name=tools.pendingPackage; tools.pendingAction=""; tools.action(kind,kind==="package-upgrade"?[]:[name]);} }
                }
            }
            ColumnLayout {
                visible: tools.page === "phone"; Layout.fillWidth: true
                Input { id: device; placeholderText: "Paired device ID" }
                C.TextArea { id: file; Layout.fillWidth:true;Layout.preferredHeight:75;placeholderText:"File paths, one per line";color:tools.theme.foreground;background:Rectangle{color:tools.theme.surface;radius:8} }
                BarButton { theme: tools.theme; label: "Send file"; enabled: device.text.length > 0 && file.text.length > 0; onClicked: tools.action("phone-share",[device.text].concat(file.text.split("\n").map(x=>x.trim()).filter(x=>x))) }
                RowLayout {BarButton{theme:tools.theme;label:"Share request history";onClicked:tools.action("phone-history")} BarButton{theme:tools.theme;label:"Clear local history";onClicked:tools.action("phone-clear-history")}}
                Input { id: phoneText; placeholderText:"Text to send (not captured automatically)" }
                BarButton { theme:tools.theme; label:"Send text"; enabled:device.text.length>0&&phoneText.text.length>0; onClicked:tools.action("phone-text",[device.text,phoneText.text]) }
            }
            Loader {
                Layout.fillWidth:true;active:tools.page==="games"&&!!tools.selectedGame;visible:active
                sourceComponent:GameSettings {theme:tools.theme;gameId:tools.selectedGame;onCloseRequested:tools.selectedGame=""}
            }
            ColumnLayout {
                Layout.fillWidth:true;visible:tools.page==="recovery"
                Input{id:restorePath;placeholderText:"HOME-relative managed path (empty = all)"}
                BarButton{theme:tools.theme;label:"Preview native restore";onClicked:tools.action("configuration-restore",[restorePath.text])}
                Input{id:backupPath;placeholderText:"Existing absolute backup directory"}
                BarButton{theme:tools.theme;label:"Export committed desktop configuration";enabled:!!backupPath.text;onClicked:tools.action("configuration-export",[backupPath.text])}
                BarButton{theme:tools.theme;label:"Create manual root snapshot";onClicked:tools.pendingAction="snapshot-create"}
                RowLayout {
                    visible:tools.pendingAction==="snapshot-create"
                    Label{text:"Create a root snapshot using the configured Snapper backend? Native authorisation is required."}
                    BarButton{theme:tools.theme;label:"Cancel";onClicked:tools.pendingAction=""}
                    BarButton{theme:tools.theme;label:"Open terminal";onClicked:{tools.pendingAction="";tools.action("snapshot-create")}}
                }
            }
            RowLayout {
                visible: tools.externalPage; Layout.fillWidth: true
                Label { text: worker.running ? "Loading…" : tools.rows.length+" entries"; color: tools.theme.muted }
                BarButton { theme: tools.theme; label: "Refresh"; enabled: !worker.running; onClicked: tools.refresh() }
            }
            Repeater {
                model: tools.externalPage && tools.page !== "theme" ? tools.rows : []
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: detail.implicitHeight + 12
                    radius: 8; color: tools.theme.surface
                    RowLayout {
                        id: detail; anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 6
                        ColumnLayout {
                            Layout.fillWidth: true
                            Label { text: modelData.label; color: tools.theme.accent }
                            Label { text: modelData.detail; color: tools.theme.muted; visible: !!text }
                        }
                        BarButton {theme:tools.theme;visible:tools.page==="games";label:"Configure";onClicked:tools.selectedGame=modelData.args[0]}
                        BarButton { theme: tools.theme; label: tools.page === "games" ? "Launch" : tools.page==="capture" ? "Preview" : "Open"; visible: !!modelData.action; enabled: !worker.running; onClicked: {if(tools.page==="capture")tools.captureSelection=modelData.args[0];else if(modelData.action==="select-phone")device.text=modelData.args[0];else tools.action(modelData.action,modelData.args)} }
                    }
                }
            }
            Label { visible: tools.page==="storage"; text:"Read-only bounded scans. Shared Btrfs extents and inaccessible files limit estimates. Nothing is deleted." }
            Label { visible: tools.page==="recovery"; text:"Checkpoints contain tracked Linux changes only. Review diffs before recovery. Snapshots are not backups." }
            C.TextArea {
                Layout.fillWidth: true
                visible: !!tools.message
                text: tools.message
                readOnly: tools.inFlightAction !== "ocr"
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                color: tools.theme.foreground
                font.family: tools.theme.font
                background: Rectangle {
                    color: tools.theme.surface
                    radius: 8
                }
                onTextChanged: {
                    if (visible && tools.inFlightAction === "ocr")
                        tools.message = text;
                }
            }
            BarButton { theme: tools.theme; visible: !!tools.message; label: "Copy result"; onClicked: Quickshell.clipboardText = tools.message }
        }
    }
    }
    RowLayout {
        Layout.fillWidth: true
        BarButton { theme: tools.theme; label: "Preferences"; onClicked: tools.action("open-config") }
        Item { Layout.fillWidth: true }
        BarButton { theme: tools.theme; label: "Close"; onClicked: tools.dismiss() }
    }
}
