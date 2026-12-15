import QtQuick

Canvas {
    id: view
    required property var theme
    property var snapshot: null
    property var settings: ({})
    property bool background: false
    implicitWidth: 300
    implicitHeight: 170
    renderTarget: Canvas.Image
    onSnapshotChanged: if (visible) requestPaint()
    onThemeChanged: if (visible) requestPaint()
    onSettingsChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onWidthChanged: if (visible) requestPaint()
    onHeightChanged: if (visible) requestPaint()
    function a(key,fallback) { return Number(snapshot?.axes?.[String(settings.axes?.[key]??fallback)]??0); }
    function b(key,fallback) { return snapshot?.buttons?.[String(settings.buttons?.[key]??fallback)]===true; }
    onPaint:{
        const c=getContext("2d"); c.reset(); c.clearRect(0,0,width,height);
        if(!snapshot) return;
        c.save(); c.scale(width/300,height/170);
        const accent=theme.accent, dim=theme.muted;
        c.strokeStyle=accent; c.lineWidth=Number(settings.lineWidth??2); c.lineCap="round"; c.lineJoin="round";
        c.beginPath(); c.moveTo(72,30); c.bezierCurveTo(45,25,30,42,24,75); c.lineTo(15,124);
        c.bezierCurveTo(8,154,30,166,49,149); c.lineTo(77,115);
        c.bezierCurveTo(91,101,106,109,120,113); c.lineTo(180,113);
        c.bezierCurveTo(195,109,209,101,223,115); c.lineTo(251,149);
        c.bezierCurveTo(270,166,292,154,285,124); c.lineTo(276,75);
        c.bezierCurveTo(270,42,255,25,228,30); c.lineTo(72,30); c.closePath();
        if(!background){c.fillStyle=theme.surface;c.fill();}
        c.stroke();
        function circle(x,y,r,on) {
            c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.strokeStyle=on?accent:dim;
            if(on){c.fillStyle=accent;c.fill();}c.stroke();
        }
        function rect(x,y,w,h,on) {c.strokeStyle=on?accent:dim;if(on){c.fillStyle=accent;c.fillRect(x,y,w,h);}c.strokeRect(x,y,w,h);}
        c.strokeStyle=dim; c.strokeRect(115,35,70,34);
        rect(47,47,45,9,b("L1",4)); rect(208,47,45,9,b("R1",5));
        rect(48,16,43,9,a("leftTrigger",2)>-.5); rect(209,16,43,9,a("rightTrigger",5)>-.5);
        circle(94,91,22,b("L3",11)); circle(206,91,22,b("R3",12));
        circle(94+a("leftX",0)*10,91+a("leftY",1)*10,10,true);
        circle(206+a("rightX",3)*10,91+a("rightY",4)*10,10,true);
        circle(241,70,7,b("triangle",3)); circle(257,86,7,b("circle",1));
        circle(241,102,7,b("cross",0)); circle(225,86,7,b("square",2));
        rect(53,66,10,12,a("dpadY",7)<-.5);rect(53,91,10,12,a("dpadY",7)>.5);
        rect(39,79,12,10,a("dpadX",6)<-.5);rect(65,79,12,10,a("dpadX",6)>.5);
        circle(150,88,8,b("PS",10)); circle(107,49,4,b("share",8));circle(193,49,4,b("options",9));
        c.restore();
    }
}
