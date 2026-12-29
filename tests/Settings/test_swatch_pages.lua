local stub = require("stub")
local W = require("secondary_world")
local S = require("swatch_world")
local world, near3, hex, controls, open, put, sample, fill, compare, noErrors = S.world, S.near3, S.hex, S.controls, S.open, S.put, S.sample, S.fill, S.compare, S.noErrors

-- The followed colors of the group and nameplate pages, a pick and its Cancel, and the custom colors that rest, on every page
-- (docs/DECISIONS.md D25).

local PAGES = { "general", "player", "target", "targettarget", "focus", "focustarget", "pet", "party", "raid", "portraits", "totems", "druidbars", "plates",
    "threat", "meters", "buffs", "chat", "databar", "xp", "minimap", "tooltips", "banners", "windows" }
local CLASSES = { "own", "SHAMAN", "WARLOCK", "ROGUE" }

T.test("swatches follow: Party and Raid: a Class (dark) text shows the ink of the tile the class pick drives; a pick is its own", function()
    local ns = world()
    for _, case in ipairs({ { "party", "Health", "percent", "Color", "Text color" },
        { "raid", "Text", "percent", "Percent color", "Percent text color" }, { "raid", "Text", "name", "Name color", "Name text color" } }) do
        local page, tab, text, label, source = unpack(case)
        local what = page .. " " .. text
        open(ns, page, tab)
        local function swatch()
            for _, row in ipairs(ns.Workspace.Window().page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    if c and c.o.key == text .. ".color" then return c end
                end
            end
        end
        for _, class in ipairs(CLASSES) do
            ns.WorkspacePreview.SetClass(class)
            T.eq(swatch().field:GetText(), hex(ns, { sample(ns).text[text]:GetTextColor() }), what .. " " .. class .. " / " .. label)
        end
        put(ns, source, "classdark")
        swatch().o.set({ 0.2, 0.4, 0.6 })
        stub.RunTimers()
        T.eq(controls(ns)[source].o.get(), "custom", what .. ": the pick is in force")
        T.truthy(near3({ sample(ns).text[text]:GetTextColor() }, { 0.2, 0.4, 0.6 }), what .. ": and the preview draws it")
    end
    noErrors()
end)

T.test("swatches follow: the dispel highlight follows the first type's color until it is picked", function()
    local ns = world()
    open(ns, "party", "Dispel")
    put(ns, "Magic", { 0.2, 0.4, 0.6 })
    T.eq(controls(ns)["Override type color"].field:GetText(), hex(ns, { 0.2, 0.4, 0.6 }))
end)

T.test("swatches follow: the nameplates' face shows the preview's hostile pair with a neutral mob's plate up", function()
    local PW = require("plates_world")
    local _, ns = PW.load()
    PW.show("nameplate1", PW.neutral())
    open(ns, "plates", "Body")
    local g = ns.WorkspacePlatePreview.View("body").plates[1].skin.tex.face.__gradient
    T.eq(compare(ns, "plates", { ["Face gradient: light end"] = { g[2].r, g[2].g, g[2].b },
        ["Face gradient: dark end"] = { g[3].r, g[3].g, g[3].b } }), "")
end)

T.test("swatches follow: on every page a custom color beside its dropdown rests until the dropdown is Custom", function()
    local ns = world()
    local bad, seen = {}, 0
    for _, page in ipairs(PAGES) do
        for tab, name in ipairs(ns.Workspace.TabLabels(page)) do
            ns.Workspace.Open(page)
            ns.Workspace.SelectTab(tab)
            stub.RunTimers()
            for _, row in ipairs(ns.Workspace.Window().page.rows) do
                local source
                for _, c in ipairs(row.controls or {}) do
                    if c and (c.kind == "dropdown" or c.kind == "seal") then
                        source = nil
                        for _, ch in ipairs(c.o.choices() or {}) do if ch[1] == "custom" then source = c end end
                    elseif c and c.kind == "swatch" and source and T.label(c):lower():find("custom", 1, true) then
                        seen = seen + 1
                        local rests = c.o.disabled ~= nil and c.o.disabled() == true or c.o.hidden ~= nil and c.o.hidden() == true
                        if source.o.get() ~= "custom" and not rests then
                            bad[#bad + 1] = page .. " / " .. name .. " / " .. T.label(source) .. " / " .. T.label(c)
                        end
                    end
                end
            end
        end
    end
    T.truthy(seen > 40, "custom colors seen: " .. seen)
    T.eq(table.concat(bad, "\n"), "")
end)

T.test("swatches follow: picking a power end starts from the shown color; Cancel leaves it following, a pick keeps the other end", function()
    local ns = world({ focus = W.ally({ class = "WARRIOR" }) })
    local inst = ns.Player.Focus
    inst.Set("showPower", true)
    inst.Set("power.mode", "chromatic")
    open(ns, "focus", "Power")
    ns.WorkspacePreview.SetClass("ROGUE")
    local picker = stub.ColorPicker()
    local c = controls(ns)["Power start color"]
    local start, finish = c.field:GetText(), controls(ns)["Power end color"].field:GetText()
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(hex(ns, { picker:GetColorRGB() }), start, "the picker opens on the shown color")
    picker:Move(0.1, 0.2, 0.3)
    T.eq(controls(ns)["Power color"].o.get(), "custom", "a pick is in force at once")
    picker:Cancel()
    for _, key in ipairs({ "power.source", "power.custom", "power.custom2" }) do
        T.isnil(rawget(inst.Saved(), key), key .. " after Cancel")
    end
    T.eq(c.field:GetText(), start, "following again")

    c.hit:GetScript("OnClick")(c.hit)
    picker:Move(0.1, 0.2, 0.3)
    picker:Okay()
    stub.RunTimers()
    local a, b = fill(sample(ns).power)
    T.truthy(near3(a, { 0.1, 0.2, 0.3 }), "the start picked is drawn")
    T.eq(hex(ns, b), finish, "the end stays as shown")
end)

T.test("swatches follow: a solid power fill shows its one color at both ends; an end color picked makes it a gradient", function()
    local ns = world({ focus = W.ally({ class = "WARRIOR" }) })
    local inst = ns.Player.Focus
    inst.Set("showPower", true)
    open(ns, "focus", "Power")
    local start, finish = controls(ns)["Power start color"], controls(ns)["Power end color"]
    T.eq(finish.field:GetText(), start.field:GetText(), "one color")
    start.o.set({ 0.1, 0.2, 0.3 })
    stub.RunTimers()
    local a, b = fill(sample(ns).power)
    T.truthy(near3(a, { 0.1, 0.2, 0.3 }) and near3(b, a), "a start picked is the whole fill")
    T.eq(controls(ns)["Power end color"].field:GetText(), hex(ns, a), "and the end shows it")
    controls(ns)["Power end color"].o.set({ 0.7, 0.2, 0.3 })
    stub.RunTimers()
    a, b = fill(sample(ns).power)
    T.truthy(near3(a, { 0.1, 0.2, 0.3 }) and near3(b, { 0.7, 0.2, 0.3 }), "an end picked is drawn")
    controls(ns)["Power end color"].o.reset.run()
    stub.RunTimers()
    T.isnil(rawget(inst.Saved(), "power.mode"), "its reset has the fill solid again")
end)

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
