local stub = require("stub")
local R = require("reach")
local C = require("collections_world")

-- Retail's collections window in PenUltimate UI's look (Study 078): the Toy Box, Mounts, Pet Journal and Appearances pages. Each is opened,
-- used and given back. The simulator's journeys play the game's real window.

local function open(page)
    local DUI, ns = C.load()
    R.set(ns, "enabled", true)
    C.Open(page)
    R.noErrors()
    local W = ns.WindowCollections
    T.truthy(W.On(), "the window wears PenUltimate UI's look")
    return W, ns, DUI, ns.GamePage.U
end

local function lit(ns, o) return ns.Passage.Lit(o) end

-- The pointer on b or off it, and the time its light takes.
local function point(b, on)
    b:GetScript(on and "OnEnter" or "OnLeave")(b)
    stub.Advance(1)
    stub.RunTimers()
end

local function color(t) return { t:GetVertexColor() } end
local function offset(r) return select(4, r:GetPoint(1)), select(5, r:GetPoint(1)) end

-- What page gives, by region, before PenUltimate UI and after it.
local function same(list, change)
    local function look()
        local out = {}
        for name, r in pairs(list) do
            local x, y = offset(r)
            out[name] = ("%.2f x %.2f at %.2f %.2f, seen %.2f"):format(r:GetWidth(), r:GetHeight(), x or 0, y or 0, r:GetAlpha())
        end
        return out
    end
    local was = look()
    change()
    for name, v in pairs(look()) do T.eq(v, was[name], name .. " as the game has it") end
end

T.test("collections: the window is as wide as its drawing, its tabs in one row, and it goes back", function()
    local W, ns, _, U = open("toys")
    local f = CollectionsJournal
    T.near(f:GetWidth(), 920 * U, 1e-6, "its width")
    local last
    for _, key in ipairs({ "MountsTab", "PetsTab", "ToysTab", "HeirloomsTab", "WardrobeTab", "WarbandScenesTab" }) do
        local x = offset(f[key])
        if last then T.truthy(last < x - f[key]:GetWidth(), key .. " starts after the one before it") end
        last = x
    end
    R.set(ns, "enabled", false)
    T.falsy(W.On(), "off: the game's")
    T.near(f:GetWidth(), 703, 1e-6, "at the game's width")
    R.set(ns, "enabled", true)
    T.truthy(W.On(), "and on again")
    R.noErrors()
end)

T.test("collections, Toy Box: a card for each toy, one not collected under dots, lit under the pointer", function()
    local W, ns, _, U = open("toys")
    local icons = ToyBox.iconsFrame
    local first, tenth = icons.spellButton1, icons.spellButton10
    local _, y1 = offset(first)
    local _, y4 = offset(icons.spellButton4)
    T.near(y1 - y4, 99 * U, 1e-6, "a card stands 99 under the one over it")
    T.falsy(W.Of(first).dots:IsShown(), "yours: no dots")
    T.truthy(W.Of(tenth).dots:IsShown(), "not yours: dots")
    T.falsy(icons.spellButton12:IsShown(), "no toy there: no card")
    point(first, true)
    T.near(lit(ns, W.Of(first)), 1, 1e-6, "lit under the pointer")
    point(first, false)
    T.near(lit(ns, W.Of(first)), 0, 1e-6, "dark after it")

    T.truthy(ns.WindowButtons.On(ToyBox.PagingFrame.NextPageButton), "Next wears the button's look")
    C.OWN = 10
    ToySpellButton_UpdateButton(tenth)
    C.OWN = 9
    T.falsy(W.Of(tenth).dots:IsShown(), "collected now: the dots go")
    R.noErrors()
end)

T.test("collections, Toy Box: off gives the game's cards back", function()
    local _, ns = open("toys")
    local b = ToyBox.iconsFrame.spellButton2
    R.set(ns, "enabled", false)
    same({ card = b, icon = b.iconTexture, bar = ToyBox.progressBar, count = ToyBox.progressBar.text, search = ToyBox.searchBox }, function()
        R.set(ns, "enabled", true)
        R.set(ns, "enabled", false)
    end)
    T.falsy(ns.WindowCollections.Of(b).edge:IsShown(), "none of PenUltimate UI's pieces")
    R.noErrors()
end)

T.test("collections, Mounts: rows with the kind under the name, the picked one on its plate", function()
    local W, ns, _, U = open("mounts")
    local J, rows = W.Journals, MountJournal.ScrollBox.rows
    local _, y1 = offset(rows[1])
    local _, y2 = offset(rows[2])
    T.near(y1 - y2, 68 * U, 1e-6, "a row stands 68 under the one over it")
    T.near(rows[1]:GetHeight(), 60 * U, 1e-6, "and is 60 high")
    T.eq(J.Of(rows[1]).kind:GetText(), "Ground")
    T.eq(J.Of(rows[2]).kind:GetText(), "Flying")
    T.falsy(J.Of(rows[1]).dots:IsShown(), "yours: no dots")
    T.truthy(J.Of(rows[3]).dots:IsShown(), "not yours: dots")
    R.near(color(J.Of(rows[1]).rim), ns.Windows.Values().tab.color, "the mount you ride has a rim in the class color")
    T.eq(MountJournal.MountDisplay.InfoButton.Source:GetText(), "Vendor: Veron Amberstill", "its source in one color")

    rows[2]:Click()
    stub.Advance(1)
    stub.RunTimers()
    T.eq(MountJournal.MountDisplay.InfoButton.Name:GetText(), "Swift Gryphon")
    T.near(lit(ns, J.Of(rows[2]).pick), 1, 1e-6, "the picked row stands on its plate")
    T.near(lit(ns, J.Of(rows[1]).pick), 0, 1e-6, "the one before does not")
    T.eq(MountJournal.MountDisplay.InfoButton.Source:GetText(), "Vendor: Veron Amberstill", "still in one color")

    R.set(ns, "enabled", false)
    T.near(rows[1]:GetHeight(), 46, 1e-6, "off: the game's height")
    T.falsy(J.Of(rows[1]).well:IsShown() or J.Of(rows[1]).kind:IsShown(), "none of PenUltimate UI's pieces")
    R.noErrors()
end)

T.test("collections, Pets: names in their quality's color, levels on tags, and a card for each pet of the team", function()
    local W, ns, _, U = open("pets")
    local J, P, rows = W.Journals, W.Pets, PetJournal.ScrollBox.rows
    T.truthy(J.Of(rows[1]).on, "the rows are dressed")
    T.eq(P.Of(rows[2]).tag.text:GetText(), "7", "a pet's level on its tag")
    R.near(color(J.Of(rows[2]).rim), ns.Style.QUALITY[2], "the rim in its quality's color")

    rows[2]:Click()
    stub.Advance(1)
    stub.RunTimers()
    local c = PetJournalPetCard
    T.eq(c.PetInfo.name:GetText(), "Bombay Cat")
    R.near({ c.PetInfo.name:GetTextColor() }, ns.Style.QUALITY[2], "the card's name in its quality's color")
    T.eq(P.Of(c.PetInfo).source:GetText(), "Vendor: Donni Anthania, Zone: Elwynn Forest", "its source on one line")
    T.near(c:GetHeight(), 170 * U, 1e-6, "the card is 170 high")
    T.eq(c.spell1.icon:GetAlpha(), 1, "an ability it knows")
    T.near(c.spell6.icon:GetAlpha(), 0.4, 1e-6, "one it is too low for is dim")

    local _, y1 = offset(PetJournal.Loadout.Pet1)
    local _, y2 = offset(PetJournal.Loadout.Pet2)
    T.near(y1 - y2, 132 * U, 1e-6, "the team's cards stand under each other")
    T.eq(P.Of(PetJournal.Loadout.Pet1.healthFrame).power:GetText(), "Power 275")
    C.locked = 3
    PetJournal_UpdatePetLoadOut()
    T.falsy(P.Of(PetJournal.Loadout.Pet3).face.white:IsShown(), "a slot not earned yet has no picture")

    R.set(ns, "enabled", false)
    T.falsy(J.Of(rows[1]).well:IsShown() or P.Of(c).card.fill:IsShown() or P.Of(PetJournal).heading:IsShown(), "off: none of PenUltimate UI's pieces")
    T.eq(c.modelScene:GetAlpha(), 1, "the game's model shows again")
    R.noErrors()
end)

T.test("collections, Appearances: the worn look has its tag, one not collected its dots, and a slot names the page", function()
    local W, ns, _, U = open("looks")
    local L, items = W.Looks, WardrobeCollectionFrame.ItemsCollectionFrame
    local m = items.Models
    local _, y1 = offset(m[1])
    local _, y7 = offset(m[7])
    T.near(y1 - y7, 164 * U, 1e-6, "a row of cards stands 164 under the one over it")
    for i = 1, 14 do
        T.eq(L.Of(m[i]).word:IsShown() and L.Of(m[i]).word:GetText() == "Worn", i == 3, "worn tag of look " .. i)
        T.eq(L.Of(m[i]).dots:IsShown(), i > 10, "dots of look " .. i)
    end
    R.near(color(L.Of(m[4]).line), ns.Style.HARM, "one you can not use has a red line")
    T.eq(L.Of(items).title:GetText(), HEADSLOT)
    items.SlotsFrame.Buttons[3]:Click()
    stub.Advance(1)
    stub.RunTimers()
    T.eq(L.Of(items).title:GetText(), CHESTSLOT, "another slot")
    T.near(lit(ns, L.Of(items.SlotsFrame.Buttons[3]).pick), 1, 1e-6, "its icon is lit")
    items.SlotsFrame.Buttons[4]:Click()
    T.falsy(L.Of(items).title:IsShown(), "a weapon's list of kinds stands in the name's place")

    R.set(ns, "enabled", false)
    T.near(m[1]:GetHeight(), 104, 1e-6, "off: the game's height")
    T.falsy(L.Of(m[1]).edge:IsShown() or L.Of(items).title:IsShown(), "none of PenUltimate UI's pieces")
    R.noErrors()
end)

T.test("collections, Sets: the search keeps its place, and the picked set's pieces stand in a row", function()
    local W, ns, _, U = open("looks")
    local w = WardrobeCollectionFrame
    local sets = w.SetsCollectionFrame
    w.SetsTab:Click()
    stub.RunTimers()
    T.near((offset(w.SearchBox)), 490 * U, 1e-6, "the search box keeps its place")
    local rows = sets.ListContainer.ScrollBox.rows
    rows[2]:Click()
    stub.Advance(1)
    stub.RunTimers()
    T.near(lit(ns, W.Journals.Of(rows[2]).pick), 1, 1e-6, "the picked set stands on its plate")
    T.truthy(W.Journals.Of(rows[3]).dots:IsShown(), "one not collected is under dots")
    local at = {}
    for p in sets.DetailsFrame.itemFramesPool:EnumerateActive() do at[p.at] = offset(p) end
    for i = 2, 5 do T.near(at[i] - at[i - 1], 54 * U, 1e-6, "piece " .. i .. " beside the one before") end
    R.set(ns, "enabled", false)
    T.falsy(W.Journals.Of(rows[2]).well:IsShown(), "off: none of PenUltimate UI's pieces")
    R.noErrors()
end)

T.test("collections: opened in a fight it waits, and is dressed when the fight ends", function()
    local _, ns = C.load()
    R.set(ns, "enabled", true)
    stub.EnterCombat()
    C.Open("mounts")
    local J = ns.WindowCollections.Journals
    T.falsy(J.Of(MountJournal.ScrollBox.rows[1]), "nothing is moved in the fight")
    stub.LeaveCombat()
    stub.RunTimers()
    T.truthy(ns.WindowCollections.On() and J.Of(MountJournal.ScrollBox.rows[1]).on, "dressed after it")
    R.noErrors()
end)
