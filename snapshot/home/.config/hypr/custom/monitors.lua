-- Restore saved display profiles before desktop startup.

local resolver = io.popen(
    'python3 "$HOME/.config/quickshell/scripts/display_startup.py" lua'
)

if resolver then
    local rules = resolver:read("*a")
    resolver:close()

    if rules and rules ~= "" then
        local valid = true

        for line in rules:gmatch("[^\r\n]+") do
            if not line:match("^hl%.monitor%(%{.*%}%)$") then
                valid = false
                break
            end
        end

        if valid then
            local chunk = load(rules, "saved-display-profile")
            if chunk then
                local ok, err = pcall(chunk)
                if not ok then
                    print("Display profile:", err)
                end
            end
        end
    end
end
