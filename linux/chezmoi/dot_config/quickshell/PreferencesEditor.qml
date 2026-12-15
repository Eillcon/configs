import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: editor
    required property var theme
    required property var preferences
    signal resetRanking()
    property string message: ""
    function reload() { source.text=JSON.stringify(preferences.data,null,2); message=""; }
    Component.onCompleted: reload()
    Process {
        id: worker
        stdout: StdioCollector { id: output }
        onExited: {
            try { const result=JSON.parse(output.text); editor.message=result.error??result.message??""; }
            catch(error) { editor.message=String(error); }
        }
    }
    component Label: Text {
        Layout.fillWidth:true; color:editor.theme.foreground; font.family:editor.theme.font; font.pointSize:editor.theme.size; wrapMode:Text.Wrap
    }
    function editPanel(key,value) {
        try {const data=JSON.parse(source.text);data.panel[key]=value;source.text=JSON.stringify(data,null,2);message="Panel draft updated; save to apply.";}catch(error){message=String(error)}
    }
    Label {text:"Panel layout and appearance";color:editor.theme.accent;font.bold:true;font.pointSize:editor.theme.size+2}
    RowLayout {
        Label {text:"Position"}
        BarButton {theme:editor.theme;label:"Top";onClicked:editor.editPanel("position","top")}
        BarButton {theme:editor.theme;label:"Bottom";onClicked:editor.editPanel("position","bottom")}
    }
    RowLayout {
        Label {text:"Width (%)"}
        C.SpinBox {from:40;to:100;value:Number(preferences.panel.widthPercent??100);onValueModified:editor.editPanel("widthPercent",value)}
        Label {text:"Height"}
        C.SpinBox {from:24;to:64;value:Number(preferences.panel.height??30);onValueModified:editor.editPanel("height",value)}
    }
    RowLayout {
        Label {text:"Opacity"}
        C.Slider {Layout.fillWidth:true;from:0;to:1;value:Number(preferences.panel.opacity??1);onMoved:editor.editPanel("opacity",value)}
        Label {text:"Corner radius"}
        C.SpinBox {from:0;to:32;value:Number(preferences.panel.radius??0);onValueModified:editor.editPanel("radius",value)}
    }
    RowLayout {
        C.CheckBox {text:"Auto-hide panel";checked:preferences.panel.autoHide===true;onToggled:editor.editPanel("autoHide",checked)}
        Label {text:"Hide delay (ms)"}
        C.SpinBox {from:0;to:3000;stepSize:50;value:Number(preferences.panel.autoHideDelayMs??350);onValueModified:editor.editPanel("autoHideDelayMs",value)}
    }
    Label {text:"Auto-hide reveals the panel at its screen edge without reserving desktop space."}
    RowLayout {
        C.CheckBox {text:"Floating groups";checked:preferences.panel.floatingGroups!==false;onToggled:editor.editPanel("floatingGroups",checked)}
        C.CheckBox {text:"Launcher icon";checked:preferences.panel.showLauncher!==false;onToggled:editor.editPanel("showLauncher",checked)}
        C.CheckBox {text:"Window title";checked:preferences.panel.showTitle!==false;onToggled:editor.editPanel("showTitle",checked)}
    }
    Label {text:"Panel click actions (launcher, title and notifications)"}
    Repeater {
        model:["launcher","title","notes"]
        RowLayout {
            required property string modelData
            Label {text:modelData}
            C.ComboBox {
                Layout.fillWidth:true
                model:["default","apps","calendar","notes","themes","tray","media","privacy","controls","tool-workspace","tool-settings","tool-system","tool-capture","tool-timer","tool-games","tool-clipboard"]
                currentIndex:Math.max(0,model.indexOf(preferences.panel.actions?.[parent.modelData]??"default"))
                onActivated:{
                    try {
                        const data=JSON.parse(source.text);
                        const actions=data.panel.actions??({});
                        if(currentText==="default")delete actions[parent.modelData];
                        else actions[parent.modelData]=currentText;
                        editor.editPanel("actions",actions);
                    } catch(error){editor.message=String(error)}
                }
            }
        }
    }
    Label {text:"Widget order and monitor selection are editable in the JSON panel.groups / panel.outputs fields below."}
    Label { text:"Rule builder · Reversible desktop effects"; color:editor.theme.accent; font.bold:true }
    Label { text:"Add a draft rule, inspect the JSON, then Save. All specified conditions must match. Higher priority wins. Manual DND is independent." }
    RowLayout {
        C.TextField { id: app; Layout.fillWidth:true; placeholderText:"Exact application ID (optional)" }
        C.TextField { id: from; Layout.preferredWidth:86; placeholderText:"From HH:MM" }
        C.TextField { id: until; Layout.preferredWidth:86; placeholderText:"Until HH:MM" }
    }
    RowLayout {
        C.TextField{id:themeTarget;Layout.fillWidth:true;placeholderText:"Theme ID (optional)"}
        C.SpinBox{id:delay;from:0;to:3600;value:0}
        C.SpinBox{id:cooldown;from:0;to:3600;value:0}
    }
    Label {text:"Delay and cooldown above are in seconds. Effects revert when conditions cease."}
    RowLayout {
        C.CheckBox { id: gaming; text:"Gaming only" }
        C.CheckBox { id: dnd; text:"Enable DND"; checked:true }
        C.CheckBox {id:hidePanel;text:"Hide panel"}
        C.CheckBox {id:hideActivities;text:"Hide activities"}
        C.SpinBox { id: priority; from: -100; to:100; value:10 }
        BarButton {
            theme:editor.theme; label:"Add rule to draft"
            onClicked:{
                try {
                    const data=JSON.parse(source.text), when={};
                    if(app.text.trim()) when.appId=app.text.trim();
                    if(from.text||until.text) {
                        if(!/^([01][0-9]|2[0-3]):[0-5][0-9]$/.test(from.text)||!/^([01][0-9]|2[0-3]):[0-5][0-9]$/.test(until.text)||from.text===until.text) throw Error("Invalid time range");
                        when.from=from.text; when.until=until.text;
                    }
                    if(gaming.checked) when.gaming=true;
                    if(!Object.keys(when).length) throw Error("Add at least one condition");
                    const effects={dnd:dnd.checked};if(hidePanel.checked)effects.panelVisible=false;if(hideActivities.checked)effects.activitiesVisible=false;if(themeTarget.text.trim())effects.theme=themeTarget.text.trim();
                    data.rules=(data.rules??[]).concat([{enabled:true,priority:priority.value,delayMs:delay.value*1000,cooldownMs:cooldown.value*1000,when,effects}]);
                    source.text=JSON.stringify(data,null,2);
                } catch(error) {editor.message=String(error);}
            }
        }
    }
    C.ScrollView {
        Layout.fillWidth:true; Layout.preferredHeight:260; clip:true
        C.TextArea {
            id:source; color:editor.theme.foreground; font.family:"monospace"; font.pointSize:editor.theme.size
            selectByMouse:true; wrapMode:TextEdit.NoWrap
            background:Rectangle { color:editor.theme.surface; radius:editor.theme.radius }
        }
    }
    RowLayout {
        BarButton { theme:editor.theme; label:"Reset draft"; onClicked:editor.reload() }
        BarButton { theme:editor.theme; label:"Reset launcher ranking"; onClicked:editor.resetRanking() }
        Item { Layout.fillWidth:true }
        BarButton {
            theme:editor.theme; label:"Save preferences"; selected:true; enabled:!worker.running
            onClicked: {
                try {
                    JSON.parse(source.text);
                    worker.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action","preferences-save",source.text];
                    worker.running=true;
                } catch(error) { editor.message=String(error); }
            }
        }
    }
    Label { text:editor.message; visible:!!text; color:editor.theme.accent }
}
