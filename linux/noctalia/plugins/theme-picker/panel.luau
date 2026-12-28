-- All appearance logic stays in the existing Python resolver.
local helper = noctalia.expandPath("~/configs/linux/noctalia/personal_profile.py")
local opened = false
local busy = false
local catalog = nil
local message = ""
local failed = false
local render
local load

local function finishError(result)
    busy = false
    failed = true
    message = result.timedOut and "Operation timed out; check the profile before retrying."
        or (result.stderr ~= "" and result.stderr or result.stdout)
    if message == "" then message = "Theme operation failed." end
    if opened then render() end
end

local function apply(theme)
    if busy then return end
    busy = true
    failed = false
    message = "Applying " .. theme.name .. "..."
    render()
    local started = noctalia.runAsync({"python3", helper, "apply-picker", theme.id}, function(result)
        if result.exitCode ~= 0 or result.timedOut then
            finishError(result)
            return
        end
        message = result.stdout
        load()
    end, 60000)
    if not started then
        finishError({stderr = "Could not start the profile helper.", stdout = ""})
    end
end

render = function()
    local rows = {}
    if catalog then
        local cards = {}
        for _, entry in ipairs(catalog.themes) do
            local theme = entry
            local current = theme.id == catalog.active
            local queued = theme.id == catalog.pending
            local swatches = {}
            for i, color in ipairs(theme.colors) do
                table.insert(swatches, ui.box({key = "swatch-" .. i, fill = color, radius = 4, width = 28, height = 15}))
            end
            table.insert(cards, ui.column({
                key = theme.id, width = 232, gap = 10, padding = 10, radius = 12,
                fill = "surface_container", border = current and "primary" or "outline_variant",
                borderWidth = current and 2 or 1
            }, {
                ui.image({path = theme.wallpaper, width = 210, height = 118, radius = 8, fit = "cover"}),
                ui.label({text = theme.name, fontSize = 18, fontWeight = "semibold"}),
                ui.row({gap = 5, align = "center"}, swatches),
                ui.button({
                    text = current and catalog.pending == "" and "Active" or (queued and "Queued" or "Apply"),
                    variant = current and "secondary" or "primary",
                    enabled = not busy and not queued and (not current or catalog.pending ~= ""),
                    onClick = function() apply(theme) end,
                }),
            }))
            if #cards == 3 then
                table.insert(rows, ui.row({gap = 12, align = "start"}, cards))
                cards = {}
            end
        end
        if #cards > 0 then table.insert(rows, ui.row({gap = 12, align = "start"}, cards)) end
    end
    panel.render(ui.column({gap = 14, padding = 14}, {
        ui.row({align = "center", justify = "space_between"}, {
            ui.label({text = "Appearance", fontSize = 24, fontWeight = "semibold"}),
            ui.button({text = "Close", variant = "ghost", onClick = function() panel.close() end}),
        }),
        ui.scroll({flexGrow = 1, gap = 12}, rows),
        ui.label({text = message ~= "" and message or "Choose a theme to update your desktop.",
            color = failed and "error" or "on_surface_variant", maxLines = 3}),
    }))
end

load = function()
    busy = true
    if opened then render() end
    local started = noctalia.runAsync({"python3", helper, "catalog"}, function(result)
        if result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
            finishError(result)
            return
        end
        local value = noctalia.json.decode(result.stdout)
        if type(value) ~= "table" or type(value.themes) ~= "table" then
            finishError({stderr = "Invalid theme catalog.", stdout = ""})
            return
        end
        catalog = value
        busy = false
        if opened then render() end
    end, 10000)
    if not started then
        finishError({stderr = "Could not read themes.", stdout = ""})
    end
end

function onOpen(_context)
    opened = true
    if not busy then
        failed = false
        message = ""
        load()
    else
        render()
    end
end

function onClose()
    opened = false
end
