local stub = require("stub")
local W = require("target_world")
local mob, load, retarget = W.mob, W.load, W.retarget

-- Every setting the Target adds (docs/tasks/p1-target.yaml new_settings), each changed alone
-- and read back from what the frame draws; each of its groups reset whole; the heal look open
-- on its page.

local function sameColor(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for i = 1, 3 do if math.abs(a[i] - b[i]) > 1e-4 then return false end end
    return true
end

-- The last paint of the target's rails: o is the rank rail's, o.nameRail the name rail's.
local function watch(ns)
    local last = {}
    local real = ns.Render.IdentityRailPaint
    ns.Render.IdentityRailPaint = function(rail, o)
        local f = ns.Player.Target.Frame() or {}
        if rail == f.rankRail then
            last.o = o
            o.nameRail = last.nameRail
        elseif rail == f.rail then
            last.nameRail = o
            if last.o then last.o.nameRail = o end
        end
        return real(rail, o)
    end
    return last
end

local function counts(ns)
    local out = {}
    for key, g in pairs(ns.PlayerAuras.For("target", "target").Set().debuff.__groups) do out[key] = g.max end
    return out
end

local function buffCounts(ns)
    local out = {}
    for key, g in pairs(ns.PlayerAuras.For("target", "target").Set().buff.__groups) do out[key] = g.max end
    return out
end

local NEW = { 0.11, 0.22, 0.33 }

-- What a player sees of the rank rail: its label's text and its border.
local function rail(ns) return ns.Player.Target.Frame().rankRail end
local function labelShown(o, ns) return o.name.on and (stub.Text(rail(ns).name) or "") ~= "" and rail(ns).frame:IsShown() end
local function crestShown(ns) local c = rail(ns).crest return rail(ns).frame:IsShown() and c and c:IsShown() or false end
local function borderShown(o) return o.housing.border.size > 0 and (o.housing.border.alpha or 1) > 0 end

-- Each new key: the unit it needs, the value set alone, and what a player then sees. A Normal
-- unit draws no rank rail (029-E C), so it has no rank setting.
local CASES = {}
for _, r in ipairs({ { "elite", "elite" }, { "rare", "rare" }, { "rareElite", "rareelite" }, { "boss", "worldboss" } }) do
    CASES[#CASES + 1] = { key = "rank." .. r[1] .. ".ink", class = r[2], value = NEW,
        live = function(o, ns) return labelShown(o, ns) and sameColor(o.name.ink, NEW) end }
    CASES[#CASES + 1] = { key = "rank." .. r[1] .. ".edge", class = r[2], value = NEW,
        live = function(o) return borderShown(o) and sameColor(o.housing.border.color, NEW) end }
end
local more = {
    { key = "rail.crest.on", class = "rare", value = false, live = function(_, ns) return not crestShown(ns) end },

    -- Rare's ink (#d6e0e9) differs from the default custom crest color (#e7c47c), so the switch
    -- shows on the drawn crest.

    { key = "rail.crest.source", class = "rare", value = "custom",
        live = function(_, ns)
            local c = { rail(ns).crest.fill:GetVertexColor() }
            return crestShown(ns) and sameColor(c, ns.Style.RANK_CREST.color) and not sameColor(c, ns.Style.RANKS.rare.ink)
        end },
    { key = "rail.crest.alpha", class = "rare", value = 0.4,
        live = function(_, ns) return crestShown(ns) and math.abs(select(4, rail(ns).crest.fill:GetVertexColor()) - 0.4) < 1e-6 end },
    { key = "rail.crest.size", class = "rare", value = 0, live = function(_, ns) return not crestShown(ns) end },
    { key = "rank.label.on", class = "elite", value = false,
        live = function(o, ns) return (stub.Text(rail(ns).name) or "") == "" and o.g.crest ~= nil end },
    { key = "rank.label.size", class = "elite", value = 14,
        live = function(o, ns) return math.abs(o.name.px - 14 * ns.Player.Target.Frame().px.k / 1.2) < 1e-6 end },
    { key = "rank.label.alpha", class = "elite", value = 0.5, live = function(o) return o.name.alpha == 0.5 end },
    { key = "rank.label.font", class = "elite", value = "Pinline600", live = function(o) return o.name.font == "Pinline600" end },
    { key = "rank.label.outline", class = "elite", value = "OUTLINE", live = function(o) return o.name.outline == "OUTLINE" end },
    { key = "rank.label.shadow", class = "elite", value = true, live = function(o) return o.name.shadow == true end },
    { key = "rail.border.source", class = "normal", value = "custom", rail = "name",
        live = function(o, ns) return sameColor(o.housing.border.color, ns.Player.Target.Store()["rail.border.color"]) end },
    { key = "rail.glow.source", class = "normal", value = "custom", rail = "name",
        live = function(o, ns) return sameColor(o.housing.glow.color, ns.Player.Target.Store()["rail.glow.color"]) end },
    { key = "nameLimitLen", class = "normal", value = 4, rail = "name",
        live = function(_, ns) return stub.Text(ns.Player.Target.Frame().rail.name) == "Dark" end },
    { key = "showAmount", class = "normal", value = true,
        live = function(_, ns) return ns.Player.Target.Frame().text.amount:IsShown() end },
    { key = "auras.maxOtherDebuffs", class = "normal", value = 2,
        live = function(_, ns) local n = counts(ns) return n.rest == 2 end },
    { key = "auras.debuffFilter", class = "normal", value = "mine",
        live = function(_, ns) local n = counts(ns) return n.mine == 5 and n.rest == 0 and n.cure == 0 end },
    { key = "auras.buffFilter", class = "normal", value = "purge",
        live = function(_, ns) local n = buffCounts(ns) return n.purge == 5 and (n.all or 0) == 0 end },
}
for _, c in ipairs(more) do CASES[#CASES + 1] = c end

T.test("target settings: each new setting changed alone reaches what the frame draws", function()
    local _, ns = load({ target = mob() })
    local inst = ns.Player.Target
    local last = watch(ns)
    local missed = {}
    local class
    for _, c in ipairs(CASES) do
        if c.class ~= class then
            retarget(mob({ classification = c.class }))
            class = c.class
        end
        T.truthy(inst.Set(c.key, c.value), c.key .. " stored")
        local o = c.rail == "name" and last.nameRail or last.o
        if not ((o or c.rail == nil and c.class == "normal") and c.live(o, ns)) then missed[#missed + 1] = c.key end
        inst.Reset(c.key)
    end
    T.eq(table.concat(missed, ", "), "", "settings whose change alone drew nothing")
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- The crest's rendered vertex color for each crest source, read from the texture: the rank's
-- ink, then a custom color, then the rank's ink again, at each rank.
T.test("target settings: the crest's drawn color follows each crest source at every rank", function()
    local bad = {}
    for _, r in ipairs({ { "elite", "elite" }, { "rare", "rare" }, { "rareElite", "rareelite" }, { "boss", "worldboss" } }) do
        local _, ns = load({ target = mob({ classification = r[2] }) })
        local inst = ns.Player.Target
        local function drawn(what, want)
            local c = rail(ns).crest
            if not crestShown(ns) then
                bad[#bad + 1] = r[1] .. ", " .. what .. ": no crest drawn"
                return
            end
            local got = { c.fill:GetVertexColor() }
            if not sameColor(got, want) then
                bad[#bad + 1] = ("%s, %s: crest drawn %.3f,%.3f,%.3f, want %.3f,%.3f,%.3f"):format(r[1], what, got[1], got[2],
                    got[3], want[1], want[2], want[3])
            end
        end
        local ink = inst.Store()["rank." .. r[1] .. ".ink"]
        drawn("rank source", ink)
        inst.Set("rail.crest.source", "custom")
        drawn("custom source, default color", inst.Store()["rail.crest.color"])
        inst.Set("rail.crest.color", NEW)
        drawn("custom source, a new color", NEW)
        inst.Set("rail.crest.source", "rank")
        drawn("rank source again", ink)
    end
    T.eq(table.concat(bad, "\n"), "")
end)

-- A value other than the default for a setting's spec.
local function other(spec, default)
    if spec == "switch" then return not default end
    if spec == "color" then return NEW end
    if type(spec) == "table" and spec.lo then return default == spec.lo and spec.hi or spec.lo end
    if type(spec) == "table" then
        for _, v in ipairs(spec) do if v ~= default then return v end end
    end
    return nil
end

T.test("target settings: each of the Target's own groups resets whole, and the frame draws the defaults again", function()
    local _, ns = load({ target = mob({ classification = "elite" }) })
    local inst = ns.Player.Target
    local t = ns.Player.Tables(ns.Player.UNITS.target)
    local last = watch(ns)
    local groups = {}
    for _, p in ipairs(ns.Player.UNITS.target.spec.props) do groups[p[2]] = true end
    local left = {}
    for group in pairs(groups) do
        local keys = {}
        for _, p in ipairs(ns.Player.UNITS.target.spec.props) do
            if p[2] == group then
                local v = other(t.settings[p[3]], t.defaults[p[3]])
                if v ~= nil and inst.Set(p[3], v) then keys[#keys + 1] = p[3] end
            end
        end
        T.truthy(#keys > 0, group .. " has settings")
        T.truthy(inst.ResetPart(group), group .. " resets")
        local st = ns.Layout.Peek("target")
        for _, key in ipairs(keys) do
            if rawget(st, key) ~= nil then left[#left + 1] = group .. ": " .. key end
        end
    end
    T.eq(table.concat(left, ", "), "", "values a group reset kept")
    T.truthy(sameColor(last.o.name.ink, ns.Style.RANKS.elite.ink), "the rank's label in its default ink")
    T.eq(last.o.name.px, 10 * ns.Player.Target.Frame().px.k / 1.2, "the rank's label at its default size")
    T.truthy(last.o.crest and sameColor(last.o.crest.color, ns.Style.RANKS.elite.ink), "the crest back on, in the rank's ink")
    local n = counts(ns)
    T.eq(n.rest, 3)
    T.eq(n.cure, 0, "no room left on the line")
end)

-- == The heal look on the mirrored body ==

T.test("target settings: Glow tip and Flow are open on the Target page as on the player's", function()
    local _, ns = load({ target = mob() })
    local function find(id)
        ns.Workspace.Open(id)
        local win = ns.Workspace.Window()
        for tab = 1, #T.sections(win) do
            ns.Workspace.SelectTab(tab)
            win = ns.Workspace.Window()
            for _, row in ipairs(win.page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    if type(c) == "table" and c.label and T.label(c) == "Incoming heal look" and not c.o.disabled() then
                        return c, true
                    end
                end
            end
        end
        for tab = 1, #T.sections(win) do
            ns.Workspace.SelectTab(tab)
            win = ns.Workspace.Window()
            for _, row in ipairs(win.page.rows) do
                for _, c in ipairs(row.controls or {}) do
                    if type(c) == "table" and c.label and T.label(c) == "Incoming heal look" then return c, false end
                end
            end
        end
    end
    local c, live = find("target")
    T.truthy(c, "the target's heal look control")
    T.truthy(live, "open on the mirrored body")
    ns.Workspace.Close()
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    local pc, plive = find("player")
    T.truthy(pc and plive, "the player's heal look stays selectable")
    ns.Workspace.Close()
end)
