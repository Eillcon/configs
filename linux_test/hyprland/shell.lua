-- Stage 7 foundation only: one lazy preview shell, no permanent panel.
hl.on("hyprland.start", function()
    hl.exec_cmd('bash "$HOME/.config/quickshell/personal/session.sh" start')
end)
hl.on("hyprland.shutdown", function()
    hl.exec_cmd('bash "$HOME/.config/quickshell/personal/session.sh" stop')
end)
