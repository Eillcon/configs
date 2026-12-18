-- Retained personal shortcuts that can operate without the desktop shell.
-- Shell-dependent actions are recorded in linux/quickshell/data/shortcuts.json.
local apps = require("programs")
local count = require("workspaces")

local function bind(key, action, description, options)
    options = options or {}
    options.description = description
    hl.bind(key, action, options)
end

bind("SUPER + Return", hl.dsp.exec_cmd(apps.terminal), "Open terminal")
bind("SUPER + E", hl.dsp.exec_cmd(apps.file_manager), "Open file manager")
bind("SUPER + B", hl.dsp.exec_cmd(apps.browser), "Open browser")

-- A normal close is graceful. Only the explicit force-close key kills.
bind("ALT + Q", hl.dsp.window.close(), "Close window")
bind("SUPER + Q", hl.dsp.window.close(), "Close window (alternative)")
bind("ALT + SHIFT + Q", hl.dsp.window.kill(), "Force-close window")
bind("ALT + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), "Fullscreen")
bind("ALT + M", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), "Maximise")

local function toggle_float()
    local window = hl.get_active_window()
    if not window then return end
    local was_floating = window.floating
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    if not was_floating then
        local monitor = hl.get_active_monitor()
        if monitor then
            local scale = monitor.scale or 1
            hl.dispatch(hl.dsp.window.resize({
                x = math.floor(monitor.width * 0.6 / scale),
                y = math.floor(monitor.height * 0.6 / scale),
                relative = false,
            }))
            hl.dispatch(hl.dsp.window.center())
        end
    end
end
bind("ALT + F", toggle_float, "Float or tile window")

local function flip_split()
    local workspace = hl.get_active_workspace()
    if not workspace then return end
    if workspace.tiled_layout == "dwindle" then
        hl.dispatch(hl.dsp.layout("togglesplit"))
    elseif workspace.tiled_layout == "master" then
        hl.dispatch(hl.dsp.layout("orientationnext"))
    end
end
bind("ALT + J", flip_split, "Flip split direction")

-- Focus only when another window lies in that direction; no wrapping.
local function focus_direction(direction)
    local current = hl.get_active_window()
    if not current or not current.workspace then return end
    local x = current.at.x + current.size.x / 2
    local y = current.at.y + current.size.y / 2
    for _, other in pairs(hl.get_workspace_windows(current.workspace.id) or {}) do
        if other.address ~= current.address then
            local dx = other.at.x + other.size.x / 2 - x
            local dy = other.at.y + other.size.y / 2 - y
            if (direction == "l" and dx < -1) or (direction == "r" and dx > 1)
                or (direction == "u" and dy < -1) or (direction == "d" and dy > 1) then
                hl.dispatch(hl.dsp.focus({ direction = direction }))
                return
            end
        end
    end
end

local directions = {
    { key = "left", direction = "l", dx = -40, dy = 0 },
    { key = "right", direction = "r", dx = 40, dy = 0 },
    { key = "up", direction = "u", dx = 0, dy = -40 },
    { key = "down", direction = "d", dx = 0, dy = 40 },
}
for _, item in ipairs(directions) do
    local key, direction = item.key, item.direction
    bind("ALT + " .. key, function() focus_direction(direction) end, "Focus window " .. key)
    bind("ALT + SHIFT + " .. key, hl.dsp.window.move({ direction = direction }), "Move window " .. key)
    bind("ALT + CTRL + " .. key, function()
        hl.dispatch(hl.dsp.window.resize({ x = item.dx, y = item.dy, relative = true }))
    end, "Resize window " .. key, { repeating = true })
end
bind("ALT + mouse:272", hl.dsp.window.drag(), "Drag window", { mouse = true })
bind("ALT + mouse:273", hl.dsp.window.resize(), "Resize window", { mouse = true })

-- Numbered selection is idempotent; 0 maps to workspace 10.
for i = 1, count do
    local key = tostring(i % 10)
    bind("SUPER + " .. key, hl.dsp.focus({ workspace = i, on_current_monitor = true }), "Workspace " .. i)
    bind("ALT + " .. key, hl.dsp.window.move({ workspace = i, follow = true }), "Move and follow to workspace " .. i)
    bind("ALT + SHIFT + " .. key, hl.dsp.window.move({ workspace = i, follow = false }), "Move to workspace " .. i .. " without following")
end

local function adjacent_workspace(step)
    local monitor = hl.get_active_monitor()
    local active = monitor and monitor.active_workspace
    if not active then return end
    local target = active.id + step
    if target >= 1 and target <= count then
        hl.dispatch(hl.dsp.focus({ workspace = target, on_current_monitor = true }))
    end
end
bind("SUPER + left", function() adjacent_workspace(-1) end, "Previous workspace", { repeating = true })
bind("SUPER + right", function() adjacent_workspace(1) end, "Next workspace", { repeating = true })
bind("SUPER + mouse_up", function() adjacent_workspace(-1) end, "Previous workspace (wheel)")
bind("SUPER + mouse_down", function() adjacent_workspace(1) end, "Next workspace (wheel)")

bind("SUPER + Z", hl.dsp.workspace.toggle_special("scratchpad"), "Toggle scratchpad")
bind("SUPER + SHIFT + Z", function()
    local window, monitor = hl.get_active_window(), hl.get_active_monitor()
    if not window or not window.workspace then return end
    if window.workspace.name == "special:scratchpad" then
        if monitor and monitor.active_workspace then
            hl.dispatch(hl.dsp.window.move({ workspace = monitor.active_workspace.id, follow = true }))
        end
    else
        hl.dispatch(hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))
    end
end, "Send window to scratchpad or back")

for _, item in ipairs({ directions[1], directions[2] }) do
    local key, direction = item.key, item.direction
    bind("SUPER + CTRL + " .. key, hl.dsp.focus({ monitor = direction }), "Focus monitor " .. key)
    bind("SUPER + ALT + " .. key, hl.dsp.window.move({ monitor = direction }), "Move window to monitor " .. key)
    bind("SUPER + ALT + SHIFT + " .. key, function()
        local original = hl.get_active_monitor()
        if not original then return end
        hl.dispatch(hl.dsp.focus({ monitor = direction }))
        local destination = hl.get_active_monitor()
        if destination and original.name ~= destination.name then
            hl.dispatch(hl.dsp.workspace.swap_monitors({
                monitor1 = original.name, monitor2 = destination.name,
            }))
        end
    end, "Swap workspace with monitor " .. key)
end

-- Core controls use already-selected tools. Playback and shell indicators
-- are restored once their Quickshell services are available.
bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"), "Volume up", { locked = true, repeating = true })
bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), "Volume down", { locked = true, repeating = true })
bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), "Mute output", { locked = true })
bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), "Mute microphone", { locked = true })
bind("XF86Launch6", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), "Mute microphone (Acer)", { locked = true })
bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 5%+"), "Brightness up", { locked = true, repeating = true })
bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -n 1 set 5%-"), "Brightness down", { locked = true, repeating = true })
bind("SUPER + SHIFT + D", function()
    hl.timer(function() hl.dispatch(hl.dsp.dpms()) end, { timeout = 500, type = "oneshot" })
end, "Toggle display power", { locked = true })
bind("SUPER + SHIFT + E", hl.dsp.exec_cmd("if command -v hyprshutdown >/dev/null 2>&1; then hyprshutdown; else hyprctl dispatch 'hl.dsp.exit()'; fi"), "Exit Hyprland")
