import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell/StyleDraft.js" as Style
TestCase {
    name:"StyleDraft"
    function test_style(){const text="[geometry]\ngap = 2\n[effects]\nblur = true\n";compare(Style.get(text,"geometry","gap",0),2);const next=Style.set(text,"geometry","gap",8);compare(Style.get(next,"geometry","gap",0),8);compare(Style.get(next,"effects","blur",false),true)}
}
