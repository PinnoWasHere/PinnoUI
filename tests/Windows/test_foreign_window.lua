local F = require("first_login")

-- PenUltimate UI does nothing for the pieces of a window another addon makes: a large one would run out of the client's time.

local function ours(run)
    local n, first = 0, nil
    jit.off()       -- a compiled call is not counted
    debug.sethook(function()
        local at = debug.getinfo(2, "S")
        local file = at and at.source:gsub("\\", "/")
        if file and file:find("PenUltimateUI/", 1, true) and not file:find("/tests/", 1, true) then
            n, first = n + 1, first or file .. ":" .. at.linedefined
        end
    end, "c")
    local ok, err = pcall(run)
    debug.sethook()
    jit.on()
    if not ok then error(err, 0) end
    return n, first
end

local function window()
    local w = CreateFrame("Frame", "SomeAddonWindow", UIParent, "BackdropTemplate")
    w:SetSize(900, 600)
    w:SetPoint("CENTER")
    for i = 1, 300 do
        local b = CreateFrame("Button", nil, w)
        b:SetSize(20, 20)
        b:SetPoint("TOPLEFT", 4, -i)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.icon:SetTexture(134400)
        b.icon:SetVertexColor(1, 0.5, 0.2)
        b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.label:SetPoint("LEFT")
        b.label:SetText("Row " .. i)
        b.label:SetTextColor(1, 1, 1)
        b:Hide()
        b:Show()
    end
    w:Hide()
    w:Show()
end

T.test("another addon's large window is built and shown without any of PenUltimate UI's code", function()
    local _, ns = F.login()
    T.truthy(ours(function() ns.Layout.PxPerUnit() end) > 0, "fixture: PenUltimate UI's code is seen")
    local n, first = ours(window)
    T.eq(n, 0, "PenUltimate UI ran " .. tostring(first))
end)
