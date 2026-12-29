local S = require("secret_scan")

-- The file-level secret helpers in Style.lua, ChatIcons.lua and Player.lua (GlowEnds and menuName
-- test through them). A global issecretvalue that is not a function counts as
-- absent: the helper answers false and never calls it.

local FILES = { "Look/Style.lua", "Chat/ChatIcons.lua", "UnitFrames/Player.lua" }

local function helper(file, detector)
    local src = S.body(file, "local function secret(v)")
    assert(#src > 0, file .. ": no secret helper")
    local fn = assert(loadstring(src .. "\nreturn secret", "=" .. file))
    setfenv(fn, { rawget = rawget, type = type, _G = { issecretvalue = detector } })
    return fn()
end

T.test("secret helpers: a detector that is not a function counts as absent", function()
    for _, file in ipairs(FILES) do
        for _, d in ipairs({ false, true, 0, "x" }) do
            local ok, got = pcall(helper(file, d), 1)
            T.truthy(ok, file .. " with issecretvalue = " .. tostring(d) .. ": " .. tostring(got))
            T.eq(got, false, file .. " with issecretvalue = " .. tostring(d))
        end
        T.eq(helper(file, nil)(1), false, file .. " without issecretvalue")
    end
end)

T.test("secret helpers: a detector function decides", function()
    for _, file in ipairs(FILES) do
        local secret = helper(file, function(v) return v == "s" end)
        T.eq(secret("s"), true, file .. ": a secret")
        T.eq(secret(1), false, file .. ": a plain value")
    end
end)
