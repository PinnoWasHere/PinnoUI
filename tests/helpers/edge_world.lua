local stub = require("stub")
local clip = require("chat_clip")

-- What Render.WatchScreen asks of the client: whose window a global name is, and where a region lies.

local M = {}

function M.use()
    local secure, W, keep = issecurevariable, stub.Widget, {}
    _G.issecurevariable = function(t, k)
        if t == _G and type(k) == "string" and (k:find("^DaylightUI") or k:find("^PenUltimateUI")) then return false, "DaylightUI" end
        return secure(t, k)
    end
    for i, name in ipairs({ "GetLeft", "GetRight", "GetTop", "GetBottom" }) do
        keep[name] = rawget(W, name)
        W[name] = function(f)
            local v = select(i, clip.Screen(f))
            return v and v / f:GetEffectiveScale()
        end
    end
    stub.onReset = stub.onReset or {}
    table.insert(stub.onReset, function()
        _G.issecurevariable = secure
        for name, f in pairs(keep) do W[name] = f end
    end)
end

-- The frames made to measure where region is.
function M.watching(region)
    local out = {}
    for _, f in ipairs({ UIParent:GetChildren() }) do
        for _, p in ipairs(f.__points or {}) do if p[2] == region then out[#out + 1] = f end end
    end
    return out
end

return M
