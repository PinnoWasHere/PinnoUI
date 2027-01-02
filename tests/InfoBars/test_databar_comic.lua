local stub = require("stub")
local L = require("databar_parity")

-- The data bar's comic looks (PenUltimateUI/InfoBars/DataBarLook.lua) and the experience bar in its comic look (PenUltimateUI/InfoBars/XPComic.lua; Study 074).

local function clean() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

local function look(w, name)
    T.truthy(w.ns.Daylight.SetOwn("databar.look", name), "the write of " .. name)
    stub.RunTimers()
end

local function load() return L.load({ look = "comic" }) end

local function shown(w)
    local out = {}
    for name, host in pairs(w.ns.DataBarLook.Live().hosts) do if host:IsShown() then out[#out + 1] = name end end
    table.sort(out)
    return table.concat(out, ",")
end

local function font(w) return (w.bar.left.slots[1].text:GetFont()) end

T.test("comic data bar: the leaning strip is the default, with Daylight UI's box, line and tab gone", function()
    local w = load()
    T.eq(w.ns.DEFAULTS.databar.look, "leaning")
    T.eq(shown(w), "leaning")
    T.falsy(w.DUI.Style.GetShell(w.bar.body):IsShown(), "the box")
    T.falsy(w.bar.line:IsShown(), "the line")
    T.falsy(w.bar.tab:IsShown(), "the middle tab")
    T.truthy(font(w):find("AsapCondensed"), "the comic letters")
    clean()
end)

T.test("comic data bar: each look draws its own strip, and Daylight UI's comes back whole", function()
    local w = load()
    look(w, "page")
    T.eq(shown(w), "page")
    look(w, "lettering")
    T.eq(shown(w), "")
    T.eq(select(3, w.bar.left.slots[1].text:GetFont()), "THICKOUTLINE", "outlined with no strip")
    look(w, "daylight")
    T.eq(shown(w), "")
    T.truthy(w.DUI.Style.GetShell(w.bar.body):IsShown(), "the box")
    T.truthy(w.bar.line:IsShown(), "the line")
    T.truthy(w.bar.tab:IsShown(), "the middle tab")
    T.falsy(font(w):find("AsapCondensed"), "its own letters")
    clean()
end)

T.test("comic data bar: a color or size is painted without Daylight UI laying its bar again, and new letters lay it once", function()
    local w = load()
    local laid, apply = 0, w.bar.Apply
    w.bar.Apply = function(...) laid = laid + 1 return apply(...) end
    local card = w.ns.DataBarLook.Live().hosts.leaning.card
    w.ns.Daylight.SetOwn("databar.stripColor", { 0.2, 0.4, 0.6 })
    T.near(select(3, card.fill:GetVertexColor()), 0.6, 1e-6, "the strip takes its color")
    w.ns.Daylight.SetOwn("databar.iconSource", "custom")
    w.ns.Daylight.SetOwn("databar.iconColor", { 0.1, 0.9, 0.3 })
    T.near(select(2, w.bar.left.slots[1].icon:GetVertexColor()), 0.9, 1e-6, "an icon too")
    T.eq(laid, 0)
    w.ns.Daylight.SetOwn("databar.textFace", "daylight")
    T.eq(laid, 1, "new letters")
    T.falsy(font(w):find("AsapCondensed"), "Daylight UI's")
    clean()
end)

T.test("comic data bar: PenUltimate UI off gives Daylight UI's bar back", function()
    local w = load()
    w.ns.Daylight.SetOwn("enabled", false)
    stub.RunTimers()
    T.eq(shown(w), "")
    T.truthy(w.DUI.Style.GetShell(w.bar.body):IsShown(), "the box")
    T.falsy(font(w):find("AsapCondensed"), "its own letters")
    clean()
end)

T.test("comic data bar: a look picked with motion on fades out and in", function()
    local w = load()
    w.DUI:Set("general", "motion", true)
    stub.timeAnimations = true
    local hosts, P = w.ns.DataBarLook.Live().hosts, w.ns.Passage
    w.ns.Daylight.SetOwn("databar.look", "page")
    T.truthy(hosts.leaning:IsShown() and not P.Shown(hosts.leaning), "the old strip is on its way out")
    T.truthy(P.Shown(hosts.page), "the new one is up")
    stub.RunTimers()
    T.falsy(hosts.leaning:IsShown(), "and the old one gone")
    stub.timeAnimations = nil
    clean()
end)

T.test("comic data bar: Page foot takes the experience bar as its top edge, and gives it back", function()
    local w = load()
    local bar = w.ns.XPBar.Bar()
    T.isnil(bar.dock, "its own place beside the leaning strip")
    local level = bar.frame:GetFrameLevel()
    look(w, "page")
    T.truthy(bar.dock, "on the strip")
    T.truthy(bar.frame:GetFrameLevel() > w.ns.DataBarLook.Live().hosts.page:GetFrameLevel(), "over it")
    T.eq(w.ns.DataBarLook.Live().over, w.ns.DataBarLook.Over(), "which has room for it")
    w.ns.XPBar.Set("look", "current")
    stub.RunTimers()
    T.isnil(bar.dock, "another look of the experience bar keeps its own place")
    T.eq(w.ns.DataBarLook.Live().over, 0, "and the strip closes the room")
    w.ns.XPBar.Set("look", "comic")
    look(w, "leaning")
    T.isnil(bar.dock)
    T.eq(bar.frame:GetFrameLevel(), level, "back on its own level")
    clean()
end)

T.test("comic experience bar: dots on the finished quests, and its texts off the bar", function()
    local w = load()
    local ns = w.ns
    local st = ns.XPBar.Shown()
    T.eq(st.look, "comic")
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(800, 80)
    local p = ns.WorkspaceXP.NewSample(host)
    ns.WorkspaceXP.SizeSample(p, st, 1)
    ns.WorkspaceXP.DrawSample(p, st, 1)
    local banked = p.comic.parts.banked
    T.truthy(banked.base:IsShown() and banked.dots:IsShown(), "the quests' part and its dots")
    T.eq(banked.dots:GetTexture(), ns.Media.COMIC.evenDots.file)
    T.falsy(p.comic.parts.earned.dots, "none on what is earned")
    T.eq(p.right:GetText(), "+15% quests")
    T.eq((p.right:GetPoint(1)), "LEFT", "after the bar")
    T.eq(select(3, p.right:GetPoint(1)), "RIGHT")
    T.eq((p.left:GetPoint(1)), "RIGHT", "the level before it")
    clean()
end)
