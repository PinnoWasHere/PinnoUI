local L = require("banners_parity")

local OFF = "off, the banner never shows, and the preview is dimmed and draws what on would"
local CARDS = "hidden: PenUltimate UI's zone title stands on cards, with no line or light"

for _, id in ipairs(require("banner_world").IDS) do
    T.test("parity: text banners, every control, " .. id, function()
        local w = L.load()
        w.id = id
        w:whole("banners", L.TAB[id], { { "PenUltimate UI's look$", "off, the preview is dimmed and draws what on would" },
            { "/ Level%-up animation$", OFF }, { "/ Reputation banner$", OFF }, { "/ Last light$", OFF }, { "/ Pull timer$", OFF },
            { "/ Quest progress pop%-up$", OFF }, { "/ Welcome on landing$", OFF },
            { "/ Subzone text size$", "hidden: PenUltimate UI's zone title has its own" }, { "/ Zone name text size$", "hidden: PenUltimate UI's zone title has its own" },
            { "/ Zone title line color$", CARDS }, { "/ Custom zone title line color$", CARDS }, { "/ Light across the zone name$", CARDS },
            { "/ Glow behind the zone name$", CARDS }, { "/ Diamond on the line$", CARDS }, { "duration$", "how long it stays" }, { "pop%-up time$", "how long it stays" } })
        w:told(L.KNOWN)
        w:clean(id)
    end)
end

T.test("text banners: a banner off in Daylight UI has a dimmed preview", function()
    local w = L.load()
    for id, s in pairs({ pull = { "UnitFrames", "pull.enabled" }, flight = { "QoL", "flightWelcome" } }) do
        w:on(id)
        local root = w.ns.WorkspaceBannersPreview.Last(id)[1].frame:GetParent()
        T.eq(root:GetAlpha(), 1)
        w.DUI:Set(s[1], s[2], false)
        w:tick(1)
        T.eq(root:GetAlpha(), w.ns.Workspace.OFF.alpha, id)
        w.DUI:Set(s[1], s[2], true)
    end
end)
