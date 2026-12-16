import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import "Shortcuts.js" as Shortcuts
import "PanelLayout.js" as PanelLayout

ShellRoot {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    readonly property string themeDir: configDir + "/themes"
    property var theme: ({ id: "pantheon", wallpaper: "wallpaper.webp", background: "#141414", surface: "#242424", foreground: "#e8e8e8", accent: "#c4c4c4", muted: "#929292", font: "Noto Sans", size: 10, radius: 2, padding: 10, backgroundOpacity: 0.8, blurEnabled: true })
    property string menu: ""
    property var menuScreen: null
    property string controlSection: "audio"
    property string toolPage: "system"
    readonly property string popupPlacement: PanelLayout.popupPlacement(menu, controlSection, panelBottom)
    readonly property var popupScreen: menuScreen ?? Quickshell.screens[0] ?? null
    readonly property string popupKey: PanelLayout.popupKey(popupPlacement, popupScreen?.name)
    property var activePopup: null
    function focusCurrentMenu() { activePopup?.focusMenu(); }
    DesktopPreferences { id: prefs }
    ControllerState { id: controllers; enabled: (root.menu === "tools" && root.toolPage === "controller") || (prefs.data.controller?.background === true && Quickshell.screens.some(s=>!mango.fullscreenOutputs.has(s.name))) }
    DesktopSession { id: desktopSession }
    ActivityState { id: desktopActivity; session: desktopSession; preferences: prefs; now: clock.date; clients: mango.allClients; focused: mango.focusedClient; networkStatus:systemState.networkStatus; bluetoothStatus:systemState.bluetoothStatus; onTimerFinished: Quickshell.execDetached(["notify-send","Pomodoro","Focus session complete"]) }
    function openTools(page) { toolPage = page; menu = "tools"; }
    readonly property bool panelBottom:prefs.panel.position==="bottom"
    readonly property real backgroundOpacity: Math.max(0, Math.min(1, Number(theme.backgroundOpacity ?? 0.8)))
    readonly property color backgroundColor: theme.background
    readonly property color translucentBackground: Qt.rgba(backgroundColor.r, backgroundColor.g, backgroundColor.b, backgroundOpacity)
    readonly property var panelGroups:PanelLayout.groups(prefs.panel)
    readonly property int panelHeight: Math.max(24, Math.min(64, Number(prefs.panel.height ?? 30)))
    readonly property var catalog: Array.from(DesktopEntries.applications.values).map(app => ({
        app: app,
        label: app.name,
        name: app.name.toLowerCase(),
        words: [app.name, app.id, app.genericName, ...app.keywords, app.comment].join(" ").toLowerCase()
    })).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var launcherActions: [
        { action:"layouts",label:"Select workspace layout",name:"select workspace layout",words:"layout tile grid monocle scroller deck" },
        { action:"shortcuts",label:"Shortcut reference",name:"shortcut reference",words:"shortcut reference key bindings" },
        { action:"power",label:"Power menu",name:"power menu",words:"power menu lock sleep logout restart shutdown" },
        { action: "controls", label: "System controls", name: "system controls", words: "system controls settings audio network bluetooth" },
        { action: "display", label: "Display settings", name: "display settings", words: "display settings monitor resolution refresh rate scale orientation" },
        { action: "notes", label: "Notifications", name: "notifications", words: "notifications history" },
        { action: "themes", label: "Choose a theme", name: "choose a theme", words: "choose a theme wallpaper appearance" },
        { action: "calendar", label: "Calendar", name: "calendar", words: "calendar date day month today" },
        { action:"privacy",label:"Privacy activity",name:"privacy activity",words:"privacy camera microphone screen recording capture applications" },
        {action:"tool-energy",label:"Power and brightness",name:"power and brightness",words:"power brightness battery backlight"},
        { action: "tool-workspace", label: "Workspace layouts and presets", name: "workspace layouts and presets", words: "workspace layouts and presets" },
        { action: "tool-media", label: "Media player", name: "media player", words: "media player" },
        { action: "tool-mixer", label: "Application audio mixer", name: "application audio mixer", words: "application audio mixer" },
        { action: "tool-clipboard", label: "Clipboard history", name: "clipboard history", words: "clipboard history" },
        { action: "tool-capture", label: "Screenshot capture OCR annotation colour picker", name: "screenshot capture ocr annotation colour picker", words: "screenshot capture ocr annotation colour picker" },
        { action: "tool-timer", label: "Pomodoro timer", name: "pomodoro timer", words: "pomodoro timer" },
        { action: "tool-profiles", label: "Functional profiles", name: "functional profiles", words: "functional profiles" },
        { action: "tool-games", label: "Game library", name: "game library", words: "game library" },
        { action: "tool-controller", label: "Controller testing", name: "controller testing", words: "controller testing" },
        { action: "tool-phone", label: "Phone integration", name: "phone integration", words: "phone integration" },
        { action: "tool-system", label: "System diagnostics resources", name: "system diagnostics resources", words: "system diagnostics resources" },
        { action: "tool-packages", label: "Package management", name: "package management", words: "package management" },
        { action: "tool-storage", label: "Storage analysis", name: "storage analysis", words: "storage large files disk cache shader prefixes" },
        { action: "tool-recovery", label: "Configuration recovery", name: "configuration recovery", words: "configuration recovery checkpoint git diff snapshots backup" },
        { action: "tool-theme", label: "Visual theme editor", name: "visual theme editor", words: "visual theme editor wallpaper extraction colours palette" },
        { action: "tool-settings", label: "Automation and preferences", name: "automation and preferences", words: "automation preferences rule editor shortcuts configuration" },
        { action: "tool-shortcuts", label:"Shortcut editor", name:"shortcut editor", words:"shortcut editor keybindings conflict raw config" },
        { action: "tool-recording", label: "Recording and instant replay", name: "recording and instant replay", words: "recording instant replay screen capture video clips" }
    ]

    // Mouse clicks already identify their output. Resolve keyboard requests only
    // on multi-output desktops, without a persistent pointer watcher.
    function openShortcut(name) {
        if (!mango.available || menu === name || Quickshell.screens.length < 2) {
            toggleMenu(name);
            return;
        }
        cursor.pending = name;
        if (!cursor.running) cursor.running = true;
    }
    Process {
        id: cursor
        property string pending
        command: ["mmsg", "get", "cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                let monitor;
                try { monitor = JSON.parse(text).monitor; }
                catch (error) { console.warn("Mango cursor", error); }
                const name = cursor.pending;
                cursor.pending = "";
                if (name) root.toggleMenu(name, Quickshell.screens.find(s => s.name === monitor)
                    ?? Quickshell.screens.find(s => s.name === mango.focusedClient?.monitor));
            }
        }
    }
    // Direct navigation between pages must not close an already-open tools popup.
    function openToolShortcut(page) {
        if (!launcherActions.some(a => a.action === "tool-" + page)) return;
        if (menu === "tools" && toolPage !== page) {
            toolPage = page;
            Qt.callLater(root.focusCurrentMenu);
            return;
        }
        toolPage = page;
        openShortcut("tools");
    }
    function openControlShortcut(section) {
        if (menu === "controls" && controlSection !== section) {
            controlSection = section;
            Qt.callLater(root.focusCurrentMenu);
            return;
        }
        controlSection = section;
        openShortcut("controls");
    }
    function toggleMenu(name, output) {
        cursor.pending = "";
        const same = menu === name && (!output || output === menuScreen);
        menuScreen = output || Quickshell.screens[0];
        menu = same ? "" : name;
    }
    function runPower(action) {
        switch (action) {
        case "lock":
            Quickshell.execDetached(["hyprlock", "--immediate-render", "--no-fade-in"]);
            break;
        case "logout":
            dispatch("quit");
            break;
        case "sleep":
            if(prefs.data.power?.allowSuspend!==true) {
                Quickshell.execDetached(["notify-send","Suspend disabled","Enable suspend only after validating the machine's resume path."]);
                break;
            }
            Quickshell.execDetached(["systemctl", "suspend"]);
            break;
        case "reboot":
        case "poweroff":
            Quickshell.execDetached(["systemctl", action]);
            break;
        default:
            return;
        }
        menu = "";
    }
    function panelAction(widget, fallback, output) {
        const action = PanelLayout.widgetAction(prefs.panel, widget, fallback);
        if (action === "controls") { openControls("audio", output); return; }
        if (action.startsWith("tool-")) {
            const page = action.slice(5);
            if (menu === "tools" && toolPage === page && menuScreen === output) menu = "";
            else { menuScreen = output; openTools(page); }
            return;
        }
        toggleMenu(action, output);
    }
    function openControls(section, output) {
        if (menu === "controls" && menuScreen === output && controlSection !== section) {
            controlSection = section;
            Qt.callLater(root.focusCurrentMenu);
            return;
        }
        controlSection = section;
        toggleMenu("controls", output);
    }
    function dispatch(action) {
        if (mango.available) Quickshell.execDetached(["mmsg", "dispatch", action]);
    }
    property string queuedTheme:""
    property bool queuedThemeAutomatic:false
    property bool themeLoaded:false
    property string automaticBaseline:""
    property string automaticApplied:""
    property string lastAutomaticDesired:""
    property bool automaticOverride:false
    readonly property string automaticTheme:desktopActivity.effects.theme??""
    function syncAutomaticTheme(){
        if(!themeLoaded||automaticTheme===lastAutomaticDesired)return;
        const previous=lastAutomaticDesired;
        lastAutomaticDesired=automaticTheme;
        if(automaticTheme){
            if(!previous)automaticBaseline=theme.id;
            automaticOverride=false;automaticApplied=automaticTheme;
            if(theme.id!==automaticTheme||themeProc.running)applyTheme(automaticTheme,true);
        }else{
            if(!automaticOverride&&automaticBaseline&&(theme.id===automaticApplied||themeProc.running))applyTheme(automaticBaseline,true);
            automaticBaseline="";automaticApplied="";automaticOverride=false;
        }
    }
    onAutomaticThemeChanged:syncAutomaticTheme()
    function applyTheme(name,automatic=false) {
        if(!automatic&&automaticTheme)automaticOverride=true;
        if(themeProc.running){queuedTheme=name;queuedThemeAutomatic=automatic;return;}
        themeProc.command = [Quickshell.env("HOME") + "/.local/bin/theme", "apply", name];
        themeProc.running = true;
    }
    function launch(app) {
        if (!app) return;
        root.menu = "";
        if (app.runInTerminal) {
            const command = Array.from(app.command).filter(arg => !/^%[fFuU]$/.test(arg));
            Quickshell.execDetached(["foot", "-D", app.workingDirectory || Quickshell.env("HOME"), "--", ...command]);
        }
        else app.execute();
    }
    FileView {
        id: activeTheme
        path: root.themeDir + "/active.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.theme = JSON.parse(text()); root.themeLoaded=true; root.syncAutomaticTheme(); } catch (error) { console.warn("Theme: " + error); } }
    }
    Process {
        id: themeProc
        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0) activeTheme.reload();
            else console.warn("Theme apply failed: " + exitCode);
            if(root.queuedTheme){const next=root.queuedTheme,automatic=root.queuedThemeAutomatic;root.queuedTheme="";Qt.callLater(()=>root.applyTheme(next,automatic));}
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    IpcHandler {
        target: "desktop"
        function launcher(): void { root.openShortcut("apps"); }
        function layouts(): void { root.openShortcut("layouts"); }
        function shortcuts(): void { root.openShortcut("shortcuts"); }
        function power(): void { root.openShortcut("power"); }
        function screenshot(): void { root.menu=""; if(!shortcutCapture.running)shortcutCapture.running=true; }
        function notifications(): void { root.openShortcut("notes"); }
        function setDoNotDisturb(enabled: bool): void { notificationPreferences.quiet = enabled; notificationPreferences.overrideActive = true; }
        function doNotDisturb(): bool { return notificationPreview.quiet; }
        function themes(): void { root.openShortcut("themes"); }
        function controls(): void { root.openControlShortcut("audio"); }
        function network(): void { root.openControlShortcut("network"); }
        function bluetooth(): void { root.openControlShortcut("bluetooth"); }
        function tools(): void { root.openToolShortcut("system"); }
        function tool(page: string): void { root.openToolShortcut(page); }
        function display(): void { root.openControlShortcut("display"); }
        function calendar(): void { root.openShortcut("calendar"); }
        function tray(): void { root.openShortcut("tray"); }
        function reloadCompositor(): void { root.dispatch("reload_config"); }
    }
    Process {
        id:shortcutCapture
        command:[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action","capture","region"]
        stdout:StdioCollector {id:shortcutCaptureResponse}
        onExited:(code,status)=>{
            if(code!==0){
                let message="Screenshot failed; check grim and slurp.";
                try {message=JSON.parse(shortcutCaptureResponse.text).error??message;}catch(e){}
                Quickshell.execDetached(["notify-send","Screenshot",message]);
            }
        }
    }
    MangoState { id: mango; permanentCount: Math.max(1, Math.min(9, Number(prefs.panel.permanentWorkspaces ?? 4))); available: !!Quickshell.env("MANGO_INSTANCE_SIGNATURE") }
    SystemState { id: systemState; preferences:prefs.data.audio??({}) }
    PrivacyState {id:privacy;enabled:prefs.data.privacy?.enabled!==false}
    Loader {id:batteryMonitor;active:prefs.data.power?.battery===true;source:"PowerBattery.qml"}
    readonly property var islandSettings: prefs.panel.island ?? ({})
    readonly property var playingMedia: islandSettings.media === false || prefs.panel.showActivities === false ? null
        : Array.from(Mpris.players.values).find(player => player.playbackState === MprisPlaybackState.Playing) ?? null
    property string audioActivity: ""
    property bool audioReady: false
    readonly property string volumeLabel: !systemState.audio ? "" : systemState.audio.muted ? "Output muted"
        : "Volume " + Math.round(systemState.audio.volume * 100) + "%"
    readonly property string microphoneLabel: !systemState.microphone ? "" : systemState.microphone.muted ? "Mic muted" : "Mic unmuted"
    function showAudioActivity(label) {
        if (!audioReady || !label || islandSettings.audio === false) return;
        audioActivity = label;
        audioExpiry.restart();
    }
    onVolumeLabelChanged: showAudioActivity(volumeLabel)
    onMicrophoneLabelChanged: showAudioActivity(microphoneLabel)
    Component.onCompleted: { audioReady = true; refreshRecording(); replayReady=true; syncReplay(); }
    Timer {
        id: audioExpiry
        interval: Math.max(1000,Math.min(10000,Number(root.islandSettings.transientMs ?? 2500)))
        onTriggered: root.audioActivity = ""
    }
    property var recordingState: ({active:false})
    property bool recordingReady:false
    function refreshRecording() { if(!recordingProbe.running) recordingProbe.running=true; }
    readonly property bool automaticReplayWanted:prefs.data.recording?.autoGamingReplay===true&&desktopActivity.automaticGaming
    property bool replayReady:false
    property bool replayQueued:false
    function syncReplay(){if(!replayReady)return;if(replayLifecycle.running){replayQueued=true;return;}replayLifecycle.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action","gaming-replay",automaticReplayWanted?"start":"stop"];replayLifecycle.running=true;}
    onAutomaticReplayWantedChanged:syncReplay()
    Process {
        id:replayLifecycle
        stdout:StdioCollector{id:replayResponse}
        onExited:{root.refreshRecording();if(root.replayQueued){root.replayQueued=false;Qt.callLater(root.syncReplay);}}
    }
    Process {
        id:recordingProbe
        command:[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action","recording-state"]
        stdout:StdioCollector {id:recordingOutput}
        onExited: {
            try {root.recordingState=JSON.parse(JSON.parse(recordingOutput.text).message);}
            catch(e) {root.recordingState=({active:false});}
            root.recordingReady=true;
        }
    }
    Timer {
        interval:5000;repeat:true;running:root.recordingState.active===true
        onTriggered:root.refreshRecording()
    }
    function islandActivities(screen) {
        if (prefs.panel.showActivities === false || desktopActivity.effects.activitiesVisible===false) return [];
        const items = [];
        if (notificationPreview.current && previewScreen === screen) items.push({id:"notifications",label:notificationPreview.current.title || "Notification",action:"notes",transient:true});
        if (privacy.captures.length) items.push({id:"privacy",label:privacy.captures.length===1?privacy.captures[0].kind:"Capture ×"+privacy.captures.length,action:"privacy",transient:true});
        if(batteryMonitor.item?.available)items.push({id:"battery",label:(batteryMonitor.item.discharging?"Battery ":"Charging ")+batteryMonitor.item.percent+"%",action:"energy"});
        if (recordingState.active) items.push({id:"recording",label:recordingState.mode==="replay"?"Replay buffer":"Recording",action:"recording",transient:true});
        if (audioActivity) items.push({id:"audio",label:audioActivity,action:"audio",transient:true});
        if (desktopActivity.remaining > 0) items.push({id:"timer",label:(desktopActivity.paused ? "Paused " : "Focus ") + desktopActivity.timerLabel(),action:"timer"});
        if (playingMedia) items.push({id:"media",label:"▶ " + (playingMedia.trackTitle || playingMedia.identity || "Media"),action:"media"});
        if (desktopActivity.gaming) items.push({id:"gaming",label:"Gaming",action:"profiles"});
        return items;
    }
    function openIsland(action,screen) {
        if (action === "audio") { openControls("audio",screen); return; }
        if (action === "calendar" || action === "notes" || action === "media" || action==="privacy") { toggleMenu(action,screen); return; }
        menuScreen=screen;
        if (menu === "tools" && toolPage === action) menu="";
        else openTools(action);
    }
    NotificationHistory {
        id: notices
        reading: root.menu === "notes"
        retain: prefs.data.notifications?.retain === true
        retentionLimit: Number(prefs.data.notifications?.maxEntries ?? 100)
        retentionDays: Number(prefs.data.notifications?.days ?? 7)
        excludedApps: prefs.data.notifications?.excludedApps ?? []
        excludedPatterns: prefs.data.notifications?.excludedPatterns ?? []
        onPreviewRequested: entry => {
            root.previewScreen = Quickshell.screens.find(screen => screen.name === mango.focusedClient?.monitor)
                ?? Quickshell.screens[0] ?? null;
            notificationPreview.offer(entry);
        }
        onEntryRemoved: entry => {
            if (notificationPreview.current === entry) notificationPreview.clear();
        }
    }
    PersistentProperties {
        id: notificationPreferences
        reloadableId: "notification-preferences"
        property bool quiet: false
        property bool overrideActive: false
    }
    property var previewScreen: null
    NotificationPreview {
        id: notificationPreview
        quiet: notificationPreferences.overrideActive ? notificationPreferences.quiet : desktopActivity.quiet
        allowed: (!mango.available || mango.clientsReady) && !!root.previewScreen && root.menu === "" && !mango.fullscreenOutputs.has(root.previewScreen.name)
    }

    PanelWindow {
        id: bannerWindow
        screen: root.previewScreen
        visible: notificationPreview.current !== null
        anchors {top:!root.panelBottom;bottom:root.panelBottom}
        margins {top:root.panelBottom?0:root.panelHeight+6;bottom:root.panelBottom?root.panelHeight+6:0}
        implicitWidth: Math.max(1, Math.min(375, (screen?.width ?? 395) - 20))
        implicitHeight: banner.implicitHeight
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "notification-banner"

        NotificationBanner {
            id: banner
            anchors.fill: parent
            theme: root.theme
            entry: notificationPreview.current
            onOpenRequested: root.toggleMenu("notes", bannerWindow.screen)
            onHideRequested: notificationPreview.clear()
        }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "theme-wallpaper"
            mask: Region { }
            color: root.theme.background
            WallpaperView {
                anchors.fill:parent;theme:root.theme;themeDir:root.themeDir;now:clock.date
                settings:prefs.data.wallpapers?.outputs?.[modelData.name]??prefs.data.wallpapers?.default??({})
                suspended:mango.fullscreenOutputs.has(modelData.name)||desktopActivity.gaming
            }
            Loader {
                active: prefs.data.controller?.background === true && !!controllers.dualsense && !mango.fullscreenOutputs.has(modelData.name)
                anchors.bottom: parent.bottom
                anchors.right: (prefs.data.controller?.position ?? "bottom-right") === "bottom-right" ? parent.right : undefined
                anchors.left: prefs.data.controller?.position === "bottom-left" ? parent.left : undefined
                anchors.margins: Number(prefs.data.controller?.margin ?? 24)
                width: Math.max(100,Math.min(500,Number(prefs.data.controller?.width ?? 230)))
                height: width*170/300
                opacity: Math.max(.05,Math.min(1,Number(prefs.data.controller?.opacity ?? .55)))
                sourceComponent: ControllerView { theme: root.theme; snapshot: controllers.dualsense; settings: prefs.data.controller ?? ({}); background:true }
            }
        }
    }
    Variants {
        model:Quickshell.screens
        Scope {
            id:panel
            required property var modelData
            readonly property var screen: modelData
            readonly property int width: PanelLayout.panelWidth(screen?.width ?? 1, prefs.panel.widthPercent)
            readonly property bool autoHide: prefs.panel.autoHide === true
            readonly property bool menuHere: root.menu !== "" && root.menuScreen === screen
            readonly property bool visible: desktopActivity.effects.panelVisible!==false && (prefs.panel.hideFullscreen===false || !mango.fullscreenOutputs.has(modelData.name))
                && (!Array.isArray(prefs.panel.outputs) || !prefs.panel.outputs.length || prefs.panel.outputs.includes(modelData.name))
            readonly property bool compact:width<68*root.theme.size
            readonly property bool narrow:width<50*root.theme.size
            readonly property int inset: Math.round((screen.width-width)/2)+Math.max(0,Math.min(24,Number(prefs.panel.padding??8)))
            readonly property int groupPadding: Math.max(0,Math.min(12,Number(prefs.panel.groupPadding??6)))
            readonly property bool expanded: !autoHide || edgePointer.hovered || leftBubble.hovered || centerBubble.hovered || rightBubble.hovered || menuHere || hideDelay.running
            readonly property var widgets:({clock:clockWidget,launcher:prefs.panel.showLauncher!==false?launcherWidget:null,workspaces:workspaceWidget,title:prefs.panel.showTitle!==false&&!compact&&mango.focusedClient?.monitor===modelData.name&&!!mango.focusedClient?.title?titleWidget:null,island:islandWidget,tray:prefs.panel.showTray!==false?trayWidget:null,status:prefs.panel.showStatus!==false?statusWidget:null,notes:prefs.panel.showNotes!==false&&!narrow?notesWidget:null})
            Timer { id:hideDelay; interval:PanelLayout.hideDelay(prefs.panel.autoHideDelayMs); repeat:false }
            function hoverChanged(hovered) { if(hovered) hideDelay.stop(); else if(autoHide) hideDelay.restart(); }
            onMenuHereChanged: if(!menuHere && autoHide) hideDelay.restart()
            // A transparent, unblurred surface reserves space or provides the reveal edge.
            PanelWindow {
                screen:panel.screen
                anchors {top:!root.panelBottom;bottom:root.panelBottom;left:true;right:true}
                implicitHeight:panel.autoHide?3:root.panelHeight
                visible:panel.visible
                exclusionMode:panel.autoHide?ExclusionMode.Ignore:ExclusionMode.Auto
                WlrLayershell.layer:panel.autoHide?WlrLayer.Overlay:WlrLayer.Top
                WlrLayershell.namespace:"theme-panel-reserve"
                color:"transparent"
                mask:Region { width:panel.autoHide?panel.screen.width:0; height:panel.autoHide?3:0 }
                HoverHandler { id:edgePointer; onHoveredChanged:panel.hoverChanged(hovered) }
            }
            component Bubble: PanelWindow {
                id:bubble
                required property string zone
                property alias hovered: pointer.hovered
                property alias contentWidth: strip.implicitWidth
                screen:panel.screen
                anchors {top:!root.panelBottom;bottom:root.panelBottom;left:bubble.zone==="left";right:bubble.zone==="right"}
                margins {left:bubble.zone==="left"?panel.inset:0;right:bubble.zone==="right"?panel.inset:0;top:root.panelBottom?0:2;bottom:root.panelBottom?2:0}
                implicitWidth:Math.max(1,Math.ceil(strip.implicitWidth+2*panel.groupPadding))
                implicitHeight:Math.max(1,root.panelHeight-4)
                visible:panel.visible && panel.expanded && strip.implicitWidth>0 && (zone!=="center" || panel.width/2 > implicitWidth/2+Math.max(leftBubble.implicitWidth,rightBubble.implicitWidth)+8)
                exclusionMode:ExclusionMode.Ignore
                WlrLayershell.layer:WlrLayer.Overlay
                WlrLayershell.namespace:"theme-panel-"+zone
                color:"transparent"
                HoverHandler {id:pointer;onHoveredChanged:panel.hoverChanged(hovered)}
                Rectangle {
                    anchors.fill:parent
                    radius:Math.max(0,Math.min(height/2,Number(prefs.panel.radius??16)))
                    color:root.translucentBackground
                    PanelStrip {
                        id:strip
                        anchors.centerIn:parent
                        widgets:root.panelGroups[bubble.zone]
                        components:panel.widgets
                        zone:bubble.zone
                        spacing:Number(prefs.panel.spacing??4)
                        panelWindow:bubble
                    }
                }
            }
            Bubble {id:leftBubble;zone:"left"}
            Bubble {id:centerBubble;zone:"center"}
            Bubble {id:rightBubble;zone:"right"}
            Component {
                id:clockWidget
                BarButton {
                    theme:root.theme
                    label:Qt.formatDateTime(clock.date,String(root.islandSettings.dateFormat??"ddd d MMM  HH:mm"))
                    Accessible.name:qsTr("Date and time, open calendar")
                    selected:root.menu==="calendar"
                    onClicked:root.toggleMenu("calendar",panel.screen)
                }
            }
            Component {
                id:launcherWidget
                BarButton {theme:root.theme;visible:prefs.panel.showLauncher!==false;label:"▦";Accessible.name:qsTr("Applications");selected:root.menu==="apps";onClicked:root.panelAction("launcher","apps",panel.screen)}
            }
            Component {
                id:workspaceWidget
                RowLayout {
                    spacing:3
                    Repeater {
                        model:mango.visibleTags(panel.modelData.name)
                        BarButton {
                            required property var modelData
                            theme:root.theme;pill:true;selected:modelData.is_active??false;occupied:(modelData.client_count??0)>0
                            label:String((prefs.panel.workspaceNames??({}))[String(modelData.index)]??modelData.index)
                            onClicked:root.dispatch("view,"+modelData.index+",0")
                        }
                    }
                }
            }
            Component {
                id:titleWidget
                Item {
                    implicitWidth:Math.min(160,Math.max(40,panel.width*.10))
                    implicitHeight:caption.implicitHeight
                    TapHandler { onTapped: root.panelAction("title","tool-workspace",panel.screen) }
                    Text {id:caption;anchors.fill:parent;text:mango.focusedClient?.monitor===panel.modelData.name?(mango.focusedClient.title??""):"";elide:Text.ElideRight;clip:true;color:root.theme.muted;font.family:root.theme.font;font.pointSize:root.theme.size;textFormat:Text.PlainText;verticalAlignment:Text.AlignVCenter}
                }
            }
            Component {
                id:islandWidget
                ActivityIsland {
                    theme:root.theme;settings:Object.assign({},root.islandSettings,{showClock:!root.panelGroups.left.concat(root.panelGroups.center,root.panelGroups.right).includes("clock") && root.islandSettings.showClock!==false})
                    idleLabel:Qt.formatDateTime(clock.date,String(settings.dateFormat??(panel.width<860?"HH:mm":"ddd d MMM  HH:mm")))
                    availableWidth:Math.max(0,Math.min(panel.width*.20,panel.width/2-centerBubble.implicitWidth/2-220))
                    activities:panel.visible?root.islandActivities(panel.screen):[]
                    visible:availableWidth>=52&&shown.length>0
                    onRequested:action=>root.openIsland(action,panel.screen)
                }
            }
            Component {
                id:trayWidget
                Tray {visible:prefs.panel.showTray!==false;theme:root.theme;menuWindow:parent?.panelWindow ?? rightBubble;showEmptyButton:true;inlineLimit:panel.compact?1:3;emptySelected:root.menu==="tray"&&root.menuScreen===panel.screen;onEmptyClicked:root.toggleMenu("tray",panel.screen)}
            }
            Component {
                id:statusWidget
                PanelStatus {visible:prefs.panel.showStatus!==false;theme:root.theme;system:systemState;compact:panel.compact;onRequested:section=>root.openControls(section,panel.screen)}
            }
            Component {
                id:notesWidget
                BarButton {
                    theme:root.theme;visible:prefs.panel.showNotes!==false&&!panel.narrow
                    label:notificationPreview.quiet?(notices.unread?"DND "+notices.unread:"DND"):notices.unread?"Notes "+notices.unread:"Notes"
                    selected:root.menu==="notes";onClicked:root.panelAction("notes","notes",panel.screen)
                }
            }
        }
    }
    // Separate transparent click-away layer; never blur this full-screen surface.
    PanelWindow {
        screen:root.menuScreen ?? Quickshell.screens[0] ?? null
        visible:root.menu !== ""
        anchors {top:true;bottom:true;left:true;right:true}
        exclusionMode:ExclusionMode.Ignore
        WlrLayershell.layer:WlrLayer.Top
        WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
        WlrLayershell.namespace:"theme-click-away"
        color:"transparent"
        MouseArea {anchors.fill:parent;onClicked:root.menu=""}
    }
    // Recreate the bounded layer surface when its placement changes. Mango
    // need not reposition an already mapped surface with old anchors.
    Variants {
        model: root.popupKey ? [root.popupKey] : []
        PanelWindow {
        id: overlay
        required property string modelData
        readonly property var locationKey: JSON.parse(modelData)
        readonly property string placement: locationKey[1]
        screen: Quickshell.screens.find(s => s.name === locationKey[0]) ?? null
        visible: root.menu !== "" && modelData === root.popupKey && screen !== null
        readonly property bool launcherOpen: root.menu === "apps"
        readonly property bool calendarOpen: root.menu === "calendar"
        readonly property bool centered: placement === "center"
        readonly property bool edgeTop: placement.startsWith("top-")
        readonly property bool edgeBottom: placement.startsWith("bottom-")
        readonly property bool edgeLeft: placement.endsWith("-left")
        readonly property bool edgeRight: placement.endsWith("-right")
        readonly property int popupHeight: Math.max(1, Math.min((screen?.height ?? 800) - root.panelHeight - 12,
            root.menu === "layouts" ? 430 : root.menu === "shortcuts" ? 510 : root.menu === "themes" ? 440 : launcherOpen ? 430 : calendarOpen ? 276 : root.menu === "media" ? 300 : root.menu === "privacy" ? 320 : root.menu === "notes" ? 410
            : root.menu === "controls" ? Math.max(118, Math.min(root.controlSection === "display" ? 660 : 292, (controls.item?.implicitHeight ?? 100) + root.theme.padding * 2 + 34))
            : root.menu === "tools" ? 720 : root.menu === "tray" ? 118 : 180))
        anchors {
            top:overlay.edgeTop
            bottom:overlay.edgeBottom
            left:overlay.edgeLeft
            right:overlay.edgeRight
        }
        margins {
            top:overlay.edgeTop ? root.panelHeight+8 : 0
            bottom:overlay.edgeBottom ? root.panelHeight+8 : 0
            left:overlay.edgeLeft ? 10 : 0
            right:overlay.edgeRight ? 10 : 0
        }
        implicitWidth: minWidth()
        implicitHeight: popupHeight
        function minWidth() {
            const preferred = root.menu === "layouts" ? 760 : root.menu === "shortcuts" ? 620 : root.menu === "themes" ? 720 : launcherOpen ? 620 : calendarOpen ? 344 : root.menu === "media" || root.menu==="privacy" ? 420 : root.menu === "tray" ? 300 : root.menu === "tools" ? 980 : root.menu === "controls" && root.controlSection === "display" ? 780 : 480;
            return Math.max(1, Math.min(preferred, (screen?.width ?? preferred + 20) - 20));
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: "theme-menu"
        color: "transparent"
        function focusMenu() {
            if (!visible) return;
            if (launcherOpen) launcher.item?.focusSearch();
            else if (calendarOpen) calendar.item?.forceActiveFocus();
            else if (root.menu === "layouts") layoutSelector.item?.focusFirst();
            else if (root.menu === "shortcuts") shortcutReference.item?.focusFirst();
            else if (root.menu === "power") powerMenu.item?.focusFirst();
            else if (root.menu === "controls") controls.item?.focusSection();
            else if (root.menu === "notes") notificationList.item?.focusSearch();
            else if (root.menu === "themes") themePicker.item?.focusCurrent();
            else frame.forceActiveFocus();
        }
        Component.onCompleted: {
            if (visible) { root.activePopup = overlay; Qt.callLater(root.focusCurrentMenu); }
        }
        Component.onDestruction: if (root.activePopup === overlay) root.activePopup = null
        onVisibleChanged: {
            if (visible) { root.activePopup = overlay; Qt.callLater(root.focusCurrentMenu); }
            else if (root.activePopup === overlay) root.activePopup = null;
        }
        Rectangle {
            id: frame
            anchors.fill:parent
            color: root.translucentBackground
            border.color: root.theme.muted
            border.width: 1
            radius: Math.max(0,Math.min(28,Number(prefs.panel.popupRadius ?? 14)))
            focus: true
            Keys.onEscapePressed: root.menu = ""
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Math.max(8,Math.min(24,Number(prefs.panel.popupPadding ?? 16)))
                spacing: 12
                RowLayout {
                    visible: !overlay.launcherOpen && !overlay.calendarOpen && root.menu !== "themes"
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: ({ layouts:"Workspace layout", shortcuts:"Shortcut reference", themes:"Themes", controls:root.controlSection==="display"?"Display settings":"Quick settings", notes:"Notifications", power:"Power", tray:"System tray", tools:"Desktop settings", media:"Now playing",privacy:"Privacy activity"})[root.menu] || ""; color: root.theme.accent; font.family: root.theme.font; font.pointSize: root.theme.size + 2 }
                }
                Loader {
                    active: root.menu === "tray"
                    visible: active
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: ColumnLayout {
                        Flickable {
                            Layout.fillWidth: true
                            implicitHeight: popupTray.implicitHeight
                            visible: popupTray.activeItems.length > 0
                            clip: true
                            contentWidth: popupTray.implicitWidth
                            contentHeight: height
                            boundsBehavior: Flickable.StopAtBounds
                            Tray { id: popupTray; theme: root.theme; menuWindow: overlay }
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: popupTray.activeItems.length === 0
                            text: qsTr("No active tray icons. Icons appear when an application publishes one.")
                            wrapMode: Text.WordWrap
                            color: root.theme.muted
                            font.family: root.theme.font
                            font.pointSize: root.theme.size
                        }
                        Item { Layout.fillHeight: true }
                    }
                }
                Loader {
                    id: launcher
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: active
                    active: overlay.launcherOpen
                    onLoaded: Qt.callLater(root.focusCurrentMenu)
                    sourceComponent: Launcher {
                        id: launcherView
                        theme: root.theme
                        applications: root.catalog
                        actions: root.launcherActions
                        clipboardEntries: desktopActivity.clipboardEntries
                        ranking: desktopSession.ranks
                        onSearchRequested: (kind, query, request) => searchProvider.submit(kind, query, request)
                        Process {
                            id: searchProvider
                            property string inFlight: ""
                            property var queued: null
                            function submit(kind, query, request) {
                                if (running) { queued = {kind, query, request}; return; }
                                queued = null;
                                inFlight = request;
                                command = [Quickshell.env("HOME") + "/.local/bin/desktop-tool", "search", kind, query];
                                running = true;
                            }
                            stdout: StdioCollector { id: searchResponse }
                            onExited: {
                                let results = [];
                                try { results = JSON.parse(searchResponse.text).results ?? []; }
                                catch (error) { console.warn("Launcher search: " + error); }
                                launcherView.acceptSearchResults(inFlight, results);
                                const next = queued;
                                queued = null;
                                if (next && next.request === launcherView.externalRequest)
                                    Qt.callLater(() => searchProvider.submit(next.kind, next.query, next.request));
                            }
                        }
                        shortcuts: bindings.entries
                        workspaces: {
                            const tags = mango.tagsByOutput[overlay.screen?.name] ?? [];
                            return tags.map(tag => {
                                const label = qsTr("Workspace %1").arg(tag.index);
                                return {
                                    label, name: label.toLowerCase(), words: label.toLowerCase(),
                                    workspace: tag.index,
                                    detail: tag.is_active ? qsTr("Active") : tag.client_count ? qsTr("Occupied") : qsTr("Empty")
                                };
                            });
                        }
                        FileView {
                            id: bindings
                            path: root.configDir + "/mango/config.conf"
                            watchChanges: true
                            property var entries: []
                            onFileChanged: reload()
                            onLoaded: entries = Shortcuts.readBindings(text())
                        }
                        onChosen: result => {
                            if (result.name && !result.external && !result.copy) {
                                const ranks = Object.assign({}, desktopSession.ranks);
                                ranks[result.name] = {count: (ranks[result.name]?.count ?? 0) + 1, last: Date.now()};
                                desktopSession.ranks = ranks;
                            }
                            if (result.app) root.launch(result.app);
                            else if (typeof result.copy === "string") {
                                Quickshell.clipboardText = result.copy;
                                root.menu = "";
                            } else if (typeof result.clipboardImage === "string") {
                                desktopActivity.copyEntry(result.clipboardImage);
                                root.menu = "";
                            } else if (Number.isInteger(result.workspace) && result.workspace > 0) {
                                root.dispatch("view," + result.workspace + ",0");
                                root.menu = "";
                            } else if (result.action === "controls") root.openControls("audio", root.menuScreen);
                            else if (result.action === "display") root.openControls("display", root.menuScreen);
                            else if (result.action?.startsWith("tool-")) root.openTools(result.action.slice(5));
                            else if (result.external) {
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/desktop-tool", "action", result.external].concat(result.args ?? []));
                                root.menu = "";
                            }
                            else root.toggleMenu(result.action, root.menuScreen);
                        }
                        onDismissed: root.menu = ""
                        onPowerRequested: action => root.runPower(action)
                    }
                }
                Loader {
                    active:root.menu==="privacy";visible:active;Layout.fillWidth:true;Layout.fillHeight:true
                    sourceComponent:PrivacyPage {theme:root.theme;captures:privacy.captures}
                }
                Loader {
                    active:root.menu==="media"
                    visible:active
                    Layout.fillWidth:true;Layout.fillHeight:true
                    sourceComponent:MediaPage {theme:root.theme;compact:true}
                }
                Loader {
                    active: root.menu === "tools"
                    visible: active
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: DesktopTools { theme: root.theme; activity: desktopActivity; preferences: prefs; controller: controllers; page: root.toolPage; onResetRanking: desktopSession.ranks = ({}); onRecordingChanged: root.refreshRecording(); onNavigate: page => root.toolPage = page; onDismiss: root.menu = "" }
                }
                Loader {
                    id: calendar
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: active
                    active: overlay.calendarOpen
                    onLoaded: Qt.callLater(root.focusCurrentMenu)
                    sourceComponent: CalendarPopup { theme: root.theme; today: clock.date }
                }
                Loader {
                    id:themePicker
                    active:root.menu==="themes"
                    visible:active
                    Layout.fillWidth:true;Layout.fillHeight:true
                    sourceComponent:ThemePicker {
                        theme:root.theme
                        onChosen:name=>{root.applyTheme(name);root.menu="";}
                        onEditRequested:root.openTools("theme")
                    }
                }
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: root.menu === "controls"
                    visible: root.menu === "controls"
                    id: controls
                    onLoaded: Qt.callLater(root.focusCurrentMenu)
                    sourceComponent: SystemControls {
                        theme: root.theme
                        displayComponent: Component { DisplaySettings { theme: root.theme } }
                        system: systemState
                        section: root.controlSection
                        onSectionRequested: section => root.controlSection = section
                    }
                }
                BarButton {
                    theme: root.theme
                    visible: root.menu === "notes"
                    label: notificationPreview.quiet ? qsTr("Do Not Disturb on") : qsTr("Do Not Disturb off")
                    selected: notificationPreview.quiet
                    onClicked: { notificationPreferences.quiet = !notificationPreview.quiet; notificationPreferences.overrideActive = true; }
                }
                BarButton { theme: root.theme; visible: root.menu === "notes" && notificationPreferences.overrideActive; label: "Use profile DND"; onClicked: notificationPreferences.overrideActive = false }
                Loader {
                    id: notificationList
                    active: root.menu === "notes"
                    visible: active
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    onLoaded: Qt.callLater(root.focusCurrentMenu)
                    sourceComponent: NotificationList { theme: root.theme; history: notices }
                }
                BarButton {
                    theme: root.theme
                    visible: root.menu === "notes" && notices.entries.length > 0
                    label: "Clear history"
                    onClicked: notices.clear()
                }
                Loader {
                    id:layoutSelector
                    active:root.menu==="layouts";visible:active
                    Layout.fillWidth:true;Layout.fillHeight:true
                    onLoaded:Qt.callLater(root.focusCurrentMenu)
                    sourceComponent:LayoutSelector {
                        id:layoutView
                        theme:root.theme
                        configuredOrder:prefs.data.workspace?.layoutOrder??null
                        onDismissed:root.menu=""
                        onActionRequested:(kind,args)=>{
                            layoutWorker.command=[Quickshell.env("HOME")+"/.local/bin/desktop-tool","action",kind].concat(args);
                            layoutWorker.running=true;
                        }
                        Process {
                            id:layoutWorker
                            stdout:StdioCollector {id:layoutResponse}
                            onExited:(code,status)=>{
                                let result;
                                try {result=JSON.parse(layoutResponse.text);}
                                catch(error){result={error:"Invalid response from layout backend: "+String(error)};}
                                if(code!==0&&!result?.error)result={error:"Layout backend failed (exit "+code+")."};
                                layoutView.complete(result);
                            }
                        }
                    }
                }
                Loader {
                    id:shortcutReference
                    active:root.menu==="shortcuts";visible:active
                    Layout.fillWidth:true;Layout.fillHeight:true
                    onLoaded:Qt.callLater(root.focusCurrentMenu)
                    sourceComponent:ShortcutReference {theme:root.theme}
                }
                Loader {
                    id: powerMenu
                    active: root.menu === "power"
                    visible: active
                    Layout.fillWidth: true
                    onLoaded: Qt.callLater(root.focusCurrentMenu)
                    sourceComponent: PowerActions {
                        theme: root.theme
                        onRequested: action => root.runPower(action)
                    }
                }
                Item { Layout.fillHeight: true; visible: root.menu === "power" }
            }
        }
        Connections {
            target: root
            function onMenuChanged() { Qt.callLater(root.focusCurrentMenu); }
        }
    }
    }
}
