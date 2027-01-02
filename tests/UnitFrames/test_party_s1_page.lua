local stub = require("stub")
local W = require("party_world")

-- Whether label on tab is Daylight UI's own setting: its raid switch, the lists of spells, and all of Pets and Targets.
local function theirs(tab, label)
    return tab == "Pets" or tab == "Targets" or tab == "General" and label == "Use raid frames in a party"
        or tab == "Auras" and label:find(" list$") ~= nil
end

local function visit(ns, fn)
    ns.Workspace.Open("party")
    local win = ns.Workspace.Window()
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.kind ~= "action" then fn(c, b.text:GetText()) end
            end
        end
    end
    ns.Workspace.Close()
end

T.test("party S1 page: every drawn layer has an editable control and a reset; Daylight UI's rows are the ones named", function()
    local _, ns = W.Load({ on = false })
    local seen, P = {}, ns.Party
    visit(ns, function(c, tab)
        local key = c.o.key
        if tab == "Icons" then return T.falsy(key, "the Icons section holds Daylight UI's settings alone") end
        if tostring(c.o.label):lower():find("target outline", 1, true) then return T.falsy(key, "Daylight UI's own switch and color") end
        if not key then
            if theirs(tab, tostring(c.o.label)) then return end
            T.eq(c.o.label, "PenUltimate UI party", tab)
            return
        end
        T.falsy(seen[key], "duplicate control " .. key)
        seen[key] = true
        local spec = P.SETTINGS[key]
        T.truthy(spec, key)
        T.truthy(c.o.reset and c.o.reset.isDefault(), key)
        local v = c.o.get()
        if spec == "switch" then
            c.o.set(not v)
        elseif spec == "color" then
            c.o.set({ 0.1, 0.2, 0.35 })
        elseif spec == "list" then
            c.o.set("AsapCondensed700")
        elseif spec.lo then
            c.o.set(v == c.o.min and c.o.max or c.o.min)
        else
            c.o.set(spec[1] == v and spec[2] or spec[1])
        end
        T.falsy(c.o.reset.isDefault(), "changed " .. key)
        c.o.reset.run()
        T.truthy(c.o.reset.isDefault(), "reset " .. key)
    end)
    for _, p in ipairs(ns.Style.PARTY_PROPS) do
        if p[2] ~= "aggro" then T.truthy(seen[p[1]], "no control for " .. p[1]) end
    end
    for _, k in ipairs({ "width", "height", "railHeight", "bevel", "stripHeight", "stripGap", "spacing",
            "showPlayer", "fill.alpha", "stripe.color", "stripe.pitch", "strip.fill.alpha" }) do
        T.truthy(seen[k], k)
    end
    for _, layer in ipairs(ns.Player.PREDICT_LAYERS) do
        T.truthy(seen["predict." .. layer] and seen["predict." .. layer .. "Alpha"], layer)
    end
    T.isnil(P.Header(), "editing preferences does not take the party")
    T.eq(ns.Daylight.Setting("UnitFrames", "party.enabled"), true)
    W.Clean()
end)

T.test("party S1 page: opening all tabs is passive, bounds are enforced and the saved store is separate", function()
    local _, ns = W.Load({ on = false })
    local P = ns.Party
    visit(ns, function() end)
    T.isnil(ns.Layout.Peek("party"))
    T.falsy(P.Set("power.look", "A"))
    T.falsy(P.Set("showPlayer", 1))
    T.falsy(P.Set("width", 0 / 0))
    T.falsy(P.Set("fill.source", "blue"))
    T.falsy(P.Set("rim.color", { 1, 1, 2 }))
    T.falsy(P.Set("width", stub.Secret(150)))
    T.falsy(P.Set("sortBy", stub.Secret("name")))
    T.falsy(P.Set("rim.color", { stub.Secret(0.1), 1, 1 }))
    T.falsy(P.Set("rim.color", { 1, 0 / 0, 1 }))
    T.isnil(ns.Layout.Peek("party"), "rejected edits leave no data")
    T.truthy(P.Set("width", 900))
    T.eq(P.Settings().width, 400)
    T.truthy(P.Set("spacing", -1))
    T.eq(P.Settings().spacing, 0)
    T.isnil(ns.Layout.Peek("player"))
    T.isnil(ns.Layout.Peek("target"))
    T.isnil(ns.Layout.Peek("party").architecture, "no full unit-store defaults")
    W.Clean()
end)

T.test("party power size: the bar's height and gap stand on the Power tab, and go back with its Reset section", function()
    local _, ns = W.Load({ on = false })
    local where = {}
    visit(ns, function(c, tab) if c.o.key then where[c.o.key] = tab end end)
    T.eq(where.stripHeight, "Power")
    T.eq(where.stripGap, "Power")
    local keys = {}
    for _, sec in ipairs((ns.Links.Sections("party", "power"))) do
        for _, k in ipairs(sec.keys) do keys[k] = true end
    end
    T.truthy(keys.stripHeight and keys.stripGap, "Reset section holds both")
    W.Clean()
end)
