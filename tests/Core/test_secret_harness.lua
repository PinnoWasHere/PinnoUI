local stub = require("stub")
local H = require("pu_harness")

-- The harness refuses a secret argument from PenUltimate UI's code to a method the game's docs
-- mark AllowedWhenUntainted or NotAllowed, as the client does (pu_harness fitSecretArgs).
-- The fake game's own code, Daylight UI's and the tests pass.

-- Calls f[name](f, value) from a chunk that claims the given source file.
local function callFrom(source, f, name, value)
    local chunk = assert(load("local f, name, v = ...; f[name](f, v)", "@" .. source))
    return pcall(chunk, f, name, value)
end

local REFUSED = "Secret values are only allowed during untainted execution for this argument."

T.test("secret harness: PenUltimate UI's code passing a secret to SetShown or SetFrameLevel raises the client's error", function()
    stub.Reset()
    T.truthy(stub.refusesSecrets and stub.refusesSecrets.SetShown, "the docs mark SetShown")
    local f = CreateFrame("Frame", nil, UIParent)
    local mine = stub.PLUGIN_DIR .. "PenUltimateUI.lua"
    for _, name in ipairs({ "SetShown", "SetFrameLevel" }) do
        local fine, why = callFrom(mine, f, name, stub.Secret(true))
        T.falsy(fine, name .. " refused")
        T.truthy(tostring(why):find(REFUSED, 1, true), name .. ": the client's message")
        T.truthy(tostring(why):find("'" .. name .. "'", 1, true), name .. ": names the method")
    end
    T.eq(stub.secretArgErrors, 2, "both counted")
    local site = next(stub.secretArgSites)
    T.truthy(site and site:find("PenUltimateUI.lua:1", 1, true), "the site names the caller: " .. tostring(site))
end)

T.test("secret harness: plain values, Daylight UI's code and the tests pass", function()
    stub.Reset()
    local f = CreateFrame("Frame", nil, UIParent)
    T.truthy(callFrom(stub.PLUGIN_DIR .. "PenUltimateUI.lua", f, "SetShown", false), "a plain value from PenUltimate UI")
    T.truthy(callFrom(stub.DUI_ROOT .. "Core.lua", f, "SetShown", stub.Secret(true)), "a secret from Daylight UI")
    T.truthy(pcall(f.SetShown, f, stub.Secret(true)), "a secret from a test")
    T.eq(stub.secretArgErrors, 0, "nothing refused")
end)

T.test("secret harness: a name refused on some types only is refused on those types", function()
    stub.Reset()
    local mine = stub.PLUGIN_DIR .. "PenUltimateUI.lua"
    T.truthy(stub.typedSecretRefusals.SetValue, "SetValue refuses on some types")
    T.falsy(callFrom(mine, CreateFrame("Slider", nil, UIParent), "SetValue", stub.Secret(1)), "Slider:SetValue refuses")
    T.truthy(callFrom(mine, CreateFrame("StatusBar", nil, UIParent), "SetValue", stub.Secret(1)), "StatusBar:SetValue accepts")
    T.truthy(callFrom(mine, CreateFrame("Frame", nil, UIParent), "SetAlpha", stub.Secret(1)), "Frame:SetAlpha accepts")
    T.falsy(callFrom(mine, CreateFont("PUSecretHarnessFont"), "SetAlpha", stub.Secret(1)), "Font:SetAlpha refuses")
    local fs = UIParent:CreateFontString()
    T.truthy(callFrom(mine, fs, "SetText", stub.Secret("x")), "FontString:SetText accepts")
    T.falsy(callFrom(mine, CreateFrame("Button", nil, UIParent), "SetText", stub.Secret("x")), "Button:SetText refuses")
    T.eq(stub.secretArgErrors, 3, "three refused")
end)

T.test("secret harness: a reset clears the count", function()
    stub.Reset()
    local f = CreateFrame("Frame", nil, UIParent)
    callFrom(stub.PLUGIN_DIR .. "PenUltimateUI.lua", f, "SetShown", stub.Secret(true))
    T.eq(stub.secretArgErrors, 1, "one refusal")
    stub.Reset()
    T.eq(stub.secretArgErrors, 0, "cleared")
    T.eq(next(stub.secretArgSites), nil, "sites cleared")
end)

T.test("secret harness: the plugin check tells PenUltimate UI's files", function()
    T.truthy(H.IsPluginFile("@" .. stub.PLUGIN_DIR .. "PenUltimateUI.lua"), "a PenUltimate UI file")
end)
