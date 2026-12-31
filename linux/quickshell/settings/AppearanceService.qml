import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "SettingsSafety.js" as Safety

Item {
    id: root
    visible: false
    property bool opened: false
    property bool reopenPending: false
    property var snapshot: null
    property var changes: ({})
    property string selectedThemeId: ""
    readonly property var selectedTheme: snapshot?.themeProfiles?.[selectedThemeId] ?? (snapshot ? {id:snapshot.theme,source:snapshot.source,sha:snapshot.sha,appearance:snapshot.appearance} : null)
    property var themePreview: null
    function chooseTheme(id) {
        if (!id || selectedTheme?.id===id) return true
        if (Object.values(changes).some(e=>e.target!=="preset")) { error="Apply or cancel the current theme edits first."; return false }
        if (!snapshot?.themeProfiles?.[id] && snapshot?.theme!==id) return false
        selectedThemeId=id
        themePreview=null
        return true
    }
    property string selectedPresetId: ""
    readonly property var selectedPreset: snapshot?.presetProfiles?.[selectedPresetId] ?? snapshot?.preset
    property var presetPreview: null
    function choosePreset(id) {
        if (!id || selectedPreset?.id===id) return true
        if (Object.values(changes).some(e=>e.target==="preset")) { error="Apply or cancel the current preset edits first."; return false }
        if (!snapshot?.presetProfiles?.[id] && snapshot?.preset?.id!==id) return false
        selectedPresetId=id
        presetPreview=null
        return true
    }
    property string error: ""
    property string message: ""
    property string action: ""
    property double readStarted: 0
    property bool busy: worker.running && action !== "live-preview"
    readonly property bool processing: worker.running
    property bool livePreviewed: false
    property bool catalogBlocked: false
    function pausePreview() { previewTimer.stop() }
    function resumePreview() { if (dirty && validDraft) { previewFailed=true; previewTimer.restart() } }
    property var lastResponse: null
    readonly property bool dirty: Object.keys(changes).length > 0
    readonly property bool validDraft: Object.values(changes).every(e => {
        if (e.group === "variant") return e.value === null
        const spec = Settings.settingsMetadata[e.group]?.find(s => s.key === e.key)
        return !!spec && Safety.validValue(spec, e.value)
    })
    property var originalAppearance: null
    property var resolvedPreview: null
    property bool previewFailed: false
    signal saved(var appearance)
    signal liveApplied(var appearance)
    signal refreshRequested()
    signal catalogManaged(var change)
    readonly property string script: Quickshell.env("HOME") + "/configs/linux/appearance/editor.py"
    readonly property bool testMode: Quickshell.env("CONFIGS_SHELL_TEST") === "1"

    function draftRequest() {
        const pack = e => {
            const v = e.value !== null && ["integer","decimal","number"].includes(e.kind) ? Number(e.value) : e.value
            return {group:e.group, key:e.key, component:e.component, value:v}
        }
        const entries = Object.values(changes)
        const request = {activeTheme:snapshot.theme,theme:selectedTheme.id, sha:selectedTheme.sha, changes:entries.filter(e=>e.target!=="preset").map(pack)}
        const presetChanges = entries.filter(e=>e.target==="preset")
        if (presetChanges.length) request.preset={id:selectedPreset.id,sha:selectedPreset.sha,changes:presetChanges.map(pack)}
        return request
    }
    function targetLabel(target) {
        return target==="preset" ? "Preset: "+(selectedPreset?.source?.name ?? selectedPreset?.id ?? "") :
            "Theme: "+(selectedTheme?.appearance?.name ?? "Active theme")
    }
    function before(e) {
        if (e.target==="preset") {
            const source=selectedPreset?.source
            const resolved=selectedPreset?.appearance
            return e.group==="wallpaper" ? source?.wallpaper : (e.component ? resolved?.components?.[e.component] ?? resolved : resolved)?.[e.group]?.[e.key]
        }
        const a = selectedTheme?.appearance ?? originalAppearance
        if (!a) return ""
        if (e.group === "variant") return a.components[e.component]?.variant
        if (e.group === "wallpaper") return a.wallpaperId
        if (e.group === "preset") return selectedTheme?.source?.preset ?? "minimal"
        return (e.component ? a.components[e.component] ?? a : a)[e.group]?.[e.key]
    }
    function open() {
        opened = true
        if (processing) { reopenPending = true; return }
        reopenPending = false
        changes = ({})
        snapshot = null
        selectedThemeId=""
        selectedPresetId=""
        originalAppearance = Settings.appearance
        resolvedPreview = null
        themePreview = null
        presetPreview = null
        error = ""; message = ""; livePreviewed = false; previewFailed = false
        if (testMode) {
            const themes={}
            for (const id of Object.keys(Settings.themeCatalog))
                themes[id]={id:id,source:{name:Settings.themeCatalog[id].name,preset:"minimal"},sha:"test",appearance:Settings.themeCatalog[id]}
            const minimal={id:"minimal",sha:"test",source:{name:"Minimal"},appearance:Object.assign({},Settings.appearance,{name:"Minimal"})}
            const alternate={id:"test-preset",sha:"test",source:{name:"Test preset"},appearance:Object.assign({},Settings.appearance,{name:"Test preset"})}
            snapshot = {theme: Settings.appearance.theme, sha:"test", source:{},
                appearance: Settings.appearance, themeProfiles:themes, presets:["minimal","test-preset"], preset:minimal,
                presetProfiles:{"minimal":minimal,"test-preset":alternate}, components:["settings","hover"]}
            return
        }
        request("read")
    }
    function restore() {
        previewTimer.stop()
        if (originalAppearance !== null) Settings.previewAppearance = originalAppearance
        const previous=previewFailed ? null : resolvedPreview ?? originalAppearance
        resolvedPreview = null
        themePreview = null
        presetPreview = null
        if (livePreviewed && !testMode) {
            livePreviewed = false
            request("restore-preview",previous)
        }
    }
    function close() {
        opened = false
        reopenPending = false
        changes = ({})
        restore()
    }
    function accept(appearance, updatedSnapshot) {
        previewTimer.stop()
        if (updatedSnapshot) snapshot=Object.assign({},updatedSnapshot,{options:snapshot?.options ?? {}})
        error=""; message=""
        if (appearance) {
            originalAppearance = appearance
            Settings.previewAppearance = appearance
            saved(appearance)
        }
        changes = ({})
        themePreview = null
        presetPreview = null
        livePreviewed = false
    }
    function change(group, key, component, value, kind, target) {
        target = target || "theme"
        const id = target + "/" + component + "/" + group + "/" + key
        const next = Object.assign({}, changes)
        next[id] = {target:target, group:group, key:key, component:component, value:value, kind:kind || ""}
        changes = next
        error = ""; message = ""
        previewTimer.restart()
    }
    readonly property var themeResetDraft: selectedTheme ? Safety.resetThemeChanges(selectedTheme.source, changes) : changes
    readonly property bool canResetTheme: Object.values(changes).some(e => e.target === "theme" && e.group !== "preset" && e.value !== null) ||
        Object.entries(themeResetDraft).some(([id,e]) => e.target === "theme" && e.group !== "preset" && e.value === null && changes[id]?.value !== null)
    function resetTheme() {
        if (!selectedTheme || processing || !canResetTheme) return
        changes = themeResetDraft
        error = ""; message = ""
        if (dirty) previewTimer.restart()
        else restore()
    }
    function resetField(group, key, component, target) {
        if (processing) return
        const source = target === "preset" ? selectedPreset?.source : selectedTheme?.source
        const parent = component ? source?.components?.[component] : source
        const raw = ["preset","wallpaper"].includes(group) ? source?.[group] : parent?.[group]?.[key]
        if (raw !== undefined) change(group,key,component,null,"",target)
        else removeChange(group,key,component,target)
    }
    function removeChange(group, key, component, target) {
        if (processing || !pending(group,key,component,target)) return
        const next = Object.assign({}, changes)
        delete next[(target || "theme") + "/" + component + "/" + group + "/" + key]
        changes = next
        if (dirty) previewTimer.restart()
        else restore()
    }
    function pending(group, key, component, target) { return changes[(target || "theme") + "/" + component + "/" + group + "/" + key] }
    function request(which, previous) {
        if (processing || (!snapshot && which !== "read" && which !== "restore-preview")) return
        if (!["read","restore-preview"].includes(which) && !validDraft) { error = "Correct invalid values first"; return }
        if (which === "preview") which = "live-preview"
        error = ""; message = ""; action = which
        if (which === "read") readStarted = Date.now()
        const args = ["python3", script, which]
        if (which === "live-preview") {
            if (testMode) return
            args.push(JSON.stringify({draft:draftRequest(),previous:previewFailed ? null : resolvedPreview ?? originalAppearance}))
            livePreviewed = true
        }
        if (which==="restore-preview" && previous) args.push(JSON.stringify(previous))
        lastResponse = null
        worker.command = args
        worker.running = true
    }
    function manage(group, operation, id, name, fields) {
        if (processing || dirty || catalogBlocked || !snapshot?.catalog) return
        action = "manage"; error = ""; message = ""
        lastResponse = null
        worker.command = ["python3",script,"manage",JSON.stringify(Object.assign({sha:snapshot.catalog.sha,group:group,operation:operation,id:id,name:name}, fields ?? {}))]
        if (!testMode) worker.running = true
    }
    function switched(result) {
        previewTimer.stop()
        snapshot = result
        selectedThemeId=result.theme
        selectedPresetId=result.preset?.id ?? ""
        themePreview=null
        presetPreview=null
        originalAppearance = result.appearance
        resolvedPreview = null
        livePreviewed = false
        changes = ({})
        Settings.previewAppearance = result.appearance
        saved(result.appearance)
    }
    function cancel() {
        if (processing) return
        changes = ({})
        restore()
        error = ""; message = ""
    }
    Timer {
        id: previewTimer
        interval: 120
        onTriggered: {
            if (!root.opened || !root.dirty || !root.validDraft) return
            if (root.processing) restart()
            else root.request("live-preview")
        }
    }
    Process {
        id: worker
        stdout: SplitParser {
            onRead: line => {
                let result
                try { result=JSON.parse(line) } catch(e) { return }
                if (result.phase==="resolved") {
                    if (root.opened && root.action==="live-preview") {
                        Settings.previewAppearance=result.appearance
                        root.message="Previewing desktop and applications…"
                    }
                } else root.lastResponse=result
            }
        }
        stderr: StdioCollector { id: errors }
        onExited: (code, status) => {
            const completed = root.action
            root.action = ""
            if (root.reopenPending) {
                root.reopenPending = false
                Qt.callLater(() => { if (root.opened) root.open() })
                return
            }
            const result=root.lastResponse
            if (!result) { root.error = errors.text.trim().slice(-600) || "Appearance editor did not return a result"; return }
            if (code !== 0 || result.error) { root.error = result.error || "Appearance operation failed"; if (completed === "live-preview") root.previewFailed=true; return }
            if (completed === "manage") {
                root.originalAppearance = result.appearance
                root.changes = ({})
                root.snapshot = result
                Settings.previewAppearance = result.appearance
                root.saved(result.appearance)
                root.catalogManaged(result.catalogChange)
                root.refreshRequested()
            } else if (completed === "live-preview" && root.opened) {
                root.previewFailed = !!result.previewWarning
                root.liveApplied(result.previewWarning ? null : result.appearance)
                root.resolvedPreview = result.appearance
                root.themePreview = result.themeProfiles?.[root.selectedTheme?.id]?.appearance ?? null
                root.presetPreview = result.presetProfiles?.[root.selectedPreset?.id]?.appearance ?? null
                Settings.previewAppearance = result.appearance
                root.message = result.previewWarning ? "Preview limited: " + result.previewWarning : "Desktop preview · Apply to save"
            } else if (completed === "read" && root.opened) {
                root.snapshot = result
                console.info("Settings appearance data ready: " + (Date.now()-root.readStarted) + " ms")
            } else if (completed === "restore-preview") {
                root.liveApplied(result.previewWarning ? null : result.appearance)
                if (result.previewWarning) Quickshell.execDetached(["notify-send","-a","Settings","Preview restoration incomplete",result.previewWarning])
            }
        }
    }
}
