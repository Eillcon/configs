-- A native, event-driven controller; no external daemon or polling loop.
-- Umbriel's modal submap is the single source of overlay visibility.
local SUBMAP = "personal-theme-picker"
local subscription = noctalia.compositor.subscribe({events = {"submap"}}, function(event, data)
    if event == "reset" then
        noctalia.layer.hide("picker")
    elseif event == "submap" then
        if data == SUBMAP then
            noctalia.layer.show("picker")
        else
            noctalia.layer.hide("picker")
        end
    end
end)
if subscription == nil then
    noctalia.log("Theme picker requires Umbriel submap events")
end
