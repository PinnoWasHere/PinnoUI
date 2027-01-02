local stub = require("stub")
local W = require("raid_world")

local function round(v) return math.floor(v + 0.5) end

T.test("raid R1: off at login, only the raid is taken and restored, one header per group of five", function()
    local DUI, ns, UF = W.Load({ on = false, raid = 12 })
    local R = ns.Raid
    T.eq(ns.Get("raid.enabled"), false, "ships off")
    T.isnil(R.Header())
    T.isnil(ns.Layout.Peek("raid"))
    local before = ns.Daylight.Setting("UnitFrames", "raid.width")
    T.truthy(ns.Daylight.SetOwn("raid.enabled", true))
    T.truthy(R.StoodIn(), R.Why())
    T.truthy(DUI.APIReport.StoodIn("raid"))
    T.falsy(DUI.APIReport.StoodIn("party"))
    T.eq(ns.Daylight.Setting("UnitFrames", "raid.enabled"), false)
    T.eq(ns.Daylight.Setting("UnitFrames", "raid.width"), before, "native settings untouched")
    T.falsy(UF.Raid.header:IsVisible(), "Daylight UI's raid is off")
    for i = 1, 8 do
        local h = R.Header(i)
        T.truthy(h:IsProtected())
        T.eq(h:GetAttribute("groupFilter"), tostring(i))
        T.eq(h:GetAttribute("unitsPerColumn"), 5)
        T.eq(h:GetAttribute("maxColumns"), 1)
        T.eq(h:GetAttribute("showRaid"), true)
        T.eq(h:GetAttribute("showPlayer"), true, "the player is in the raid as in Daylight UI's")
        T.eq(h:GetAttribute("showSolo"), false)
        T.eq(UF.ClickCast.extra[h], "header")
        T.truthy(h:IsVisible(), "group " .. i)
    end
    for i = 1, 40 do
        local b = R.Tile(i).opts.button
        T.truthy(b and b:IsProtected(), "slot " .. i)
        T.eq(UF.ClickCast.extra[b], "button", "slot " .. i)
        T.eq(b:GetAttribute("*type1"), "target")
    end
    T.eq(R.Tile(1).unit, "raid1")
    T.eq(R.Tile(5).unit, "raid5")
    T.eq(R.Tile(6).unit, "raid6", "group two starts the second header")
    T.eq(R.Tile(11).unit, "raid11")
    T.eq(R.Tile(12).unit, "raid12")
    T.isnil(R.Tile(13).unit)
    T.isnil(R.Tile(40).unit)
    ns.Daylight.SetOwn("raid.enabled", false)
    T.falsy(R.Header(1):IsShown())
    T.isnil(UF.ClickCast.extra[R.Header(1)])
    T.isnil(UF.ClickCast.extra[R.Tile(1).opts.button])
    T.falsy(DUI.APIReport.StoodIn("raid"))
    T.eq(ns.Daylight.Setting("UnitFrames", "raid.enabled"), true)
    T.isnil(R.Tile(1).unit)
    ns.Daylight.SetOwn("raid.enabled", true)
    ns.Daylight.SetOwn("enabled", false)
    T.falsy(R.Header(1):IsShown(), "PenUltimate UI off stops the raid")
    T.eq(ns.Daylight.Setting("UnitFrames", "raid.enabled"), true)
    W.Clean()
end)

T.test("raid R1: shows only in a raid, and every slot exists before a fight", function()
    local _, ns = W.Load({ solo = true })
    local R = ns.Raid
    T.truthy(R.StoodIn(), R.Why())
    for i = 1, 8 do
        T.falsy(R.Header(i):IsShown(), "solo")
        T.truthy(R.Header(i):GetAttribute("child5"), "spares in group " .. i)
    end
    stub.EnterCombat()
    W.Raid(40)
    for i = 1, 8 do T.truthy(R.Header(i):IsShown(), "raid formed in combat") end
    T.eq(R.Tile(40).unit, "raid40")
    T.eq(R.Tile(21).unit, "raid21")
    W.LeaveRaid()
    T.falsy(R.Header(1):IsShown())
    stub.LeaveCombat()
    W.Clean()
end)

local function loadClique(addon)
    local _, ns, UF = W.Load({ on = false, solo = true })
    local previous = _G.ClickCastFrames
    stub.onReset[#stub.onReset + 1] = function() _G.ClickCastFrames = previous end
    stub.loadedAddOns[addon], _G.ClickCastFrames = true, {}
    return ns, UF
end

for _, addon in ipairs({ "Clique", "CliqueForever" }) do
    T.test("raid R1: " .. addon .. " gets all forty buttons before a fight and loses them on release", function()
        local ns, UF = loadClique(addon)
        local R = ns.Raid
        ns.Daylight.SetOwn("raid.enabled", true)
        local function count()
            local n = 0
            for i = 1, 40 do
                if ClickCastFrames[R.Tile(i).opts.button] then n = n + 1 end
            end
            return n
        end
        T.eq(count(), 40)
        T.isnil(ClickCastFrames[R.Header(1)])
        stub.EnterCombat()
        W.Raid(25)
        T.eq(R.Tile(25).unit, "raid25")
        T.eq(count(), 40, "active in combat")
        ns.Daylight.SetOwn("raid.enabled", false)
        T.eq(count(), 40, "release waits for combat")
        stub.LeaveCombat()
        T.eq(count(), 0)
        for i = 1, 8 do T.isnil(UF.ClickCast.extra[R.Header(i)]) end
        W.Clean()
    end)
end

T.test("raid R1: a late button joins click-casting, and its sizing waits for combat to end", function()
    local ns, UF = loadClique("Clique")
    local R = ns.Raid
    ns.Daylight.SetOwn("raid.enabled", true)
    local h = R.Header(3)
    stub.EnterCombat()
    stub.inSecure = 1
    local late = CreateFrame("Button", nil, h, h:GetAttribute("template"))
    h:SetAttributeNoHandler("child2", late)
    stub.inSecure = 0
    h:GetScript("OnAttributeChanged")(h, "child2", late)
    T.truthy(ClickCastFrames[late], "public registration in combat")
    T.truthy(R.Pending())
    T.isnil(late:GetAttribute("*type1"), "no protected setup in combat")
    stub.LeaveCombat()
    T.falsy(R.Pending())
    T.eq(R.Tile(12).opts.button, late, "group three, member two")
    T.eq(late:GetAttribute("*type1"), "target")
    T.eq(ns.Geometry.SizePx(late), ns.Geometry.SizePx(R.Tile(11).opts.button))
    T.eq(UF.ClickCast.extra[late], "button")
    W.Clean()
end)

T.test("raid R1: refusals unwind the stand-in and bindings, a native retake wins, and a retry succeeds", function()
    local DUI, ns, UF = W.Load({ on = false, raid = 5 })
    local R, cast = ns.Raid, ns.me.ClickCast
    ns.me.ClickCast = function(b)
        if R.Header(2) and b == R.Header(2):GetAttribute("child3") then return false end
        return cast(b)
    end
    ns.Daylight.SetOwn("raid.enabled", true)
    T.falsy(R.Header(1):IsShown(), "no partly bound raid")
    T.falsy(DUI.APIReport.StoodIn("raid"))
    T.isnil(UF.ClickCast.extra[R.Header(1)])
    T.eq(ns.Daylight.Setting("UnitFrames", "raid.enabled"), true)
    ns.me.ClickCast = cast
    R.Apply()
    T.truthy(R.StoodIn(), R.Why())
    T.truthy(R.Header(1):IsShown())
    DUI:Set("UnitFrames", "raid.enabled", true)
    T.falsy(R.StoodIn(), "the player took Daylight UI's raid back")
    T.falsy(R.Header(1):IsShown())
    T.truthy(ns.Daylight.Yielded("raid"))
    R.Set("width", 80)
    T.falsy(R.StoodIn(), "no retake on an edit")
    ns.Daylight.SetOwn("raid.enabled", false)
    ns.Daylight.SetOwn("raid.enabled", true)
    T.truthy(R.StoodIn())
    local rival = DUI.API.For("OtherRaid")
    ns.Daylight.SetOwn("raid.enabled", false)
    local claim = rival.StandIn("raid")
    T.truthy(claim)
    ns.Daylight.SetOwn("raid.enabled", true)
    T.falsy(R.StoodIn(), "another owner keeps it")
    DUI.API.Off(claim)
    R.Apply()
    T.truthy(R.StoodIn(), R.Why())
    W.Clean()
end)

T.test("raid R1: edits in a fight wait for regen and ink edits keep the headers shown", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local h = R.Header(1)
    local hidden = 0
    h:HookScript("OnHide", function() hidden = hidden + 1 end)
    R.Set("name.color", { 0.2, 0.4, 0.6 })
    R.Set("well.alpha", 0.5)
    T.eq(hidden, 0, "paint does not cycle the secure group")
    T.eq(R.Tile(1).Frame().text.name:GetTextColor(), 0.2)
    stub.EnterCombat()
    R.Set("width", 90)
    R.Set("sortBy", "name")
    T.truthy(R.Pending())
    T.eq(round(ns.Geometry.SizePx(h:GetAttribute("child1"))), ns.Style.RAID.tile.w, "protected size waits")
    T.eq(h:GetAttribute("sortMethod"), "INDEX")
    stub.LeaveCombat()
    T.falsy(R.Pending())
    T.eq(round(ns.Geometry.SizePx(h:GetAttribute("child1"))), 90)
    T.eq(h:GetAttribute("sortMethod"), "NAME")
    T.truthy(h:IsShown())
    W.Clean()
end)

T.test("raid R1: sort settings set each header's own order without touching Daylight UI's", function()
    local _, ns = W.Load({ raid = 10 })
    local R = ns.Raid
    local native = ns.Daylight.Setting("UnitFrames", "raid.sortBy")
    T.eq(R.Settings().sortBy, "index")
    for i = 1, 8 do
        T.eq(R.Header(i):GetAttribute("sortMethod"), "INDEX")
        T.isnil(R.Header(i):GetAttribute("groupBy"))
    end
    T.truthy(R.Set("sortBy", "role"))
    for i = 1, 8 do
        T.eq(R.Header(i):GetAttribute("groupBy"), "ASSIGNEDROLE")
        T.eq(R.Header(i):GetAttribute("groupingOrder"), "TANK,HEALER,DAMAGER,NONE")
        T.eq(R.Header(i):GetAttribute("sortMethod"), "INDEX")
    end
    T.truthy(R.Set("sortBy", "name"))
    T.eq(R.Header(2):GetAttribute("sortMethod"), "NAME")
    T.isnil(R.Header(2):GetAttribute("groupBy"))
    T.eq(ns.Daylight.Setting("UnitFrames", "raid.sortBy"), native)
    T.falsy(R.Set("sortBy", "class"))
    W.Clean()
end)

local function at(frame)
    local p, rel, rp, x, y = frame:GetPoint(1)
    return p, rel, rp, x, y
end

T.test("raid R1: groups grow as columns or rows, either way, and the holder fits the groups shown", function()
    local _, ns = W.Load({ raid = 40 })
    local R, Geo = ns.Raid, ns.Geometry
    local holder = R.Holder()
    local function px(v) return round(v / Geo.Px(holder, 1)) end
    local l = R.Layout()
    local tile = ns.Style.RAID.tile
    T.eq(px(l.w), tile.w)
    T.eq(px(l.h), tile.h)
    T.eq(px(l.gap), 6)
    T.eq(px(l.across), 6)
    T.eq(round(Geo.SizePx(holder)), 8 * tile.w + 7 * 6, "eight columns")
    T.eq(round(select(2, Geo.SizePx(holder))), 5 * tile.h + 4 * 6, "five members")
    local p, rel, rp, x, y = at(R.Header(3))
    T.eq(p, "TOPLEFT")
    T.eq(rel, holder)
    T.eq(px(x), 2 * (tile.w + 6))
    T.eq(y, 0)
    T.eq(R.Header(3):GetAttribute("point"), "TOP")
    T.eq(px(R.Header(3):GetAttribute("yOffset")), -6)
    T.eq(R.Header(3):GetAttribute("columnAnchorPoint"), "LEFT")
    R.Set("growH", "left")
    R.Set("growV", "up")
    p, rel, rp, x, y = at(R.Header(3))
    T.eq(p, "BOTTOMRIGHT")
    T.eq(px(x), -2 * (tile.w + 6))
    T.eq(R.Header(3):GetAttribute("point"), "BOTTOM")
    T.eq(px(R.Header(3):GetAttribute("yOffset")), 6)
    T.eq(R.Header(3):GetAttribute("columnAnchorPoint"), "RIGHT")
    R.Set("direction", "rows")
    p, rel, rp, x, y = at(R.Header(3))
    T.eq(p, "BOTTOMRIGHT")
    T.eq(x, 0)
    T.eq(px(y), 2 * (tile.h + 6))
    T.eq(R.Header(3):GetAttribute("point"), "RIGHT")
    T.eq(px(R.Header(3):GetAttribute("xOffset")), -6)
    T.eq(R.Header(3):GetAttribute("columnAnchorPoint"), "BOTTOM")
    T.eq(round(Geo.SizePx(holder)), 5 * tile.w + 4 * 6)
    T.eq(round(select(2, Geo.SizePx(holder))), 8 * tile.h + 7 * 6)
    R.Set("direction", nil)
    R.Set("groups", 3)
    T.eq(round(Geo.SizePx(holder)), 3 * tile.w + 2 * 6, "three groups")
    T.eq(R.Header(3):GetAttribute("showRaid"), true)
    T.eq(R.Header(4):GetAttribute("showRaid"), false)
    T.eq(R.Tile(11).unit, "raid11")
    T.isnil(R.Tile(16).unit, "group four is not shown")
    T.truthy(R.Set("groups", 2.7))
    T.eq(R.Settings().groups, 2)
    R.Set("groups", nil)
    T.eq(R.Tile(16).unit, "raid16")
    W.Clean()
end)

T.test("raid R1: neither the raid switch nor its stand-in reanchor a live chat", function()
    local _, ns = W.Load({ on = false, chat = true })
    T.eq(ns.ChatPanel.State(), "taken")
    local frame = ns.ChatPanel.Panel().frame
    local count, clear = 0, frame.ClearAllPoints
    frame.ClearAllPoints = function(...)
        count = count + 1
        return clear(...)
    end
    for _, on in ipairs({ true, false }) do
        ns.Daylight.SetOwn("raid.enabled", on)
        stub.RunTimers()
        T.eq(count, 0, "chat reanchored on the Raid switch")
    end
    W.Clean()
end)
