-- Build launch commands from the generated application role table.
local roles = require("selected_apps")
local function launch(role)
    local app = assert(roles[role], "Missing application role: " .. role)
    if app.terminal then
        return roles.terminal.command .. " " .. app.command
    end
    return app.command
end
return { terminal = launch("terminal"), browser = launch("browser"), file_manager = launch("file_manager"), editor = launch("editor") }
