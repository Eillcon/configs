local a = require("appearance")
-- Temporarily disabled pending physical hardware rendering verification.
local enabled = false
hl.config({ animations = { enabled = enabled } })
if enabled and a.animationMs > 0 then
    hl.curve("desktop", { type = "bezier", points = { {0.22, 1}, {0.36, 1} } })
    local function animation(leaf, style)
        hl.animation({ leaf = leaf, enabled = true, speed = a.animationMs / 100, bezier = "desktop", style = style })
    end
    animation("global")
    animation("windows", "popin 94%")
    animation("workspaces", "slide")
    animation("layers", "fade")
end
