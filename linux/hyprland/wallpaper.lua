-- Only the selected wallpaper daemon; Quickshell remains deferred to Stage 7.
hl.on("hyprland.start", function()
    hl.exec_cmd('bash "$HOME/.config/personal-desktop/appearance/wallpaper.sh"')
end)
