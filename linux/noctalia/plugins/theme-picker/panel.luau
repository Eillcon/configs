-- The resolver owns all theme data; browsing does not modify the desktop.
local helper = noctalia.expandPath("~/configs/linux/noctalia/personal_profile.py")
local opened = false
local busy = false
local catalog = nil
local message = ""
local failed = false
local position = 0
local target = 0
local SIDE = 244
local CENTRE = 364
local render
local load

local function count()
    return catalog and #catalog.themes or 0
end

local function themeAt(index)
    local n = count()
    if n == 0 then return nil end
    return catalog.themes[index % n + 1]
end

local function finishError(result)
    busy = false
    failed = true
    message = result.timedOut and "Operation timed out; check the profile before retrying."
        or (result.stderr ~= "" and result.stderr or result.stdout)
    if message == "" then message = "Theme operation failed." end
    if opened then render() end
end

local function apply(theme)
    if busy or not theme then return end
    if theme.id == catalog.active and catalog.pending == "" then
        panel.close()
        return
    end
    busy = true
    failed = false
    message = "Applying " .. theme.name .. "..."
    render()
    local started = noctalia.runAsync({"python3", helper, "apply-picker", theme.id}, function(result)
        if result.exitCode ~= 0 or result.timedOut then
            finishError(result)
            return
        end
        if result.stdout:find("queued for next login", 1, true) then
            message = theme.name .. " queued for next login"
            load()
        else
            busy = false
            message = ""
            if opened then panel.close() end
        end
    end, 60000)
    if not started then finishError({stderr = "Could not start the profile helper.", stdout = ""}) end
end

local function goTo(index)
    if busy or count() < 2 then return end
    -- A circular strip keeps the two adjacent themes visible even at the ends.
    target = index
    panel.setNeedsFrameTick(true)
end

local function press(index)
    if busy then return end
    if index == target then
        apply(themeAt(index))
    else
        goTo(index)
    end
end

render = function()
    local tiles = {}
    local n = count()
    if n > 0 then
        -- Keep the viewport width constant while the centre grows, its old
        -- neighbour shrinks and the two outside tiles enter/leave.
        local base = math.floor(position)
        local first, last = base - 1, base + 2
        if n == 1 then first, last = target, target end
        for index = first, last do
            local distance = math.abs(index - position)
            local emphasis = math.max(0, 1 - distance)
            local reveal = math.clamp(2 - distance, 0, 1)
            local fullWidth = SIDE + (CENTRE - SIDE) * emphasis
            local slotWidth = math.floor(fullWidth * reveal + 0.5)
            if slotWidth > 1 then
                local theme = themeAt(index)
                local tileIndex = index
                local imageWidth = math.floor(fullWidth - 12 + 0.5)
                local accent = theme.colors[3]
                local focused = index == target
                table.insert(tiles, ui.column({
                    key = "slot-" .. index, width = slotWidth, clip = true,
                    align = "center", justify = "center",
                }, {
                    ui.column({
                        width = imageWidth, gap = 7, align = "center",
                        onClick = function() press(tileIndex) end,
                    }, {
                        ui.image({
                            path = theme.wallpaper, width = imageWidth,
                            height = math.floor(imageWidth * 9 / 16 + 0.5),
                            radius = 9, fit = "cover",
                            border = focused and accent or "#00000000",
                            borderWidth = focused and 2 or 0,
                        }),
                        ui.row({gap = 7, align = "center", justify = "center"}, {
                            ui.box({fill = accent, radius = 5, width = 10, height = 10}),
                            ui.label({
                                text = theme.name,
                                color = focused and "on_surface" or "on_surface_variant",
                                fontSize = focused and 16 or 14,
                            }),
                        }),
                    }),
                }))
            end
        end
    end
    local children = {
        ui.row({key = "carousel", flexGrow = 1, gap = 0, clip = true,
            align = "center", justify = "center"}, tiles),
    }
    -- No heading, instructions, status badges or buttons in the normal view.
    if message ~= "" then
        table.insert(children, ui.label({text = message,
            color = failed and "error" or "on_surface_variant", textAlign = "center", maxLines = 2}))
    end
    panel.render(ui.column({
        gap = 5, padding = 12, flexGrow = 1, align = "stretch",
        radius = 12, fill = "surface/0.96",
    }, children))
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
        if type(value) ~= "table" or type(value.themes) ~= "table" or #value.themes == 0 then
            finishError({stderr = "No themes found.", stdout = ""})
            return
        end
        catalog = value
        local chosen = catalog.pending ~= "" and catalog.pending or catalog.active
        target = 0
        for i, theme in ipairs(catalog.themes) do
            if theme.id == chosen then target = i - 1 break end
        end
        position = target
        busy = false
        if opened then render() end
    end, 10000)
    if not started then finishError({stderr = "Could not read themes.", stdout = ""}) end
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
    panel.setNeedsFrameTick(false)
end

function onKey(chord, pressed, repeated)
    if not pressed or busy or not catalog then return end
    if chord == "Left" then
        goTo(target - 1)
    elseif chord == "Right" then
        goTo(target + 1)
    elseif (chord == "Return" or chord == "KP_Enter") and not repeated then
        apply(themeAt(target))
    end
end

function onFrameTick(deltaMs)
    if not opened then return end
    local distance = target - position
    if math.abs(distance) < 0.025 then
        position = target
        panel.setNeedsFrameTick(false)
    else
        position += distance * (1 - math.exp(-math.min(tonumber(deltaMs) or 16, 50) / 55))
    end
    render()
end
