hl.window_rule({
    name = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Enforce the theme shadow policy per window; global shadow state can reset on reload.
if not require("appearance").shadowEnabled then
    hl.window_rule({
        name = "theme-no-shadow",
        match = { class = ".*" },
        no_shadow = true,
    })
end
