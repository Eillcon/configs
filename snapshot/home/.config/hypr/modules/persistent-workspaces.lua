-- Keep workspaces 1–10 alive, even when empty.
for i = 1, 10 do
    hl.workspace_rule({
        workspace = tostring(i),
        persistent = true
    })
end
