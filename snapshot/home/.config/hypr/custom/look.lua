
-- Persistent theme accent
local accentFile = io.open(
    os.getenv("HOME") .. "/.local/state/quickshell/border-accent",
    "r"
)

if accentFile then
    local accent = accentFile:read("*l")
    accentFile:close()

    if accent and #accent == 6 and accent:match("^%x+$") then
        hl.config({
            general = {
                col = {
                    active_border = "rgba(" .. accent .. "ff)"
                }
            }
        })
    end
end

-- Append new windows to the bottom of the master stack.
hl.config({
    master = {
        new_status = "slave",
        new_on_top = false
    }
})
