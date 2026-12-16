.pragma library

function readBindings(text) {
    const results = [];
    const seen = new Set();
    const variables = Object.create(null);
    const expand = value => value.replace(/\$\{([A-Za-z_][A-Za-z0-9_]*)\}|\$([A-Za-z_][A-Za-z0-9_]*)/g, (whole,a,b) => variables[a ?? b] ?? whole);
    const names = {
        view: "Switch to workspace",
        tag: "Move window to workspace and follow",
        tagsilent: "Move window to workspace and stay",
        resizewin: "Resize window",
        togglefloating: "Toggle floating",
        togglemaximizescreen: "Maximise window",
        minimized: "Minimise window",
        restore_minimized: "Restore minimised window",
        viewtoleft: "Previous workspace",
        viewtoright: "Next workspace",
        focusdir: "Focus window",
        move_client: "Move window",
        togglefullscreen: "Toggle fullscreen",
        toggleworkspaceoverview: "Workspace overview",
        overcircle: "Window switcher",
        toggleoverview: "Window overview",
        reload_config: "Reload Mango configuration",
        killclient: "Close window",
        quit: "Log out",
        switch_layout: "Switch layout"
    };

    for (const line of text.split("\n")) {
        const variable = /^\s*var\s*=\s*([A-Za-z_][A-Za-z0-9_]*)\s*,\s*(.*?)\s*$/.exec(line);
        if (variable) { variables[variable[1]] = expand(variable[2]); continue; }
        const binding = /^\s*bind(r?)\s*=\s*([^,]*),([^,]+),([^,]+)(?:,(.*))?\s*$/.exec(line);
        if (!binding) continue;
        const [, release, rawModifiers, rawKey, rawAction, rawArgument] = binding;
        const action = rawAction.trim();
        const argument = (rawArgument ?? "").trim();
        const normalized = { super: "Super", ctrl: "Ctrl", alt: "Alt", shift: "Shift" };
        const key = rawKey.trim();
        const modifiers = [...new Set(expand(rawModifiers).trim().split("+")
            .map(value => value.trim().toLowerCase()).filter(value => value && value !== "none")
            .map(value => normalized[value] ?? value))];
        const modifierTap = release && /^Super_[LR]$/.test(key) && modifiers.join("+") === "Super";
        const chord = modifierTap ? "Tap Super"
            : modifiers.concat(key.length === 1 ? key.toUpperCase() : key).join("+") + (release ? " (release)" : "");
        let name = names[action] ?? action.replace(/_/g, " ");
        if (action === "view" || action === "tag" || action === "tagsilent" || action === "focusdir" || action === "move_client") {
            const first = argument.split(",")[0];
            if (/^[a-z0-9]+$/i.test(first)) name += " " + first;
        } else if (action === "spawn") {
            const shellAction = /^quickshell ipc call desktop ([a-z]+)(?: ([a-z]+))?$/.exec(argument);
            const menuNames = { launcher: "Open launcher", controls: "Open system controls",
                notifications: "Open notifications", themes: "Choose a theme", bluetooth: "Bluetooth",
                network: "Network", display: "Display settings", calendar: "Calendar", tools: "Desktop tools / diagnostics",
                tray: "System tray", layouts:"Select workspace layout", screenshot:"Region screenshot", shortcuts:"Shortcut reference", power:"Power menu" };
            const toolNames = { mixer: "Application audio mixer", clipboard: "Clipboard history", theme: "Visual theme editor", profiles: "Functional profiles", games: "Game library", controller: "Controller testing", shortcuts: "Shortcut editor", packages: "Package management", media: "Media player", phone: "Phone integration", timer: "Pomodoro timer", recording: "Recording and replay", settings: "Automation and preferences", capture: "Capture, OCR and colour picker", workspace: "Workspace layouts and presets", storage: "Storage analysis", recovery: "Configuration recovery" };
            const label = shellAction?.[1] === "tool" ? toolNames[shellAction[2]] : menuNames[shellAction?.[1]];
            name = label ?? ({"foot":"Open terminal","foot -- yazi":"Open file manager","brave":"Open browser","hyprlock --immediate-render --no-fade-in":"Lock screen"}[argument] ?? "Launch command");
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
