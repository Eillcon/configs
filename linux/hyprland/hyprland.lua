-- Personal compositor configuration, Hyprland 0.57.
for _, name in ipairs({"monitors", "env", "look", "layouts", "animations", "input", "workspaces", "keybinds", "windowrules", "layerrules", "wallpaper", "shell"}) do
    require(name)
end

-- Apply the resolved shadow policy after all compositor modules.
hl.config({ decoration = { shadow = { enabled = require("appearance").shadowEnabled } } })
