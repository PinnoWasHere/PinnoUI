-- Every .lua file under a tests folder, as paths inside it ("UnitFrames/test_player.lua", "pin.lua"), sorted.
-- The game's own code (blizzard/) is left out. dir ends in a slash.

return function(dir)
    local windows = package.config:sub(1, 1) == "\\"
    local cmd = windows and ('dir /s /b /a-d "' .. dir:gsub("/", "\\") .. '*.lua" 2>nul')
        or ('find "' .. dir .. '" -name "*.lua" 2>/dev/null')
    local pipe, out = io.popen(cmd), {}
    for line in pipe:lines() do
        local path = "/" .. line:gsub("%s+$", ""):gsub("\\", "/")
        -- dir on Windows prints whole paths: what follows the last "/<dir>" is the path inside it.
        local at, from = nil, 1
        while true do
            local _, e = path:lower():find("/" .. dir:lower(), from, true)
            if not e then break end
            at, from = e, e
        end
        local rel = at and path:sub(at + 1)
        if rel and not rel:find("^blizzard/") then out[#out + 1] = rel end
    end
    pipe:close()
    table.sort(out)
    return out
end
