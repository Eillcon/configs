local a = require("appearance")
hl.on("hyprland.start", function()
    hl.exec_cmd('"$HOME/.local/bin/personal-wallpaper" ' .. a.theme)
end)
