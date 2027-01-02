local Check = require("release_check")
local MEANT = require("release_moves")

-- A player who updates from the last release finds every setting and frame as they left it, on both games. Only a value that
-- differs from its default is saved, so a changed default moves everyone who never touched it. tests/data/release_<game>.lua is what
-- that release gave (tests/release_snapshot.lua).

local HOW = "\nKeep the earlier value for a player who updates (Settings/Former.lua), or, when the change is wanted, "
    .. "list it with why in tests/helpers/release_moves.lua."

local used = {}
local function meant(game, name, to, new)
    for _, m in ipairs(MEANT) do
        if (m.game or game) == game and (m.new == true) == (new == true) and (new or m.to == to) then
            for _, pattern in ipairs(m.names) do
                if name:find(pattern) then
                    used[game .. pattern] = true
                    return true
                end
            end
        end
    end
    return false
end

-- A release before the rename (docs/DECISIONS.md D46) recorded its places under the old name. Each has to stand under the new one.
local function named(text) return (text:gsub("PinnoUI", "PenUltimateUI")) end

local function moved(game, was, now, out)
    for old, v in pairs(was) do
        local name = named(old)
        v = named(v)
        local is = now[name] or "gone"
        if is ~= v and not meant(game, name, is) then out[#out + 1] = ("  %s: %s -> %s"):format(name, v, is) end
    end
end

for _, game in ipairs({ "forever", "retail" }) do
    local version, players = Check.Release(game)
    for _, player in ipairs(Check.PLAYERS) do
        T.test(("release moves, %s: a player from %s, %s, finds nothing moved"):format(game, version, Check.WHO[player]), function()
            local was = players[player]
            local values, places = Check.Read(game, was.saved)
            local out = {}
            moved(game, was.values, values, out)
            moved(game, was.places, places, out)
            for name, v in pairs(values) do
                if was.values[name] == nil and v == "true" and not meant(game, name, v, true) then
                    out[#out + 1] = ("  %s: a new switch, on for a player who updates"):format(name)
                end
            end
            table.sort(out)
            T.eq(table.concat(out, "\n"), "", #out .. " changed since " .. version .. HOW)
        end)
    end
end

T.test("release moves: every change listed as meant is still one", function()
    local left = {}
    for _, m in ipairs(MEANT) do
        for _, pattern in ipairs(m.names) do
            local seen = m.game and used[m.game .. pattern] or not m.game and (used["forever" .. pattern] or used["retail" .. pattern])
            if not seen then left[#left + 1] = pattern end
        end
    end
    T.eq(table.concat(left, "\n"), "", "listed in tests/helpers/release_moves.lua, but nothing moved there")
end)
