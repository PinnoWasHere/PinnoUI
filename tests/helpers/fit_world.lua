local stub = require("stub")
local H = require("pu_harness")

-- Daylight UI with every module, at a version PenUltimate UI was or was not tested on, with one of its internals gone or changed for PenUltimate UI
-- alone (docs/tasks/newer-daylight.yaml): Daylight UI's own code still finds it, as after a rename, and an API call works as before.

local F = {}

local WORLDS = { "npcworld", "charworld", "questworld", "bagworld", "craftworld", "bookworld", "guildworld", "socialworld", "inspectworld",
    "mailworld", "lfgworld", "legacyworld", "panelworld" }

-- Whether PenUltimate UI's code reads the field (the caller of the __index function).
local function ours()
    local i = debug.getinfo(3, "S")
    return i ~= nil and H.IsPluginFile(i.source)
end

-- t[key] reads as shape for PenUltimate UI, nil for gone.
function F.hide(t, key, shape)
    local real = rawget(t, key)
    T.truthy(real ~= nil, key .. " is there")
    t[key] = nil
    local was = getmetatable(t) or {}
    local mt = {}
    for k, v in pairs(was) do mt[k] = v end
    mt.__index = function(self, k)
        if k == key then
            if ours() then return shape end
            return real
        end
        local up = was.__index
        if type(up) == "function" then return up(self, k) end
        return up and up[k]
    end
    mt.__newindex = function(self, k, v) if k == key then real = v else rawset(self, k, v) end end
    setmetatable(t, mt)
end

-- The table at path under root.
function F.at(root, path)
    for key in path:gmatch("[^.]+") do root = root[key] end
    return root
end

-- Module name's namespace, or DUI itself without a name.
function F.root(DUI, name) return name and DUI:GetModule(name).ns or DUI end

-- o: version, on (false: PenUltimate UI's windows and tooltips stay off), change(DUI) (before PenUltimate UI loads), db (the saved settings).
function F.load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, actionbars = true, skins = true, bags = true, tooltip = true, qol = true, infopanel = true,
        quests = true, before = function()
            stub.addonMeta.DaylightUI = { Version = o.version or "3.6.0" }
            for _, name in ipairs(WORLDS) do
                local w = require(name)
                if name == "panelworld" then w.world() else w.world({})() end
            end

            _G.CreateFontFamily = function(name, members)
                local f = stub.NewWidget("Font", name)
                f:SetFont(members[1].file, members[1].height, members[1].flags)
                return f
            end
            stub.onReset = stub.onReset or {}
            table.insert(stub.onReset, function() _G.CreateFontFamily = nil end)
            stub.units.player = { name = "Pinno", class = "PALADIN", isPlayer = true }
            if o.db then _G.DaylightUIDB = o.db end
        end, after = o.change })
    F.frames(3)
    if o.on ~= false then
        ns.Daylight.SetOwn("windows.enabled", true)
        ns.Daylight.SetOwn("tooltips.enabled", true)
        DUI:Set("InfoPanel", "databar.enabled", true)
        F.frames(3)
    end
    return DUI, ns
end

function F.frames(n) for _ = 1, n do stub.RunTimers() end end

-- The errors raised, but the one a skin of Daylight UI's raises in these mixed worlds with no PenUltimate UI there.
local OWN = "[/\\]Style%.lua:%d+: attempt to index local 'fs' %(a nil value%)"

function F.errors()
    local out = {}
    for _, e in ipairs(stub.errors) do if not tostring(e):find(OWN) then out[#out + 1] = tostring(e) end end
    return table.concat(out, "\n")
end

-- The lines PenUltimate UI wrote in chat about its fit.
function F.said()
    local out = {}
    for _, m in ipairs(stub.chat) do if tostring(m):find("This PenUltimate UI was not made for", 1, true) then out[#out + 1] = m end end
    return out
end

-- A window of Daylight UI's kit with its shared pieces, as a plugin makes one.
function F.window(DUI, name)
    local P, W = DUI.Win.Parts, DUI.Widgets
    local f = DUI.Win.New({ name = name or "SomeNewWindow", w = 600, h = 500 })
    f:Show()
    local o = { f = f, stack = P.Stack(f, {}), foot = P.Footer(f), rule = P.Rule(f, true), bar = W.Bar(f) }
    o.stack:Begin()
    o.section = o.stack:Section("Heading")
    o.line = o.stack:Line({ text = "One", id = 1, picked = true })
    o.tile = o.stack:Items({ { name = "Linen Cloth", quality = 3 } })[1]
    o.stack:End()
    o.foot:Set({ { text = "Go", primary = true } })
    W.BarAccent(o.bar)
    o.button, o.check = W.Button(f, "Click"), W.Switch(f, function() return true end, function() end)
    F.frames(5)
    return o
end

-- What a player does that reaches every part: the Character window, a window of the kit, a tooltip, the banners.
function F.play(DUI, ns)
    local C = DUI:GetModule("Character").ns
    C.Window.Open("PaperDollFrame")
    F.frames(2)
    local o = F.window(DUI)
    GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    GameTooltip:AddLine("A tooltip")
    GameTooltip:Show()
    F.frames(2)
    stub.qol.LevelUp.Play(28, 18, 15, 1, 0, 2, 0, 1, 0)
    stub.qol.ZoneTitle.Play("Hillsbrad Foothills", "Tarren Mill", "(Contested Territory)", stub.qol.ZoneTitle.COLORS.contested)
    stub.quests.Progress.Show("count", "Mudsnout Gnoll slain: 5/8", true)
    ns.Daylight.SetOwn("windows.bodyAlpha", 0.6)
    F.frames(3)
    return o
end

-- Which parts work, as a table of id -> true, false or "some".
function F.parts(ns)
    local Fit, out = ns.Daylight.Fit, {}
    for _, p in ipairs(Fit.PARTS) do out[p[1]] = not Fit.Off(p[1]) and Fit.Ok(p[1]) and (Fit.Partly(p[1]) and "some" or true) or false end
    return out
end

return F
