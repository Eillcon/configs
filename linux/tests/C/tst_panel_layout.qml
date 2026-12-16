import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell/PanelLayout.js" as Layout
import "../../chezmoi/dot_config/quickshell/LayoutModes.js" as Modes
TestCase {
    name:"PanelLayout"
    function test_popup_placement() {
        compare(Layout.popupPlacement("controls","audio",false),"top-right")
        compare(Layout.popupPlacement("apps","audio",false),"center")
        compare(Layout.popupPlacement("controls","display",false),"center")
        compare(Layout.popupPlacement("calendar","audio",false),"top-left")
        compare(Layout.popupPlacement("notes","audio",true),"bottom-right")
        compare(Layout.popupPlacement("media","audio",true),"bottom-center")
        compare(Layout.popupPlacement("","audio",false),"")
    }
    function test_layout_order() {
        compare(Modes.order(["grid","grid","unknown","tile"]),["grid","tile"])
        compare(Modes.move(["grid","tile"],1,-1),["tile","grid"])
        compare(Modes.order([]).length,8)
        compare(Layout.popupPlacement("layouts","audio",false),"center")
        compare(Layout.popupPlacement("shortcuts","audio",false),"center")
    }
    function test_popup_key() {
        compare(Layout.popupKey("", "Virtual-1"), "")
        compare(Layout.popupKey("center", ""), "")
        verify(Layout.popupKey("center", "Virtual-1") !== Layout.popupKey("top-right", "Virtual-1"))
        verify(Layout.popupKey("center", "Virtual-1") !== Layout.popupKey("center", "Virtual-2"))
        compare(JSON.parse(Layout.popupKey("center", "DP-1"))[0], "DP-1")
    }
    function test_geometry(){compare(Layout.panelWidth(1920,50),960);compare(Layout.panelWidth(320,40),320);compare(Layout.panelWidth(1920,100),1920);compare(Layout.panelWidth(1920,"bad"),1920);compare(Layout.hideDelay(undefined),350);compare(Layout.hideDelay(-1),0);compare(Layout.hideDelay(5000),3000)}
    function test_actions(){compare(Layout.widgetAction({actions:{launcher:"themes"}},"launcher","apps"),"themes");compare(Layout.widgetAction({actions:{launcher:"poweroff"}},"launcher","apps"),"apps");compare(Layout.widgetAction({},"notes","notes"),"notes")}
    function test_defaults(){const g=Layout.groups({});compare(g.left,["clock"]);compare(g.center,["workspaces"]);verify(g.right.includes("status"));verify(g.right.includes("island"))}
    function test_unique(){const g=Layout.groups({groups:{left:["status","invalid"],center:["island","status"],right:[]}});compare(g.left,["status"]);compare(g.center,["island"]);compare(g.right,[])}
}
