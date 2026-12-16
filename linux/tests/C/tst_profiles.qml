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
    function test_delay_and_cooldown(){
        const rules=[{when:{gaming:true},effects:{panelVisible:false},delayMs:100,cooldownMs:300}];
        const ctx={gaming:true,now:new Date()};
        let plan=Rules.schedule(rules,ctx,[],1000);compare(plan.eligible.length,0);compare(plan.next,1100);
        plan=Rules.schedule(rules,ctx,plan.states,1100);compare(plan.eligible.length,1);
        compare(Rules.resolveEffects({},plan.eligible,ctx,[]).panelVisible,false);
        ctx.gaming=false;plan=Rules.schedule(rules,ctx,plan.states,1200);compare(plan.eligible.length,0);
        ctx.gaming=true;plan=Rules.schedule(rules,ctx,plan.states,1250);compare(plan.next,1500);
    }
    function test_automatic_gaming_modifier() {
        const gaming=Rules.gamingModifier([{name:"Gaming",effects:{dnd:true,panelVisible:false,activitiesVisible:false}}]);
        const context={now:new Date(),gaming:true};
        compare(Rules.resolveEffects({},[],context,[],gaming).panelVisible,false);
        compare(Rules.resolveEffects({},[],context,[{effects:{panelVisible:true}}],gaming).panelVisible,true);
        compare(Rules.resolveEffects({},[{when:{gaming:true},effects:{panelVisible:true}}],context,[],gaming).panelVisible,true);
        context.gaming=false;
        compare(Rules.resolveEffects({},[],context,[],null).panelVisible,true);
        compare(Rules.resolveEffects({},[],context,[],null).activitiesVisible,true);
        compare(Rules.gamingModifier([]).dnd,true);
    }
    function test_no_automatic_theme() {
        const ctx={now:new Date(),gaming:true};
        const rules=[{when:{gaming:true},effects:{theme:"f40",dnd:true}}];
        const result=Rules.resolveEffects({theme:"iss"},rules,ctx,[{effects:{theme:"pantheon"}}]);
        verify(result.theme===undefined);
        compare(result.dnd,true);
    }
    function test_game() {
        verify(Rules.gameActive(["steam_app_1"],[{app_id:"steam_app_1"}]));
        verify(!Rules.gameActive([], [{app_id:"steam_app_1"}]));
    }
}
