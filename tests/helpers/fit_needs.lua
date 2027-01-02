local F = require("fit_world")

-- Every internal PenUltimate UI's look needs (Daylight.Fit.PARTS), one at a time, gone and of another shape, on Daylight UI 3.6.0. The table is the
-- adapter's own. run(shard, of) takes every of-th need.

local N = {}

local KINDS = { "fn", "number", "string", "table" }

-- Every need once: { at, path, key, kind, broken = { part = "off" or "some" } }. The Character window's namespace is the core's DUI.Char, so
-- a need is told by its table.
local function needs(DUI, Fit)
    local list, byKey = {}, {}
    for _, p in ipairs(Fit.PARTS) do
        for _, set in ipairs({ { p.core, nil, "off" }, { p.own, p.at, "off" }, { p.at and p.pages, p.at, "some" } }) do
            for _, need in ipairs(set[1] or {}) do
                for _, kind in ipairs(KINDS) do
                    for key in (need[kind] or ""):gmatch("%S+") do
                        local name = tostring(F.at(F.root(DUI, set[2]), need[1])) .. key
                        local n = byKey[name]
                        if not n then
                            n = { name = (set[2] or "") .. ":" .. need[1] .. "." .. key, at = set[2], path = need[1], key = key, kind = kind, broken = {} }
                            byKey[name], list[#list + 1] = n, n
                        end
                        n.broken[p[1]] = set[3]
                    end
                end
            end
        end
    end
    for _, n in ipairs(list) do
        for _, p in ipairs(Fit.PARTS) do if p.after and n.broken[p.after] == "off" then n.broken[p[1]] = "off" end end
    end
    return list
end

-- Whether a part's look is drawn, for the parts that have one answer.
local DRAWN = {
    character = function(ns) return next(ns.Windows.Hooks()) ~= nil end,
    quests = function(ns) return ns.Windows.QuestHooks().qbox ~= nil end,
    boxes = function(ns) return ns.Shells.State() == "on" end,
    buttons = function(ns, o) return ns.WindowButtons.On(o.button) end,
    controls = function(ns, o) return ns.WindowControls.On(o.check) end,
    insides = function(ns) return ns.WindowInsides.On() end,
    tooltips = function(ns) return ns.Tooltips.State() == "on" end,
    ["banner.level"] = function(ns) return ns.Banners.State("level") == "on" end,
    ["banner.zone"] = function(ns) return ns.Banners.State("zone") == "on" end,
    ["banner.quest"] = function(ns) return ns.Banners.State("quest") == "on" end,
}

-- One load with need n as shape for PenUltimate UI; what is wrong with it, or nil.
local function try(n, shape)
    local DUI, ns = F.load({ change = function(DUI) F.hide(F.at(F.root(DUI, n.at), n.path), n.key, shape) end })
    local ok, o = xpcall(F.play, debug.traceback, DUI, ns)
    if not ok then return "raised in play: " .. o end
    if F.errors() ~= "" then return "errors: " .. F.errors() end
    if ns.Windows.State() ~= "on" then return "the windows are off" end
    local parts, lines = F.parts(ns), F.said()
    for id, is in pairs(parts) do
        local want = n.broken[id]
        want = (id == "slots" or want == "off") and "false" or want == "some" and "some" or "true"
        if tostring(is) ~= want then return id .. " is " .. tostring(is) .. ", not " .. want end
        local _, times = table.concat(lines, "\n"):gsub("[:,d] " .. (want == "some" and "some of " or "") .. ns.Daylight.Fit.Words(id) .. "%f[,. ]", "")
        if times ~= (want == "true" and 0 or 1) then return "chat names " .. id .. " " .. times .. " times: " .. table.concat(lines, " | ") end
        if DRAWN[id] and DRAWN[id](ns, o) ~= (is ~= false) then return id .. " drawn: " .. tostring(DRAWN[id](ns, o)) end
    end
    return nil
end

function N.run(shard, of)
    T.test("fit: each internal gone or changed costs its own parts alone, with one line in chat, " .. shard .. " of " .. of, function()
        local DUI, ns = F.load()
        local list, wrong = needs(DUI, ns.Daylight.Fit), {}
        T.truthy(#list > 120, "the table: " .. #list)
        for i = shard, #list, of do
            local n = list[i]
            for _, shape in ipairs({ { nil, "gone" }, { n.kind == "table" and "words" or {}, "changed" } }) do
                local why = try(n, shape[1])
                if why then wrong[#wrong + 1] = n.name .. " " .. shape[2] .. ": " .. why end
            end
        end
        T.eq(table.concat(wrong, "\n"), "", #wrong .. " wrong")
    end)
end

return N
