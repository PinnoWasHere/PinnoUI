local stub = require("stub")
local R = require("reach")
local PW = require("craftworld")
local L = require("parts_lists")
local W = require("window_parity")

-- The sample shows the look the windows share, which the Professions window has where it is not built to its drawing.

require("former_look").Shared()

-- The sample window's parts against the live Professions window's (window_parity.lua).

W.test("parity windows: the sample window's shell, lines, tabs, fields, buttons, tiles, rows and bar are the live ones", function()
    local _, ns = R.load(PW.world({}))
    L.ns = ns
    PW.Open(197)
    L.frame(30)
    local f, n = stub.craft.Window.frame, stub.craft
    local page = f.pages.recipes
    local native = W.native(f)
    R.set(ns, "enabled", true)
    L.frame(30)
    local over = ns.Windows.Overlay
    local picked, hovered = n.List.lines[n.Window.Picked()], nil
    for _, l in ipairs(L.lines(page.list.stack)) do if l ~= picked then hovered = hovered or l end end
    hovered:GetScript("OnEnter")(hovered)
    L.frame(30)
    local search = page.list.search
    local field = ns.Windows.Field(search)
    search:ClearAllPoints()
    search:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -60)
    search:SetSize(180, 24)
    search:SetFocus()
    if not field.m.on then search:GetScript("OnEditFocusGained")(search) end
    for _ = 1, 30 do L.stepper()(0.05) end
    local tab
    for _, b in ipairs(f.tabs) do if b.picked then tab = b end end
    local foot = n.Make.foot
    local main, plain
    for _, b in ipairs(foot.buttons) do
        if b:IsShown() and b:IsEnabled() then if b.main then main = main or b else plain = plain or b end end
    end
    local tile = page.recipe.tiles[1]
    local section = L.sections(page.list.stack)[1]
    local spell = n.Spells.row.icons[1]
    W.quality(1, { 1, 1, 1 })
    local cases = {
        { name = "shell", frame = f, part = "shell", only = W.of(f, over(f.rule)), state = { band = -select(5, f.rule:GetPoint(1)) / ns.Geometry.Px(f, 1) } },
        { name = "header rule", frame = f, box = f.rule, takes = { f.rule }, only = W.just(f.rule), flat = true, part = "top", state = { key = "rule" } },
        { name = "top line", frame = f, box = f.topLine, takes = { f.topLine }, only = W.just(f.topLine), flat = true, part = "top", state = { key = "topLine" } },
        { name = "tab", frame = tab, box = tab.lineRest, takes = { tab.line }, only = W.just(tab.line), flat = true, part = "bottom", state = { key = "tab" } },
        { name = "section", frame = section, box = over(section.line), only = W.just(over(section.line)), flat = true, part = "bottom", state = { key = "section" } },
        { name = "footer", frame = foot.frame, box = over(foot.frame.line), only = W.just(over(foot.frame.line)), flat = true, part = "top", state = { key = "footer" } },
        { name = "search", frame = search, icon = search.icon, part = "search", state = { icon = true, focus = true } },
        { name = "chip", frame = page.list.skill, part = "chip", state = { sealed = true, word = page.list.skill.text:GetText() } },
        { name = "chip with no box", frame = page.list.slot, part = "chip", state = { word = page.list.slot.text:GetText() } },
        { name = "button", frame = plain, part = "button", state = {} },
        { name = "main button", frame = main, part = "button", state = { main = true } },
        { name = "tile", frame = tile, icon = tile.icon, part = "tile", state = { icon = true, quality = 1 } },
        { name = "picked row", frame = picked, takes = { picked.pick, picked.pickEdge }, part = "row", state = { picked = true } },
        { name = "hovered row", frame = hovered, part = "row", state = { hot = true } },
        { name = "bar", frame = f.skill, takes = { f.skill.fill }, part = "bar", state = { share = 148 / 225 } },
        { name = "spell icon", frame = spell.well, icon = spell.icon, part = "spell", state = { icon = true } },
    }
    W.check(ns, native, cases, ns.Style.WINDOW.layers, function() L.frame(1) end)
end)

-- The bar textures picked on General: Daylight UI's own (its shading in a normal blend), another addon's
-- (multiplied), and each with a background or none.

W.test("parity windows: the sample's bar takes the bar textures the player picked, as the live one", function()
    for _, pick in ipairs({ { fill = "bar-silk.tga" }, { fill = "bar-silk.tga", back = "bar-glass.tga" },
        { fill = "Other", back = "Other2" }, { back = "bar-glass.tga" } }) do
        local DUI, ns = R.load(PW.world({}))
        L.ns = ns
        local function file(name) return name and (name:find("^bar") and DUI.MEDIA .. name or name) end
        DUI.Style.SharedBar = function() return file(pick.fill) end
        DUI.Style.SharedBack = function() return file(pick.back) end
        PW.Open(197)
        L.frame(30)
        local f = stub.craft.Window.frame
        DUI.Widgets.PaintBarTexture(f.skill)
        local native = W.native(f)
        R.set(ns, "enabled", true)
        L.frame(30)
        local takes = { f.skill.fill }
        if f.skill.grain then takes[2] = f.skill.grain end
        local layers = {}
        for _, l in ipairs(ns.Style.WINDOW.layers) do if l.group == "progress" then layers[#layers + 1] = l end end
        W.check(ns, native, { { name = "bar " .. (pick.fill or "none") .. " on " .. (pick.back or "none"), frame = f.skill, takes = takes,
            part = "bar", state = { share = 148 / 225 } } }, layers, function() L.frame(1) end)
    end
end)
