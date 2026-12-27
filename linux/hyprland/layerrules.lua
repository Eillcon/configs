local style = require("appearance")
if style.blurEnabled then
    hl.layer_rule({ match = { namespace = "^personal-surface$" }, blur = true, ignore_alpha = 0.01 })
end
