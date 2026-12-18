hl.config({
    input = {
        kb_layout = "gb", follow_mouse = 1, sensitivity = 0,
        repeat_delay = 300, repeat_rate = 40, accel_profile = "flat",
        touchpad = { natural_scroll = true },
    },
    cursor = { inactive_timeout = 5 },
})
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
