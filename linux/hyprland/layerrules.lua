local style = require("appearance")
-- Keep named handles available to the reversible live appearance adapter.
configsSurfaceBlur = hl.layer_rule({ name = "configs-surface-blur", match = { namespace = "^personal-surface$" }, blur = true, ignore_alpha = 0.01 })
configsSurfaceBlur:set_enabled(style.blurEnabled)
configsPanelBlur = hl.layer_rule({ name = "configs-panel-blur", match = { namespace = "^personal-panel$" }, blur = true, ignore_alpha = 0.01 })
configsPanelBlur:set_enabled(style.panelBlurEnabled)

-- The panel owns its own interaction animations. Never animate its layer entrance.
hl.layer_rule({ name = "configs-panel-no-entrance", match = { namespace = "^personal-panel$" }, no_anim = true })

-- These surfaces already establish their own geometry; avoid a second compositor entrance delay.
hl.layer_rule({ name = "configs-overlay-no-entrance", match = { namespace = "^(personal-surface|impasto-capture)$" }, no_anim = true })
