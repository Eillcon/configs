import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell" as Desktop
Item {
    width:760; height:430
    Desktop.LayoutSelector {
        id: selector
        anchors.fill:parent
        theme: ({accent:"#aabbcc",background:"#222222",surface:"#333333",foreground:"#eeeeee",muted:"#aaaaaa",font:"sans-serif",size:10,radius:8})
        configuredOrder:["grid","tile"]
    }
    TestCase {
        name:"LayoutSelector"
        when:windowShown
        function test_initial_order() {
            compare(selector.draft,["grid","tile"])
            compare(selector.shown[0].id,"grid")
            compare(selector.shown[1].id,"tile")
        }
        function test_editing_blocks_dispatch() {
            selector.editing=true
            selector.choose(0)
            compare(selector.operation,"")
            selector.editing=false
        }
    }
}
