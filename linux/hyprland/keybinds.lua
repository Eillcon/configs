local apps = require("programs")
local function bind(key, action, description)
    hl.bind(key, action, { description = description })
end
bind("SUPER + Return", hl.dsp.exec_cmd(apps.terminal), "Terminal")
bind("SUPER + E", hl.dsp.exec_cmd(apps.file_manager), "File manager")
bind("SUPER + B", hl.dsp.exec_cmd(apps.browser), "Browser")
bind("SUPER + Q", hl.dsp.window.kill(), "Close window")
bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), "Fullscreen")
bind("SUPER + V", hl.dsp.window.float({ action = "toggle" }), "Toggle floating (temporary)")
bind("SUPER + SHIFT + E", hl.dsp.exec_cmd("hyprctl dispatch 'hl.dsp.exit()'"), "Exit Hyprland")
for key, direction in pairs({ left = "l", right = "r", up = "u", down = "d" }) do
    bind("ALT + " .. key, hl.dsp.focus({ direction = direction }), "Focus " .. key)
    bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ direction = direction }), "Move window " .. key)
end
for i = 1, 9 do
    bind("SUPER + " .. i, hl.dsp.focus({ workspace = i }), "Workspace " .. i)
    bind("SUPER + SHIFT + " .. i, hl.dsp.window.move({ workspace = i, follow = true }), "Move and follow to workspace " .. i)
end
bind("ALT + Tab", hl.dsp.window.cycle_next(), "Next window (temporary)")
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Drag window" })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Resize window" })
