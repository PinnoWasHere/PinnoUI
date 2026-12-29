local stub = require("stub")
local W = require("raid_world")

local function controls(ns)
    ns.Workspace.Open("raid")
    local win = ns.Workspace.Window()
    local seen, tabs = {}, {}
    for _, b in ipairs(T.sections(win)) do
        b:GetScript("OnClick")(b)
        tabs[#tabs + 1] = b.text:GetText()
        for _, row in ipairs(win.page.rows) do
            for _, c in ipairs(row.controls or {}) do
                if c and c.o.key then seen[c.o.key] = c end
            end
        end
    end
    ns.Workspace.Close()
    return seen, tabs
end

T.test("raid R2 page: every new layer's color, opacity and size has a control on the Raid page", function()
    local _, ns = W.Load({ on = false })
    local seen, tabs = controls(ns)
    for key in pairs(ns.Raid.SETTINGS) do T.truthy(seen[key], "no control for " .. key) end
    for _, key in ipairs({ "state.color", "state.alpha", "state.size", "state.dead.color", "state.ghost.alpha",
            "state.offline.color", "aggro.color", "aggro.alpha", "aggro.size", "aggro.offset", "predictHeals",
            "predict.absorbs", "predict.absorbsAlpha", "buff.count", "debuff.anchor", "debuff.x", "private.y",
            "private.anchor", "dispel.size", "dispel.alpha", "dispel.Magic", "dispelRim.size", "dispelTint.alpha" }) do
        T.truthy(seen[key], "control for " .. key)
    end
    local names = table.concat(tabs, ",")
    for _, tab in ipairs({ "States", "Prediction", "Auras", "Dispel" }) do
        T.truthy(names:find(tab), "tab " .. tab)
    end
    -- A state fill follows the well until edited, and again on reset.
    local c = seen["state.dead.color"]
    T.truthy(c.o.reset.isDefault())
    ns.Raid.Set("well.color", { 0.3, 0.3, 0.3 })
    T.eq(ns.Style.ToHex(ns.Raid.Settings()["state.dead.color"]), ns.Style.ToHex({ 0.3, 0.3, 0.3 }))
    W.Clean()
end)

T.test("raid R2: leaning bottom, the power strip stops inside the rim's slant", function()
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    R.Set("lean", "bottom")
    local f = R.Tile(2).Frame()
    local g = f.px
    local px = ns.Geometry.Px(f.frame, 1)
    local cut = R.Settings().bevel * g.k / ns.Player.REF
    -- Geometry.At pins the strip by its top left and bottom right corners.
    local function right()
        local p, rel, _, x = f.power:GetPoint(2)
        T.eq(p, "BOTTOMRIGHT")
        T.eq(rel, f.frame)
        return x / px
    end
    T.truthy(right() <= g.W - cut + 0.01, ("strip ends at %.2f, the slant's foot at %.2f"):format(right(), g.W - cut))
    T.truthy(right() > g.W - cut - 1, "no more than a pixel short of the slant")
    T.eq(f.pg.W, math.floor(right() + 0.5), "the strip's material has the strip's width")
    R.Set("lean", "top")
    T.near(right(), g.W, 0.01, "a top lean keeps the full strip")
    W.Clean()
end)

T.test("raid R2: the bloom and shadow follow the whole tile, the strip included", function()
    local _, ns = W.Load({ raid = 5 })
    local R = ns.Raid
    local f = R.Tile(2).Frame()
    local soft = R.Soft(f)
    T.truthy(soft, "a tile-wide soft housing")
    T.near(soft.last.glow.alpha, ns.Style.RAID.bloom.alpha)
    T.eq(soft.lastH, f.px.frameH, "the whole tile's height")
    T.eq(soft.lastW, f.px.W)
    T.near(f.material.bloom.alpha, 0, 1e-9, "the body draws no bloom of its own")
    T.near(f.material.shadow.alpha, 0, 1e-9, "nor a shadow")
    T.truthy(soft.host:GetFrameLevel() < f.health:GetFrameLevel(), "under the body")
    R.Set("bloom.alpha", 0.5)
    T.near(R.Soft(f).last.glow.alpha, 0.5)
    R.Set("shadow.alpha", 0.4)
    T.near(R.Soft(f).last.shadow.alpha, 0.4)
    T.eq(ns.Style.ToHex(R.Soft(f).last.glow.color), ns.Style.ToHex(ns.Style.M028.classes[stub.units.raid2.class][1]))
    W.Clean()
end)
