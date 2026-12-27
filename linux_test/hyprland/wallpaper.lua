-- Set the selected wallpaper on compositor startup.
hl.on("hyprland.start", function()
    hl.exec_cmd('bash "$HOME/.config/personal-desktop/appearance/wallpaper.sh"')
end)
