local Q, QW = require("quests_world"), require("questworld")

-- The colors a player picks for the quest tracker's words and bars show, live and in the sample (TrackerLook.lua, Daylight.lua's Quests.BarPair).

local PICK = { 0.2, 0.4, 0.8 }
local LIST = {
    QW.quest(1, "Ore", { zone = "Elwynn Forest", level = 10, objs = { { text = "Ore: 1/3", have = 1, need = 3 }, { text = "Gem: 2/2", have = 2, need = 2, done = true } } }),
    QW.quest(2, "Hold", { zone = "Elwynn Forest", level = 10, pct = 40, objs = { { text = "Line held", have = 0, need = 100, type = "progressbar" } } }),
}

local function load()
    local DUI, ns, qns = Q.load({ quests = LIST })
    ns.Daylight.SetOwn("windows.enabled", true)
    Q.settle()
    local function line(id, test)
        for _, l in pairs(Q.trackerRow(qns.Tracker, id).lines) do if test(l) then return l end end
        error("no such line")
    end
    local function pick(key, mode)
        if mode then DUI:Set("Quests", "colors." .. mode[1], mode[2]) end
        DUI:Set("Quests", "colors." .. key, { unpack(PICK) })
        Q.settle()
    end
    return ns, line, pick
end

local function undone(l) return l.kind == "obj" and not l.last.done end
local function finished(l) return l.kind == "obj" and l.last.done end

T.test("tracker colors: a word keeps PenUltimate UI's color until the player picks one", function()
    local ns, line, pick = load()
    local quiet = ns.Style.TRACKER.quiet
    for _, c in ipairs({ { "objective", undone, "label" }, { "done", finished, "label" }, { "count", undone, "count" } }) do
        T.rgb({ line(1, c[2])[c[3]]:GetTextColor() }, quiet, c[1] .. " at first")
        pick(c[1])
        T.rgb({ line(1, c[2])[c[3]]:GetTextColor() }, PICK, c[1] .. " picked")
    end
end)

T.test("tracker colors: one color for every title", function()
    local ns, line, pick = load()
    local function title(l) return l.kind == "title" end
    T.rgb({ line(1, title).label:GetTextColor() }, ns.Style.TRACKER.title, "white at first")
    pick("title", { "titleMode", "one" })
    T.rgb({ line(1, title).label:GetTextColor() }, PICK, "picked")
end)

T.test("tracker colors: a progress bar follows the accent until the player picks a color", function()
    local ns, line, pick = load()
    local bars = ns.Daylight.Windows.Quests
    T.eq(bars.BarPair(), nil)
    pick("bar", { "barMode", "custom" })
    T.rgb(bars.BarPair()[1], PICK)
    local bar = line(2, function(l) return l.kind == "bar" end).bar
    T.rgb({ bar:GetStatusBarColor() }, PICK, "the bar")
end)
