local a = require("appearance")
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
        rounding = a.windowRadius, active_opacity = a.windowOpacity, inactive_opacity = a.inactiveWindowOpacity,
        shadow = { enabled = a.shadowEnabled },
        blur = { enabled = a.blurEnabled, size = a.blurSize, passes = a.blurPasses, new_optimizations = true },
    },
    misc = { disable_hyprland_logo = true, force_default_wallpaper = -1 },
})

-- Optional original Impasto refraction backend. Never load an unverified ABI plugin.
if hl.plugin and hl.plugin.hyprglass ~= nil then
    hl.plugin.hyprglass.config({
        enabled = a.blurEnabled and a.refractionEnabled,
        blur_strength = 0.7,
        refraction_strength = 1.0,
        chromatic_aberration = 0.6,
        fresnel_strength = 1.0,
        specular_strength = 1.0,
        edge_thickness = 0.10,
        lens_distortion = 0.3,
        tint_color = 0x8899aa11,
        dark = { brightness = 1.0, contrast = 1.0, saturation = 0.9, adaptive_dim = 0.0 },
    })
end

-- Reapply the selected shadow policy after the glass backend is configured.
hl.config({ decoration = { shadow = { enabled = a.shadowEnabled } } })
