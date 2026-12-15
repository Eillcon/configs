import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell/PanelLayout.js" as Layout
TestCase {
    name:"PanelLayout"
    function test_defaults(){compare(Layout.groups({}).center,["island"])}
    function test_unique(){const g=Layout.groups({groups:{left:["status","invalid"],center:["island","status"],right:[]}});compare(g.left,["status"]);compare(g.center,["island"]);compare(g.right,[])}
}
