import QtQuick

Item {
    id:view
    required property var theme
    required property string themeDir
    property var settings:({})
    readonly property string fallback:"file://"+themeDir+"/"+theme.id+"/"+theme.wallpaper
    readonly property string selected:{
        const id=String(settings.theme??theme.id);
        if(!/^[A-Za-z0-9_-]+$/.test(id))return fallback;
        // Legacy lists retain their first valid still image, without rotation.
        const files=typeof settings.file==="string"?[settings.file]:Array.isArray(settings.files)?settings.files:[];
        const file=files.find(f=>typeof f==="string"&&/^[A-Za-z0-9][A-Za-z0-9_.-]*\.(jpg|jpeg|png|webp)$/i.test(f));
        return file?"file://"+themeDir+"/"+id+"/"+file:fallback;
    }
    Image {
        id:still
        anchors.fill:parent
        property bool failed:false
        source:failed?view.fallback:view.selected
        fillMode:Image.PreserveAspectCrop
        retainWhileLoading:true
        asynchronous:true
        onStatusChanged:if(status===Image.Error&&source.toString()!==view.fallback)failed=true
        Connections {target:view;function onSelectedChanged(){still.failed=false}}
    }
}
