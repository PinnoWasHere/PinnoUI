local stub = require("stub")
local W = require("party_world")

T.test("party page: the switch ships off, stands in on request and returns the party", function()
    local DUI, ns = W.Load({ on = false })
    ns.Workspace.Open("party")
    local win = ns.Workspace.Window()
    T.eq(win.title:GetText(), "Party")
    T.falsy((win.subtitle:GetText():find("no effect", 1, true)))
    local controls = { win.switch }
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if c then controls[#controls + 1] = c end
        end
    end
    local c = controls[1]
    T.eq(c.kind, "check")
    T.truthy(c.frame:IsVisible())
    T.eq(c.o.get(), false)
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(ns.Get("party.enabled"), true)
    T.eq(c.o.get(), true)
    T.truthy(DUI.APIReport.StoodIn("party"))
    c.hit:GetScript("OnClick")(c.hit)
    T.eq(ns.Get("party.enabled"), false)
    T.falsy(DUI.APIReport.StoodIn("party"))
    ns.Workspace.Close()
    W.Clean()
end)

local function checkParty(DUI, ns)
    local changes = DUI.APIReport.Changes("PenUltimateUI")
    T.eq(changes and changes.paints and changes.paints.party or 0, 0)
    T.truthy(DUI.APIReport.StoodIn("party"))
    T.eq(ns.Daylight.Setting("UnitFrames", "party.enabled"), false)
    for _, style in ipairs(DUI.APIReport.FrameStyles()) do
        T.falsy(style.owner == "PenUltimateUI", "no Party style registered")
    end
end

T.test("party switch: no paint claims, style registration or unrelated repaint", function()
    local DUI, ns = W.Load({ on = false })
    DUI.SetTestMode(true)
    stub.RunTimers()
    -- Taking the party causes Daylight UI to lay out its unit frames. Distinguish
    -- those native paint notifications from an unrelated PenUltimate UI repaint.
    local draws, repaint = 0, ns.Frames.Repaint
    ns.Frames.Repaint = function()
        draws = draws + 1
        return repaint()
    end
    ns.Frames.Repaint()
    T.eq(draws, 1)
    draws = 0
    T.truthy(ns.Daylight.SetOwn("party.enabled", true))
    T.eq(draws, 0, "no unrelated repaint")
    stub.RunTimers()
    ns.Frames.Repaint = repaint
    checkParty(DUI, ns)
end)

T.test("party page: an enabled preference survives login and takes the stand-in again", function()
    local _, ns = W.Load({ on = false })
    T.truthy(ns.Daylight.SetOwn("party.enabled", true))
    stub.FireEvent("PLAYER_LOGOUT")
    local saved = _G.DaylightUIDB
    local DUI, nextLogin = W.Load({ on = false, saved = saved })
    stub.RunTimers()
    T.eq(nextLogin.Get("party.enabled"), true)
    checkParty(DUI, nextLogin)
    W.Clean()
end)

T.test("party page: a legacy instances.party preset and appearance survive without applying a preset", function()
    local DUI, ns = W.Load({ on = false })
    -- The old page stored flat appearance keys on the first edit. Include retired data and
    -- a saved native geometry different from the old preset's, so a replay is observable.
    local old = {
        preset = { ["party.width"] = 187, ["party.height"] = 25, ["party.style"] = "PenUltimateUI:party" },
        width = 260, height = 30, bevel = 7, railHeight = 16, stripHeight = 5, stripGap = 3, spacing = 10,
        ["rim.size"] = 2.5, ["rail.level.on"] = false, ["aggro.offset"] = 3, ["shadow.y"] = 2,
        ["fill.source"] = "custom", ["fill.from"] = { 0.2, 0.4, 0.6 }, ["fill.to"] = { 0.1, 0.2, 0.3 },
        ["fill.grain"] = 0.065, ["percent.size"] = 14, ["strip.source"] = "resource",
    }
    ns.mod.db.instances = ns.mod.db.instances or {}
    ns.mod.db.instances.party = old
    DUI:Set("UnitFrames", "party.width", 202)
    stub.FireEvent("PLAYER_LOGOUT")
    local live, nextLogin = W.Load({ on = false, saved = _G.DaylightUIDB })
    stub.RunTimers()
    T.falsy(live.APIReport.StoodIn("party"))
    T.eq(nextLogin.Get("party.enabled"), false)
    nextLogin.Workspace.Open("party")
    local s = nextLogin.Party.Settings()
    T.eq(s.width, 260)
    T.eq(s["rail.level.on"], false)
    T.eq(s["fill.from"][3], 0.6)
    T.eq(s["fill.alpha"], 1, "new defaults apply without rewriting the legacy store")
    T.eq(s["strip.fill.source"], "resource")
    T.isnil(nextLogin.Layout.Peek("party")["fill.alpha"])
    T.eq(nextLogin.Layout.Peek("party")["aggro.offset"], 3)
    T.eq(nextLogin.Layout.Peek("party").preset["party.width"], 187)
    nextLogin.Daylight.SetOwn("party.enabled", true)
    local f = nextLogin.Party.Tile(1).Frame()
    T.eq(f.px.W, 260)
    T.eq(f.material.border.size, 2.5)
    T.falsy(f.rail.level:IsShown())
    T.eq(nextLogin.Daylight.Setting("UnitFrames", "party.width"), 202)
    nextLogin.Daylight.SetOwn("party.enabled", false)
    T.eq(nextLogin.Daylight.Setting("UnitFrames", "party.width"), 202)
    nextLogin.Workspace.Close()
    W.Clean()
end)
