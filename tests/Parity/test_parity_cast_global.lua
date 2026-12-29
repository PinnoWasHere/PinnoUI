local P = require("parity")
local U = require("unit_parity")

-- Global appearance's cast bar preview against the Player's live bar, piece by piece (D17): a cast
-- under way, with nothing set and with every global value off its default.

local function open(w)
    w.ns.Workspace.Open("general")
    for i = 1, #T.sections(w.ns.Workspace.Window()) do
        w.ns.Workspace.SelectTab(i)
        if w.ns.Workspace.Window().pageTab.id == "casts" then return end
    end
    error("no Cast bars tab")
end

local function differ(w, what)
    local live, bar = w.ns.Player.Production.cast, w.ns.WorkspaceCastPreview.Bar("normal")

    -- The preview's bar has its state's name in the spell's place.

    live.bar.label:SetText("Cast")

    -- The burst's drawing follows the clock, and the two sides draw it moments apart.

    local function pose(b) if b.mat and b.mat.print and b.mat.print.burst then b.mat.print.burst.art:SetTexCoord(0, 1, 0, 1) end end
    pose(live.bar)
    pose(bar.bar or bar.b or bar)
    local d = P.Diff({ frames = { live.holder }, unit = P.Screen() },
        { frames = { bar.holder }, unit = P.Screen(w.ns.Workspace.Window().specimen), alpha = { [bar.holder] = 1 } }, 0.6)
    T.eq(#d, 0, what .. ": " .. P.Text(d, 6))
    T.truthy(#P.Pieces({ frames = { bar.holder } }) > 10, what .. ": the bar has pieces")
end

T.test("cast preview parity: the cast on Global appearance is the Player's, at the defaults and with every global set", function()
    local w = U.load({ class = "MAGE" })
    open(w)
    differ(w, "defaults")
    local n = 0
    for g, def in pairs(w.ns.Links.GLOBAL) do
        if g:find("^cast%.") then
            n = n + 1
            local v = def.spec == "color" and { 0.2, 0.9, (n % 10) / 10 } or def.spec.lo + (def.spec.hi - def.spec.lo) * 0.4
            T.truthy(w.ns.Links.SetGlobal(g, v), g)
            w.ns.Links.Changed(g)
        end
    end
    w.ns.Workspace.Layout()
    differ(w, "every global set")
    w.ns.Workspace.Close()
end)
