//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "core"
import "components" as UI
import "panel" as Bar
import "notifications" as Notices
import "capture" as Capture
import "settings" as ConfigUI

ShellRoot {
    id: desktop
    property int settingsSection: 0
    property var settingsOutput: null
    readonly property string shellInstance: Date.now().toString()+"-"+Math.random().toString()
    property var resumeNavigation: null
    property bool selectingTheme: themeSelection.running
    function settingsNavigation() { return settingsWindow.active && settingsWindow.item ? settingsWindow.item.navigation() : null }
    function refreshSettings(savedNavigation) {
        if (Quickshell.env("CONFIGS_SHELL_TEST")==="1") return
        const nav=savedNavigation ?? settingsNavigation()
        const args=["python3",appearanceEditor.script,"refresh"]
        if (nav!==null) args.push(JSON.stringify(nav))
        Quickshell.execDetached(args)
    }
    function switchTheme(id) {
        if (selectingTheme || appearanceEditor.processing || appearanceEditor.dirty || behaviorService.dirty) return
        resumeNavigation=settingsNavigation()
        if (themePicker.active) themePicker.active=false
        if (Quickshell.env("CONFIGS_SHELL_TEST")==="1") {
            if (Settings.themeCatalog[id]) {
                committedAppearance=Settings.themeCatalog[id]
                appearanceEditor.switched({theme:id,appearance:committedAppearance,source:{},sha:"test",preset:{id:"minimal",sha:"test",source:{name:"Minimal"}},presets:["minimal"],components:["settings","hover"]})
                if (resumeNavigation && settingsWindow.item) settingsWindow.item.restoreNavigation(resumeNavigation)
                resumeNavigation=null
            }
            return
        }
        themeSelection.command=["python3",appearanceEditor.script,"select",JSON.stringify(id)]
        themeSelection.running=true
    }
    Process {
        id: themeSelection
        stdout: StdioCollector { id: selectionOutput }
        stderr: StdioCollector { id: selectionError }
        onExited: code => {
            let result
            try { result=JSON.parse(selectionOutput.text.trim().split("\n").pop()) } catch(e) { result={error:selectionError.text || "Theme switch failed"} }
            if (code!==0 || result.error) {
                Settings.previewAppearance=desktop.committedAppearance
                appearanceEditor.request("restore-preview")
                Quickshell.execDetached(["notify-send","-a","Settings","Theme switch failed",result.error || "Deployment failed"])
                return
            }
            appearanceEditor.switched(result)
            if (desktop.resumeNavigation && settingsWindow.item) settingsWindow.item.restoreNavigation(desktop.resumeNavigation)
            // The runtime refresh patches the existing shell and retains navigation.
            desktop.refreshSettings(desktop.resumeNavigation)
            desktop.resumeNavigation=null
        }
    }
    function finishSettingsClose(): void {
        if (!settingsWindow.active) return
        appearanceEditor.close()
        behaviorService.close()
        settingsWindow.active = false
    }
    function closeSettings(): bool {
        if (!settingsWindow.active) return true
        if (selectingTheme) return false
        if (!settingsWindow.item || !settingsWindow.item.requestClose()) return false
        finishSettingsClose()
        return true
    }
    function toggleSettings(): void {
        if (settingsWindow.active) { if (themePicker.active) themePicker.item.cancel(); closeSettings(); return }
        if (themePicker.active) themePicker.item.cancel()
        preview.active = false
        for (const p of panels.instances) p.closeOperations("")
        captureService.cancel()
        settingsOutput=(panels.instances.find(p=>p.monitor?.focused) ?? panels.instances[0])?.screen ?? Quickshell.screens[0] ?? null
        const started = Date.now()
        appearanceEditor.open()
        behaviorService.open()
        settingsWindow.active = true
        console.info("Overlay settings activation: " + (Date.now()-started) + " ms")
    }
    // Only code changes require a restart. Runtime settings are patched atomically
    // via IPC after the complete deployment transaction; avoid file-watch reloads.
    Component.onCompleted: Quickshell.watchFiles = false
    property var committedAppearance: Settings.committedAppearance
    property var nativeAppearance: Settings.baseAppearance
    ConfigUI.AppearanceService {
        id: appearanceEditor
        onSaved: appearance => desktop.committedAppearance = appearance
        onLiveApplied: appearance => desktop.nativeAppearance=appearance
        onRefreshRequested: desktop.refreshSettings()
    }
    ConfigUI.DesktopService { id: behaviorService }
    SystemClock { id: wallClock; precision: SystemClock.Minutes }
    Capture.Service { id: captureService }
    Process {
        running: true
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"]
    }
    Variants {
        model: Quickshell.screens
        Capture.CaptureOverlay {
            required property var modelData
            screen: modelData
            capture: captureService
        }
    }
    IpcHandler {
        target: "controls"
        function toggle(): void {
            const panel = panels.instances.find(p => p.monitor?.focused) ?? panels.instances[0]
            if (panel) panel.toggleMedia()
        }
    }
    IpcHandler {
        target: "overview"
        function toggle(): void {
            if (!desktop.closeSettings()) return
            if (themePicker.active) themePicker.item.cancel()
            captureService.cancel()
            const panel = panels.instances.find(p => p.monitor?.focused) ?? panels.instances[0]
            if (panel) panel.toggleOverview()
        }
    }
    IpcHandler {
        target: "notifications"
        function toggle(): void {
            if (!desktop.closeSettings()) return
            if (themePicker.active) themePicker.item.cancel()
            captureService.cancel()
            const panel = panels.instances.find(p => p.monitor?.focused) ?? panels.instances[0]
            if (panel) { panel.closeOperations("notifications"); notificationService.toggleHistory(panel.screen) }
        }
    }
    IpcHandler {
        target: "keys"
        function toggle(): void {
            if (!desktop.closeSettings()) return
            if (themePicker.active) themePicker.item.cancel()
            captureService.cancel()
            const panel = panels.instances.find(p => p.monitor?.focused) ?? panels.instances[0]
            if (panel) panel.toggleKeys()
        }
    }
    IpcHandler {
        target: "session"
        function toggle(): void {
            if (!desktop.closeSettings()) return
            if (themePicker.active) themePicker.item.cancel()
            captureService.cancel()
            const panel = panels.instances.find(p => p.monitor?.focused) ?? panels.instances[0]
            if (panel) panel.togglePower()
        }
    }
    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            if (!desktop.closeSettings()) return
            if (themePicker.active) themePicker.item.cancel()
            captureService.cancel()
            const panel = panels.instances.find(p => p.monitor?.focused) ?? panels.instances[0]
            if (panel) panel.toggleClipboard()
        }
    }
    IpcHandler {
        target: "launcher"
        function toggle(): void {
            if (!desktop.closeSettings()) return
            if (themePicker.active) themePicker.item.cancel()
            captureService.cancel()
            const panel = panels.instances.find(p => p.monitor?.focused) ?? panels.instances[0]
            const started = Date.now()
            if (panel) panel.toggleLauncher()
            if (panel?.launcherOpen) console.info("Overlay launcher activation: " + (Date.now()-started) + " ms")
        }
    }
    IpcHandler {
        target: "capture"
        function record(): void { if (!desktop.closeSettings()) return; for (const p of panels.instances) p.launcherOpen = false; if (themePicker.active) themePicker.item.cancel(); captureService.toggleRecording() }
        function open(): void { if (!desktop.closeSettings()) return; for (const p of panels.instances) p.launcherOpen = false; if (themePicker.active) themePicker.item.cancel(); captureService.open("", "photo", "", 1) }
    }
    IpcHandler {
        target: "appearance"
        function toggle(): void {
            if (!desktop.closeSettings()) return
            if (themePicker.active) { themePicker.item.cancel(); return }
            for (const p of panels.instances) p.closeOperations("")
            captureService.cancel()
            const started = Date.now()
            themePicker.active = true
            console.info("Overlay theme selector activation: " + (Date.now()-started) + " ms")
        }
    }
    IpcHandler {
        target: "settings"
        function toggle(): void { desktop.toggleSettings() }
        function close(): void { desktop.closeSettings() }
        function closeForShortcut(): bool {
            if (!settingsWindow.active) return false
            if (themePicker.active) themePicker.item.cancel()
            desktop.closeSettings()
            return true
        }
        function reopen(navigation: string): void {
            let nav
            try { nav=JSON.parse(navigation) } catch(e) { return }
            if (!settingsWindow.active) desktop.toggleSettings()
            desktop.resumeNavigation=nav
            reopenTimer.restart()
        }
        function testThemePicker(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST")==="1" && settingsWindow.active) themePicker.active=true
        }
        function testSelectTheme(id: string): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST")==="1") desktop.switchTheme(id)
        }
        function testDrafts(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST") !== "1" || !settingsWindow.active) return
            appearanceEditor.change("panel","workspaceAppearance","","numbers","choice")
            behaviorService.fieldEdit("workspaceCount",5)
            appearanceEditor.change("style","padding","",9,"integer","preset")
        }
        function testEditTarget(kind: string): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST")==="1" && settingsWindow.active && settingsWindow.item) settingsWindow.item.testEditTarget(kind)
        }
        function testStepProfile(direction: int): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST")==="1" && settingsWindow.active && settingsWindow.item) settingsWindow.item.stepProfile(direction)
        }
        function testClear(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST")==="1" && settingsWindow.active && settingsWindow.item) settingsWindow.item.clearDrafts()
        }
        function testUnrestrictedColors(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST")!=="1" || !settingsWindow.active) return
            const draft=JSON.parse(JSON.stringify(Settings.appearance))
            for (const k of Object.keys(draft.colors)) draft.colors[k]="#111111"
            delete draft.components.settings
            delete draft.components.island
            draft.style.backgroundOpacity=0.2
            draft.overrides.style=[...(draft.overrides.style ?? []),"backgroundOpacity"]
            draft.overrides.panel=(draft.overrides.panel ?? []).filter(k=>k!=="opacity")
            Settings.previewAppearance=draft
        }
        function testApply(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST")==="1" && settingsWindow.active && settingsWindow.item) settingsWindow.item.applyDrafts()
        }
        function testDiscard(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST") === "1" && settingsWindow.active && settingsWindow.item) settingsWindow.item.discardDrafts()
        }
        function testLiveStyle(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST") !== "1" || !settingsWindow.active) return
            const draft=JSON.parse(JSON.stringify(Settings.appearance))
            draft.style.padding=6
            draft.style.radius=2
            draft.style.borderWidth=2
            draft.style.backgroundOpacity=0.72
            draft.style.terminalFontSize=9
            draft.colors.accent="#123456"
            draft.panel.workspaceAppearance="numbers"
            draft.overrides.style=["padding","radius","borderWidth","backgroundOpacity","terminalFontSize"]
            draft.overrides.panel=[]
            delete draft.components.panel
            delete draft.components.settings
            delete draft.components.island
            delete draft.overrides.components.panel
            delete draft.overrides.components.settings
            delete draft.overrides.components.island
            Settings.previewAppearance=draft
        }
        function stressPreview(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST") !== "1" || !settingsWindow.active) return
            const extreme = JSON.parse(JSON.stringify(Settings.appearance))
            extreme.style.padding = 100
            extreme.components.settings = {style:Object.assign({}, extreme.style, {padding:100, terminalFontSize:72, backgroundOpacity:0.01}), colors:extreme.colors}
            Settings.previewAppearance = extreme
        }
        function cancelPreview(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST") === "1" && settingsWindow.active) appearanceEditor.cancel()
        }
    }
    Timer {
        id: reopenTimer
        interval: 100
        repeat: true
        onTriggered: {
            if (!settingsWindow.active || !settingsWindow.item) return
            settingsWindow.item.restoreNavigation(desktop.resumeNavigation)
            desktop.resumeNavigation=null
            stop()
        }
    }
    LazyLoader {
        id: settingsWindow
        active: false
        UI.LayerSurface {
            id: settingsSurface
            readonly property var recoveryStatus: settingsContent.recoveryStatus
            readonly property var actionStatus: settingsContent.actionStatus
            readonly property color actualBackground: revealBackground.fill
            readonly property real filletSize: revealBackground.filletSize
            readonly property real outlineWidth: revealBackground.outlineWidth
            readonly property real notchMargin: Math.max(0,Settings.panel.notchRadius)
            readonly property color actualText: settingsContent.colors.text
            readonly property real actualOpacity: settingsContent.opacityValue
            readonly property real expansionWidth: reveal.width
            readonly property real expansionHeight: reveal.height
            readonly property bool opened: revealProgress>=0.999
            readonly property var originPanel: panels.instances.find(p=>p.screen===screen)
            // Settings is a fully interactive surface on its first frame.
            readonly property real revealProgress: 1
            anchors.top:true
            mask:Region { item:reveal }
            readonly property bool confirming: settingsContent.confirming
            readonly property int pendingCount: settingsContent.pendingRows.length
            readonly property var pendingLabels: settingsContent.pendingRows.map(row=>row.label)
            function discardDrafts() { settingsContent.discarded() }
            function applyDrafts() { settingsContent.applyAll(false) }
            function clearDrafts() { settingsContent.clearChanges() }
            function stepProfile(direction) { settingsContent.stepProfile(direction) }
            function testEditTarget(kind) { settingsContent.testEditTarget(kind) }
            function requestClose(): bool { return settingsContent.requestClose() }
            function navigation() { return settingsContent.navigation() }
            function restoreNavigation(n) { settingsContent.restoreNavigation(n) }
            visible: !themePicker.active
            dismissOnOutside: !settingsContent.pinned && !desktop.selectingTheme
            regrabAfterDismiss: true
            onOutsideDismissed: desktop.closeSettings()
            screen: Quickshell.screens.includes(desktop.settingsOutput) ? desktop.settingsOutput : (panels.instances.find(p=>p.monitor?.focused) ?? panels.instances[0])?.screen ?? null
            implicitWidth: Math.min(settingsContent.implicitWidth+2*notchMargin, Math.max(1, (screen ? screen.width : 800) - 2 * settingsContent.pad))
            implicitHeight: Math.min(settingsContent.implicitHeight, Math.max(1, (screen ? screen.height : 600) - 2 * settingsContent.pad))
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            Item {
                id:reveal
                anchors.top:parent.top
                anchors.horizontalCenter:parent.horizontalCenter
                width: Math.min(settingsSurface.width,((settingsSurface.originPanel?.settingsAnchorWidth ?? Settings.panel.islandWidth)+2*settingsSurface.notchMargin)*(1-settingsSurface.revealProgress)+settingsSurface.width*settingsSurface.revealProgress)
                height: Math.min(settingsSurface.height,Settings.panel.height*(1-settingsSurface.revealProgress)+settingsSurface.height*settingsSurface.revealProgress)
                clip:true
                UI.IslandBackground {
                    id:revealBackground
                    anchors.fill:parent
                    anchors.leftMargin:settingsSurface.notchMargin
                    anchors.rightMargin:settingsSurface.notchMargin
                    corner:Settings.styleOverride("settings","radius") ? settingsContent.tokens.radius : Settings.styleOverride("island","radius") ? Settings.componentStyle("island").style.radius : Settings.panel.height/2
                    notchRadius:Settings.panel.notchRadius
                    fill:settingsContent.surfaceColor
                    outlineWidth:0
                    Behavior on fill { ColorAnimation { duration:settingsContent.tokens.animationMs } }
                }
            ConfigUI.SettingsView {
                id: settingsContent
                availableWidth: settingsSurface.screen?.width ?? 800
                availableHeight: settingsSurface.screen?.height ?? 600
                width:Math.max(1,settingsSurface.width-2*settingsSurface.notchMargin)
                height:settingsSurface.height
                anchors.top:parent.top
                anchors.horizontalCenter:parent.horizontalCenter
                attached:true
                revealProgress:settingsSurface.revealProgress
                enabled: !desktop.selectingTheme
                editor: appearanceEditor
                desktopEditor: behaviorService
                section: desktop.settingsSection
                onSectionRequested: index => desktop.settingsSection = index
                onDismissed: desktop.closeSettings()
                onDiscarded: desktop.finishSettingsClose()
                onAccepted: (appearance,closeAfter) => {
                    if (closeAfter) {
                        desktop.finishSettingsClose()
                        desktop.refreshSettings()
                    } else {
                        const nav=settingsContent.navigation()
                        behaviorService.open()
                        desktop.refreshSettings(nav)
                    }
                }
                onSelectTheme: id => desktop.switchTheme(id)
            }
            }
        }
    }
    LazyLoader {
        id: themePicker
        active: false
        UI.LayerSurface {
            id: picker
            dismissOnOutside: true
            onOutsideDismissed: cancel()
            screen: Quickshell.screens.length ? Quickshell.screens[0] : null
            implicitWidth: Math.min(screen ? screen.width * 0.85 : 1200, 1200)
            implicitHeight: Math.round(implicitWidth * 0.27)
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            property var themes: Object.keys(Settings.themeCatalog).map(id => ({id:id, name:Settings.themeCatalog[id].name, accent:Settings.themeCatalog[id].colors.accent}))
            property bool ready: false
            function path(id) { return Quickshell.env("HOME") + "/" + Settings.themeCatalog[id].wallpaper }
            function applyPickerAppearance(target) {
                const previous=JSON.parse(JSON.stringify(desktop.nativeAppearance ?? desktop.committedAppearance))
                const footColors=(target.components.foot ?? target).colors
                const priorFoot=(previous.components.foot ?? previous)
                const prompt=target.components.starship ?? {style:target.style,colors:target.colors}
                const priorPrompt=previous.components.starship ?? {style:previous.style,colors:previous.colors}
                const hypr=previous.components.hyprland ?? {style:previous.style,colors:previous.colors}
                const colors=(target.components.hyprland ?? target).colors
                Settings.previewAppearance=target
                if (JSON.stringify(priorFoot.colors)!==JSON.stringify(footColors) || JSON.stringify(priorPrompt)!==JSON.stringify(prompt))
                    Quickshell.execDetached(["python3",Quickshell.env("HOME")+"/configs/linux/appearance/foot-live.py",JSON.stringify(target)])
                if (hypr.colors.accent!==colors.accent || hypr.colors.border!==colors.border)
                    Quickshell.execDetached(["hyprctl","eval",'hl.config({general={col={active_border="rgba('+colors.accent.slice(1)+'ff)",inactive_border="rgba('+colors.border.slice(1)+'ff)"}}})'])
                if (previous.wallpaper!==target.wallpaper)
                    Quickshell.execDetached(["awww","img","--transition-type","none",Quickshell.env("HOME")+"/"+target.wallpaper])
                previous.wallpaper=target.wallpaper
                previous.components.foot={style:priorFoot.style,colors:footColors}
                previous.components.starship=prompt
                previous.components.hyprland={style:hypr.style,colors:Object.assign({},hypr.colors,{accent:colors.accent,border:colors.border})}
                desktop.nativeAppearance=previous
            }
            function applyPreview(id) { applyPickerAppearance(Settings.themeCatalog[id]) }
            function cancel() {
                previewDelay.stop()
                applyPickerAppearance(desktop.committedAppearance)
                desktop.nativeAppearance=desktop.committedAppearance
                themePicker.active=false
            }
            function confirm() {
                previewDelay.stop()
                desktop.switchTheme(themes[carousel.currentIndex].id)
            }
            Timer {
                id: previewDelay
                interval: 40
                onTriggered: picker.applyPreview(picker.themes[carousel.currentIndex].id)
            }
            PathView {
                id: carousel
                anchors.fill: parent
                model: picker.themes
                pathItemCount: 3
                preferredHighlightBegin: 0.5
                preferredHighlightEnd: 0.5
                highlightRangeMode: PathView.StrictlyEnforceRange
                snapMode: PathView.SnapOneItem
                highlightMoveDuration: Motion.duration
                focus: true
                Component.onCompleted: {
                    currentIndex = Math.max(0, picker.themes.findIndex(t => t.id === committedAppearance.theme))
                    forceActiveFocus()
                    picker.ready = true
                }
                onCurrentIndexChanged: if (picker.ready) { Settings.previewAppearance = Settings.themeCatalog[picker.themes[currentIndex].id]; previewDelay.restart() }
                Keys.onLeftPressed: decrementCurrentIndex()
                Keys.onRightPressed: incrementCurrentIndex()
                Keys.onReturnPressed: picker.confirm()
                Keys.onEnterPressed: picker.confirm()
                Keys.onEscapePressed: picker.cancel()
                path: Path {
                    startX: -carousel.width * 0.05
                    startY: carousel.height / 2
                    PathLine { x: carousel.width * 1.05; y: carousel.height / 2 }
                }
                delegate: Item {
                    required property var modelData
                    required property int index
                    width: carousel.width * 0.32
                    height: carousel.height * 0.88
                    scale: PathView.isCurrentItem ? 1.08 : 0.88
                    opacity: PathView.isCurrentItem ? 1 : 0.75
                    Behavior on scale { NumberAnimation { duration: Motion.duration; easing.type: Motion.curve } }
                    Image {
                        anchors.fill: parent
                        source: "file://" + picker.path(modelData.id)
                        fillMode: Image.PreserveAspectCrop
                        // Match the card, not the original wallpaper resolution.
                        sourceSize.width: Math.ceil(carousel.width * 0.32 * 2)
                        asynchronous: true
                    }
                    Row {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: Style.padding
                        spacing: Style.gap
                        Rectangle { width: Style.size; height: width; radius: width / 2; color: modelData.accent }
                        Text { text: modelData.name; color: Theme.ink; style: Text.Outline; styleColor: Theme.colors.background; font.family: Style.family; font.pixelSize: Style.size }
                    }
                    TapHandler { onTapped: { if (carousel.currentIndex === index) picker.confirm(); else carousel.currentIndex = index } }
                }
            }
            UI.Button {
                anchors.left:parent.left; anchors.verticalCenter:parent.verticalCenter
                width:Style.size*3; text:"‹"
                enabled:picker.themes.length>1
                onClicked:{ carousel.decrementCurrentIndex(); carousel.forceActiveFocus() }
            }
            UI.Button {
                anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter
                width:Style.size*3; text:"›"
                enabled:picker.themes.length>1
                onClicked:{ carousel.incrementCurrentIndex(); carousel.forceActiveFocus() }
            }
        }
    }
    Notices.Service { id: notificationService }
    Variants {
        id: panels
        model: Quickshell.screens
        Bar.Panel {
            required property var modelData
            screen: modelData
            clock: wallClock.date
            notices: notificationService
            capture: captureService
            settingsExpansionWidth: settingsWindow.active && settingsWindow.item && settingsWindow.item.visible && settingsWindow.item.screen===modelData ? settingsWindow.item.expansionWidth : 0
            allowOperation: ()=>!desktop.selectingTheme
            testMode: Quickshell.env("CONFIGS_SHELL_TEST") === "1"
        }
    }
    IpcHandler {
        target: "desktop"
        function currentNativeAppearance(): string { return JSON.stringify(desktop.nativeAppearance) }
        function commitRuntime(payload: string): bool {
            let data
            try { data=JSON.parse(payload) } catch(e) { return false }
            if (data.codeRevision !== Settings.codeRevision || !data.appearance || !data.themeCatalog) return false
            const next = JSON.stringify(Settings.appearance)===JSON.stringify(data.appearance) ? Settings.appearance : data.appearance
            if (Settings.committedAppearance!==next) Settings.committedAppearance=next
            desktop.committedAppearance=next
            desktop.nativeAppearance=data.nativeOK===false ? null : data.appearance
            if (Settings.previewAppearance!==null) Settings.previewAppearance=null
            if (JSON.stringify(Settings.themeCatalog)!==JSON.stringify(data.themeCatalog)) Settings.themeCatalog=data.themeCatalog
            for (const key of ["shortcuts","applications","roles","launchArgv","desktop"])
                if (JSON.stringify(Settings[key])!==JSON.stringify(data[key])) Settings[key]=data[key]
            Settings.runtimeRevision=data.revision
            Settings.runtimeNativeRevision=data.nativeRevision
            return true
        }
        function status(): string {
            return JSON.stringify({theme: Theme.name, profile: Settings.profile,
                layout: Commands.keys("layout"), terminal: Commands.argv("terminal"),
                shellInstance: desktop.shellInstance, revision: Settings.runtimeRevision, codeRevision: Settings.codeRevision, nativeRevision: Settings.runtimeNativeRevision, panelCount: panels.instances.length,
                panels: panels.instances.map(p => ({screen: p.screen ? p.screen.name : "", height: p.barHeight, visible: p.visible, workspace: p.activeWorkspace, geometry: p.geometryStatus, connectivity: p.connectivityIds, networkKind: p.networkKind})),
                notificationHistory: notificationService.historyOpen,
                appearancePadding: Settings.appearance.style.padding,
                settingsGeometry: settingsWindow.active && settingsWindow.item ? settingsWindow.item.recoveryStatus : null,
                settingsActions:settingsWindow.active && settingsWindow.item ? settingsWindow.item.actionStatus : null,
                settingsOpacity:settingsWindow.active && settingsWindow.item ? settingsWindow.item.actualOpacity : null,
                settingsColors:settingsWindow.active && settingsWindow.item ? [settingsWindow.item.actualBackground.toString(),settingsWindow.item.actualText.toString()] : null,
                settingsExpansion:settingsWindow.active && settingsWindow.item ? {ready:settingsWindow.item.opened,width:settingsWindow.item.expansionWidth,height:settingsWindow.item.expansionHeight,screenHeight:settingsWindow.item.screen?.height,screen:settingsWindow.item.screen?.name,attachedTop:settingsWindow.item.anchors.top,filletSize:settingsWindow.item.filletSize,outlineWidth:settingsWindow.item.outlineWidth} : null,
                settingsConfirming: settingsWindow.active && settingsWindow.item ? settingsWindow.item.confirming : false,
                settingsSize: settingsWindow.active && settingsWindow.item ? [settingsWindow.item.width,settingsWindow.item.height] : null,
                settingsNavigation: desktop.settingsNavigation(),
                themePicker: themePicker.active,
                settingsPendingLabels: settingsWindow.active && settingsWindow.item ? settingsWindow.item.pendingLabels : [],
                settingsPendingCount: settingsWindow.active && settingsWindow.item ? settingsWindow.item.pendingCount : 0,
                settings: settingsWindow.active, settingsReady: settingsWindow.active && settingsWindow.item !== null,
                preview: preview.active,
                previewReady: preview.active && preview.item !== null})
        }
        function togglePreview(): void { if (!desktop.closeSettings()) return; preview.active = !preview.active }
        function closePreview(): void { preview.active = false }
    }
    LazyLoader {
        id: preview
        active: false
        UI.LayerSurface {
            id: window
            dismissOnOutside: true
            onOutsideDismissed: preview.active = false
            // The preview is a bounded surface on one screen, not an overlay over all outputs.
            screen: Quickshell.screens.length ? Quickshell.screens[0] : null
            implicitWidth: Math.min(content.implicitWidth, Math.max(1, (screen ? screen.width : 440) - 32))
            implicitHeight: Math.min(content.implicitHeight, Math.max(1, (screen ? screen.height : 720) - 32))
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            UI.Preview {
                id: content
                anchors.fill: parent
                wallpaper: "file://" + Quickshell.env("HOME") + "/" + Settings.appearance.wallpaper
                onDismissed: preview.active = false
                Shortcut { sequence: "Escape"; onActivated: preview.active = false }
            }
        }
    }
}
