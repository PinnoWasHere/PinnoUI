-- The identity rail's profile cases, shared by test_player_rail_profiles.lua and
-- test_player_rail_amount.lua: the fixture, the saved profiles, their layout recorded on commit
-- a0eca4d, and the span and collision helpers. require("rail_profiles") returns them.

local stub = require("stub")

local function player(o)
    o = o or {}
    return { name = o.name or "Pinno", class = "DRUID", isPlayer = true, health = o.health or 2624,
        maxHealth = o.maxHealth or 3200, pct = o.pct or 82, mana = 500, maxMana = 500, powerType = 0,
        powerToken = "MANA", guid = "Player-1-0000TEST", level = 60 }
end

local function load(o)
    o = o or {}
    local _, ns = stub.LoadPlugin({ module = true, before = function()
        stub.SetUnits({ player = player(o.unit) })
        stub.SetScreen(5120, 1440, o.scale or 0.64)
    end })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()

    -- The client reads a formatted text back as its string; the fake game keeps the format.

    local f = ns.Player.Frame()
    f.text.amount.GetText = function(self) return stub.Text(self) end
    return ns, ns.Player, f
end

-- Sparse profiles as players saved them before the rail. owner is the owner's own.
local PROFILES = {
    sparse = {},
    name = { showName = true },
    label = { showClassLabel = true },
    left = { ["amount.align"] = "LEFT" },
    right = { ["amount.align"] = "RIGHT" },
    offset = { ["amount.x"] = 12, ["amount.y"] = 3 },
    leftOffset = { ["amount.align"] = "LEFT", ["amount.x"] = -4 },
    colors = { showName = true, ["name.x"] = 5, ["name.source"] = "custom", ["amount.source"] = "class" },
    labelName = { showName = true, showClassLabel = true },
    reviewLabel = { showName = false, showClassLabel = true, ["amount.align"] = "LEFT", ["classLabel.x"] = 80 },
    level = { showLevel = true },
    -- Under the row the level's right edge stops at the frame's left (the row's level bound), so this
    -- profile's x 6 draws at 0.
    levelOffset = { showLevel = true, ["level.x"] = 6, ["level.y"] = -3, ["level.size"] = 14 },
    nameRight = { showName = true, ["name.align"] = "RIGHT", ["amount.align"] = "LEFT" },
    narrow = { w = 175, showName = true },
    labelFar = { showClassLabel = true, ["classLabel.x"] = 90 },
    owner = { architecture = "v2", w = 290, h = 33.33, showName = true, showClassLabel = false,
        ["amount.align"] = "LEFT", ["amount.x"] = -21, ["amount.y"] = -28 },
    bigOffset = { ["amount.align"] = "RIGHT", ["amount.x"] = -200, ["amount.y"] = 10 },
    wide = { w = 368 },
    wideRight = { w = 368, ["amount.align"] = "RIGHT" },
    minimum = { w = 40 },
}
local SCALES = { 0.5333, 0.64, 1 }

-- Each text's box (x, alignment, top, size), whether it shows and its anchor, the level text's
-- visibility and anchor, and the head room, recorded on commit a0eca4d with the same profiles
-- at UI scales 0.5333, 0.64 and 1 (5120 x 1440). The level's anchor is the merged tree's: its
-- baseline sits on the row's foot (docs/tasks/p1-player-assembly.yaml). levelOffset's level
-- draws its positive X as set, over the row's strips (D14).
local A0 = {
    ["0.5333|bigOffset"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=79/RIGHT/-25.333/9.166/true/79.005/25.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=false/-2/-31.669 head=26",
    ["0.5333|colors"] = "name=13/LEFT/-20.666/15.832/true/13.001/20.667 amount=279/RIGHT/-15.333/9.166/true/279.017/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|label"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=279/RIGHT/-15.333/9.166/true/279.017/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=50/LEFT/-16/8.749/true/50.003/16.001 level=false/-2/-31.669 head=21",
    ["0.5333|labelFar"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=279/RIGHT/-15.333/9.166/true/279.017/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=140/LEFT/-16/8.749/true/140.009/16.001 level=false/-2/-31.669 head=21",
    ["0.5333|labelName"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=279/RIGHT/-15.333/9.166/true/279.017/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=50/LEFT/-16/8.749/true/50.003/16.001 level=false/-2/-31.669 head=21",
    ["0.5333|left"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=28/LEFT/-15.333/9.166/true/28.002/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|leftOffset"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=24/LEFT/-15.333/9.166/true/24.002/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|level"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=279/RIGHT/-15.333/9.166/true/279.017/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=true/-2/-31.669 head=21",
    ["0.5333|levelOffset"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=279/RIGHT/-15.333/9.166/true/279.017/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=true/4/-30.803 head=21",
    ["0.5333|minimum"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=12/RIGHT/-15.333/9.166/true/12.001/15.334 percent=30/RIGHT/4.001/17.499/true/30.002/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|name"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=279/RIGHT/-15.333/9.166/true/279.017/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|nameRight"] = "name=299/RIGHT/-20.666/15.832/true/299.019/20.667 amount=28/LEFT/-15.333/9.166/true/28.002/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|narrow"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=147/RIGHT/-15.333/9.166/true/147.009/15.334 percent=165/RIGHT/4.001/17.499/true/165.01/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|offset"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=291/RIGHT/-18.333/9.166/true/291.018/18.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|owner"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=7/LEFT/12.667/9.166/true/7/-12.668 percent=280/RIGHT/8.001/17.499/true/280.018/-8.001 classLabel=none/false level=false/-2/-40.67 head=21",
    ["0.5333|reviewLabel"] = "name=8/LEFT/-20.666/15.832/false/8.001/20.667 amount=28/LEFT/-15.333/9.166/true/28.002/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=130/LEFT/-16/8.749/false/130.008/16.001 level=false/-2/-31.669 head=16",
    ["0.5333|right"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=279/RIGHT/-15.333/9.166/true/279.017/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|sparse"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=279/RIGHT/-15.333/9.166/true/279.017/15.334 percent=297/RIGHT/4.001/17.499/true/297.019/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|wide"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=340/RIGHT/-15.333/9.166/true/340.021/15.334 percent=358/RIGHT/4.001/17.499/true/358.022/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.5333|wideRight"] = "name=8/LEFT/-20.666/15.832/true/8.001/20.667 amount=340/RIGHT/-15.333/9.166/true/340.021/15.334 percent=358/RIGHT/4.001/17.499/true/358.022/-4.001 classLabel=none/false level=false/-2/-31.669 head=21",
    ["0.64|bigOffset"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=94/RIGHT/-30.8/11/true/78.333/25.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=31",
    ["0.64|colors"] = "name=16/LEFT/-25.2/19/true/13.333/21 amount=334/RIGHT/-18.8/11/true/278.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|label"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=334/RIGHT/-18.8/11/true/278.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=60/LEFT/-19.4/10.5/true/50/16.167 level=false/-1.667/-31.833 head=26",
    ["0.64|labelFar"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=334/RIGHT/-18.8/11/true/278.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=168/LEFT/-19.4/10.5/true/140/16.167 level=false/-1.667/-31.833 head=26",
    ["0.64|labelName"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=334/RIGHT/-18.8/11/true/278.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=60/LEFT/-19.4/10.5/true/50/16.167 level=false/-1.667/-31.833 head=26",
    ["0.64|left"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=34/LEFT/-18.8/11/true/28.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|leftOffset"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=29/LEFT/-18.8/11/true/24.167/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|level"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=334/RIGHT/-18.8/11/true/278.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=true/-1.667/-31.833 head=26",
    ["0.64|levelOffset"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=334/RIGHT/-18.8/11/true/278.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=true/4.167/-31.3 head=26",
    ["0.64|minimum"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=14/RIGHT/-18.8/11/true/11.667/15.667 percent=36/RIGHT/5.2/21/true/30/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|name"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=334/RIGHT/-18.8/11/true/278.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|nameRight"] = "name=358/RIGHT/-25.2/19/true/298.333/21 amount=34/LEFT/-18.8/11/true/28.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|narrow"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=176/RIGHT/-18.8/11/true/146.667/15.667 percent=198/RIGHT/5.2/21/true/165/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|offset"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=348/RIGHT/-22.8/11/true/290/19 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|owner"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=9/LEFT/15.2/11/true/7.5/-12.667 percent=336/RIGHT/10.2/21/true/280/-8.5 classLabel=none/false level=false/-1.667/-40.167 head=26",
    ["0.64|reviewLabel"] = "name=10/LEFT/-25.2/19/false/8.333/21 amount=34/LEFT/-18.8/11/true/28.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=156/LEFT/-19.4/10.5/false/130/16.167 level=false/-1.667/-31.833 head=20",
    ["0.64|right"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=334/RIGHT/-18.8/11/true/278.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|sparse"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=334/RIGHT/-18.8/11/true/278.333/15.667 percent=356/RIGHT/5.2/21/true/296.667/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|wide"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=408/RIGHT/-18.8/11/true/340/15.667 percent=430/RIGHT/5.2/21/true/358.333/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["0.64|wideRight"] = "name=10/LEFT/-25.2/19/true/8.333/21 amount=408/RIGHT/-18.8/11/true/340/15.667 percent=430/RIGHT/5.2/21/true/358.333/-4.333 classLabel=none/false level=false/-1.667/-31.833 head=26",
    ["1|bigOffset"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=147/RIGHT/-48.75/17.188/true/78.4/26 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=49",
    ["1|colors"] = "name=25/LEFT/-39.75/29.688/true/13.333/21.2 amount=522/RIGHT/-29.75/17.188/true/278.4/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|label"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=522/RIGHT/-29.75/17.188/true/278.4/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=94.625/LEFT/-31.125/16.406/true/50.467/16.6 level=false/-1.6/-32.133 head=40",
    ["1|labelFar"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=522/RIGHT/-29.75/17.188/true/278.4/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=263.625/LEFT/-31.125/16.406/true/140.6/16.6 level=false/-1.6/-32.133 head=40",
    ["1|labelName"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=522/RIGHT/-29.75/17.188/true/278.4/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=94.625/LEFT/-31.125/16.406/true/50.467/16.6 level=false/-1.6/-32.133 head=40",
    ["1|left"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=53/LEFT/-29.75/17.188/true/28.267/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|leftOffset"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=46/LEFT/-29.75/17.188/true/24.533/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|level"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=522/RIGHT/-29.75/17.188/true/278.4/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=true/-1.6/-32.133 head=40",
    ["1|levelOffset"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=522/RIGHT/-29.75/17.188/true/278.4/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=true/4.267/-31.467 head=40",
    ["1|minimum"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=22/RIGHT/-29.75/17.188/true/11.733/15.867 percent=56/RIGHT/7.75/32.813/true/29.867/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|name"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=522/RIGHT/-29.75/17.188/true/278.4/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|nameRight"] = "name=559/RIGHT/-39.75/29.688/true/298.133/21.2 amount=53/LEFT/-29.75/17.188/true/28.267/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|narrow"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=275/RIGHT/-29.75/17.188/true/146.667/15.867 percent=309/RIGHT/7.75/32.813/true/164.8/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|offset"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=545/RIGHT/-35.75/17.188/true/290.667/19.067 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|owner"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=14/LEFT/22.25/17.188/true/7.467/-11.867 percent=525/RIGHT/15.75/32.813/true/280/-8.4 classLabel=none/false level=false/-1.6/-40.133 head=40",
    ["1|reviewLabel"] = "name=16/LEFT/-39.75/29.688/false/8.533/21.2 amount=53/LEFT/-29.75/17.188/true/28.267/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=244/LEFT/-31.125/16.406/false/130.133/16.6 level=false/-1.6/-32.133 head=32",
    ["1|right"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=522/RIGHT/-29.75/17.188/true/278.4/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|sparse"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=522/RIGHT/-29.75/17.188/true/278.4/15.867 percent=556/RIGHT/7.75/32.813/true/296.533/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|wide"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=637/RIGHT/-29.75/17.188/true/339.733/15.867 percent=671/RIGHT/7.75/32.813/true/357.867/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
    ["1|wideRight"] = "name=16/LEFT/-39.75/29.688/true/8.533/21.2 amount=637/RIGHT/-29.75/17.188/true/339.733/15.867 percent=671/RIGHT/7.75/32.813/true/357.867/-4.133 classLabel=none/false level=false/-1.6/-32.133 head=40",
}

local function r3(v)
    v = stub.Plain(v)
    return math.floor(v * 1000 + 0.5) / 1000
end

local function geometry(f)
    local parts = {}
    for _, t in ipairs({ "name", "amount", "percent", "classLabel" }) do
        local b, fs = f.boxes[t], f.text[t]
        local _, _, _, x, y = fs:GetPoint(1)
        if b then
            parts[#parts + 1] = ("%s=%s/%s/%s/%s/%s/%s/%s"):format(t, r3(b.x), b.align, r3(b.top), r3(b.px),
                tostring(fs:IsShown()), r3(x or 0), r3(y or 0))
        else
            parts[#parts + 1] = t .. "=none/" .. tostring(fs:IsShown())
        end
    end
    local _, _, _, lx, ly = f.level:GetPoint(1)
    parts[#parts + 1] = ("level=%s/%s/%s"):format(tostring(f.level:IsShown()), r3(lx or 0), r3(ly or 0))
    parts[#parts + 1] = "head=" .. r3(f.px.head)
    return table.concat(parts, " ")
end

local function apply(P, profile)
    local keys = {}
    for k in pairs(profile) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do T.truthy(P.Set(k, profile[k]), "sets " .. k) end
end

-- The box fields of text t in an A0 record: x, alignment, top and size.
local function a0Box(rec, t)
    return rec:match(" ?" .. t .. "=([^/]+/[^/]+/[^/]+/[^/]+)/")
end

local function box(f, t)
    local b = f.boxes[t]
    return ("%s/%s/%s/%s"):format(r3(b.x), b.align, r3(b.top), r3(b.px))
end

-- A text's drawn span { l, r, t, b } in px from the body's top left, measured as the client
-- would; nil when hidden.
local function span(ns, P, f, t)
    local fs, b = f.text[t], f.boxes[t]
    if not (b and fs:IsShown()) then return nil end
    local st = P.Settings()
    local s = stub.Plain(stub.Text(fs))
    local w = ns.Render.TextWidth(f.measure, st[t .. ".font"], b.px, st[t .. ".outline"], s) or 0
    local l = b.align == "RIGHT" and b.x - w or b.align == "CENTER" and b.x - w / 2 or b.x
    l = l + (b.shift or 0)
    return { l = l, r = l + w, t = b.top, b = b.top + b.px, what = t }
end

local function railSpan(f)
    local r = f.railBox
    return r and { l = r.l, r = r.r, t = r.t, b = r.b, what = "rail" } or nil
end

local function overlaps(a, b)
    return a.l < b.r and b.l < a.r and a.t < b.b and b.t < a.b
end

-- Every pair of the rail and the texts against it that overlaps, as "a/b".
local function collisions(ns, P, f)
    local rail, out = railSpan(f), {}
    if not rail then return "" end
    for _, t in ipairs({ "name", "amount", "percent", "classLabel" }) do
        local s = span(ns, P, f, t)
        if s and overlaps(s, rail) then out[#out + 1] = t .. "/rail" end
    end
    return table.concat(out, ", ")
end

local function stored(profile)
    return profile["amount.align"] ~= nil or profile["amount.x"] ~= nil or profile["amount.y"] ~= nil
end

return { player = player, load = load, PROFILES = PROFILES, SCALES = SCALES, A0 = A0, r3 = r3,
    geometry = geometry, apply = apply, a0Box = a0Box, box = box, span = span, railSpan = railSpan,
    overlaps = overlaps, collisions = collisions, stored = stored }
