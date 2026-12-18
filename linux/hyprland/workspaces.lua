-- Ten shared persistent workspaces, including 10 (bound to the 0 key).
local count = 10
for i = 1, count do
    hl.workspace_rule({ workspace = tostring(i), persistent = true })
end
return count
