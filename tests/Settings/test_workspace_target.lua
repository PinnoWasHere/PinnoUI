local stub = require("stub")
local W = require("target_world")
local mob, load = W.mob, W.load

-- The Target's page in PinnoUI Settings (docs/tasks/p1-target.yaml): the player page's
-- builders on the target's instance, no copied page. Listed whether the Target is on or off; every
-- control writes the target's store; the parts the Target does not draw are off with a reason;
-- the rank rail's colors, the crest and the amount have their own controls.

local TABS = { "General", "Layout", "Content", "Appearance", "Visibility", "Cast bar", "Combo points", "Icons", "Threat and damage" }
if os.getenv("PINNOUI_GAME") == "retail" then table.remove(TABS, 7) end     -- its points are Forever's

local function labelOf(c)
    return c and ((c.label and T.label(c)) or (c.text and c.text:GetText())) or nil
end

local function openTab(ns, tab)
    ns.Workspace.Open("target")
    local win = ns.Workspace.Window()
    ns.Workspace.SelectTab(tab)
    return ns.Workspace.Window()
end

local function find(ns, tab, label)
    local win = openTab(ns, tab)
    for _, row in ipairs(win.page.rows) do
        for _, c in ipairs(row.controls or {}) do
            if type(c) == "table" and labelOf(c) == label then return c end
        end
    end
end

local function sections(ns, tab)
    local win = openTab(ns, tab)
    local titles = {}
    for _, row in ipairs(win.page.rows) do if row.section then titles[#titles + 1] = row.section.heading:GetText() end end
    return "," .. table.concat(titles, ",") .. ","
end

T.test("target page: listed while the Target is off (D15 Q4) and once it is on, nine tabs and no swing timer", function()
    local _, ns = load({ on = false, target = mob() })
    local off = false
    for _, id in ipairs(ns.Workspace.Listed()) do if id == "target" then off = true end end
    T.truthy(off, "listed with the Target off")
    ns.mod.db.target.enabled = true
    ns.Player.Target.Apply()
    local listed = false
    for _, id in ipairs(ns.Workspace.Listed()) do if id == "target" then listed = true end end
    T.truthy(listed)
    ns.Workspace.Open("target")
    local win = ns.Workspace.Window()
    T.eq(win.title:GetText(), "Target frame")
    T.eq(#T.sections(win), #TABS)
    for i, name in ipairs(TABS) do T.eq(T.sections(win)[i].text:GetText(), name) end
    ns.Workspace.Close()
end)

T.test("target page: built from the player page's builders on the target's description", function()
    local _, ns = load({ target = mob() })
    local WP = ns.WorkspacePlayer
    T.truthy(WP.Target and WP.Target.facade, "the Target's pages come from the same build")
    T.eq(WP.Target.facade.description, ns.Player.UNITS.target)
    T.eq(WP.Target.facade.KEY, "target")
    local s = sections(ns, 4)
    for _, name in ipairs({ "Identity rail", "Rail level", "Rail name", "Rank rail", "Crest", "V2 border" }) do
        T.truthy(s:find("," .. name .. ",", 1, true), "Appearance has " .. name)
    end
    ns.Workspace.Close()
end)

T.test("target page: its controls write the target's store, never the player's", function()
    local _, ns = load({ target = mob() })
    local before = ns.Layout.Peek("player")
    local c = find(ns, 4, "Crest size (px)")
    T.truthy(c, "the crest's size slider")
    ns.Controls.Set(c, 30)
    T.eq(rawget(ns.Layout.Peek("target"), "rail.crest.size"), 30)
    T.isnil(before and rawget(before, "rail.crest.size"), "nothing in the player's store")
    T.falsy(c.o.reset.isDefault())
    c.o.reset.run()
    T.truthy(c.o.reset.isDefault())
    local amountSwitch = find(ns, 3, "Show amount")
    T.truthy(amountSwitch, "the amount's own switch")
    ns.Controls.Set(amountSwitch, true)
    T.eq(rawget(ns.Layout.Peek("target"), "showAmount"), true)
    T.truthy(ns.Player.Target.Frame().text.amount:IsShown())
    local others = find(ns, 3, "Most others' debuffs")
    T.truthy(others, "the others' debuff count")
    local elite = find(ns, 4, "Elite label")
    T.truthy(elite, "each rank's label color")
    ns.Controls.Set(elite, { 0.2, 0.4, 0.6 })
    T.eq(rawget(ns.Layout.Peek("target"), "rank.elite.ink")[2], 0.4)
    ns.Workspace.Close()
end)

T.test("target page: a Normal unit has no rank rail, so no Normal row; the rank label, the name rail and the flip", function()
    local _, ns = load({ target = mob() })
    T.falsy(find(ns, 4, "Normal label"), "no Normal label color")
    T.falsy(find(ns, 4, "Normal edge"), "no Normal edge color")
    T.falsy(find(ns, 4, "Normal edge thickness (px)"), "no Normal edge thickness")
    for _, r in ipairs({ "Elite", "Rare", "Rare Elite", "Boss" }) do
        T.truthy(find(ns, 4, r .. " label"), r .. " label color")
        T.truthy(find(ns, 4, r .. " edge"), r .. " edge color")
    end
    for _, label in ipairs({ "Rank label", "Rank label size (px)", "Rank label opacity", "Rank label font",
        "Rank label outline", "Rank label shadow", "Rail name size (px)", "Rail name color", "Rail border color",
        "Rail glow color", "Maximum name width (px)" }) do
        T.truthy(find(ns, 4, label), label)
    end
    local D = ns.Player.Tables(ns.Player.UNITS.target).defaults
    for _, key in ipairs({ "rank.normal.ink", "rank.normal.edge", "rail.border.normalSize" }) do
        T.eq(D[key], nil, "no setting " .. key)
    end
    T.eq(D["rail.name.size"], ns.Style.IDENTITY_RAIL.name.size, "the name rail's name at the identity rail's")
    T.eq(D["rank.label.size"], 10, "the rank word at 10")
    local flip = find(ns, 4, "Flip the rail")
    T.truthy(flip.o.disabled(), "the rails do not flip")
    T.eq(flip.o.reason(), ns.WorkspacePlayer.Target.NO_FLIP)
    local border = find(ns, 4, "Rail border color")
    T.eq(border.o.get(), D["rail.border.source"], "the setting's own default")
    ns.Workspace.Close()
end)

T.test("target page: the parts the Target does not draw are off with the reason; the name's own rows wait for the rails off", function()
    local _, ns = load({ target = mob() })
    for _, label in ipairs({ "Resting", "Druid mana in forms", "Spell cost", "Combat cue", "Mana regeneration" }) do
        local c = find(ns, 3, label)
        T.truthy(c, label)
        T.truthy(c.o.disabled(), label .. " off")
        T.eq(c.o.reason(), ns.WorkspacePlayer.Target.NOT_DRAWN, label .. " says why")
    end
    local name = find(ns, 3, "Show name")
    T.truthy(name.o.disabled(), "the name rail shows the name")
    T.eq(name.o.reason(), ns.WorkspacePlayer.Target.RAIL.name)
    local instant = find(ns, 6, "Show instant casts")
    T.truthy(instant.o.disabled(), "the player's own instant light")
    T.truthy(type(instant.o.reason) == "function" and instant.o.reason(), "with its reason")
    local reverse = find(ns, 6, "Fill from the right")
    T.falsy(reverse.o.disabled(), "the mirrored bar's direction is selectable")
    ns.Workspace.Close()
end)

T.test("target page: the player's page keeps its own controls and selections", function()
    local _, ns = load({ target = mob() })
    ns.mod.db.player.enabled = true
    ns.Player.Apply()
    ns.Workspace.Open("player")
    local win = ns.Workspace.Window()
    T.eq(#T.sections(win), 7, "the player still has its swing timer tab")
    ns.Workspace.Close()
    T.truthy(ns.WorkspacePlayer.SelectText ~= ns.WorkspacePlayer.Target.SelectText, "selections apart")
end)

T.test("target page: the Settings Preview is a target instance of its own on a ranked hostile fixture", function()
    local _, ns = load({ target = mob() })
    openTab(ns, 1)
    local p = ns.WorkspacePlayer.Target.Preview()
    T.truthy(p, "the preview is made")
    T.eq(p.unit, "target")
    local f = p.Frame()
    T.falsy(f.frame:IsProtected(), "no secure button")
    T.truthy(p.Mirrored(), "mirrored")
    T.eq(p.Rank(), "elite")
    T.eq(stub.Text(f.rail.name), "Dark Iron Sapper")
    T.eq(stub.Text(f.rankRail.name), "ELITE")
    T.truthy(f.rankRail.frame:IsShown(), "the rank rail on the preview")
    ns.Workspace.Close()
    T.eq(table.concat(stub.errors, "\n"), "")
end)
