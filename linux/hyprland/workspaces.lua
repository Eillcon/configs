local desktop = require("desktop")
local count = desktop.workspaceCount
for i = 1, count do
    local rule = { workspace = tostring(i), persistent = true }
    local layout = desktop["layout" .. i]
    if layout ~= "default" then rule.layout = layout end
    hl.workspace_rule(rule)
end
return count
