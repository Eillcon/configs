import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as C
import Quickshell
import Quickshell.Io

ColumnLayout {
    id:editor
    required property var theme
    required property string path
    signal closeRequested()
    signal saved()
    property string tool:"arrow"
    property string ink:theme.accent
    property var operations:[]
    property var undone:[]
    property var draft:null
    property string message:""
    readonly property var kinds:[["arrow","Arrow"],["rect","Rectangle"],["ellipse","Ellipse"],["line","Line"],["pen","Pen"],["highlight","Highlight"],["text","Text"],["number","Number"],["blur","Blur"],["redact","Redact"],["crop","Crop"]]
    function point(x,y){return [Math.max(0,Math.min(1,x/Math.max(1,overlay.width))),Math.max(0,Math.min(1,y/Math.max(1,overlay.height)))]}
    function add(op){
        if(!op||operations.length>=200)return;
        if(op.kind==="crop")operations=operations.filter(x=>x.kind!=="crop");
        operations=operations.concat([op]);undone=[];overlay.requestPaint()
    }
    function undo(){if(operations.length){undone=undone.concat([operations[operations.length-1]]);operations=operations.slice(0,-1);overlay.requestPaint()}}
    function redo(){if(undone.length){operations=operations.concat([undone[undone.length-1]]);undone=undone.slice(0,-1);overlay.requestPaint()}}
    onPathChanged:{operations=[];undone=[];draft=null;overlay?.requestPaint()}
    Process {
        id:worker
        stdout:StdioCollector{id:response}
        onExited:{try{const r=JSON.parse(response.text);editor.message=r.error??r.message??"";if(!r.error)editor.saved()}catch(e){editor.message=String(e)}}
    }
    Flow {
        Layout.fillWidth:true;spacing:4
        Repeater {
            model:editor.kinds
            BarButton {required property var modelData;theme:editor.theme;label:modelData[1];selected:editor.tool===modelData[0];onClicked:editor.tool=modelData[0]}
        }
    }
    RowLayout {
        C.TextField {id:colour;Layout.preferredWidth:100;text:editor.ink;placeholderText:"#RRGGBB";onTextEdited:if(/^#[0-9a-fA-F]{6}$/.test(text))editor.ink=text}
        C.SpinBox {id:weight;from:1;to:24;value:4}
        C.TextField {id:annotationText;Layout.fillWidth:true;placeholderText:editor.tool==="number"?"Number":"Annotation text";visible:editor.tool==="text"||editor.tool==="number"}
        BarButton {theme:editor.theme;label:"Undo";enabled:editor.operations.length>0;onClicked:editor.undo()}
        BarButton {theme:editor.theme;label:"Redo";enabled:editor.undone.length>0;onClicked:editor.redo()}
    }
    Rectangle {
        Layout.fillWidth:true;Layout.preferredHeight:Math.min(430,Math.max(220,width*.62));color:editor.theme.surface;radius:8;clip:true
        Image {
            id:preview;anchors.fill:parent;anchors.margins:6;source:"file://"+editor.path
            fillMode:Image.PreserveAspectFit;sourceSize.width:1280;sourceSize.height:900;asynchronous:true
        }
        Canvas {
            id:overlay
            anchors.centerIn:preview
            width:preview.paintedWidth;height:preview.paintedHeight
            onWidthChanged:requestPaint()
            onHeightChanged:requestPaint()
            onPaint:{
                const c=getContext("2d");c.clearRect(0,0,width,height)
                const ops=editor.operations.concat(editor.draft?[editor.draft]:[])
                for(const op of ops){
                    const a=[op.a[0]*width,op.a[1]*height],b=[op.b[0]*width,op.b[1]*height]
                    const x=Math.min(a[0],b[0]),y=Math.min(a[1],b[1]),w=Math.abs(a[0]-b[0]),h=Math.abs(a[1]-b[1])
                    c.save();c.strokeStyle=op.colour;c.fillStyle=op.colour;c.lineWidth=op.weight
                    if(op.kind==="rect")c.strokeRect(x,y,w,h)
                    else if(op.kind==="redact"){c.fillStyle="#000000";c.fillRect(x,y,w,h)}
                    else if(op.kind==="highlight"){c.globalAlpha=.32;c.fillRect(x,y,w,h)}
                    else if(op.kind==="blur"||op.kind==="crop"){
                        c.globalAlpha=.5;c.strokeRect(x,y,w,h);c.fillText(op.kind==="blur"?"BLUR":"CROP",x+5,y+15)
                    } else if(op.kind==="ellipse"){
                        c.beginPath();c.ellipse(x,y,w,h);c.stroke()
                    } else if(op.kind==="text"||op.kind==="number"){
                        c.font=Math.max(14,op.weight*5)+"px sans-serif";c.fillText(op.text,a[0],a[1]+Math.max(14,op.weight*5))
                    } else {
                        c.beginPath();c.moveTo(a[0],a[1])
                        if(op.kind==="pen"){for(const p of op.points)c.lineTo(p[0]*width,p[1]*height)}
                        else c.lineTo(b[0],b[1])
                        if(op.kind==="arrow"){
                            const angle=Math.atan2(b[1]-a[1],b[0]-a[0]),size=Math.max(10,op.weight*5)
                            for(const t of [-.55,.55]){c.moveTo(b[0],b[1]);c.lineTo(b[0]-size*Math.cos(angle+t),b[1]-size*Math.sin(angle+t))}
                        }
                        c.stroke()
                    }
                    c.restore()
                }
            }
            MouseArea {
                anchors.fill:parent
                enabled:preview.status===Image.Ready&&!worker.running
                onPressed:mouse=>{
                    const p=editor.point(mouse.x,mouse.y)
                    editor.draft={kind:editor.tool,a:p,b:p,points:[p],colour:editor.ink,weight:weight.value,text:annotationText.text}
                    overlay.requestPaint()
                }
                onPositionChanged:mouse=>{
                    if(!pressed||!editor.draft)return
                    const p=editor.point(mouse.x,mouse.y),old=editor.draft
                    const pts=old.kind==="pen"&&old.points.length<511?old.points.concat([p]):old.points
                    editor.draft=Object.assign({},old,{b:p,points:pts})
                    overlay.requestPaint()
                }
                onReleased:mouse=>{
                    if(!editor.draft)return
                    const p=editor.point(mouse.x,mouse.y),old=editor.draft
                    editor.draft=null
                    editor.add(Object.assign({},old,{b:p,points:old.points.concat([p])}))
                }
                onCanceled:{editor.draft=null;overlay.requestPaint()}
            }
        }
    }
    Text {Layout.fillWidth:true;wrapMode:Text.Wrap;text:"Blur and crop outlines are previews; export applies them at original resolution. Opaque redaction permanently replaces pixels in the exported PNG; the original remains separate.";color:editor.theme.muted;font.family:editor.theme.font;font.pointSize:editor.theme.size}
    RowLayout {
        BarButton {theme:editor.theme;label:"Back";enabled:!worker.running;onClicked:editor.closeRequested()}
        Item {Layout.fillWidth:true}
        BarButton {
            theme:editor.theme;label:worker.running?"Exporting…":"Export flattened PNG";selected:true;enabled:editor.operations.length>0&&!worker.running
            onClicked:{const payload=JSON.stringify(editor.operations);if(payload.length>100000){editor.message="Too many drawing points; export this pass before adding more.";return;}worker.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action","annotate-export",editor.path,payload];worker.running=true}
        }
    }
    Text {Layout.fillWidth:true;visible:!!editor.message;wrapMode:Text.Wrap;text:editor.message;color:editor.theme.accent;font.family:editor.theme.font}
}
