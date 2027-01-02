local stub = require("stub")
local W = require("plates_world")
require("former_look").Use()

-- Enemy nameplates at the owner's settings (docs/tasks/p2-plates.yaml "other rail", 2026-12-17).
-- Daylight UI: height 13, width 140, scale 1.2, other plates 0.85, the target 1.2 tall and 1.3
-- large. PenUltimate UI: rail 13, level 10 in a compartment 17 wide, both sets Fit name, length 170,
-- no overhangs. The rail stands down only off "above" or under another addon's claim; the level
-- is drawn at its set size (D14) and a long name is cut off. A name the client keeps secret fits
-- by anchors.

local function skin(ns, p) return ns.Plates.States()[p] end
local function noErrors() T.eq(table.concat(stub.errors, "\n"), "") end

local function near(a, b, what, tol)
    T.truthy(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (tol or 1e-4),
        (what or "") .. ": " .. tostring(a) .. " vs " .. tostring(b))
end

-- Letters 0.55 of the font's size wide, as Asap Condensed's digits and capitals about are, so a
-- text's width follows its size. Color codes take no room.
local EM = 0.55
local function plainOf(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function sized(fs)
    local _, size = fs:GetFont()
    local t = fs:GetText()
    if type(t) ~= "string" then return 0 end
    return #plainOf(t) * (size or 10) * EM, size or 10
end

local function ownerWorld()
    local DUI, ns = W.load()
    for key, v in pairs({ height = 13, width = 140, scale = 1.2, ["others.scale"] = 0.85,
        ["target.height"] = 1.2, ["target.scale"] = 1.3, nameColor = "classGradient" }) do
        DUI:Set("Nameplates", key, v)
    end
    stub.RunTimers()
    local db = ns.mod.db.plates
    db.levelSize, db.levelWidth, db.railHeight = 10, 17, 13
    db.other = { railWidth = "fit", railLength = 170, railOverhangLeft = 0, railOverhangRight = 0 }
    db.target = { railWidth = "fit", rail = true, railLength = 170 }
    ns.Plates.Repaint()
    stub.RunTimers()
    return DUI, ns
end

local function run(name, fn)
    T.test(name, function()
        stub.measure = sized
        local ok, err = pcall(fn)
        stub.measure = nil
        if not ok then error(err, 0) end
    end)
end

-- A text's width in px at the size it was drawn.
local function widthPx(s, fs, text)
    local _, size = fs:GetFont()
    return #plainOf(text) * size * EM / s.u
end

run("other rail: ranked other plates at the owner's settings keep the rail; the level at its set size", function()
    local _, ns = ownerWorld()
    local plates = {
        W.show("nameplate1", W.mob("Blackmaw Berserker", { classification = "elite", level = 56 })),
        W.show("nameplate2", W.mob("Blackmaw Headhunter", { classification = "elite", level = 57 })),
        W.show("nameplate3", W.mob("Legashi Slayer", { classification = "elite", level = 58 })),
        W.show("nameplate4", W.mob("Swarming Imp", { level = 56 })),
    }
    W.target("nameplate1")
    for i, p in ipairs(plates) do
        local s = skin(ns, p)
        local what = "#" .. i .. " (" .. s.set .. ")"
        T.eq(s.set, i == 1 and "target" or "other", what .. ": set")
        T.truthy(s.rail:IsShown(), what .. ": the rail shows (" .. tostring(s.railWhy) .. ")")
        T.eq(p.name:GetAlpha(), 0, what .. ": Daylight UI's name held")
        T.truthy(s.levelText:IsShown(), what .. ": the level in its compartment")
        local _, size = s.levelText:GetFont()
        near(size / s.u, 10 * s.k, what .. ": the level at its set size", 1e-3)
        T.eq(select(3, s.levelText:GetPoint(1)), "CENTER", what .. ": centered on its compartment")
    end
    noErrors()
end)

run("other rail: Fit name ends the rail just past the name on both sets", function()
    local _, ns = ownerWorld()
    local p1 = W.show("nameplate1", W.mob("Swarming Imp", { level = 56 }))
    local p2 = W.show("nameplate2", W.mob("Swarming Imp", { level = 55 }))
    W.target("nameplate1")
    for _, p in ipairs({ p1, p2 }) do
        local s = skin(ns, p)
        T.truthy(s.rail:IsShown(), s.set .. ": rail")
        local tw = widthPx(s, s.nameText, "Swarming Imp")
        local gap = ns.Style.PLATES.rail.gap * s.k
        local foot = s.railFoot > 0 and s.railSpec.w - math.floor(math.max(ns.Style.PLATES.rail.min * s.k, tw + gap) + 0.5) or 0
        T.truthy(s.railSpec.w <= tw + gap + foot + 1, s.set .. ": the rail " .. s.railSpec.w .. " ends past the name " .. tw)
        local W0 = ns.Plates.BarBox(s) / s.u
        T.truthy(s.railSpec.w < W0 * 0.75, s.set .. ": the rail " .. s.railSpec.w .. " does not run the body " .. W0)
    end
    noErrors()
end)

-- The housing's right end, in px from its left, where the fit bar's fill would end for a name
-- tw px wide: the bar spans lo to hi and its range is the name's width over that span.
local function fillEnd(s, tw)
    local fb, fit = s.fitBar, s.railFit
    local mn, mx = fb:GetMinMaxValues()
    local v = math.min(mx, math.max(mn, tw * fit.unit))
    return fit.lo + (v - mn) / (mx - mn) * (fit.hi - fit.lo)
end

run("other rail: a secret name fits by anchors to the plain name's width", function()
    local _, ns = ownerWorld()
    for i, name in ipairs({ "Swarming Imp", "Blackmaw Berserker", "Kel'Thuzad's Exceedingly Long-Winded Lieutenant" }) do
        local plain = W.show("nameplate" .. (2 * i - 1), W.mob(name, { level = 56 }))
        local hidden = W.show("nameplate" .. (2 * i), W.mob(stub.Secret(name), { level = 56 }))
        local a, s = skin(ns, plain), skin(ns, hidden)
        T.truthy(a.rail:IsShown() and s.rail:IsShown(), name .. ": both rails")
        T.truthy(s.railFit ~= nil and s.railSpec.pin ~= nil, name .. ": the secret one is elastic")
        T.truthy(s.railSpec.w < a.railSpec.w + 1e-6, name .. ": drawn at its shortest")

        -- The rail's right end hangs from the fit bar's fill; the bar holds the secret width.

        local _, rel, relPoint = s.rail:GetPoint(2)
        T.eq(rel, s.fitBar:GetStatusBarTexture(), name .. ": the rail's right on the fill")
        T.eq(relPoint, "TOPRIGHT")
        T.truthy(issecretvalue(s.fitBar:GetValue()), name .. ": the bar's value is the secret width")

        -- Read as the client would draw it, the fill ends where the plain name's rail does.

        local tw = widthPx(s, s.nameText, name)
        near(fillEnd(s, tw), a.railSpec.w, name .. ": the secret rail's end", 1.01)
    end
    noErrors()
end)

-- What the client leaves after it fades a nameplate in: every frame and texture under it at alpha 1.
local function clientFade(f)
    for _, t in ipairs({ f:GetRegions() }) do t:SetAlpha(1) end
    for _, c in ipairs({ f:GetChildren() }) do
        c:SetAlpha(1)
        clientFade(c)
    end
end

run("other rail: a secret elite name keeps the dark box after the client fades the plate in", function()
    local _, ns = ownerWorld()
    local plates = {}
    for i = 1, 2 do
        plates[i] = W.show("nameplate" .. i, W.mob(stub.Secret("Frost Elemental"), { classification = "elite", level = 61 }))
    end
    W.target("nameplate1")
    for _, p in ipairs(plates) do
        local s = skin(ns, p)
        clientFade(s.root)
        T.truthy(s.crest:IsShown() and s.crestBox.fill:IsShown(), s.set .. ": the icon in its box")
        for _, key in ipairs({ "fitBar", "ghostBar" }) do
            T.eq(s[key]:GetStatusBarTexture():GetTexture(), ns.Media.COMIC.clear, s.set .. " " .. key .. ": nothing of it to see")
        end
    end
    noErrors()
end)

run("other rail: an elastic rail's bevel strokes hang from its frame's right", function()
    local _, ns = ownerWorld()
    local p = W.show("nameplate1", W.mob(stub.Secret("Swarming Imp"), { level = 56 }))
    local s = skin(ns, p)
    local right, left = 0, 0
    for _, t in ipairs(W.Outline(s.railHousing)) do
        local _, _, rp = t:GetPoint(1)
        local pinned = rp:find("RIGHT") ~= nil
        if pinned then right = right + 1 else left = left + 1 end
        local _, _, rp2 = t:GetPoint(2)
        if pinned then T.truthy(rp2:find("RIGHT"), "a pinned stroke whole on the right") end
    end
    T.truthy(right > 0 and left > 0, "pinned " .. right .. ", kept " .. left)

    -- At full width the rail is laid out whole and nothing stays pinned.

    ns.mod.db.plates.other.railWidth = "full"
    ns.Plates.Repaint()
    T.truthy(s.rail:IsShown())
    T.falsy(s.railSpec.pin, "no pin")
    T.falsy(s.fitBar:IsShown(), "the fit bar hidden")
    T.truthy(#W.Outline(s.railHousing) > 0, "its outline drawn")
    noErrors()
end)

run("other rail: a name longer than its room is cut off; the rail stays", function()
    local _, ns = ownerWorld()
    local p = W.show("nameplate1", W.mob("Kel'Thuzad's Exceedingly Long-Winded Lieutenant Commander",
        { classification = "rareelite", level = 58 }))
    local s = skin(ns, p)
    T.truthy(s.rail:IsShown(), "the rail shows")
    T.eq(p.name:GetAlpha(), 0)
    local W0 = ns.Plates.BarBox(s) / s.u
    T.truthy(s.nameText:GetWidth() / s.u < W0, "the name's box is held inside the body")
    noErrors()
end)
