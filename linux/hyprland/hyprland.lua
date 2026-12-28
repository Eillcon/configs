-- Personal compositor configuration, Hyprland 0.57.
-- Reload generated inputs as well as configuration modules.
for _, name in ipairs({"appearance", "programs", "shortcuts"}) do
    package.loaded[name] = nil
end
for _, name in ipairs({"monitors", "env", "look", "layouts", "animations", "input", "workspaces", "keybinds", "windowrules", "layerrules", "wallpaper", "shell"}) do
    package.loaded[name] = nil
    require(name)
end

