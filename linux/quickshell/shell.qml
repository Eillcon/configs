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
    function finishSettingsClose(): void {
        if (!settingsWindow.active) return
        appearanceEditor.close()
        behaviorService.close()
        settingsWindow.active = false
    }
    function closeSettings(): bool {
        if (!settingsWindow.active) return true
        if (!settingsWindow.item || !settingsWindow.item.requestClose()) return false
        finishSettingsClose()
        return true
    }
    function toggleSettings(): void {
        if (settingsWindow.active) { closeSettings(); return }
        if (themePicker.active) themePicker.item.cancel()
        preview.active = false
        for (const p of panels.instances) p.closeOperations("")
        captureService.cancel()
        appearanceEditor.open()
        behaviorService.open()
        settingsWindow.active = true
    }
    // Deploy the complete configuration transaction first, then restart on
    // a changed revision. Avoid watching individual files mid-transaction.
    Component.onCompleted: Quickshell.watchFiles = false
    property var committedAppearance: Settings.baseAppearance
    ConfigUI.AppearanceService {
        id: appearanceEditor
        onSaved: appearance => desktop.committedAppearance = appearance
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
            if (panel) panel.toggleLauncher()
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
            themePicker.active = true
        }
    }
    IpcHandler {
        target: "settings"
        function toggle(): void { desktop.toggleSettings() }
        function close(): void { desktop.closeSettings() }
        function testDrafts(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST") !== "1" || !settingsWindow.active) return
            appearanceEditor.change("panel","workspaceAppearance","","numbers","choice")
            behaviorService.fieldEdit("workspaceCount",5)
        }
        function testDiscard(): void {
            if (Quickshell.env("CONFIGS_SHELL_TEST") === "1" && settingsWindow.active && settingsWindow.item) settingsWindow.item.discardDrafts()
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
    LazyLoader {
        id: settingsWindow
        active: false
        UI.LayerSurface {
            id: settingsSurface
            readonly property var recoveryStatus: settingsContent.recoveryStatus
            readonly property bool confirming: settingsContent.confirming
            readonly property int pendingCount: settingsContent.pendingRows.length
            function discardDrafts() { settingsContent.discarded() }
            function requestClose(): bool { return settingsContent.requestClose() }
            regrabAfterDismiss: settingsContent.confirming
            dismissOnOutside: Quickshell.env("CONFIGS_SHELL_TEST") !== "1"
            onOutsideDismissed: desktop.closeSettings()
            screen: (panels.instances.find(p => p.monitor?.focused) ?? panels.instances[0])?.screen ?? null
            implicitWidth: Math.min(settingsContent.implicitWidth, Math.max(1, (screen ? screen.width : 800) - 2 * settingsContent.pad))
            implicitHeight: Math.min(settingsContent.implicitHeight, Math.max(1, (screen ? screen.height : 600) - 2 * settingsContent.pad))
            WlrLayershell.keyboardFocus: Quickshell.env("CONFIGS_SHELL_TEST") === "1" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            ConfigUI.SettingsView {
                id: settingsContent
                availableWidth: settingsSurface.screen?.width ?? 800
                availableHeight: settingsSurface.screen?.height ?? 600
                anchors.fill: parent
                editor: appearanceEditor
                desktopEditor: behaviorService
                section: desktop.settingsSection
                onSectionRequested: index => desktop.settingsSection = index
                onDismissed: desktop.closeSettings()
                onDiscarded: desktop.finishSettingsClose()
                onAccepted: appearance => {
                    desktop.finishSettingsClose()
                    Quickshell.execDetached(["python3", appearanceEditor.script, "refresh"])
                }
                onThemeRequested: {
                    if (!desktop.closeSettings()) return
                    themePicker.active = true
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
            function updateTerminalColors() {
                const a = Settings.componentStyle("foot").colors
                Quickshell.execDetached(["python3", Quickshell.env("HOME") + "/configs/linux/appearance/foot-live.py", JSON.stringify(a)])
            }
            function applyPreview(id) {
                Settings.previewAppearance = Settings.themeCatalog[id]
                updateTerminalColors()
                const a = Settings.componentStyle("hyprland").colors
                Quickshell.execDetached(["hyprctl", "eval", 'hl.config({general={col={active_border="rgba(' + a.accent.slice(1) + 'ff)",inactive_border="rgba(' + a.border.slice(1) + 'ff)"}}})'])
                Quickshell.execDetached(["awww", "img", "--transition-type", "none", picker.path(id)])
            }
            function cancel() {
                previewDelay.stop()
                Settings.previewAppearance = committedAppearance
                updateTerminalColors()
                const a = Settings.componentStyle("hyprland").colors
                Quickshell.execDetached(["hyprctl", "eval", 'hl.config({general={col={active_border="rgba(' + a.accent.slice(1) + 'ff)",inactive_border="rgba(' + a.border.slice(1) + 'ff)"}}})'])
                Quickshell.execDetached(["awww", "img", "--transition-type", "none", Quickshell.env("HOME") + "/" + Settings.appearance.wallpaper])
                themePicker.active = false
            }
            function confirm() {
                previewDelay.stop()
                const previousIconTheme = committedAppearance.style.iconTheme
                applyPreview(themes[carousel.currentIndex].id)
                committedAppearance = Settings.previewAppearance
                const args = ["bash", Quickshell.env("HOME") + "/configs/linux/sync.sh", "--home", "--apply"]
                if (previousIconTheme === committedAppearance.style.iconTheme) args.push("--no-live-refresh")
                args.push("--theme", themes[carousel.currentIndex].id, "--palette", "fixed", "--wallpaper", "default")
                Quickshell.execDetached(args)
                themePicker.active = false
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
                    Image { anchors.fill: parent; source: "file://" + picker.path(modelData.id); fillMode: Image.PreserveAspectCrop }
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
            allowOperation: ()=>desktop.closeSettings()
            onOperationOpened: desktop.closeSettings()
            testMode: Quickshell.env("CONFIGS_SHELL_TEST") === "1"
        }
    }
    IpcHandler {
        target: "desktop"
        function status(): string {
            return JSON.stringify({theme: Theme.name, profile: Settings.profile,
                layout: Commands.keys("layout"), terminal: Commands.argv("terminal"),
                revision: Settings.revision, panelCount: panels.instances.length,
                panels: panels.instances.map(p => ({screen: p.screen ? p.screen.name : "", height: p.barHeight, visible: p.visible, workspace: p.activeWorkspace, geometry: p.geometryStatus, connectivity: p.connectivityIds, networkKind: p.networkKind})),
                notificationHistory: notificationService.historyOpen,
                appearancePadding: Settings.appearance.style.padding,
                settingsGeometry: settingsWindow.active && settingsWindow.item ? settingsWindow.item.recoveryStatus : null,
                settingsConfirming: settingsWindow.active && settingsWindow.item ? settingsWindow.item.confirming : false,
                settingsSize: settingsWindow.active && settingsWindow.item ? [settingsWindow.item.width,settingsWindow.item.height] : null,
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
