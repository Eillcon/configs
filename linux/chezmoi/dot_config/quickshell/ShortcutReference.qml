import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io
import "Shortcuts.js" as Shortcuts

ColumnLayout {
    id:reference
    required property var theme
    property var entries:[]
    function focusFirst(){search.forceActiveFocus()}
    FileView {
        path:(Quickshell.env("XDG_CONFIG_HOME")||Quickshell.env("HOME")+"/.config")+"/mango/config.conf"
        watchChanges:true
        onFileChanged:reload()
        onLoaded:reference.entries=Shortcuts.readBindings(text())
    }
    C.TextField {id:search;Layout.fillWidth:true;placeholderText:"Search actions or keys";selectByMouse:true}
    ListView {
        Layout.fillWidth:true;Layout.fillHeight:true;clip:true
        model:reference.entries.filter(e=>!search.text.trim()||e.words.includes(search.text.trim().toLowerCase()))
        spacing:3
        delegate:RowLayout {
            required property var modelData
            width:ListView.view.width
            Text {Layout.fillWidth:true;text:modelData.label;color:reference.theme.foreground;font.family:reference.theme.font;elide:Text.ElideRight}
            Text {text:modelData.detail;color:reference.theme.accent;font.family:reference.theme.font}
        }
        C.ScrollBar.vertical:C.ScrollBar {}
    }
}
