// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   A P P E A R A N C E   S E C T I O N                                    │
// │   appearance · palette, windows, fonts and motion                        │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Io

import "../theme"
import "../services"
import "../components"

// The wallpaper and its palette, the terminal, type and the shell's motion.
// What Hyprland does to windows is `WindowsSection`.
SettingsSection {
    id: root

    // The visible part; set by `SettingsPanel`.
    property string tab: ""

    signal panelRequested(string panel)

    Component.onCompleted: FontService.load()

    // The names `theme_manager.py` takes in `themeTargets`.
    readonly property var themeApplications: [
        { id: "terminal", label: "Foot" }, { id: "zed", label: "Zed" }, { id: "greeting", label: Tr.t("Terminal greeting") },
        { id: "btop", label: "btop" }, { id: "cava", label: "cava" },
        { id: "yazi", label: "yazi" }, { id: "nvim", label: "Neovim" },
        { id: "imv", label: "imv" }, { id: "gtk", label: "GTK" },
        { id: "qt", label: Tr.t("Qt and KDE") }, { id: "vesktop", label: "Vesktop" },
        { id: "spotify", label: "Spotify" }, { id: "vscodium", label: "VSCodium" },
        { id: "zen", label: "Zen" }, { id: "nautilus", label: "Nautilus" }
    ]

    function themeTargetOn(id: string): bool {
        const targets = SettingsService.themeTargets
        return SettingsService.shapeOf(targets) !== "list" || targets.indexOf(id) >= 0
    }

    // Null stays for "all", so a program added later is on by default.
    function setThemeTarget(id: string, on: bool): void {
        const kept = root.themeApplications.map(app => app.id)
            .filter(name => name === id ? on : root.themeTargetOn(name))
        SettingsService.set("themeTargets", kept.length === root.themeApplications.length ? null : kept)
    }

    property var draft: null
    property string scope: "theme"
    property string editError: ""
    property var previewProfile: null
    property bool previewQueued: false
    function beginEdit() {
        const p = ThemeService.personalProfile
        draft = p ? JSON.parse(JSON.stringify(p.edits)) : null
        editError = ""
        previewProfile = p
    }
    function scopeKey() {
        return scope === "preset" ? "preset:" + ThemeService.personalProfile.preset : "theme:" + ThemeService.activeId
    }
    function changeColor(key, value) {
        if (!draft || !/^#[0-9a-fA-F]{6}$/.test(value)) return
        const next = JSON.parse(JSON.stringify(draft))
        const id = scopeKey()
        next[id] = next[id] || {}
        next[id].colors = next[id].colors || {}
        next[id].colors[key] = value
        draft = next
        preview()
    }
    function changeStyle(key, value) {
        if (!draft) return
        const next = JSON.parse(JSON.stringify(draft))
        const id = scopeKey()
        next[id] = next[id] || {}
        next[id].style = next[id].style || {}
        next[id].style[key] = value
        draft = next
        preview()
    }
    function resetStyle(key) {
        const next = JSON.parse(JSON.stringify(draft))
        const id = scopeKey()
        next[id] = next[id] || {}
        next[id].style = next[id].style || {}
        next[id].style[key] = null
        draft = next
        preview()
    }
    function resetColor(key) {
        const next = JSON.parse(JSON.stringify(draft))
        const id = scopeKey()
        next[id] = next[id] || {}
        next[id].colors = next[id].colors || {}
        next[id].colors[key] = null
        draft = next
        preview()
    }
    function preview() {
        if (!draft) return
        if (previewProcess.running) { previewQueued = true; return }
        previewProcess.command = [ThemeService.script, "preview-personal-profile", ThemeService.activeId, JSON.stringify(draft)]
        previewProcess.running = true
    }
    Process {
        id: previewProcess
        onExited: code => {
            if (code !== 0) root.editError = "Invalid appearance value"
            if (root.previewQueued) { root.previewQueued = false; root.preview() }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const p = ThemeService.parseJson(text, "preview")
                if (root.draft && p && p.id === ThemeService.activeId) {
                    root.previewProfile = p
                    Theme.profileStyle = p.style
                    Theme.apply(p.colors, p.name)
                }
            }
        }
    }
    Process {
        id: saveProcess
        onExited: code => {
            if (code === 0) {
                root.draft = null
                ThemeService.loadPersonalProfile(ThemeService.activeId)
            } else root.editError = "Could not save profile"
        }
    }
    Connections {
        target: ThemeService
        function onActiveIdChanged() { root.draft = null; root.previewProfile = null; root.previewQueued = false }
    }
    Component.onDestruction: {
        if (draft && ThemeService.personalProfile) {
            Theme.profileStyle = ThemeService.personalProfile.style
            Theme.apply(ThemeService.personalProfile.colors, ThemeService.personalProfile.name)
        }
    }

    // ── WALLPAPER ───────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "wallpaper"

        // Theme and wallpaper are chosen in the island's appearance panel;
        // this row only opens it.
        SettingGroup {
            title: Tr.t("Theme")
            note: Tr.t("Choose a fixed palette independently of the wallpaper, or use Adaptive to derive colours from it.")
            hint: Tr.t("Changing a fixed palette keeps the last selected wallpaper.")

            SettingRow {
                label: Tr.t("Theme and wallpaper")
                reading: Tr.t(Theme.activeName)

                PillButton {
                    text: Tr.t("Open")
                    icon: "󰏘"
                    active: true
                    implicitWidth: 92
                    implicitHeight: 30
                    onClicked: root.panelRequested("appearance")
                }
            }
        }

        SettingGroup {
            title: Tr.t("Personal themes")
            note: Tr.t("Select a personal theme with its matching wallpaper.")

            Repeater {
                model: ThemeService.availableThemes.filter(theme =>
                    ["f40", "iss", "pantheon", "adaptive"].indexOf(theme.id) >= 0)

                SettingRow {
                    id: personalThemeRow
                    required property var modelData
                    label: personalThemeRow.modelData.name

                    PillButton {
                        text: ThemeService.activeId === personalThemeRow.modelData.id
                            ? Tr.t("Selected") : Tr.t("Select")
                        active: ThemeService.activeId === personalThemeRow.modelData.id
                        implicitWidth: 92
                        implicitHeight: 30
                        onClicked: {
                            ThemeService.setTheme(personalThemeRow.modelData.id)
                            const entry = WallpaperService.collection.find(item => item.path.endsWith("/" + personalThemeRow.modelData.id + ".webp"))
                            if (entry) WallpaperService.apply(entry.path)
                        }
                    }
                }
            }
        }

        SettingGroup {
            title: "Edit personal theme"
            enabled: !saveProcess.running
            visible: ThemeService.personalProfile !== null
            PillButton {
                text: "Edit appearance"
                visible: root.draft === null
                onClicked: root.beginEdit()
            }
            Controls.ComboBox {
                visible: root.draft !== null
                model: ["theme", "preset"]
                onActivated: root.scope = currentText
            }
            Repeater {
                model: root.draft && ThemeService.personalProfile ? Object.keys(ThemeService.personalProfile.colors).sort() : []
                SettingRow {
                    required property string modelData
                    label: modelData
                    Controls.TextField {
                        text: {
                            const entry = root.draft && root.draft[root.scopeKey()]
                            const p = root.previewProfile || ThemeService.personalProfile
                            return root.scope === "preset" ? p.presetColors[modelData] : p.colors[modelData]
                        }
                        onEditingFinished: root.changeColor(modelData, text)
                    }
                    PillButton {
                        text: "Reset"
                        onClicked: root.resetColor(modelData)
                    }
                }
            }
            Repeater {
                model: root.draft ? ["radius", "padding", "windowRadius", "borderWidth", "gapInner", "gapOuter", "blurSize", "blurPasses", "animationMs", "cursorSize", "terminalFontSize", "promptGradientStep"] : []
                SettingRow {
                    required property string modelData
                    label: modelData
                    Controls.SpinBox {
                        from: ({blurSize:1, blurPasses:1, cursorSize:1, terminalFontSize:6})[modelData] || 0
                        to: ({promptGradientStep:33, borderWidth:20, blurPasses:10, animationMs:5000, cursorSize:128, terminalFontSize:72})[modelData] || 100
                        value: (root.scope === "preset" ? (root.previewProfile || ThemeService.personalProfile).presetStyle : (root.previewProfile || ThemeService.personalProfile).style)[modelData]
                        onValueModified: root.changeStyle(modelData, value)
                    }
                    PillButton {
                        text: "Reset"
                        onClicked: root.resetStyle(modelData)
                    }
                }
            }
            Repeater {
                model: root.draft ? ["backgroundOpacity", "windowOpacity", "inactiveWindowOpacity"] : []
                SettingRow {
                    required property string modelData
                    label: modelData
                    Controls.SpinBox {
                        from: 1
                        to: 100
                        value: Math.round((root.scope === "preset" ? root.previewProfile.presetStyle : root.previewProfile.style)[modelData] * 100)
                        onValueModified: root.changeStyle(modelData, value / 100)
                    }
                    PillButton { text: "Reset"; onClicked: root.resetStyle(modelData) }
                }
            }
            Repeater {
                model: root.draft ? ["blurEnabled", "shadowEnabled", "refractionEnabled"] : []
                SettingRow {
                    required property string modelData
                    label: modelData
                    Controls.CheckBox {
                        checked: (root.scope === "preset" ? root.previewProfile.presetStyle : root.previewProfile.style)[modelData]
                        onToggled: root.changeStyle(modelData, checked)
                    }
                    PillButton { text: "Reset"; onClicked: root.resetStyle(modelData) }
                }
            }
            SettingRow {
                visible: root.draft !== null
                label: "Prompt gradient"
                Controls.ComboBox {
                    model: ["foreground", "background", "light", "dark"]
                    currentIndex: ThemeService.personalProfile ? model.indexOf((root.previewProfile || ThemeService.personalProfile).style.promptGradient) : 0
                    onActivated: root.changeStyle("promptGradient", currentText)
                }
                PillButton {
                    text: "Reset"
                    onClicked: root.resetStyle("promptGradient")
                }
            }
            RowLayout {
                visible: root.draft !== null
                PillButton {
                    text: root.scope === "theme" ? "Reset theme overrides" : "Reset preset overrides"
                    onClicked: {
                        const next = JSON.parse(JSON.stringify(root.draft))
                        const source = root.scope === "theme" ? ThemeService.personalProfile.sourceTheme : ThemeService.personalProfile.sourcePreset
                        const id = root.scopeKey()
                        next[id] = {colors: {}, style: {}}
                        for (const group of ["colors", "style"]) {
                            for (const key of Object.keys(source[group] || {})) next[id][group][key] = null
                        }
                        root.draft = next
                        root.preview()
                    }
                }
                PillButton {
                    text: "Clear"
                    onClicked: {
                        root.draft = null
                        root.previewQueued = false
                        Theme.profileStyle = ThemeService.personalProfile.style
                        Theme.apply(ThemeService.personalProfile.colors, ThemeService.personalProfile.name)
                        ThemeService.loadPersonalProfile(ThemeService.activeId)
                    }
                }
                PillButton {
                    text: "Apply"
                    enabled: !saveProcess.running && !previewProcess.running && !root.previewQueued
                    onClicked: {
                        saveProcess.command = [ThemeService.script, "save-personal-profile", ThemeService.activeId, JSON.stringify(root.draft)]
                        saveProcess.running = true
                    }
                }
            }
            Text { text: root.editError; color: Theme.red; visible: text !== "" }
        }

        // Each tile loops its awww transition in miniature.
        SettingGroup {
            title: Tr.t("Transition")
            note: Tr.t("How the next wallpaper arrives over the last one.")
            hint: Tr.t("Random picks one of the effects above each time a wallpaper is applied.")

            SettingTiles {
                label: Tr.t("Effect")

                Repeater {
                    model: WallpaperService.transitions

                    PreviewTile {
                        id: transitionTile

                        required property var modelData

                        stageHeight: 52
                        caption: Tr.t(transitionTile.modelData.label)
                        selected: SettingsService.wallpaperTransition === transitionTile.modelData.id
                        onPicked: SettingsService.set("wallpaperTransition", transitionTile.modelData.id)

                        WallpaperTransitionPreview {
                            anchors.centerIn: parent
                            effect: transitionTile.modelData.id
                        }
                    }
                }
            }
        }

        // What `theme_manager.py` writes when the palette changes. Left on,
        // each program gets a theme file in its own config folder.
        SettingGroup {
            title: Tr.t("Applications")
            note: Tr.t("The programs the palette is written to.")
            hint: Tr.t("Each program on this list gets a theme file in its own config folder when the palette changes. Turn one off to leave its files alone.")

            Repeater {
                model: root.themeApplications

                SettingRow {
                    id: applicationRow

                    required property var modelData

                    label: applicationRow.modelData.label

                    ToggleSwitch {
                        checked: root.themeTargetOn(applicationRow.modelData.id)
                        onToggled: checked => root.setThemeTarget(applicationRow.modelData.id, checked)
                    }
                }
            }
        }
    }

    // ── TERMINAL ────────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "terminal"

        SettingGroup {
            title: Tr.t("Look")
            note: Tr.t("What kitty's window is made of.")
            hint: Tr.t("Classic is solid black, Glass the accent-tinted ground over a blur of the wallpaper, and Liquid a clear frosted pane. Its typeface is the monospace one, under Type.")

            GroundRow {
                key: "terminalGround"
            }
        }

        // The tiles play the generated greeting scenes in the current palette.
        SettingGroup {
            title: Tr.t("Greeting")
            note: Tr.t("The animation shown beside fastfetch when you run fa.")
            hint: Tr.t("Four pixel-art scenes, redrawn in the current palette whenever it changes. Random picks a new one on every run, and fa with a scene name (fa koi) plays that one.")

            SettingTiles {
                label: Tr.t("Scene")

                Repeater {
                    model: ThemeService.greetings

                    PreviewTile {
                        id: greetingTile

                        required property var modelData

                        stageHeight: 124
                        caption: Tr.t(greetingTile.modelData.label)
                        selected: SettingsService.greeting === greetingTile.modelData.id
                        onPicked: SettingsService.set("greeting", greetingTile.modelData.id)

                        GreetingPreview {
                            anchors.centerIn: parent
                            scene: greetingTile.modelData.id
                            version: ThemeService.greetingStamp
                        }
                    }
                }
            }
        }
    }

    // ── TYPE ────────────────────────────────────────────────────────────────
    //
    // Families come from fontconfig: Qt silently substitutes a family that is
    // not installed, so a typed name could look applied when it is not.

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "type"

        SettingGroup {
            title: Tr.t("Interface")
            note: Tr.t("Everything Quickshell draws.")

            SettingBlock {
                padding: 6

                FontPicker {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 132
                    families: FontService.sans
                    current: SettingsService.fontFamily
                    sample: Tr.t("The quick brown fox 0123")
                    onPicked: family => SettingsService.set("fontFamily", family)
                }
            }
        }

        SettingGroup {
            title: Tr.t("Monospace")
            note: Tr.t("The bar's glyphs and readings, and the terminal.")
            hint: Tr.t("kitty is given the same family, so the terminal and the shell always match. It must be a Nerd Font, or the bar's icons show as empty boxes.")

            SettingBlock {
                padding: 6

                FontPicker {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 132
                    families: FontService.mono
                    current: SettingsService.fontMono
                    sample: "il1 O0 {} => 0123"
                    warning: Tr.t("Icons need a Nerd Font patched family.")
                    onPicked: family => SettingsService.set("fontMono", family)
                }
            }
        }
    }

    // ── MOTION ──────────────────────────────────────────────────────────────
    //
    // The shell's own pace; the windows' animation is Hyprland's, on the
    // Windows page, and neither can use the other's curves.

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "motion"

        SettingGroup {
            title: Tr.t("Game mode")
            note: Tr.t("Everything still, for a game or a slow machine.")
            hint: Tr.t("Stops the shell's animations and the spectrum, makes the island and the dock solid without shadows, and turns off Hyprland's animations, blur, shadow and glass. The settings below are kept and come back when it is turned off.")

            SettingRow {
                label: Tr.t("Game mode")
                reading: ShortcutService.current("Shell · Turn game mode on or off")

                ToggleSwitch {
                    checked: SettingsService.gameMode
                    onToggled: checked => SettingsService.set("gameMode", checked)
                }
            }
        }

        SettingGroup {
            title: Tr.t("The shell")
            note: Tr.t("The island, its panels, the chips — everything Qt draws.")

            // Named only when no preset matches, since the chosen tile
            // already says which it is.
            SettingTiles {
                label: Tr.t("Pace")
                reading: Theme.motionPresets.some(
                    row => row.scale === SettingsService.motionScale
                        && row.curve === SettingsService.motionCurve) ? "" : Tr.t("Custom")

                Repeater {
                    model: Theme.motionPresets

                    PreviewTile {
                        id: shellTile

                        required property var modelData

                        stageHeight: 52
                        caption: Tr.t(shellTile.modelData.label)
                        selected: SettingsService.motionScale === shellTile.modelData.scale
                            && SettingsService.motionCurve === shellTile.modelData.curve
                        onPicked: {
                            SettingsService.set("motionScale", shellTile.modelData.scale)
                            SettingsService.set("motionCurve", shellTile.modelData.curve)
                        }

                        IslandMotionPreview {
                            anchors.centerIn: parent
                            preset: shellTile.modelData
                        }
                    }
                }
            }
        }
    }
}
