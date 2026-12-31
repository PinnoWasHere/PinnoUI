local stub = require("stub")

-- What the surface previews must not do (docs/tasks/p3-preview-surfaces.yaml): store a setting, hear an event,
-- make a secure frame, or leave Daylight UI's own functions changed after a draw, an error in it included. And
-- what one redraw costs, since a held slider makes one a frame. That they draw what the live surfaces draw is
-- the parity files'.

local PAGES = {
    { "plates", "Body", os.getenv("PINNOUI_GAME") == "retail" and 1008000 or 930000, function() return require("plates_parity").load() end },
    -- 525000 before a dark letter's shadow and scale were asked on each of its 24 counts (2026-12-30): 541500 on retail, 519400 on Forever.
    { "buffs", nil, os.getenv("PINNOUI_GAME") == "retail" and 581000 or 555000, function() return require("buffs_parity").load() end },
    { "actionbars", "Look", 1330000, function() return require("bars_parity").load() end },
    { "tooltips", nil, 573400, function() return require("tooltips_parity").load("rich") end },
    { "banners", "Reputation", 200000, function() return require("banners_parity").load() end },
    { "databar", "Line and border", 365000, function() return require("databar_parity").load() end },
    { "totems", "Look", 200000, function() return require("totems_parity").load() end },
    { "druidbars", "Look", 235000, function() return require("druid_parity").load() end },
    { "minimap", nil, 115000, function() return require("minimap_parity").load() end },
}

local function flat(v, out, path, seen)
    if type(v) ~= "table" then out[#out + 1] = path .. "=" .. tostring(v) return end
    if seen[v] then return end
    seen[v] = true
    for k, x in pairs(v) do flat(x, out, path .. "." .. tostring(k), seen) end
end
local function saved()
    local out = {}
    flat(_G.DaylightUIDB, out, "", {})
    table.sort(out)
    return table.concat(out, "\n")
end

-- Every function of Daylight UI's a draw may stand in for, by name.
local function functions(w)
    local DUI, out = w.DUI, {}
    local function take(name, t)
        for k, v in pairs(type(t) == "table" and t or {}) do
            if type(v) == "function" then out[name .. "." .. tostring(k)] = v end
        end
    end
    take("DUI", DUI)
    take("Motion", DUI.Motion)
    take("APIReport", DUI.APIReport)
    for name, m in pairs({ plates = stub.nameplates, buffs = stub.buffs, bars = stub.actionbars, tip = stub.tooltip, panel = stub.infopanel }) do
        for k, t in pairs(m) do take(name .. "." .. tostring(k), t) end
    end
    return out
end

local function changed(a, b)
    local out = {}
    for k, v in pairs(a) do if b[k] ~= v then out[#out + 1] = k end end
    table.sort(out)
    return table.concat(out, ", ")
end

-- Lua instructions of f, counted in the interpreter.
local function cost(f)
    local n = 0
    jit.off()
    jit.flush()
    debug.sethook(function() n = n + 1 end, "", 100)
    f()
    debug.sethook()
    jit.on()
    return n * 100
end

-- The frames the five previews made ahead stand on. The other pages' previews have tests of their own.
local function roots(ns)
    local out, n = {}, 0
    local function add(f)
        if f then out[f], n = true, n + 1 end
    end
    for id in pairs(ns.WorkspacePlatePreview.TABS) do add(ns.WorkspacePlatePreview.View(id).stage.host) end
    for _, v in pairs(ns.WorkspaceBuffsPreview.Views()) do add(v.frame) end
    local bar, tip, map = ns.WorkspaceBarPreview.Bar(), ns.WorkspaceTooltipPreview.Last(), ns.WorkspaceMinimapPreview.Set()
    add(bar and bar.holder)
    add(tip and tip.frame)
    add(map and map.strip)
    return out, n
end

-- Made ahead, while another page is open, a preview is the same one: nothing of it is held, and when its page
-- opens it already draws what the live surface does.

T.test("surface previews made ahead of their pages are what their pages show", function()
    for _, page in ipairs(PAGES) do
        for _, k in ipairs({ "nameplates", "buffs", "actionbars", "tooltip", "infopanel" }) do stub[k] = nil end
        local w = page[4]()
        T.truthy(w:ahead("general") > 5, "previews made ahead")
        local made, n = roots(w.ns)
        T.truthy(n > 0, page[1] .. " made ahead")
        for path in pairs(require("isolation").Holding(made)) do
            for _, list in ipairs({ "made%.", "previews%.", "skinned", "ownButtons", "strips", "tweens" }) do
                T.falsy(path:find(list), page[1] .. " made ahead is held in " .. path)
            end
        end
        w:open(page[1], page[2])
        w:check("made ahead")
        w:clean(page[1])
    end
end)

for _, page in ipairs(PAGES) do
    local id, tab, budget, load = page[1], page[2], page[3], page[4]
    local what = id .. (tab and " / " .. tab or "")

    T.test("surface preview " .. what .. ": stores nothing, hears nothing, makes nothing secure, puts Daylight UI back", function()
        for _, k in ipairs({ "nameplates", "buffs", "actionbars", "tooltip", "infopanel" }) do stub[k] = nil end
        local w = load()
        w.ns.Workspace.Open("windows")
        stub.RunTimers()
        local before, was = saved(), functions(w)
        local create, heard, secure = _G.CreateFrame, {}, {}
        _G.CreateFrame = function(kind, name, parent, template, ...)
            local f = create(kind, name, parent, template, ...)
            if type(template) == "string" and template:find("Secure") then secure[#secure + 1] = template end
            for _, m in ipairs({ "RegisterEvent", "RegisterUnitEvent" }) do
                local real = f[m]
                f[m] = function(self, e, ...)
                    heard[#heard + 1] = tostring(e)
                    return real(self, e, ...)
                end
            end
            return f
        end
        w:open(id, tab)
        _G.CreateFrame = create
        T.eq(table.concat(heard, ", "), "", "events asked for")
        T.eq(table.concat(secure, ", "), "", "secure frames made")
        T.eq(changed(was, functions(w)), "", "Daylight UI's functions after a draw")
        local after = saved()
        T.eq(after:gsub("%.[%w_]*workspace[^\n]*\n", ""), before:gsub("%.[%w_]*workspace[^\n]*\n", ""), "nothing saved but the page shown")
        T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    end)

    T.test("surface preview " .. what .. ": a redraw stays in its budget", function()
        local w = load()
        w:open(id, tab)
        w.ns.Workspace.Preview()
        local n = cost(function() w.ns.Workspace.Preview() end)
        print(("      %s: %d Lua instructions a redraw, budget %d"):format(what, n, budget))
        T.truthy(n <= budget, ("%s: %d Lua instructions a redraw, budget %d"):format(what, n, budget))
    end)
end

T.test("surface previews: an error in Daylight UI's drawing leaves its functions as they were", function()
    local P = require("plates_parity").load()
    P:open("plates", "General")
    local was = functions(P)
    local place = stub.nameplates.Plate.PlaceSpots
    stub.nameplates.Plate.PlaceSpots = function() error("a fault of the test") end
    P.ns.Workspace.Preview()
    stub.nameplates.Plate.PlaceSpots = place
    T.eq(changed(was, functions(P)), "", "nameplates")
    for i = #stub.errors, 1, -1 do stub.errors[i] = nil end

    local B = require("buffs_parity").load()
    B:open("buffs")
    was = functions(B)
    local flow = stub.buffs.Layout.Flow
    stub.buffs.Layout.Flow = function() error("a fault of the test") end
    B.ns.Workspace.Preview()
    stub.buffs.Layout.Flow = flow
    T.eq(changed(was, functions(B)), "", "buffs")
    for i = #stub.errors, 1, -1 do stub.errors[i] = nil end
end)

T.test("surface previews: one of Daylight UI's movers scaled with the page open, the preview takes its scale", function()
    local w = require("buffs_parity").load()
    w:open("buffs")
    local c = w.ns.WorkspaceBuffsPreview.Views().debuff.frame
    for _, k in ipairs({ 0.6, 1.4 }) do
        w.DUI.DB.General().frameScales = { ["buffs.debuff"] = k }
        w.DUI.Fire("MoverApplied", "buffs.debuff")
        stub.RunTimers()
        T.near(c:GetScale(), k, 1e-6, "at " .. k)
    end
end)
