local stub = require("stub")
local R = require("reach")
local BW = require("bookworld")
local L = require("parts_lists")
local MW = require("mailworld")

-- A window's title on its tag: the tag stays while the words change, every Daylight UI window has one, and the words stand in its middle.

local function timed(name, body)
    T.test(name, function()
        stub.timeAnimations = true
        local ok, why = pcall(body)
        stub.timeAnimations = nil
        if not ok then error(why, 0) end
    end)
end

-- The client answers a text's GetAlpha with what its running fade shows.
local function clientAlpha(fs)
    local own = fs.GetAlpha
    fs.GetAlpha = function(self)
        for _, g in ipairs({ self:GetAnimationGroups() }) do if g:IsPlaying() then return 0 end end
        return own(self)
    end
end

-- Whether a fade runs on region.
local function easing(region)
    for _, g in ipairs({ region:GetAnimationGroups() }) do if g:IsPlaying() then return true end end
    return false
end

-- Every frame that has something to run, for n frames.
local function run(n)
    for _ = 1, n do
        L.frame(1)
        local f = EnumerateFrames()
        local due = {}
        while f do
            if f:GetScript("OnUpdate") and f:IsVisible() then due[#due + 1] = f end
            f = EnumerateFrames(f)
        end
        for _, g in ipairs(due) do if g:GetScript("OnUpdate") then stub.RunOnUpdate(g, 1 / 30) end end
    end
end

local function book()
    stub.measure = stub.PixelMeasure()
    local world = BW.world({})
    local DUI, ns = R.load(function()
        world()
        DaylightUIDB = { profileData = { ["DPS/Tank"] = { modules = { Book = { enabled = true } } } } }
    end)
    L.ns = ns
    R.set(ns, "enabled", true)
    BW.Open(BW.SPELLBOOK)
    L.frame(30)
    return ns, stub.book.Window.frame, DUI
end

-- The spellbook's line as Daylight UI writes it, on its plate.
local function lineOf(ns, f, DUI)
    UnitClass = function() return "Rogue", "ROGUE", 4 end
    DUI.Win.SetTitle(f, "Spellbook", nil, "Rogue · Level 30")
    run(30)
    return ns.Windows.Kit.Beside.Of(f)
end

local function tagOf(ns, f) return ns.Windows.Body(f).title end

timed("window titles: the tag stays while a tab's new words fade in", function()
    local ns, f, DUI = book()
    local t = tagOf(ns, f)
    T.truthy(t.cell.fill:IsShown(), "fixture: a tag")
    clientAlpha(f.title)
    DUI.Win.SetTitle(f, "Another page")
    T.eq(f.title:GetAlpha(), 0, "fixture: the words are clear in their first moment")
    L.frame(3)
    T.truthy(t.cell.fill:IsShown(), "the tag stays")
    T.eq(select(4, t.cell.fill:GetVertexColor()), ns.Links.TitleTag().alpha, "whole")
    R.noErrors()
end)

timed("window titles: the tag eases to the width of longer words", function()
    local ns, f, DUI = book()
    local t = tagOf(ns, f)
    local was = t.cell.box:GetWidth()
    DUI.Win.SetTitle(f, "A page with a much longer name")
    stub.RunTimers()
    T.near(t.cell.box:GetWidth(), was, 1e-6, "no jump")
    T.truthy(t.wide > was + 10, "fixture: longer")
    run(1)
    local now = t.cell.box:GetWidth()
    T.truthy(now > was and now < t.wide, "on its way")
    run(30)
    T.near(t.cell.box:GetWidth(), t.wide, 1e-6, "there")
end)

T.test("window titles: the mailbox has its title on a tag, and gives it back", function()
    stub.measure = stub.PixelMeasure()
    local DUI, ns = R.load(MW.world({ letters = {} }))
    MW.Open()
    L.frame(30)
    local f = DUI.Mail.Window.frame
    for name, at in pairs({ GetLeft = 160, GetBottom = 670, GetHeight = 18, GetWidth = 300 }) do f.title[name] = function() return at end end
    local font, y = (f.title:GetFont()), (select(5, f.title:GetPoint(1)))
    R.set(ns, "enabled", true)
    local top, left = stub.Widget.GetTop, stub.Widget.GetLeft
    stub.Widget.GetTop, stub.Widget.GetLeft = function() return 700 end, function() return 100 end
    f.title:SetText("Mailbox")
    L.frame(30)
    stub.Widget.GetTop, stub.Widget.GetLeft = top, left
    local r, g, b = f.title:GetTextColor()
    local ink = ns.Links.TitleTag().text
    R.near({ r, g, b }, ink, "the words in the tag's ink")
    T.truthy((select(5, f.title:GetPoint(1))) > y, "lifted to the middle of the tag")
    R.set(ns, "enabled", false)
    L.frame(30)
    T.eq((f.title:GetFont()), font, "its font")
    T.near((select(5, f.title:GetPoint(1))), y, 1e-6, "its place")
    R.noErrors()
end)

timed("spellbook: a spell's clicks in click-cast mode read on the page", function()
    UnitClass = function() return "Shaman", "SHAMAN", 7 end
    local ns, _, DUI = book()
    local S, B = stub.book.Spells, DUI.ClickBind
    local cell = S.Cells()[1]
    T.truthy(cell, "a spell on the page")
    local entry, clicks, binding = B.Entry, B.Clicks, S.binding
    B.Entry, B.Clicks, S.binding = function() return { spell = 1 } end, function() return { "Left" } end, true
    S.PaintCell(cell, cell.cell)
    B.Entry, B.Clicks, S.binding = entry, clicks, binding
    T.eq(cell.rank:GetText(), "Left")
    R.near({ cell.rank:GetTextColor() }, ns.Style.AccentWords(), "in the accent as it reads")
end)

timed("window titles: the line beside the tag stands on a plate, and Daylight UI's own comes back", function()
    local ns, f, DUI = book()
    local o = lineOf(ns, f, DUI)
    local bare = o.fs:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    T.eq(bare, "Level 30 Rogue", "the class last, as drawn")
    local code = o.fs:GetText():match("|cff(%x%x%x%x%x%x)")
    T.truthy(code, "in its color")
    T.truthy(ns.Style.Contrast(ns.Style.Hex(code), ns.Style.COMIC.button.fill) >= ns.Style.TEXT_READS, "which reads on the plate")
    T.truthy(o.cell.fill:IsShown() and o.fs:IsShown(), "on its plate")
    T.eq(f.sub:IsShown(), false, "Daylight UI's own line is under it")
    R.set(ns, "enabled", false)
    L.frame(30)
    T.eq(o.cell.fill:IsShown() or o.fs:IsShown(), false, "off: no plate")
    T.eq(f.sub:IsShown(), true, "off: Daylight UI's own line")
    R.noErrors()
end)

timed("window titles: new words beside the tag come once the old have gone, and none take the plate away", function()
    local ns, f, DUI = book()
    local o = lineOf(ns, f, DUI)
    local wide, seen = o.cell.box:GetWidth(), nil
    hooksecurefunc(o.fs, "SetText", function(fs) seen = fs:IsShown() end)
    DUI.Win.SetTitle(f, "Spellbook", nil, "A much longer line than there was")
    L.frame(1)
    T.eq(seen, false, "written once the old words are out of sight")
    T.near(o.cell.box:GetWidth(), wide, 1e-6, "no jump")
    run(30)
    T.eq(o.fs:GetText(), "A much longer line than there was", "the new ones")
    T.truthy(o.cell.box:GetWidth() > wide + 10, "on a longer plate")
    DUI.Win.SetTitle(f, "Spellbook", nil, "")
    run(30)
    T.eq(o.fs:IsShown() or o.cell.fill:IsShown(), false, "no words: no plate")
    R.noErrors()
end)

timed("window titles: a line that comes back to an open window eases in with its plate", function()
    local ns, f, DUI = book()
    local o = lineOf(ns, f, DUI)
    local whole = o.cell.box:GetWidth()
    local function gone(after)
        DUI.Win.SetTitle(f, "Spellbook", nil, "")
        run(after)
        DUI.Win.SetTitle(f, "Spellbook", nil, "Rogue · Level 30")
        L.frame(1)
    end
    gone(30)
    T.truthy(easing(o.fs), "the words fade in")
    T.truthy(o.at < whole - 10, "the plate grows")
    run(30)
    T.truthy(o.fs:IsShown(), "there")
    T.near(o.at, whole, 1e-6, "whole")
    local fades = 0
    hooksecurefunc((o.fs:GetAnimationGroups()), "Play", function() fades = fades + 1 end)
    gone(0)
    T.eq(fades, 2, "back while the old ones still fade: those go first, then it fades in")
    run(30)
    T.truthy(o.fs:IsShown(), "they stay")
    R.noErrors()
end)

timed("window titles: a first line in a window that is open already eases in", function()
    local ns, f, DUI = book()
    DUI.Win.SetTitle(f, "Spellbook", nil, "")
    run(30)
    T.falsy(ns.Windows.Kit.Beside.Of(f), "fixture: no line yet")
    UnitClass = function() return "Rogue", "ROGUE", 4 end
    DUI.Win.SetTitle(f, "Spellbook", nil, "Rogue · Level 30")
    L.frame(1)
    local o = ns.Windows.Kit.Beside.Of(f)
    T.truthy(easing(o.fs), "the words fade in")
    T.truthy(o.at < o.wide - 10, "the plate grows")
    run(30)
    T.truthy(o.fs:IsShown() and o.cell.fill:IsShown(), "there")
    R.noErrors()
end)

-- The words on the foot strips.
local function face(fs) return (fs:GetFont()) end

T.test("window titles: the words on a foot strip are in the title font, as the buttons beside them, and go back", function()
    local ns, f = book()
    local title = ns.Media.FontFile("pinlineDisplay")
    local spells = f.pages.spells
    BW.Open(BW.TALENTS)
    L.frame(30)
    local talents = f.pages.talents
    local foot, button = talents.foot, talents.actions.buttons[1]
    local _, size = foot.label:GetFont()
    T.eq(face(button.text), title, "fixture: a button's words")
    T.near(size, select(2, button.text:GetFont()), 1e-6, "as tall as a button's")
    T.truthy(select(2, foot.left:GetFont()) > size, "the points left stand out")
    local words = { foot.left, foot.label, foot.split, spells.switch.text, spells.passives.text }
    for i, fs in ipairs(words) do T.eq(face(fs), title, "text " .. i) end
    T.eq(face(talents.note), ns.Media.WindowFile("body"), "a page's own words stay in the window font")
    R.set(ns, "enabled", false)
    for i, fs in ipairs(words) do T.truthy(face(fs) ~= title, "Daylight UI's own font on text " .. i) end
    R.noErrors()
end)
