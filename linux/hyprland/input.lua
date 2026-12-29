local desktop = require("desktop")
hl.config({
    input = {
        kb_layout = desktop.keyboardLayout, follow_mouse = desktop.followMouse == "follow mouse" and 1 or 0, sensitivity = desktop.pointerSensitivity,
        repeat_delay = desktop.repeatDelay, repeat_rate = desktop.repeatRate, accel_profile = desktop.accelProfile,
        touchpad = { natural_scroll = desktop.naturalScroll },
    },
    cursor = { inactive_timeout = 5 },
})
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
