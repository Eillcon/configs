import QtQuick

Item {
    id:view
    required property var theme
    required property string themeDir
    property var settings:({})
    property date now:new Date()
    property bool suspended:false
    readonly property string fallback:"file://"+themeDir+"/"+theme.id+"/"+theme.wallpaper
    readonly property string selected:{
        const id=String(settings.theme??theme.id)
        if(!/^[A-Za-z0-9_-]+$/.test(id))return fallback;
        const files=(Array.isArray(settings.files)?settings.files:[]).filter(f=>typeof f==="string"&&/^[A-Za-z0-9_.-]+$/.test(f)&&!f.startsWith("."))
        if(!files.length)return fallback;
        const interval=Math.max(1,Math.min(1440,Number(settings.rotationMinutes??60)))*60000
        return "file://"+themeDir+"/"+id+"/"+files[Math.floor(now.getTime()/interval)%files.length];
    }
    readonly property bool animated:settings.animated===true
    Loader {
        anchors.fill:parent
        active:!view.animated
        sourceComponent:Image {
            id:still
            property bool failed:false
            source:failed?view.fallback:view.selected
            fillMode:Image.PreserveAspectCrop;retainWhileLoading:true;asynchronous:true
            onStatusChanged:if(status===Image.Error&&source.toString()!==view.fallback)failed=true
            Connections {target:view;function onSelectedChanged(){still.failed=false}}
        }
    }
    Loader {
        anchors.fill:parent
        active:view.animated
        sourceComponent:AnimatedImage {
            source:view.selected
            fillMode:Image.PreserveAspectCrop
            playing:!view.suspended && view.visible
            cache:false
            asynchronous:true
        }
    }
}
