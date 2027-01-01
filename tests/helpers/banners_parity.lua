local stub = require("stub")
local W = require("banner_world")
local S = require("surface_parity")

-- The Text banners page's previews against the live banners at rest (D17). The live words are the sample's, and each live banner's holder
-- hangs in the screen's middle with the scale its mover gives it.

local L = S.class()

L.KNOWN = { { name = "the words", said = "made-up words", why = "what a banner says is the game's" } }

function L.load(o)
    local w = W.load({ class = o and o.class, before = function()
        S.before()
        stub.SetScreen(5120, 1440, 0.64)
    end })
    w.DUI:Set("general", "motion", false)
    stub.RunTimers()
    return S.new(L, { DUI = w.DUI, ns = w.ns, world = w })
end

local TAB = { level = "Level up", zone = "Zone title", quest = "Quest progress", pull = "Pull timer", rep = "Reputation", death = "Death", flight = "Flight landing",
    cc = "Crowd control alert" }
L.TAB = TAB

function L:on(id)
    self.id = id
    self:open("banners", TAB[id])
end

-- What a banner draws, by the names its parts have.
local function side(parts)
    local frames, names = {}, {}
    for i, p in ipairs(parts) do
        frames[i] = p.frame
        names["part" .. i] = { texts = p.texts, shapes = p.shapes, haze = p.glow[1], gem = p.id == "zone" and p.glow[2] or nil }
    end
    return { frames = frames, names = names }
end

function L:diff()
    local id = self.id
    for k, tab in pairs(TAB) do if self.ns.Workspace.Window().pageTab.label == tab then id = k end end

    -- The world takes its fit a frame after a draw measured it.

    stub.RunTimers()
    self.world:show(id)
    local live, sample = self.ns.Banners.Parts(id), self.ns.WorkspaceBannersPreview.Last(id)
    for _, p in ipairs(live) do for key, fs in pairs(p.texts) do if key == "Old" then fs:SetText("") end end end
    if live[1].texts.Gains then live[1].texts.Gains:SetText(table.concat({ "+18 Health", "+15 Mana", "+2 Strength", "+1 Stamina" }, "    ")) end
    if id == "pull" then
        live[1].texts.Number:SetText("3")

        -- The page has the word at zero beside the count, whose place it takes on the screen.

        sample[1].shapes.Go.frame:Hide()
    end
    local a, b = side(live), side(sample)
    return self:compare(a, b, L.KNOWN)
end

return L
