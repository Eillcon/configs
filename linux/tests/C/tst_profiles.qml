import QtQuick
import QtTest
import "../../chezmoi/dot_config/quickshell/ProfileRules.js" as Rules

TestCase {
    name:"ProfileRules"
    function test_schedule() {
        const rules=[{when:{from:"22:00",until:"07:00"},dnd:true,priority:0}];
        compare(Rules.resolve(false,rules,{now:new Date(2026,11,15,23,0),gaming:false}),true);
        compare(Rules.resolve(false,rules,{now:new Date(2026,11,15,12,0),gaming:false}),false);
    }
    function test_precedence() {
        const rules=[{when:{gaming:true},dnd:true,priority:0},{when:{gaming:true},dnd:false,priority:5}];
        compare(Rules.resolve(false,rules,{now:new Date(),gaming:true}),false);
    }
    function test_reversible_effects() {
        const rules=[{when:{workspace:3,network:"wifi"},effects:{panelVisible:false,activitiesVisible:false},priority:3}];
        const ctx={now:new Date(),gaming:false,focused:{tags:[3]},network:"wifi"};
        compare(Rules.resolveEffects({dnd:false},rules,ctx,[]).panelVisible,false);
        ctx.network="wired";
        compare(Rules.resolveEffects({dnd:false},rules,ctx,[]).panelVisible,true);
        compare(Rules.resolveEffects({dnd:false},rules,ctx,[{effects:{dnd:true}}]).dnd,true);
    }
    function test_game() {
        verify(Rules.gameActive(["steam_app_1"],[{app_id:"steam_app_1"}]));
        verify(!Rules.gameActive([], [{app_id:"steam_app_1"}]));
    }
}
