-- Run the compositor binding definitions against a mocked 0.57 dispatcher API.
-- No compositor or graphical session is needed.
package.path = assert(CONFIG_ROOT) .. "/?.lua;" .. package.path

local registered, workspaces, dispatched = {}, {}, {}
local function dispatchers(prefix)
    return setmetatable({}, {
        __index = function(_, key) return dispatchers(prefix .. "." .. key) end,
        __call = function(_, args) return { name = prefix, args = args } end,
    })
end
local active_id = 5
local layout = "dwindle"
local hidden = nil
local window = { address = "first", workspace = { id = 5 }, at = { x = 0, y = 0 }, size = { x = 100, y = 100 } }
local monitor = { name = "Virtual-1", active_workspace = { id = active_id } }
hl = {
    dsp = dispatchers(""),
    workspace_rule = function(rule) workspaces[tonumber(rule.workspace)] = rule; if rule.layout then layout = rule.layout end end,
    bind = function(key, action, options)
        assert(not registered[key], "duplicate shortcut: " .. key)
        registered[key] = { action = action, options = options }
    end,
    dispatch = function(action) table.insert(dispatched, action) end,
    get_active_monitor = function() monitor.active_workspace.id = active_id; return monitor end,
    get_active_window = function() return window end,
    get_active_workspace = function() return { id = active_id, tiled_layout = layout } end,
    get_workspace = function(name) if name == "special:minimized" then return hidden end end,
    get_workspace_windows = function(id)
        if id == -99 then return {window} end
        return { window, { address = "second", at = { x = 200, y = 200 }, size = { x = 100, y = 100 } } }
    end,
}
-- Exercise the generated window geometry without changing shell geometry.
local config
hl.config = function(value) config = value end
require("look")
assert(config.general.gaps_in == 3 and config.general.gaps_out == 5)
assert(config.decoration.rounding == 5)
require("workspaces")
require("keybinds")

local function press(key)
    local entry = assert(registered[key], "missing shortcut " .. key)
    dispatched = {}
    if type(entry.action) == "function" then entry.action() else hl.dispatch(entry.action) end
    return dispatched[#dispatched]
end

assert(#workspaces == 10)
for i = 1, 10 do
    local key = tostring(i % 10)
    assert(workspaces[i].persistent)
    local select = press("SUPER + " .. key)
    assert(select.name == ".focus" and select.args.workspace == i)
    local move = press("ALT + " .. key)
    assert(move.name == ".window.move" and move.args.workspace == i and move.args.follow)
    local stay = press("ALT + SHIFT + " .. key)
    assert(stay.name == ".window.move" and stay.args.workspace == i and not stay.args.follow)
end
for key, dir in pairs({ left = "l", right = "r", up = "u", down = "d" }) do
    local move = press("ALT + SHIFT + " .. key)
    assert(move.name == ".window.move" and move.args.direction == dir)
    local resize = press("ALT + CTRL + " .. key)
    assert(resize.name == ".window.resize" and resize.args.relative)
    if key == "right" or key == "down" then
        assert(press("ALT + " .. key).args.direction == dir)
    else
        assert(not press("ALT + " .. key)) -- no wrap into another window
    end
end
active_id = 1
assert(not press("SUPER + left"))
assert(press("SUPER + right").args.workspace == 2)
active_id = 10
assert(not press("SUPER + right"))
assert(press("SUPER + left").args.workspace == 9)
for _, key in ipairs({"ALT + Q", "SUPER + Q"}) do
    local close = press(key)
    assert(close.name == ".exec_cmd")
    assert(close.args:find("settings closeForShortcut", 1, true))
    assert(close.args:find("hl.dsp.window.close()", 1, true))
end
assert(press("ALT + SHIFT + Q").name == ".window.kill")
assert(registered["ALT + mouse:272"].options.mouse)
assert(registered["ALT + mouse:273"].options.mouse)
assert(not registered["ALT + Tab"], "overview must not be replaced with cycling")
assert(not registered["SUPER + V"], "clipboard shortcut must not be repurposed")
active_id = 5
press("SUPER + SHIFT + Tab")
assert(workspaces[5].layout == "master" and workspaces[5].persistent)
press("SUPER + SHIFT + Tab")
assert(workspaces[5].layout == "scrolling")
press("SUPER + SHIFT + Tab")
assert(workspaces[5].layout == "dwindle")
assert(press("ALT + N").args.workspace == "special:minimized")
hidden = { id = -99 }
assert(press("ALT + SHIFT + N").args.window == "address:first")
assert(dispatched[1].args.workspace == 5)
assert(press("XF86AudioPlay").args == "playerctl play-pause")
assert(press("XF86AudioNext").args == "playerctl next")

-- Stage 11A: shell bindings must come from the same central registry.
hl.on = function() end
require("shell")
assert(press("SUPER + I").name == ".exec_cmd")
assert(press("SUPER + I").args == "qs ipc -c personal call settings toggle")
