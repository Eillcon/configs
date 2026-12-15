import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell/PanelLayout.js" as Layout
TestCase {
    name:"PanelLayout"
    function test_geometry(){compare(Layout.panelWidth(1920,50),960);compare(Layout.panelWidth(320,40),320);compare(Layout.panelWidth(1920,100),1920);compare(Layout.panelWidth(1920,"bad"),1920);compare(Layout.hideDelay(undefined),350);compare(Layout.hideDelay(-1),0);compare(Layout.hideDelay(5000),3000)}
    function test_defaults(){compare(Layout.groups({}).center,["island"])}
    function test_unique(){const g=Layout.groups({groups:{left:["status","invalid"],center:["island","status"],right:[]}});compare(g.left,["status"]);compare(g.center,["island"]);compare(g.right,[])}
}
