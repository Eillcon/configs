local a = require("appearance")
local function rgba(color)
    return "rgba(" .. color:sub(2) .. "ff)"
end
hl.config({
    general = {
        gaps_in = a.gapInner, gaps_out = a.gapOuter, border_size = a.borderWidth,
        col = { active_border = rgba(a.accent), inactive_border = rgba(a.border) },
        layout = require("shortcuts").layouts[1], resize_on_border = require("desktop").resizeOnBorder, allow_tearing = false,
    },
    decoration = {
        rounding = a.windowRadius, active_opacity = a.windowOpacity, inactive_opacity = a.inactiveWindowOpacity,
        shadow = { enabled = a.shadowEnabled },
        blur = { enabled = a.blurEnabled, size = a.blurSize, passes = a.blurPasses, new_optimizations = true },
    },
    -- Match the active appearance before the wallpaper client has its first frame.
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true,
             force_default_wallpaper = -1, background_color = rgba(a.background) },
})

-- Optional original Impasto refraction backend. Never load an unverified ABI plugin.
function configsSetRefraction(enabled)
    if hl.plugin and hl.plugin.hyprglass ~= nil then
        hl.plugin.hyprglass.config({
        enabled = enabled,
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
end
configsSetRefraction(a.blurEnabled and a.refractionEnabled)

