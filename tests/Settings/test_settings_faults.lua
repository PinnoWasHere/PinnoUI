local stub = require("stub")
local A = require("all_settings")
local S = require("settings_sweep")
local sweep, controls = S.sweep, S.controls

-- What a player found wrong in the settings window of version 14, looked for on every page and section of this game.

T.test("faults: the list under More opens over the window", function()
    local ns = A.load()
    -- In a window as narrow as it gets, so the names of the sections do not all fit.
    ns.mod.db.instances = { workspace = { w = 100, h = 100 } }
    stub.measure = stub.PixelMeasure(4, 14)
    local opened = 0
    sweep(ns, function(win, id, label)
        local tabs = win.sections
        if #tabs.hidden == 0 then return end
        for _, b in ipairs(tabs.slots) do
            if b:IsShown() and b.more then
                b:GetScript("OnClick")(b, "LeftButton")
                local popup = PenUltimateUIDropdownList
                T.truthy(popup and popup:IsShown(), id .. " / " .. label .. ": it opens")
                T.eq(popup:GetFrameStrata(), "FULLSCREEN_DIALOG", id .. " / " .. label .. ": over a window at " .. win.p.frame:GetFrameStrata())
                ns.Controls.ClosePopup()
                opened = opened + 1
            end
        end
    end)
    T.truthy(opened > 0, "a page with a More list")
end)

T.test("faults: a control's tooltip has its name first and its hint whole under it", function()
    local ns = A.load()
    local title, line, wraps
    local tip = CreateFrame("Frame", nil, UIParent)
    tip.SetOwner, tip.GetOwner = function(self, o) self.owner = o end, function(self) return self.owner end
    tip.SetText = function(_, text) title, line, wraps = text, nil, nil end
    tip.AddLine = function(_, text, _, _, _, wrap) line, wraps = text, wrap end
    local was, n, bad = rawget(_G, "GameTooltip"), 0, {}
    rawset(_G, "GameTooltip", tip)
    local ok, err = pcall(sweep, ns, function(win, id, label)
        for _, c in ipairs(controls(win)) do
            local text = c.shown and c.hit and ns.Controls.TipText(c.o)
            local enter = text and c.hit:GetScript("OnEnter")
            if enter then
                title, line = nil, nil
                enter(c.hit)
                if title then
                    n = n + 1
                    if title == text or line == nil or not wraps then bad[#bad + 1] = id .. " / " .. label .. ": " .. text:sub(1, 40) end
                end
            end
        end
    end)
    rawset(_G, "GameTooltip", was)
    if not ok then error(err, 0) end
    T.truthy(n > 100, n .. " hints")
    T.eq(table.concat(bad, "\n"), "", "hints Daylight UI would cut")
end)

T.test("faults: every section title stays inside its card", function()
    local ns = A.load()
    local n, bad = 0, {}
    sweep(ns, function(win, id, label)
        for _, row in ipairs(win.page.rows) do
            local c = row.section or row.head or row
            local fs = type(c) == "table" and c.heading
            if fs and c.w and fs:GetText() then
                n = n + 1
                local left, right = ns.Controls.CardInset(c.s)
                local room = c.w - left - right
                local lines = c.headLines or 1
                if c.headingW > room * lines then bad[#bad + 1] = id .. " / " .. label .. ": " .. fs:GetText() end
            end
        end
    end)
    T.truthy(n > 100, n .. " titles")
    T.eq(table.concat(bad, "\n"), "", "titles past their card")
end)
