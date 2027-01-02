-- Stage 7 foundation only: one lazy preview shell, no permanent panel.
hl.on("hyprland.start", function()
    hl.exec_cmd('python3 "$HOME/.config/personal-desktop/appearance/app-dark-mode.py"')
    local appearance = require("appearance")
    hl.exec_cmd("hyprctl setcursor '" .. appearance.cursorTheme .. "' " .. tostring(appearance.cursorSize))
    hl.exec_cmd('bash "$HOME/.config/quickshell/personal/session.sh" start')
    hl.exec_cmd("hypridle")
end)
hl.on("hyprland.shutdown", function()
    hl.exec_cmd('bash "$HOME/.config/quickshell/personal/session.sh" stop')
end)

-- Capture chords are reserved in the central registry.
local shortcuts = require("shortcuts")
for _, entry in ipairs(shortcuts.shortcuts or {}) do
    if entry.action == "launcher" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call launcher toggle"), { description = "Application launcher", release = true })
    elseif entry.action == "controls" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call controls toggle"), { description = "Toggle media island" })
    elseif entry.action == "overview" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call overview toggle"), { description = "Workspace overview" })
    elseif entry.action == "notifications" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call notifications toggle"), { description = "Notification history" })
    elseif entry.action == "keys" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call keys toggle"), { description = "Shortcut reference" })
    elseif entry.action == "lock" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("loginctl lock-session"), { description = "Lock session" })
    elseif entry.action == "session" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call session toggle"), { description = "Power menu" })
    elseif entry.action == "clipboard" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call clipboard toggle"), { description = "Clipboard history" })
    elseif entry.action == "capture" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call capture open"), { description = "Screen capture" })
    elseif entry.action == "record" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call capture record"), { description = "Screen recording" })
    elseif entry.action == "settings" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call settings toggle"), { description = "Settings" })
    elseif entry.action == "appearance" and entry.key ~= "" then
        hl.bind(entry.key, hl.dsp.exec_cmd("qs ipc -c personal call appearance toggle"), { description = "Theme selector" })
    end
end
