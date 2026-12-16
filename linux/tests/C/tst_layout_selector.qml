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
    SignalSpy {id:request;target:selector;signalName:"actionRequested"}
    SignalSpy {id:dismissal;target:selector;signalName:"dismissed"}
    TestCase {
        name:"LayoutSelector"
        when:windowShown
        function init() {
            selector.draft=["grid","tile"]
            selector.editing=false
            selector.busy=false
            selector.operation=""
            selector.message=""
            request.clear()
            dismissal.clear()
            selector.focusFirst()
            tryCompare(selector,"activeFocus",true)
        }
        function test_initial_order() {
            compare(selector.draft,["grid","tile"])
            compare(selector.shown[0].id,"grid")
            compare(selector.shown[1].id,"tile")
        }
        function test_editing_blocks_dispatch() {
            selector.editing=true
            selector.choose(0)
            compare(request.count,0)
        }
        function test_number_selection() {
            keyClick(Qt.Key_2)
            compare(request.count,1)
            compare(request.signalArguments[0][0],"layout")
            compare(request.signalArguments[0][1],["tile"])
            verify(selector.busy)
            selector.choose(0)
            compare(request.count,1)
            selector.complete({message:"Done"})
            verify(!selector.busy)
            compare(dismissal.count,1)
        }
        function test_failure_does_not_dismiss() {
            selector.choose(0)
            selector.complete({error:"Backend unavailable"})
            compare(selector.message,"Backend unavailable")
            compare(dismissal.count,0)
            verify(!selector.busy)
        }
        function test_save_order() {
            selector.editing=true
            selector.draft=["tile","grid"]
            selector.request("layout-order-save",[JSON.stringify(selector.draft)])
            compare(request.signalArguments[0][0],"layout-order-save")
            compare(JSON.parse(request.signalArguments[0][1][0]),["tile","grid"])
            selector.complete({message:"Saved"})
            verify(!selector.editing)
            compare(dismissal.count,0)
        }
    }
}
