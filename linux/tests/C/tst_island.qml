import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell" as Desktop

Item {
    width:800; height:80
    Desktop.ActivityIsland {
        id:island
        theme:({background:"#111111",surface:"#222222",foreground:"#eeeeee",accent:"#bbbbbb",size:10,font:"sans-serif"})
        idleLabel:"Tue 15 Dec 21:00"
        availableWidth:600
    }
    TestCase {
        name:"ActivityIsland"
        function init(){ island.settings=({}); island.activities=[]; island.availableWidth=600; }
        function test_idle(){compare(island.shown.length,1); compare(island.shown[0].action,"calendar")}
        function test_simultaneous(){island.activities=[{id:"timer",label:"Focus 24:59",action:"timer"},{id:"media",label:"Song",action:"media"}];compare(island.shown.length,3);compare(island.shown[1].action,"timer")}
        function test_disabled(){island.settings=({showClock:false,media:false});island.activities=[{id:"media",label:"Song",action:"media"},{id:"timer",label:"Focus 24:59",action:"timer"}];compare(island.shown.length,1);compare(island.shown[0].action,"timer")}
        function test_space(){island.availableWidth=30;compare(island.shown.length,0)}
    }
}
