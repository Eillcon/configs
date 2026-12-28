-- The resolver owns theme data; browsing is a reversible live preview.
local helper = noctalia.expandPath("~/configs/linux/noctalia/personal_profile.py")
local opened = false
local busy = false
local catalog = nil
local message = ""
local failed = false
local position = 0
local target = 0
local previewToken = nil
local previewRunning = false
local lastPreview = nil
local generation = 0
local preview
local SIDE = 244
local CENTRE = 364
local render
local load
local closing = false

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

local function cancelToken(token)
    if token then
        noctalia.runAsync({"python3", helper, "cancel-preview", token})
    end
end

preview = function()
    if not opened or busy or previewRunning or not previewToken then return end
    local theme = themeAt(target)
    if not theme or theme.id == lastPreview then return end
    local token = previewToken
    local thisGeneration = generation
    previewRunning = true
    lastPreview = theme.id
    local started = noctalia.runAsync({"python3", helper, "preview-picker", token, theme.id}, function(result)
        if thisGeneration ~= generation or token ~= previewToken then return end
        previewRunning = false
        if busy then return end
        if result.exitCode ~= 0 or result.timedOut then
            finishError(result)
            return
        end
        -- Coalesce rapid navigation to the latest target, without waiting
        -- for the animation to finish.
        preview()
    end, 30000)
    if not started then
        previewRunning = false
        finishError({stderr = "Could not preview theme.", stdout = ""})
    end
end

local function closeOverlay()
    if closing then return end
    closing = true
    -- The compositor event will hide this layer. If IPC fails, hide as
    -- a fallback; Escape remains a native, unconditional submap reset.
    local sent = noctalia.umbriel.action({action = "submap", submap = "reset"}, function(ok, _err)
        if not ok then noctalia.layer.hide("picker") end
    end)
    if not sent then noctalia.layer.hide("picker") end
end

local function apply(theme)
    if busy or not theme or not previewToken then return end
    if theme.id == catalog.active and catalog.pending == "" then
        closeOverlay()
        return
    end
    busy = true
    failed = false
    message = "Applying " .. theme.name .. "..."
    render()
    local token = previewToken
    local thisGeneration = generation
    local started = noctalia.runAsync({"python3", helper, "commit-preview", token, theme.id}, function(result)
        if thisGeneration ~= generation then return end
        if result.exitCode ~= 0 or result.timedOut then
            finishError(result)
            return
        end
        if result.stdout:find("queued for next login", 1, true) then
            message = theme.name .. " queued for next login"
            previewToken = nil
            busy = false
            if opened then render() end
        else
            previewToken = nil
            busy = false
            message = ""
            if opened then closeOverlay() end
        end
    end, 60000)
    if not started then finishError({stderr = "Could not start the profile helper.", stdout = ""}) end
end

local function goTo(index)
    if busy or count() < 2 then return end
    -- A circular strip keeps the two adjacent themes visible even at the ends.
    target = index
    layer.setNeedsFrameTick(true)
    preview()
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
                local imageHeight = math.floor(imageWidth * 9 / 16 + 0.5)
                local accent = theme.colors[3]
                local focused = index == target
                table.insert(tiles, ui.column({
                    key = "slot-" .. index, width = slotWidth, clip = true,
                    align = "center", justify = "center",
                }, {
                    ui.column({
                        width = imageWidth, height = imageHeight, gap = 0, align = "start", clip = true,
                        onClick = function() press(tileIndex) end,
                    }, {
                        ui.image({
                            path = theme.wallpaper, width = imageWidth,
                            height = imageHeight,
                            radius = 9, fit = "cover",
                            border = focused and accent or "#00000000",
                            borderWidth = focused and 2 or 0,
                        }),
                        -- Paint this caption back over the lower left of the image.
                        ui.row({width = imageWidth, height = 28, translateY = -30,
                            paddingH = 10, gap = 7, align = "center", justify = "start"}, {
                            ui.box({fill = accent, radius = 5, width = 10, height = 10}),
                            ui.label({
                                text = theme.name,
                                color = "#ffffff", shadow = true, fontWeight = "semibold",
                                fontSize = focused and 16 or 14,
                            }),
                        }),
                    }),
                }))
            end
        end
    end
    local children = {
        ui.row({key = "carousel", width = SIDE * 2 + CENTRE, height = 220, gap = 0, clip = true,
            align = "center", justify = "center"}, tiles),
    }
    -- No heading, instructions, status badges or buttons in the normal view.
    if message ~= "" then
        table.insert(children, ui.label({text = message,
            color = failed and "error" or "on_surface_variant", textAlign = "center", maxLines = 2}))
    end
    -- An actual layer-shell surface has no Noctalia panel decoration.
    layer.render(ui.column({
        gap = 5, flexGrow = 1, align = "center", justify = "center",
        fill = "#00000000", onClick = closeOverlay,
    }, children))
end

load = function()
    busy = true
    if opened then render() end
    local thisGeneration = generation
    local started = noctalia.runAsync({"python3", helper, "begin-preview"}, function(result)
        if result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
            if thisGeneration == generation then finishError(result) end
            return
        end
        local value = noctalia.json.decode(result.stdout)
        if thisGeneration ~= generation or not opened then
            if type(value) == "table" then cancelToken(value.token) end
            return
        end
        if type(value) ~= "table" or type(value.token) ~= "string" or type(value.themes) ~= "table" or #value.themes == 0 then
            finishError({stderr = "No themes found.", stdout = ""})
            return
        end
        catalog = value
        previewToken = value.token
        lastPreview = catalog.active
        previewRunning = false
        local chosen = catalog.active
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

-- Layer entries are created only while the compositor submap is active.
function onIpc(event, _payload)
    if busy or not catalog or closing then return end
    if event == "left" then
        goTo(target - 1)
    elseif event == "right" then
        goTo(target + 1)
    elseif event == "apply" then
        apply(themeAt(target))
    end
end

function onExit()
    opened = false
    generation += 1
    cancelToken(previewToken)
end

-- Render on entry, since layers have no panel onOpen lifecycle.
opened = true
generation += 1
load()

function onFrameTick(deltaMs)
    if not opened then return end
    local distance = target - position
    if math.abs(distance) < 0.025 then
        position = target
        layer.setNeedsFrameTick(false)
    else
        position += distance * (1 - math.exp(-math.min(tonumber(deltaMs) or 16, 50) / 34))
    end
    render()
end
