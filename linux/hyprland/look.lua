hl.config({
    general = { gaps_in = 1, gaps_out = 2, border_size = 1, layout = "dwindle", resize_on_border = true, allow_tearing = false },
    decoration = {
        rounding = 2, active_opacity = 1.0, inactive_opacity = 1.0,
        shadow = { enabled = false },
        blur = { enabled = true, size = 6, passes = 2, new_optimizations = true },
    },
    misc = { disable_hyprland_logo = true, force_default_wallpaper = -1 },
})
