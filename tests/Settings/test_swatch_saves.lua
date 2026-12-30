local stub = require("stub")
local S = require("swatch_world")
local world, open = S.world, S.open

-- The followed colors write nothing by themselves (docs/DECISIONS.md D25).

T.test("swatches follow: opening the pages saves nothing", function()
    local ns = world()
    local DB = rawget(_G, "DaylightUI").DB
    local function text(v)
        if type(v) ~= "table" then return tostring(v) end
        local out = {}
        for k, x in next, v do out[#out + 1] = tostring(k) .. "=" .. text(x) end
        table.sort(out)
        return "{" .. table.concat(out, ",") .. "}"
    end

    -- The window saves which page is open, so it starts and ends on one page.

    open(ns, "target", "General")
    local was = text(DB.Active())
    for _, page in ipairs({ "targettarget", "focus", "focustarget", "pet", "party", "raid", "plates", "player", "target" }) do
        for tab in ipairs(ns.Workspace.TabLabels(page)) do
            ns.Workspace.Open(page)
            ns.Workspace.SelectTab(tab)
            stub.RunTimers()
        end
    end
    T.eq(text(DB.Active()) == was, true)
end)
