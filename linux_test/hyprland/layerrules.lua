local style = require("appearance")
if style.blurEnabled then
    hl.layer_rule({ match = { namespace = "^personal-surface$" }, blur = true, ignore_alpha = 0.01 })
end
-- The grouped panel and island share one bounded layer surface.
if style.panelBlurEnabled then
    hl.layer_rule({ match = { namespace = "^personal-panel$" }, blur = true, ignore_alpha = 0.01 })
end
