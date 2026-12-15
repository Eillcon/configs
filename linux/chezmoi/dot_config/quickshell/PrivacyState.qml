import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Scope {
    id:privacy
    property bool enabled:true
    readonly property var candidateLinks:enabled?Array.from(Pipewire.links.values).filter(link=>{
        const source=link.source,target=link.target;
        if(!source||!target)return false;
        const audio=(source.type & PwNodeType.Audio)!==0 && (source.type & PwNodeType.Source)!==0 && !source.isStream && target.isStream;
        const video=(source.type & PwNodeType.Video)!==0 && (source.type & PwNodeType.Source)!==0;
        return audio||video;
    }):[]
    PwObjectTracker {objects:privacy.candidateLinks}
    readonly property var captures:{
        const result=[],seen=new Set();
        for(const link of candidateLinks) {
            if(link.state!==PwLinkState.Active)continue;
            const source=link.source,target=link.target;
            if(!source||!target)continue;
            const kind=(source.type&PwNodeType.Video)!==0?"Video capture":"Audio capture";
            const key=kind+":"+target.id;
            if(seen.has(key))continue;
            seen.add(key);
            result.push({kind:kind,app:target.description||target.name||"Unknown consumer",source:source.description||source.name||"Unknown source"});
        }
        return result;
    }
}
