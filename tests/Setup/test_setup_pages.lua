local stub = require("stub")
local F = require("first_login")

-- Every page of the first-time setup is drawn, with every topic's pictures, for each way a player gets to it (Setup/Setup.lua,
-- Pictures.lua, Board.lua).

local function walk(ns)
    stub.units.player = { name = "Pinno", class = "WARLOCK", isPlayer = true }
    local Setup, seen = ns.Setup, 0
    local win = Setup.Window()
    for _, id in ipairs(win.steps) do
        Setup.Go(id)
        T.eq(win.page, id)
        T.truthy(win.pages[id]:IsShown(), id .. " is shown")
        if id == "style" then
            for _, row in ipairs(win.pages.style.rows) do
                row:GetScript("OnClick")(row)
                seen = seen + 1
                T.truthy(win.pages.style.topic, "a topic is open")
            end
        end
    end
    T.truthy(seen >= 6, "the topics of the style page: " .. seen)
end

T.test("setup pages: every page is drawn for a player with a profile of their own, to All set", function()
    local _, ns = F.login(F.daylightOnly())
    T.eq(ns.Setup.Window().page, "cover")
    walk(ns)
    ns.Setup.Finish()
    T.eq(ns.Setup.Window().page, "done")
end)

T.test("setup pages: every page is drawn after the guide's one button", function()
    local _, ns = F.login(F.playNow((F.login())))
    walk(ns)
end)
