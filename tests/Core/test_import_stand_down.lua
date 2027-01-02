local stub = require("stub")
local W = require("import_world")

-- PenUltimate UI stands down before Daylight UI replaces the settings in use, so what is saved is what the same import
-- saves with PenUltimate UI not installed, whatever the player did before it and does until the reload.

-- The game's color picker under Daylight UI's own W.OpenColorPicker.
local function gamePicker()
    _G.IsMouseButtonDown = function() return false end
    local cp = CreateFrame("Frame", "ColorPickerFrame", UIParent)
    cp:Hide()
    function cp:SetupColorPickerAndShow(info)
        self.info, self.r, self.g, self.b = info, info.r, info.g, info.b
        self:Show()
    end
    function cp:GetColorRGB() return self.r, self.g, self.b end
    function cp:SetColorRGB(r, g, b) self.r, self.g, self.b = r, g, b end
    function cp.pick(r, g, b)
        cp:SetColorRGB(r, g, b)
        cp.info.swatchFunc()
    end
    return cp
end

local twoMeters, imports = W.twoMeters, W.imports

-- == Review 1 ==

T.test("import (1.1): a color picker open through it closes, and no later color or Cancel is saved", function()
    local p = W.shared(function(m) m.PenUltimateUI.windows = { trackerQuestsColor = { 0.3, 0.2, 0.1 }, schema = 9 } end)
    imports(p, nil, function(_, ns, brought)
        local cp = gamePicker()
        local c = W.control(ns, "windows", 2, "Quests badge (%)")
        c.tint.hit:GetScript("OnClick")(c.tint.hit)
        cp.pick(0.7, 0.6, 0.5)
        brought()
        T.falsy(cp:IsShown(), "the picker closed")
        cp.pick(0.9, 0.8, 0.7)
        cp.info.cancelFunc()
    end)
end)

T.test("import (1.2): a chat tab dragged through it moves nothing", function()
    local p = W.shared(function(m)
        m.Chat.tabs = { { name = "Mine", all = true, v = 10 }, { name = "Guild", kinds = { guild = true }, v = 10 } }
    end)
    imports(p, nil, function(_, ns, brought)
        ns.ChatIcons.Stop = function() end              -- the fake game's strip has no room beside the icons
        ns.ChatTabs.Refresh()
        local d = ns.ChatTabs.Strip(false)
        local a, b = d.tabs.buttons[1], d.tabs.buttons[2]
        b.IsMouseOver = function() return true end
        a:GetScript("OnDragStart")(a)
        brought()
        a:GetScript("OnDragStop")(a)
    end)
end)

T.test("import (1.3, 2.10): hovers, roster updates, Details and the threat window save nothing for windows it does not have", function()
    local file, id = twoMeters()
    local p = W.shared(function(m) m.PenUltimateUI.instances = nil end)
    imports(p, nil, function(DUI, ns, brought)
        local M = ns.Daylight.Meter
        M.HoverReadable, M.Who = function() return true end, function() return {} end
        ns.MeterDetails.Open(ns.Meter.Instance("main"), 1)
        ns.Threat.Set("rows", 12)
        brought()
        local f = ns.Meter.Instance(id).p.frame
        for _, name in ipairs({ "OnEnter", "OnLeave" }) do
            local run = f:GetScript(name)
            if run then run(f) end
        end
        stub.FireEvent("GROUP_ROSTER_UPDATE")
        ns.Meter.Apply()
        ns.Meter.Refresh()
        ns.Threat.Redraw()
        DUI.Fire("MeterWindowsChanged")
    end, file)
end)

T.test("import (1.4): a raid width held through an import of another raid size saves neither size", function()
    local p = W.shared(function(m) m.PenUltimateUI.raid = { enabled = true, size = 40 } end)
    local file = imports(p, nil, function(_, ns, brought)
        ns.Raid.SetEditing(10)
        ns.Raid.Set("width", 71, 40)
        local release = W.hold(W.control(ns, "raid", 1, "Width"), 90)
        brought()
        release()
    end)
    T.eq(W.saved(file, "PenUltimateUI", "raid.size"), 40)
end)

-- == Review 2 ==

T.test("import (2.6): an older version's settings are saved as they came, and brought up to date by the reload", function()
    local p = W.shared(function(m)
        local all = m.PenUltimateUI.instances
        all["meter.main"], all.meter_main = all.meter_main, nil
        all["meter.main"].rowHeight = 27
    end)
    local file = imports(p, nil, function(_, ns, brought)
        brought()
        ns.Meter.Apply()
        ns.Meter.Store("main")
        ns.Meter.Set("main", "rowHeight", 40)
    end)
    T.eq(file.profileData.Mine.modules.PenUltimateUI.instances["meter.main"].rowHeight, 27)
    local _, after = W.load(file)
    T.eq(after.Meter.Instance("main").store.rowHeight, 27, "the meter reads it after the reload")
    T.isnil(after.mod.db.instances["meter.main"], "under its key of now")
end)

T.test("import (2.7): a grip held through it, then Daylight UI's fade choice for all, save nothing of PenUltimate UI's", function()
    local p = W.shared(function(m) m.PenUltimateUI.instances = nil end)
    local DUI, ns = W.load(W.file())
    local at = ns.Layout.MoverKey("meter.main")
    local g, h = W.grip("PenUltimateUIMeter_main"), W.grip("PenUltimateUIThreat")
    W.grab(g, 410, 333)
    W.grab(h, 300, 360)
    W.import(DUI, p)
    W.release(g)
    W.release(h)
    T.isnil(DUI.DB.Positions()[at], "no spot is saved for the meter")
    DUI.Fade.SetAll("mode", "always")
    W.same(function(D)
        W.import(D, p)
        D.Fade.SetAll("mode", "always")
    end)
end)

T.test("import (2.8): a label color picked for one meter is not saved for another", function()
    local file, id = twoMeters()
    local p = W.shared(function(m) m.PenUltimateUI.instances.meter_main = nil end)
    imports(p, nil, function(_, ns, brought)
        local cp, c = gamePicker(), nil
        for i = 1, 6 do
            local ok, found = pcall(W.control, ns, "meters", i, "Current / Overall color")
            if ok then c = found break end
        end
        T.truthy(c, "fixture: the label's color")
        c.hit:GetScript("OnClick")(c.hit)
        cp.pick(0.7, 0.6, 0.5)
        brought()
        ns.WorkspaceMeter.selected = id
        cp.pick(0.1, 0.2, 0.3)
        cp:Hide()
    end, file)
end)

T.test("import (2.9): a held meter window imported away and back switched off stays off", function()
    local file, id = twoMeters()
    local none = W.shared()
    local off = W.shared(function(m)
        for _, w in pairs(m.InfoPanel.meters.windows) do w.enabled = false end
    end, file)
    local DUI, ns = W.load(file)
    W.import(DUI, none)
    DUI:Set("PenUltimateUI", "meter.enabled", false)
    W.settle()
    W.import(DUI, off)
    ns.Meter.Apply()
    local saved = W.same(function(D)
        W.import(D, none)
        W.import(D, off)
    end, file)
    T.eq(saved.profileData.Mine.modules.InfoPanel.meters.windows[id].enabled, false)
end)
