-- Retained personal shortcuts that can operate without the desktop shell.
-- All key combinations come from linux/shortcuts.json, rendered at sync.
local apps = require("programs")
local count = require("workspaces")
local shortcuts = require("shortcuts")

local function bind(id, action, description, options)
    local key = assert(shortcuts.native[id], "Missing shortcut " .. id)
    options = options or {}
    options.description = description
    if key ~= "" then hl.bind(key, action, options) end
end

bind("terminal", hl.dsp.exec_cmd(apps.terminal), "Open terminal")
bind("file_manager", hl.dsp.exec_cmd(apps.file_manager), "Open file manager")
bind("browser", hl.dsp.exec_cmd(apps.browser), "Open browser")

-- A normal close is graceful. Only the explicit force-close key kills.
-- The settings layer is not a normal client. Consume the close chord when
-- confirmation is needed as well as when it closes; never close the client behind it.
local close_command = [[if [ "$(qs ipc -c personal call settings closeForShortcut 2>/dev/null)" != true ]; then hyprctl dispatch 'hl.dsp.window.close()'; fi]]
bind("close", hl.dsp.exec_cmd(close_command), "Close window or settings")
bind("close_alt", hl.dsp.exec_cmd(close_command), "Close window or settings (alternative)")
bind("force_close", hl.dsp.window.kill(), "Force-close window")
bind("fullscreen", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), "Fullscreen")
bind("maximize", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), "Maximise")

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
bind("floating", toggle_float, "Float or tile window")

local function flip_split()
    local workspace = hl.get_active_workspace()
    if not workspace then return end
    if workspace.tiled_layout == "dwindle" then
        hl.dispatch(hl.dsp.layout("togglesplit"))
    elseif workspace.tiled_layout == "master" then
        hl.dispatch(hl.dsp.layout("orientationnext"))
    end
end
bind("flip_split", flip_split, "Flip split direction")

local function cycle_layout()
    local workspace = hl.get_active_workspace()
    if not workspace then return end
    local order = shortcuts.layouts
    local next_layout = order[1]
    for index, name in ipairs(order) do
        if name == workspace.tiled_layout then
            next_layout = order[index % #order + 1]
            break
        end
    end
    hl.workspace_rule({ workspace = tostring(workspace.id), persistent = true, layout = next_layout })
end
bind("layout", cycle_layout, "Cycle workspace layout")

-- A hidden special workspace, separate from the visible scratchpad.
local minimized = "special:minimized"
local minimized_order = {}
bind("minimizeWindow", function()
    local window = hl.get_active_window()
    if not window or not window.workspace or window.workspace.name == minimized then return end
    minimized_order[#minimized_order + 1] = window.address
    hl.dispatch(hl.dsp.window.move({ workspace = minimized, follow = false }))
end, "Minimize focused window")
bind("restoreWindow", function()
    local target = hl.get_active_workspace()
    local hidden = hl.get_workspace(minimized)
    if not target or not hidden then return end
    local windows = hl.get_workspace_windows(hidden.id) or {}
    local recent, live = nil, {}
    for _, window in pairs(windows) do
        live[window.address] = window
        if not recent then recent = window end
    end
    while #minimized_order > 0 do
        local address = table.remove(minimized_order)
        if live[address] then recent = live[address]; break end
    end
    if not recent then return end
    local address = "address:" .. recent.address
    hl.dispatch(hl.dsp.window.move({ workspace = target.id, window = address, follow = false }))
    hl.dispatch(hl.dsp.focus({ window = address }))
end, "Restore minimized window")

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

local increment = require("desktop").resizeIncrement
local directions = {
    { key = "left", direction = "l", dx = -increment, dy = 0 },
    { key = "right", direction = "r", dx = increment, dy = 0 },
    { key = "up", direction = "u", dx = 0, dy = -increment },
    { key = "down", direction = "d", dx = 0, dy = increment },
}
for _, item in ipairs(directions) do
    local key, direction = item.key, item.direction
    bind("focus_" .. key, function() focus_direction(direction) end, "Focus window " .. key)
    bind("move_" .. key, hl.dsp.window.move({ direction = direction }), "Move window " .. key)
    bind("resize_" .. key, function()
        hl.dispatch(hl.dsp.window.resize({ x = item.dx, y = item.dy, relative = true }))
    end, "Resize window " .. key, { repeating = true })
end
bind("drag", hl.dsp.window.drag(), "Drag window", { mouse = true })
bind("drag_resize", hl.dsp.window.resize(), "Resize window", { mouse = true })

-- Numbered selection is idempotent; 0 maps to workspace 10.
for i = 1, count do
    bind("workspace_" .. i, hl.dsp.focus({ workspace = i, on_current_monitor = true }), "Workspace " .. i)
    bind("send_follow_" .. i, hl.dsp.window.move({ workspace = i, follow = true }), "Move and follow to workspace " .. i)
    bind("send_stay_" .. i, hl.dsp.window.move({ workspace = i, follow = false }), "Move to workspace " .. i .. " without following")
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
bind("previous_workspace", function() adjacent_workspace(-1) end, "Previous workspace", { repeating = true })
bind("next_workspace", function() adjacent_workspace(1) end, "Next workspace", { repeating = true })
bind("previous_workspace_wheel", function() adjacent_workspace(-1) end, "Previous workspace (wheel)")
bind("next_workspace_wheel", function() adjacent_workspace(1) end, "Next workspace (wheel)")

bind("scratchpad", hl.dsp.workspace.toggle_special("scratchpad"), "Toggle scratchpad")
bind("scratchpad_send", function()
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
    bind("monitor_focus_" .. key, hl.dsp.focus({ monitor = direction }), "Focus monitor " .. key)
    bind("monitor_move_" .. key, hl.dsp.window.move({ monitor = direction }), "Move window to monitor " .. key)
    bind("monitor_swap_" .. key, function()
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

-- Core controls use system utilities; shell indicators are independent.
bind("volume_up", hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"), "Volume up", { locked = true, repeating = true })
bind("volume_down", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), "Volume down", { locked = true, repeating = true })
bind("mute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), "Mute output", { locked = true })
bind("mute_mic", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), "Mute microphone", { locked = true })
bind("mute_mic_acer", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), "Mute microphone (Acer)", { locked = true })
bind("brightness_up", hl.dsp.exec_cmd("brightnessctl set 5%+"), "Brightness up", { locked = true, repeating = true })
bind("brightness_down", hl.dsp.exec_cmd("brightnessctl -n 1 set 5%-"), "Brightness down", { locked = true, repeating = true })
bind("display_power", function()
    hl.timer(function() hl.dispatch(hl.dsp.dpms()) end, { timeout = 500, type = "oneshot" })
end, "Toggle display power", { locked = true })
bind("exit", hl.dsp.exec_cmd("if systemctl --user is-active --quiet wayland-wm@hyprland.desktop.service; then uwsm stop; else hyprshutdown; fi"), "Exit Hyprland")
bind("playPause", hl.dsp.exec_cmd("playerctl play-pause"), "Play/pause", { locked = true })
bind("playPause_alt", hl.dsp.exec_cmd("playerctl play-pause"), "Play/pause (pause key)", { locked = true })
bind("nextTrack", hl.dsp.exec_cmd("playerctl next"), "Next track", { locked = true })
bind("previousTrack", hl.dsp.exec_cmd("playerctl previous"), "Previous track", { locked = true })
