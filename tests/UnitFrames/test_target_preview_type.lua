local stub = require("stub")

-- The Target type picker of the preview column (docs/tasks/target-preview-type.yaml; D15, D28): what it offers on each
-- page, that it fits, and that nothing of it is kept. What it draws is test_parity_target_units'.

local function load(o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = { name = "Pinno", class = o.class or "WARRIOR", isPlayer = true, health = 620, maxHealth = 1000,
            pct = 62, mana = 30, maxMana = 100, powerType = 1, powerToken = "RAGE", guid = "Player-1-0000TEST", level = 60 } })
        stub.SetScreen(unpack(o.screen or { 5120, 1440, 0.64 }))
    end })
    for _, id in ipairs({ "player", "target", "focus", "targettarget" }) do
        ns.mod.db[id] = ns.mod.db[id] or {}
        ns.mod.db[id].enabled = true
    end
    ns.Player.Apply()
    ns.Player.Target.Apply()
    return DUI, ns
end

local function dump(v)
    if type(v) ~= "table" then return tostring(v) end
    local out = {}
    for k, x in next, v do out[#out + 1] = tostring(k) .. "=" .. dump(x) end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end

-- The card's inputs in sight, in order, as one string.
local function inputs(ns)
    local b, out = ns.Workspace.Window().inputs, {}
    for _, name in ipairs({ "type", "class", "reaction", "rank" }) do
        if b[name].frame:IsShown() then
            out[#out + 1] = name
            T.truthy(b[name .. "Label"]:IsShown(), name .. " has its label")
        end
    end
    return table.concat(out, " ")
end

local function open(ns, id, tab)
    ns.Workspace.Open(id)
    if tab then ns.Workspace.SelectTab(tab) end
    return ns.Workspace.Window().inputs, ns.Workspace.PreviewOf()
end

T.test("target type: the Target starts as an NPC with a reaction and a rank; a player has a class", function()
    local _, ns = load()
    local b = open(ns, "target")
    T.eq(inputs(ns), "type reaction rank")
    T.eq(b.reaction.value:GetText() .. ", " .. b.rank.value:GetText(), "Hostile, Elite")
    ns.Controls.Set(b.type, "player")
    T.eq(inputs(ns), "type class")
    ns.Workspace.SelectTab(7)
    T.eq(inputs(ns), "type class", "the pick holds on the Combo points section")
    open(ns, "portraits", 3)
    T.eq(inputs(ns), "type class", "and on the Portraits page's Target")
    ns.Controls.Set(b.type, "npc")
    T.eq(inputs(ns), "type reaction rank")
    open(ns, "player")
    T.eq(inputs(ns), "class", "the Player page has no type")
end)

-- A dropdown draws a choice's third value as a texture behind its name, and the game shows a file it lacks in solid green.
T.test("target type: no input of the card has a texture behind its choice", function()
    local _, ns = load()
    for _, list in ipairs({ ns.WorkspacePreview.TYPES, ns.WorkspacePreview.REACTIONS, ns.WorkspacePreview.RANKS }) do
        for _, ch in ipairs(list) do T.isnil(ch[3], ch[2]) end
    end
end)

T.test("target type: Focus and Target of target start as a player and take an NPC of each reaction", function()
    local _, ns = load()
    for _, id in ipairs({ "focus", "targettarget" }) do
        local b, pv = open(ns, id)
        local I = pv.instance()
        T.eq(inputs(ns), "type class", id)
        T.truthy(I.IsPlayer(), id .. " is a player")
        T.eq(select(3, I.Resource()), 0, id .. "'s sample has its own mana, whatever the player's class")
        ns.Controls.Set(b.type, "npc")
        T.eq(inputs(ns), "type reaction", id)
        for _, r in ipairs({ { "hostile", "reaction:HOSTILE" }, { "neutral", "reaction:NEUTRAL" }, { "friendly", "reaction:FRIENDLY" },
            { "tapped", "tapped" } }) do
            ns.Controls.Set(b.reaction, r[1])
            T.eq(I.PairKey(), r[2], id)
        end
        ns.Workspace.Close()
    end
end)

T.test("target type: the picks reach no store and end with the window", function()
    local _, ns = load()
    local b, pv = open(ns, "target")
    local before = dump(ns.mod.db)
    ns.Controls.Set(b.reaction, "neutral")
    ns.Controls.Set(b.rank, "worldboss")
    ns.Controls.Set(b.type, "player")
    ns.Controls.Set(b.class, "ROGUE")
    T.eq(pv.instance().PairKey(), "class:ROGUE")
    T.eq(dump(ns.mod.db), before, "nothing stored")
    ns.Workspace.Close()
    b = open(ns, "target")
    T.eq(inputs(ns), "type reaction rank")
    T.eq(b.reaction.value:GetText() .. ", " .. b.rank.value:GetText(), "Hostile, Elite")
    T.eq(pv.instance().PairKey() .. ", " .. pv.instance().Rank(), "reaction:HOSTILE, elite", "the preview starts over with them")
end)

T.test("target type: the column fits the smallest window at every UI scale, no input over another", function()
    for _, sc in ipairs({ { 5120, 1440, 0.64 }, { 5120, 1440, 0.5333 }, { 1920, 1080, 1 } }) do
        local _, ns = load({ screen = sc })
        local WPv, Px = ns.WorkspacePreview, ns.Layout.Px
        local b, pv = open(ns, "target")
        local win = ns.Workspace.Window()
        local s = ns.Layout.Scale(win.p.frame)
        local _, least = ns.Workspace.Required({ w = 1, h = 1 }, s)
        local room = least - Px(ns.Workspace.FRAME.title, s) - Px(ns.Workspace.FRAME.footer, s)
        local need = WPv.ColumnPx(s, Px(WPv.COLUMN.world, s), pv)
        T.truthy(need <= room, ("scale %s: %d of %d"):format(sc[3], need, room))
        T.eq(win.columnH, need, "the column is as tall as it says")
        local u = ns.Geometry.Px(win.column, 1)
        local function left(c) return select(4, c.frame:GetPoint(1)) / u end
        T.truthy(left(b.reaction) + b.reaction.frame:GetWidth() / u < left(b.rank), "Reaction ends before Rank")
        local bottom = Px(ns.Style.KIT.control, s) - select(5, b.rank.frame:GetPoint(1)) / u
        T.truthy(bottom <= need - Px(WPv.COLUMN.padY, s), "the card holds its row")
        local title = ns.Geometry.Px(b.heading.frame, 1)
        T.truthy(select(4, b.heading.heading:GetPoint(1)) / title + b.heading.heading:GetStringWidth() / title
            < select(4, b.typeLabel:GetPoint(1)) / title, "the card's title ends before Target type")
        T.falsy(b.rank.cut or b.reaction.cut, "their values are whole")
        ns.Controls.Set(b.rank, "rareelite")
        T.falsy(b.rank.cut, "Rare elite too")
    end
end)
