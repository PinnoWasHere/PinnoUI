local A = require("all_settings")

-- Every row of Daylight UI's on PenUltimate UI's pages, changed through its control and put back (test_all_settings_save_a.lua and _b.lua, a
-- half of the pages each).

-- Rows that do not read back what they are set to here, by their English label.
local ELSEWHERE = {
    ["Copy look from"] = "a pick for the button beside it, saved nowhere",
    ["Enable damage meter"] = "PenUltimate UI's meter stands in once Daylight UI's is on",
    ["Micro menu size"] = "the game's own, in its Edit Mode layout",
    ["Minimap icon size"] = "the game's own, in its Edit Mode layout",
    ["Rotate as you turn"] = "a setting of the game's own",
    ["Track new quests automatically"] = "a setting of the game's own",
}

-- What is off as Daylight UI ships and rests a page's rows, by the page's id.
local SWITCHES = { ["UnitFrames.personal"] = { "UnitFrames", "personal.enabled" }, ["UnitFrames.partyTarget"] = { "UnitFrames", "partyTarget.enabled" },
    ["InfoPanel.xp"] = { "InfoPanel", "rep.enabled" } }

-- The game's chat colors, kept as it keeps them.
local function chatColors()
    ChatTypeInfo = setmetatable({}, { __index = function(t, kind)
        t[kind] = { r = 1, g = 1, b = 1 }
        return t[kind]
    end })
    ChangeChatColor = function(kind, r, g, b) ChatTypeInfo[kind] = { r = r, g = g, b = b } end
end

-- Another value for a row that reads info, as its control takes it, or nil for a row with no choice left.
local function other(info)
    local v = info.value
    if info.type == "toggle" then return v ~= true end
    if info.type == "color" then return { v and v[1] == 0.25 and 0.5 or 0.25, 0.5, 0.75 } end
    if info.type == "slider" then return (v == info.min and info.max or info.min) * (info.unit == "%" and 100 or 1) end
    for _, c in ipairs(info.choices or {}) do
        if c.key ~= v then return c.key end
    end
end

local function same(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-4 end
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    return same(a[1], b[1]) and same(a[2], b[2]) and same(a[3], b[3])
end

return function(part)
    local ids = {}
    for id in pairs(A.HOME) do ids[#ids + 1] = id end
    table.sort(ids)
    for i = part, #ids, 3 do
        local id, at = ids[i], A.HOME[ids[i]]
        T.test("all settings: " .. id .. ": each row the player can change now saves the change, and its undo takes it back", function()
            local info0, change0 = ChatTypeInfo, ChangeChatColor
            chatColors()
            local ns, DUI = A.load()
            if SWITCHES[id] then T.truthy(DUI:Set(SWITCHES[id][1], SWITCHES[id][2], true)) end
            local R = ns.Daylight.Rows
            local _, controls = A.built(ns, at, id)
            local lacks, n = {}, 0
            for _, card in ipairs(R.Cards(id)) do
                for _, row in ipairs(card.rows) do
                    local c, info = controls[row.item], R.Read(row)
                    if c and ns.WorkspaceTheirs.KINDS[row.item.type] and c.o.set and info and not c.o.hidden() and not c.o.disabled()
                        and not ELSEWHERE[row.item.label] then
                        local v = other(info)
                        local was = c.o.get()
                        local undo = c.o.keep and c.o.keep()
                        if v ~= nil then
                            n = n + 1
                            c.o.set(v)
                            if not same(c.o.get(), v) then lacks[#lacks + 1] = ("%s / %s: %s, not %s"):format(card.name, info.label, tostring(c.o.get()), tostring(v)) end
                            if undo then undo.undo() else c.o.set(was) end
                            if not same(c.o.get(), was) then lacks[#lacks + 1] = ("%s / %s: not put back"):format(card.name, info.label) end
                        end
                    end
                end
            end
            ChatTypeInfo, ChangeChatColor = info0, change0
            T.eq(table.concat(lacks, "\n"), "")
            print(("  %s: %d rows changed"):format(id, n))
        end)
    end
end
