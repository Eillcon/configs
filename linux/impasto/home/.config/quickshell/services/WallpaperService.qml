// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   W A L L P A P E R   S E R V I C E                                      │
// │   wallpaper listing and application                                      │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

import "../theme"

// Lists and applies static wallpapers. Emits `applied` instead of calling
// ThemeService, so the dependency only runs one way.
QtObject {
    id: root

    signal applied(string path)

    readonly property string script: Quickshell.shellPath("scripts/theme_manager.py")

    property var wallpapers: []
    property string currentWallpaper: ""
    property bool scanning: false

    readonly property string chosen: root.currentWallpaper

    function supports(path: string): bool {
        // Reject legacy motion paths before changing selection. The backend
        // also rejects files with video MIME types.
        return Boolean(path) && !/\.(mp4|webm|mkv|mov|gif|avi|m4v|mpeg|mpg|wmv|flv|ogv|3gp)$/i.test(path)
    }

    // The pictures as they sit in the collection's folders.
    readonly property var collection: root.wallpapers
        .map(entry => ({ entry: entry, key: `${entry.folder ?? ""}/${entry.path.split("/").pop()}` }))
        .sort((a, b) => a.key < b.key ? -1 : a.key > b.key ? 1 : 0)
        .map(pair => pair.entry)

    // ── FAVOURITES ──────────────────────────────────────────────────────────
    //
    // Paths, in the order they were kept; one no longer in the collection is
    // left out of the list but kept, so a folder renamed back finds it again.

    readonly property var favourites: (SettingsService.wallpaperFavourites ?? [])
        .map(path => root.collection.find(entry => entry.path === path))
        .filter(entry => entry !== undefined)

    function isFavourite(path: string): bool {
        return path !== "" && (SettingsService.wallpaperFavourites ?? []).indexOf(path) >= 0
    }

    function toggleFavourite(path: string): void {
        const kept = Array.from(SettingsService.wallpaperFavourites ?? [])
        const at = kept.indexOf(path)
        if (at >= 0)
            kept.splice(at, 1)
        else
            kept.push(path)
        SettingsService.set("wallpaperFavourites", kept)
    }

    // ── FOLDERS ─────────────────────────────────────────────────────────────
    //
    // The picker browses the collection by folder: what one folder of a list
    // shows is a tile back up, unless it is the top, a tile per folder
    // inside it that holds anything of the list, and then its own entries.

    function parentOf(folder: string): string {
        const cut = folder.lastIndexOf("/")
        return cut < 0 ? "" : folder.slice(0, cut)
    }

    function viewOf(list: var, folder: string): var {
        const prefix = folder === "" ? "" : `${folder}/`
        const folders = []
        const byPath = ({})
        const files = []
        for (const entry of list) {
            const own = entry.folder ?? ""
            if (own === folder) {
                files.push(entry)
                continue
            }
            if (!own.startsWith(prefix))
                continue
            const path = prefix + own.slice(prefix.length).split("/")[0]
            if (!byPath[path]) {
                byPath[path] = { kind: "folder", name: path.slice(prefix.length), folder: path,
                                 picture: entry.path, count: 0 }
                folders.push(byPath[path])
            }
            byPath[path].count += 1
        }
        const up = folder === "" ? [] : [{ kind: "up", folder: root.parentOf(folder) }]
        return up.concat(folders, files)
    }

    // The folder what is applied sits in, for opening the picker there.
    function folderOfChosen(list: var): string {
        const entry = list.find(candidate => candidate.path === root.chosen)
        return entry ? (entry.folder ?? "") : ""
    }

    readonly property Process scanProcess: Process {
        command: [root.script, "list-wallpapers"]
        running: true
        onExited: root.scanning = false
        stdout: StdioCollector {
            onStreamFinished: {
                const list = root.parseJson(text)
                if (Array.isArray(list))
                    root.wallpapers = list
            }
        }
    }

    readonly property Process currentProcess: Process {
        command: [root.script, "get-state"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const state = root.parseJson(text)
                if (state) {
                    if (state.currentWallpaper)
                        root.currentWallpaper = state.currentWallpaper
                }
                if (root.asked !== "") {
                    root.asked = ""
                    root.applied(root.currentWallpaper)
                }
            }
        }
    }

    // Read back the applied state before repainting the adaptive palette.
    property string asked: ""

    readonly property Process applyProcess: Process {
        onExited: exitCode => {
            if (exitCode === 0) {
                root.currentProcess.running = true
            } else {
                console.warn("Could not apply wallpaper:", root.asked)
                // the warning alone only reaches the log
                OsdService.requested("󰀦", Tr.t("Could not apply wallpaper"), -1)
                // `apply` named it already: read back what is really up
                root.asked = ""
                root.currentProcess.running = true
            }
        }
    }

    // ── RESTORE AT LOGIN ────────────────────────────────────────────────────
    //
    // awww's own cache stores the resolved path and breaks if the file moves,
    // so restore from the shell's record, which points at the copy in the
    // data directory. The script only paints outputs that show nothing, so a
    // shell restart does not repaint; it exits 3 while the daemon is still
    // starting (quickshell is launched first), hence the retry.
    readonly property Process restoreProcess: Process {
        command: [root.script, "restore"]
        running: true
        onExited: exitCode => {
            if (exitCode === 3 && restoreRetry.tries < 8) {
                restoreRetry.tries += 1
                restoreRetry.restart()
            }
        }
    }

    readonly property Timer restoreRetry: Timer {
        property int tries: 0
        interval: 1500
        onTriggered: root.restoreProcess.running = true
    }

    // ── HOTPLUG ─────────────────────────────────────────────────────────────
    //
    // awww does not paint outputs added after the wallpaper was set. The
    // restore above only touches empty outputs, so rerun it.
    readonly property Connections hotplug: Connections {
        target: Hyprland

        function onRawEvent(event): void {
            if (event.name === "monitoradded" || event.name === "monitoraddedv2")
                root.arriving.restart()
        }
    }

    // One hotplug emits several events, and awww needs a moment to see the
    // new output.
    readonly property Timer arriving: Timer {
        interval: 700
        onTriggered: {
            root.restoreRetry.tries = 0
            root.restoreProcess.running = true
        }
    }

    function parseJson(text: string): var {
        if (!text || text.trim() === "")
            return null
        try {
            return JSON.parse(text)
        } catch (error) {
            console.warn("Cannot parse the wallpaper list:", error)
            return null
        }
    }

    function scan(): void {
        root.scanning = true
        root.scanProcess.running = true
    }

    // ── TRANSITIONS ─────────────────────────────────────────────────────────
    //
    // awww transition types under the shell's labels. `random` picks from
    // these rows rather than using awww's own, which can pick `none`.
    readonly property var transitions: [
        { id: "fade",   label: "Fade",   type: "fade" },
        { id: "wipe",   label: "Wipe",   type: "wipe" },
        { id: "wave",   label: "Wave",   type: "wave" },
        { id: "circle", label: "Circle", type: "center" },
        { id: "outer",  label: "Outer",  type: "outer" },
        { id: "none",   label: "None",   type: "none" },
        { id: "random", label: "Random", type: "" }
    ]

    function transitionType(id: string): string {
        if (id === "random") {
            const pool = root.transitions.filter(entry => entry.type !== "" && entry.type !== "none")
            return pool[Math.floor(Math.random() * pool.length)].type
        }
        const entry = root.transitions.find(entry => entry.id === id)
        return entry && entry.type !== "" ? entry.type : "wipe"
    }

    function apply(path: string): void {
        if (!root.supports(path))
            return
        root.currentWallpaper = path
        root.asked = path
        root.applyProcess.command = [root.script, "set-wallpaper", path,
                                     root.transitionType(SettingsService.wallpaperTransition)]
        root.applyProcess.running = true
    }
}
