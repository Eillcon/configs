local a = require("appearance")
-- Virtual GPU rendering glitches when Hyprglass and animations coexist.
local vm = os.execute("systemd-detect-virt --vm --quiet") == true
local enabled = a.animationMs > 0 and not (vm and a.refractionEnabled and a.blurEnabled)
hl.config({ animations = { enabled = enabled } })
if enabled then
    hl.curve("desktop", { type = "bezier", points = { {0.22, 1}, {0.36, 1} } })
    local function animation(leaf, style)
        hl.animation({ leaf = leaf, enabled = true, speed = a.animationMs / 100, bezier = "desktop", style = style })
    end
    animation("global")
    animation("windows", "popin 94%")
    animation("workspaces", "slide")
    animation("layers", "fade")
end
