local stub = require("stub")
local secretUses = require("secret_uses")
local S = require("secret_scan")

-- A secret name or level on every path that touches it (docs/tasks/p1-player-rail.yaml,
-- corrections of review round one): the floating name, the rail, the class label's collision
-- code and the level text. The fake secret cannot trap a truth test, so the paths' source is
-- scanned too, with negative controls.

local function player(o)
    o = o or {}
    return { name = o.name or "Pinno", class = "DRUID", isPlayer = true, health = 2624, maxHealth = 3200, pct = 82,
        mana = 500, maxMana = 500, powerType = 0, powerToken = "MANA", guid = "Player-1-0000TEST", level = o.level or 60 }
end

local function load(o)
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o) })
        stub.SetScreen(5120, 1440, 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    return ns, ns.Player, ns.Player.Frame()
end

-- == The event path ==

T.test("rail secret: a secret name goes whole to the floating name and the rail on every event, any profile", function()
    for _, profile in ipairs({
        {},
        { showName = true },
        { showName = true, nameLimitLen = 4 },
        { showClassLabel = true },
        { showName = true, showClassLabel = true, ["amount.align"] = "RIGHT" },
        { ["rail.on"] = false, showClassLabel = true },
    }) do
        local ns, P, f = load()
        for k, v in pairs(profile) do T.truthy(P.Set(k, v), k) end
        stub.units.player.name = stub.Secret("Pinnochiothesecret")
        stub.units.player.level = stub.Secret(61)
        local events = { { "UNIT_NAME_UPDATE", "player" }, { "UNIT_LEVEL", "player" }, { "PLAYER_LEVEL_UP", 61 },
            { "UNIT_HEALTH", "player" }, { "UNIT_MAXHEALTH", "player" }, { "PLAYER_ENTERING_WORLD" } }
        for _, e in ipairs(events) do
            local ok, err = pcall(stub.FireEvent, e[1], e[2])
            T.truthy(ok, e[1] .. ": " .. tostring(err))
        end
        T.truthy(P.Set("w", 300), "a layout with the secret standing")
        P.Refresh()
        local shown = f.text.name.__text
        T.truthy(issecretvalue(shown), "the floating name holds the secret")
        T.eq(stub.Plain(shown), "Pinnochiothesecret", "whole, never cut")
        if f.rail.frame:IsShown() then
            T.truthy(issecretvalue(f.rail.name.__text), "the rail's name holds it")
            T.eq(stub.Plain(f.rail.name.__text), "Pinnochiothesecret")
            T.eq(stub.Plain(stub.Text(f.rail.level)), "61", "the secret level written whole")
        end
        T.eq(table.concat(stub.errors, "\n"), "", "nothing compared, measured or joined")
        ns.Workspace.Close()
    end
end)

T.test("rail secret: the name and level change back and forth between plain and secret", function()
    local ns, P, f = load()
    T.truthy(P.Set("showName", true))
    for _, v in ipairs({ stub.Secret("Hidden"), "Plainname", stub.Secret("Hidden"), "Other" }) do
        stub.units.player.name = v
        stub.units.player.level = issecretvalue(v) and stub.Secret(60) or 60
        stub.FireEvent("UNIT_NAME_UPDATE", "player")
        stub.FireEvent("UNIT_LEVEL", "player")
        T.eq(stub.Plain(f.rail.name.__text), stub.Plain(v), "the rail follows")
        T.eq(stub.Plain(f.text.name.__text), stub.Plain(v), "the floating name follows")
    end
    T.eq(table.concat(stub.errors, "\n"), "")
end)

-- == The source ==

-- The four paths are secret_scan.lua's "rail" group, scanned with the calls whose results are
-- game values (Player.Cut hands a secret back whole).

local function problems(src)
    local names = { "name", "level", "cls" }
    for _, n in ipairs(S.SOURCES) do names[#names + 1] = n end
    return secretUses(src, names)
end

T.test("rail secret: the name, rail, class label and level paths test a secret before any truth test or arithmetic", function()
    T.eq(table.concat(S.run("rail"), "\n"), "", "every maybe-secret name and level tested first or handed on whole")
end)

T.test("rail secret: the scan reports the forms that truth-test a secret name (negative controls)", function()
    local UNSAFE = {

        -- I.Name as reviewed in round one (Player.lua 3312 at e16c639).

        [[    function I.Name()
        local name = game("UnitName", U)
        local limit = st.nameLimitLen
        f.text.name:SetText((limit and limit > 0 and Player.Cut(name, limit) or name) or "")
    end]],
        "local name = game(\"UnitName\", U)\nif name then fs:SetText(name) end",
        "local name = game(\"UnitName\", U)\nfs:SetText(name or \"\")",
        "local name = game(\"UnitName\", U)\nif name == \"\" then return end",
        "local level = game(\"UnitLevel\", U)\nif level < 1 then fs:SetText(\"??\") end",
        "local s = game(\"UnitName\", U) or \"\"",
        "local w = #name",
    }
    local SAFE = {
        "local name = game(\"UnitName\", U)\nif secret(name) then fs:SetText(name) else fs:SetText(name == \"\" and \"?\" or name) end",
        "local level = game(\"UnitLevel\", U)\nif secret(level) or level >= 1 then fs:SetFormattedText(\"%d\", level) end",
        "fs:SetText(name)",
    }
    local missed, wrong = {}, {}
    for _, src in ipairs(UNSAFE) do
        if #problems(src) == 0 then missed[#missed + 1] = (src:gsub("\n", " / ")) end
    end
    for _, src in ipairs(SAFE) do
        local bad = problems(src)
        if #bad > 0 then wrong[#wrong + 1] = (src:gsub("\n", " / ")) .. " -> " .. table.concat(bad, "; ") end
    end
    T.eq(table.concat(missed, "\n"), "", "unsafe forms the scan missed")
    T.eq(table.concat(wrong, "\n"), "", "safe forms the scan reported")
end)
