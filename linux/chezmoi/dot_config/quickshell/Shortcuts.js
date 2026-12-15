.pragma library

function readBindings(text) {
    const results = [];
    const seen = new Set();
    const names = {
        view: "Switch to workspace",
        tag: "Move window to workspace",
        focusdir: "Focus window",
        move_client: "Move window",
        togglefullscreen: "Toggle fullscreen",
        toggleworkspaceoverview: "Workspace overview",
        overcircle: "Window overview",
        reload_config: "Reload Mango configuration",
        killclient: "Close window",
        quit: "Log out",
        switch_layout: "Switch layout"
    };

    for (const line of text.split("\n")) {
        const binding = /^\s*bind(r?)\s*=\s*([^,]*),([^,]+),([^,]+)(?:,(.*))?\s*$/.exec(line);
        if (!binding) continue;
        const [, release, rawModifiers, rawKey, rawAction, rawArgument] = binding;
        const action = rawAction.trim();
        const argument = (rawArgument ?? "").trim();
        const normalized = { super: "Super", ctrl: "Ctrl", alt: "Alt", shift: "Shift" };
        const key = rawKey.trim();
        const modifiers = rawModifiers.trim().split("+")
            .map(value => value.trim().toLowerCase()).filter(value => value && value !== "none")
            .map(value => normalized[value] ?? value);
        const modifierTap = release && /^Super_[LR]$/.test(key) && modifiers.join("+") === "Super";
        const chord = modifierTap ? "Tap Super"
            : modifiers.concat(key.length === 1 ? key.toUpperCase() : key).join("+") + (release ? " (release)" : "");
        let name = names[action] ?? action.replace(/_/g, " ");
        if (action === "view" || action === "tag" || action === "focusdir" || action === "move_client") {
            const first = argument.split(",")[0];
            if (/^[a-z0-9]+$/i.test(first)) name += " " + first;
        } else if (action === "spawn") {
            const shellAction = /^quickshell ipc call desktop (launcher|controls|notifications|themes)$/.exec(argument)?.[1];
            name = shellAction ? ({ launcher: "Open launcher", controls: "Open system controls",
                notifications: "Open notifications", themes: "Choose a theme" })[shellAction]
                : argument === "foot" ? "Open terminal" : "Launch command";
        }

        const deduplicationKey = chord + "\n" + name;
        if (seen.has(deduplicationKey)) continue;
        seen.add(deduplicationKey);
        results.push({
            label: name, name: name.toLowerCase(), words: (name + " " + chord).toLowerCase(),
            detail: chord, copy: chord
        });
    }
    return results;
}
