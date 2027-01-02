local stub = require("stub")
local S = require("surface_parity")
local A = require("angled")
local M = require("minimap_parity")

-- The Data bar page's preview against Daylight UI's live data bar with PenUltimate UI's look and line on it (D17), the values the sample texts show
-- given to the game. The bar is in Daylight UI's own look, or the default comic one with o.look "comic". The comparer does not solve a Line, so the bent ends and the border's angled ones are told apart here.

local L = S.class()

L.KNOWN = {
    { name = "the texts' values", said = "sample texts", why = "Daylight UI's own sample values; the live bar is given the same" },
    { name = "place, fade and light", said = "place, fade and hover light", why = "the sample has no place on the screen, never fades and takes no pointer" },
}

function L.load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, infopanel = true, bags = o.bags, before = function()
        S.before()
        require("panelworld").world()
        if o.bags then require("bagworld").world()() end
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        stub.SetUnits({ player = { name = "Me", class = o.class or "SHAMAN", friend = true } })
        stub.SetScreen(o.wide or 2560, 1440, 0.64)
    end })
    stub.RunTimers()
    M.values()

    -- The client sizes the bar's body by its anchors on the bar's frame, which the fake game does not.

    local B = stub.infopanel.DataBar
    function B.body:GetWidth() return B.frame:GetWidth() end
    function B.body:GetHeight() return B.frame:GetHeight() end
    DUI:Set("general", "motion", false)
    DUI:Set("InfoPanel", "databar.enabled", true)
    if o.look ~= "comic" then ns.Daylight.SetOwn("databar.look", "daylight") end
    if o.windows ~= false then ns.Daylight.SetOwn("windows.enabled", true) end
    stub.RunTimers()
    local w = S.new(L, { DUI = DUI, ns = ns, bar = B })
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    return w
end

-- What an angled line of the bar draws: its two ends and thickness in the bar's units, and its color.
local function line(l)
    if not (l and l:IsShown()) then return "none" end
    local r, g, b, a = l:GetVertexColor()
    local at = A.Read(l)
    local out = { ("%.3f thick, %.3f %.3f %.3f %.3f"):format(at.across, r, g, b, a) }
    for _, k in ipairs({ "low", "high" }) do out[#out + 1] = ("%s %.2f %.2f"):format(k, at[k][1], at[k][2]) end
    return table.concat(out, "; ")
end

local function lines(own, box)
    local out = {}
    for _, k in ipairs({ "left", "right" }) do
        out["bent " .. k] = own and own.run:IsShown() and line(own[k]) or "none"
        out["border " .. k] = box and line(box.ends[k]) or "none"
    end
    return out
end

function L:diff()
    local B, ns = self.bar, self.ns
    self:tick(1)
    for name in pairs(stub.infopanel.DataTexts.TEXTS) do stub.infopanel.DataTexts.Redraw(name) end
    local d, live = ns.WorkspaceDataBarPreview.Bar(), ns.DataBar.Live()
    local shellOf, Shells = self.DUI.Style.GetShell, ns.Shells
    local shell, sample = shellOf(B.body), shellOf(d.body)
    local mine, its = Shells.Box(shell), Shells.SampleBox(sample)
    local a = { frames = { B.body }, names = { shell = shell, tab = B.tab, line = B.line, slanted = live.own and live.own.run,
        zone = { B.left.slots, B.center.slots, B.right.slots }, box = mine } }
    local b = { frames = { d.body }, names = { shell = sample, tab = d.tab, line = d.line, slanted = d.own and d.own.run,
        zone = { d.zones[1].slots, d.zones[2].slots, d.zones[3].slots }, box = its } }
    self.live = a
    local out = self:compare(a, b, L.KNOWN)
    local x, y = lines(live.own, mine), lines(d.own, its)
    for k, v in pairs(x) do
        if v ~= y[k] then out[#out + 1] = { name = k, what = "place or color", live = v, preview = y[k] } end
    end
    return out
end

return L
