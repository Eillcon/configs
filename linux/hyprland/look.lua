local a = require("appearance")
local blur = {
    enabled = a.blurEnabled, size = a.blurSize, passes = a.blurPasses,
    new_optimizations = true, variant = a.blurVariant,
    acrylic = {
        refraction = a.blurRefraction, clarity = a.blurClarity,
        bulb = a.blurBulb, aberration = a.blurAberration,
    },
}
local function rgba(color)
    return "rgba(" .. color:sub(2) .. "ff)"
end
hl.config({
    general = {
        gaps_in = a.gapInner, gaps_out = a.gapOuter, border_size = a.borderWidth,
        col = { active_border = rgba(a.accent), inactive_border = rgba(a.border) },
        layout = require("shortcuts").layouts[1], resize_on_border = true, allow_tearing = false,
    },
    decoration = {
        rounding = a.radius, active_opacity = a.windowOpacity, inactive_opacity = a.inactiveWindowOpacity,
        shadow = { enabled = a.shadowEnabled },
        blur = blur,
    },
    misc = { disable_hyprland_logo = true, force_default_wallpaper = -1 },
})
