local A = require("all_settings")

-- Daylight UI's ways to a piece's settings open PenUltimate UI's window at them (PenUltimateUI/Settings/Shortcuts.lua): the Options button in
-- unlock mode, and the options icons in the chat's and a meter's header.

-- The pieces with no settings in PenUltimate UI: Daylight UI's own look of a unit frame, and PenUltimate UI's window itself.
local NONE = { ["unitframes.player"] = 1, ["unitframes.playerPower"] = 1, ["unitframes.playerPortrait"] = 1, ["unitframes.target"] = 1,
    ["unitframes.targetPower"] = 1, ["unitframes.targetThreat"] = 1, ["unitframes.targetPortrait"] = 1, ["unitframes.targettarget"] = 1,
    ["unitframes.pet"] = 1, ["unitframes.pettarget"] = 1, ["unitframes.focus"] = 1, ["unitframes.focusPower"] = 1,
    ["unitframes.focusPortrait"] = 1, ["unitframes.focustarget"] = 1, ["unitframes.focusCastbar"] = 1, ["unitframes.targetCastbar"] = 1,
    ["unitframes.playerCastbar"] = 1, ["unitframes.healermana"] = 1, ["unitframes.swing"] = 1, ["unitframes.swingMain"] = 1,
    ["unitframes.swingOff"] = 1, ["unitframes.swingRanged"] = 1, ["unitframes.arena"] = 1, ["unitframes.raid"] = 1,
    ["unitframes.raid20"] = 1, ["unitframes.raid40"] = 1, ["unitframes.party"] = 1, ["plugin.PenUltimateUI.workspace"] = 1,
    ["unitframes.boss"] = 1, ["unitframes.res.skyriding"] = 1 }

local function world()
    local ns, DUI = A.load()
    local shows = {}
    DUI.OptionsPanel.JumpTo = function() end
    ns.me.Hook(DUI.OptionsPanel, "Show", function() if DUI.OptionsPanel.IsShown() then shows[#shows + 1] = DUI.OptionsPanel.Current() end end)
    return ns, DUI, shows
end

-- The page and section PenUltimate UI's window shows, "page/section", or nil while it is closed.
local function at(ns)
    if not ns.Workspace.IsOpen() then return nil end
    local v = ns.Workspace.View()
    for _, m in ipairs(ns.Workspace.Window().search.o.modules()) do
        if m.id == v.shown then return m.id .. "/" .. m.tabs[v.tab].id end
    end
end

T.test("shortcuts: every place is a section there is", function()
    local ns, DUI = world()
    ns.Workspace.Open("general")
    local there, lacks, pieces = {}, {}, {}
    for _, key in ipairs(DUI.Movers.Keys()) do pieces[key] = true end
    if DUI.IS_RETAIL then pieces["unitframes.druidBars"] = nil end      -- registered there, and never shown
    for _, m in ipairs(ns.Workspace.Window().search.o.modules()) do
        for _, t in ipairs(m.tabs or {}) do there[m.id .. "/" .. t.id] = true end
    end
    for _, places in ipairs({ ns.Shortcuts.PLACES, ns.Shortcuts.ICONS }) do
        for key, place in pairs(places) do
            local boss = key:find("^plugin%.PenUltimateUI%.boss") ~= nil      -- Forever has none, and retail lacks some of the others
            local has = pieces[key] or not (DUI.IS_RETAIL or boss)
            if has and not there[place] then lacks[#lacks + 1] = key .. ": " .. place end
        end
    end
    T.eq(table.concat(lacks, "\n"), "")
end)

T.test("shortcuts: the Options button of each piece in unlock mode opens PenUltimate UI's window at it", function()
    local ns, DUI, shows = world()
    local M, bad = DUI.Movers, {}

    -- Building a page for each of some eighty pieces is slow, so the sweep reads the place asked for; two open for real below.

    local open, place = ns.Shortcuts.Open
    function ns.Shortcuts.Open(to) place = to end
    for _, key in ipairs(M.Keys()) do
        place = nil
        local has = ns.Shortcuts.Has(key)
        if has == (NONE[key] ~= nil) then bad[#bad + 1] = key .. ": has settings here " .. tostring(has) end
        if has then
            if M.OptionsOf(key) == nil then bad[#bad + 1] = key .. ": no button" end
            M.OpenOptions(key)
            if not place then bad[#bad + 1] = key .. ": opened nothing" end
        end
    end
    T.eq(table.concat(bad, "\n"), "")
    ns.Shortcuts.Open = open
    T.eq(#shows, 0, "Daylight UI's window stayed shut")
    M.Unlock()
    M.OpenOptions("buffs.debuff")
    T.falsy(M.unlocked, "unlock mode is over")
    T.eq(at(ns), "buffs/debuffbar")
    M.OpenOptions("actionbars.bar5")
    T.eq(at(ns), "actionbars/bars")
    for _, g in ipairs(DUI.Options.GetPage("ActionBars.barlayout").groups) do
        if g.Picked then T.eq(g.Picked(), "bar5", "the bar is picked") end
    end
    ns.Workspace.Close()
    M.OpenOptions("unitframes.pettarget")
    T.eq(shows[1], "UnitFrames.pettarget", "a piece without settings here keeps Daylight UI's page")
    T.eq(at(ns), nil)
end)

T.test("shortcuts: the options icons in the headers open PenUltimate UI's window, those made later too", function()
    local ns, DUI, shows = world()
    local W = DUI.Widgets
    local function press(row)
        local b = row.icons.options
        ns.Workspace.Close()
        b:GetScript("OnClick")(b, "LeftButton")
        return at(ns)
    end
    T.eq(press(W.IconRowsOf("chat")[1]), "chat/layout")
    T.eq(press(W.IconRowsOf("chatside")[1]), "chat/second")
    T.eq(press(W.IconRowsOf("meter")[1]), "meters/more")
    local late = W.IconRow(UIParent, { name = "meter" })
    late.Add("options", { icon = "ui-options.png", tip = "Options", onClick = function() DUI.OptionsPanel.Show("InfoPanel.meter") end })
    T.eq(press(late), "meters/more")
    T.eq(#shows, 0)

    -- Only those: Daylight UI's window opens as ever.

    DUI.OptionsPanel.Show("Chat.chat")
    T.eq(shows[1], "Chat.chat")
end)

T.test("shortcuts: with PenUltimate UI off they are Daylight UI's own", function()
    local ns, DUI, shows = world()
    ns.Daylight.SetOwn("enabled", false)
    local b = DUI.Widgets.IconRowsOf("chat")[1].icons.options
    b:GetScript("OnClick")(b, "LeftButton")
    DUI.Movers.OpenOptions("tooltip")
    T.eq(table.concat(shows, " "), "Chat.chat Tooltip.tooltip")
    T.eq(at(ns), nil)
end)
