local stub = require("stub")
local H = require("pu_harness")
local W = require("import_world")

-- What a login costs. The client stops a script that runs too long, and Daylight UI's login handler enables every module in
-- one go. So PenUltimate UI's part runs in handlers of its own, and taking over a unit frame does not have Daylight UI lay out all
-- of its frames again each time. Counted in millions of Lua instructions, so the speed of the PC does not matter.

local EVERY = 1000

-- Logs in on a saved file. The longest handler and all of them together, how often Daylight UI laid out its unit
-- frames, and PenUltimate UI's namespace.
local function login(file)
    local fire = stub.FireEvent
    local longest, all, layouts = 0, 0, 0
    stub.FireEvent = function(event, ...)
        if event ~= "PLAYER_LOGIN" then return fire(event, ...) end
        local units = DaylightUI:GetModule("UnitFrames").ns
        local personal, wrapped = units.Personal.Layout, {}
        units.Personal.Layout = function(...)
            layouts = layouts + 1
            return personal(...)
        end
        for _, f in ipairs(H.locals({ fire }).byEvent.value.PLAYER_LOGIN.list) do
            local handler = f.__scripts.OnEvent
            if handler then
                wrapped[f] = handler
                f.__scripts.OnEvent = function(...)
                    local n = 0
                    debug.sethook(function() n = n + 1 end, "", EVERY)
                    handler(...)
                    debug.sethook()
                    longest, all = math.max(longest, n), all + n
                end
            end
        end
        jit.off()
        fire(event, ...)
        jit.on()
        for f, handler in pairs(wrapped) do f.__scripts.OnEvent = handler end
        units.Personal.Layout = personal
    end
    W.asShipped = true
    local _, ns = W.load(file)
    W.asShipped, stub.FireEvent = nil, fire
    return longest * EVERY / 1e6, all * EVERY / 1e6, layouts, ns
end

-- A new player who has been through PenUltimate UI's own setup.
local function setUp()
    local file = W.without(function(D)
        D.Installer.Install("DPS/Tank")
        D.Installer.MarkSeen()
    end, {})
    file.profileData["DPS/Tank"].modules.PenUltimateUI = { start = 1, setup = "done" }
    return file
end

local PLAYERS = {
    { "a new player", function() return nil end, asked = true },
    { "a player just set up", setUp },
    { "a player with every part on and settings of their own", W.file },
}
for _, who in ipairs(PLAYERS) do
    T.test("login: " .. who[1] .. "'s work stays in short handlers", function()
        local longest, all, layouts, ns = login(who[2]())
        print(("login, %s: longest handler %.0f million, all %.0f million, %d layouts"):format(who[1], longest, all, layouts))
        for _, part in ipairs({ "player", "target", "party", "raid", "actionbars", "windows" }) do
            T.truthy(ns.IsOn(part .. ".enabled"), part .. " is on")
        end
        T.eq(ns.Daylight.Holds("raid") and ns.Daylight.Holds("player") or false, not who.asked, "PenUltimate UI's frames stand in, once the setup is answered")
        T.truthy(layouts <= 4, layouts .. " layouts of every unit frame: its own, and one for each step that takes frames")
        T.truthy(longest < 80, "the longest handler: " .. longest)
        T.truthy(all < 230, "all of them: " .. all)
    end)
end

T.test("login: PenUltimate UI's parts come up at once when its module starts after the login", function()
    local file, held = setUp(), nil
    local fire = stub.FireEvent
    stub.FireEvent = function(event, ...)
        if event ~= "PLAYER_LOGIN" then return fire(event, ...) end
        held = DaylightUI:GetModule("PenUltimateUI")
        local start = held.OnEnable
        held.OnEnable = function() end
        fire(event, ...)
        held.OnEnable = start
    end
    W.asShipped = true
    local _, ns = W.load(file)
    W.asShipped, stub.FireEvent = nil, fire
    T.falsy(ns.Daylight.Holds("raid"), "not up yet")
    held:OnEnable()
    T.truthy(ns.Daylight.Holds("player") and ns.Daylight.Holds("raid"), "all up")
end)
