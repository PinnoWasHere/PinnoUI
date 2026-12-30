local stub = require("stub")

-- The buff and debuff bars beside the minimap under Paper tags (PinnoUI/Buffs/Buffs.lua, AuraPaper.lua), on Daylight UI's real Buffs
-- module.

local function load(look)
    local DUI, ns = stub.LoadPlugin({ module = true, buffs = true, before = function()
        _G.GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
        CreateFrame("Frame", "BuffFrame", UIParent)
        CreateFrame("Frame", "DebuffFrame", UIParent)
        stub.SetUnits({ player = { name = "Me", class = "ROGUE" } })
    end })
    stub.SetScreen(2560, 1440, 0.64)
    stub.RunTimers()
    ns.mod.db.buffs.enabled = true
    if look then ns.mod.db.buffs.look = look end
    ns.Buffs.Apply()
    stub.RunTimers()
    return DUI, ns
end

local function each(ns, f)
    local n = 0
    for btn, rec in pairs(ns.Buffs.Painted()) do
        n = n + 1
        f(btn, rec)
    end
    return n
end

T.test("buffs paper: the tag is the default, and every icon of both bars has one", function()
    local _, ns = load()
    T.eq(ns.DEFAULTS.buffs.look, "paper")
    local kinds = {}
    T.truthy(each(ns, function(btn, rec)
        kinds[rec.info.bar] = true
        T.truthy(rec.paper and rec.paper.on, "in the look")
        T.truthy(rec.paper.tag:IsShown(), "a tag")
        local L = ns.Buffs.Layer(btn)
        T.eq(select(3, L.time:GetPoint(1)), "BOTTOM", "the time is on the tag")
        local r, g, b = L.time:GetTextColor()
        for i, v in ipairs({ r, g, b }) do T.near(v, ns.Style.AURA.paper.text[i], 1e-3) end
    end) > 0)
    T.truthy(kinds.buffs and kinds.debuffs, "both bars")
end)

T.test("buffs paper: a row has room for the tags, and Daylight UI's own back without them", function()
    local DUI, ns = load()
    local BL = DUI.modules and DUI.modules.Buffs and DUI.modules.Buffs.ns or stub.buffs
    local bar = BL.Bar
    local with = bar:GroupLayout(1).lineSpacing
    local w = bar:Size()
    T.near(with, bar:Setting("spacing") + ns.AuraPaper.Drop(ns.PlayerAuras.PaperLook(function(_, d) return d end, { tagged = true, buff = true }), w), 1e-6)
    ns.mod.db.buffs.look = "daylight"
    ns.Buffs.Apply()
    stub.RunTimers()
    T.truthy(bar:GroupLayout(1).lineSpacing < with)
    each(ns, function(_, rec) T.falsy(rec.paper and rec.paper.on, "no tag under the other look") end)
end)

T.test("buffs paper: off gives Daylight UI's texts and rows back", function()
    local _, ns = load()
    local kept = {}
    each(ns, function(btn, rec) kept[btn] = rec end)
    ns.mod.db.buffs.enabled = false
    ns.Buffs.Apply()
    stub.RunTimers()
    for btn, rec in pairs(kept) do
        T.falsy(rec.paper.on)
        T.falsy(rec.paper.ink:IsShown())
        T.eq(rec.parts.duration:GetAlpha(), 1)
        T.falsy(ns.Buffs.Layer(btn).over:IsShown())
    end
end)

T.test("buffs paper: a debuff on the bar takes a new color for its type at once", function()
    local DUI, ns = load()
    local function curse()
        local n, out = 0, nil
        each(ns, function(btn, rec)
            if rec.info.bar ~= "debuffs" then return end
            for _, d in ipairs(btn.__dispels or {}) do
                if d.tex == rec.paper.typed then n, out = n + 1, d.opts.customDispelColorMap.Curse end
            end
        end)
        T.truthy(n > 0, "the client colors a tag")
        return out
    end
    DUI:Set("UnitFrames", "colors.dispelCurse", { 0.9, 0.15, 0.3 })
    stub.RunTimers()
    local c = curse()
    for i, v in ipairs({ c.r, c.g, c.b }) do T.near(v, ({ 0.9, 0.15, 0.3 })[i], 1e-3) end
end)

T.test("buffs paper: a repaint draws a tag again only when its look changed", function()
    local _, ns = load()
    local quad, count = ns.Render.Quad, 0
    ns.Render.Quad = function(...) count = count + 1 return quad(...) end
    ns.Daylight.Buffs.Restyle()
    stub.RunTimers()
    T.eq(count, 0, "nothing changed")
    each(ns, function(btn, rec)
        T.eq(select(3, ns.Buffs.Layer(btn).time:GetPoint(1)), "BOTTOM", "the time is back on its tag")
        T.truthy(rec.paper.tag:IsShown())
    end)
    ns.mod.db.buffs.paperInk = { 0.1, 0.2, 0.3 }
    ns.Daylight.Buffs.Restyle()
    stub.RunTimers()
    T.truthy(count > 0, "a new color")
    ns.mod.db.buffs.paperInk[1] = 0.9
    ns.Daylight.Buffs.Restyle()
    stub.RunTimers()
    ns.Render.Quad = quad
    each(ns, function(_, rec) T.near((rec.paper.ink:GetVertexColor()), 0.9, 1e-3, "a color changed in place") end)
end)

-- Test mode's icons by the bar they stand for, and how far each stands below the first row.
local function samples()
    local out = { buffs = {}, debuffs = {} }
    for bar, name in pairs({ buffs = "DaylightUIBuffsPreview", debuffs = "DaylightUIDebuffsPreview" }) do
        for _, btn in ipairs({ _G[name]:GetChildren() }) do
            if btn.Icon and btn:IsShown() then out[bar][#out[bar] + 1] = btn end
        end
    end
    return out
end

T.test("buffs paper: test mode's icons wear the tags, in rows with room for them, and lose them with the bars", function()
    local DUI, ns = load()
    local BL = DUI:GetModule("Buffs").ns
    BL.DB.settings.columns = 5
    if #BL.Data.Names() == 0 then      -- the fake game names none of retail's spells
        BL.Data.Names = function()
            local names = {}
            for i = 1, 40 do names[i] = "Buff " .. i end
            return names
        end
    end
    BL.Preview.Set(1, 12)
    stub.RunTimers()
    local seen, records = samples(), ns.Buffs.Painted()
    T.truthy(#seen.buffs > 5 and #seen.debuffs == 6, "both bars show samples")
    local plain, typed = 0, {}
    for bar, list in pairs(seen) do
        for _, btn in ipairs(list) do
            local rec = records[btn]
            T.truthy(rec and rec.paper and rec.paper.on, bar .. ": in the look")
            local timed = bar == "debuffs" or btn.entry.timed
            T.eq(rec.paper.tag ~= nil and rec.paper.tag:IsShown(), timed, bar .. ": a tag where there is a time")
            if not timed then plain = plain + 1 end
            if bar == "debuffs" then
                local color, want = { rec.paper.typed:GetVertexColor() }, ns.PlayerAuras.PaperColors()[btn.sample.dispel] or ns.Style.AURA.paper.none
                for i = 1, 3 do T.near(color[i], want[i], 1e-3, btn.sample.dispel) end
                T.eq(rec.paper.plate:IsShown(), (btn.sample.stacks or 0) > 1, btn.sample.name .. "'s stacks")
                typed[btn.sample.dispel] = true
            end
        end
    end
    T.truthy(plain > 0 and typed.Magic and typed.Curse, "a buff with no time, and debuffs of every type")

    local w, h = seen.buffs[1]:GetSize()
    local function step()
        local rows = {}
        for _, btn in ipairs(seen.buffs) do rows[#rows + 1] = -select(5, btn:GetPoint(1)) end
        table.sort(rows)
        for i, y in ipairs(rows) do if y > 0 then return y, rows[#rows] end end
    end
    local gap = BL.Bar:GroupLayout(1).lineSpacing
    local first, last = step()
    T.near(first, h + gap, 1e-6, "a row as far down as the live bar's")
    T.near(_G.DaylightUIBuffsPreview:GetHeight(), last + h, 1e-6, "the sample's own height")

    ns.mod.db.buffs.enabled = false
    ns.Buffs.Apply()
    stub.RunTimers()
    for _, list in pairs(samples()) do
        for _, btn in ipairs(list) do
            T.eq(btn.Duration:GetParent(), btn)
            T.eq(select(3, btn.Duration:GetPoint(1)), "TOP", "the time is back on the top edge")
        end
    end
    T.near((step()), h + BL.Bar:GroupLayout(1).lineSpacing, 1e-6, "Daylight UI's rows")
    T.eq(w, (seen.buffs[1]:GetSize()))

    ns.mod.db.buffs.enabled = true
    ns.Buffs.Apply()
    stub.RunTimers()
    for _, btn in ipairs(samples().debuffs) do T.truthy(ns.Buffs.Painted()[btn].paper.on, "switched on while they show") end
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
end)
