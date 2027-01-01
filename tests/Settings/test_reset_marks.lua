local S = require("settings_off")

-- A setting's reset mark in the color presets, whose colors are what a setting reads at its default (Look/Palette.lua).

-- Pages whose marks another change puts right.
local LATER = { combattext = true }

-- Every page's marks after a click on each lit one, in preset id.
local function clicked(id)
    local ns = S.world(nil, true)
    ns.Palette.Choose(id)
    ns.Palette.Sync()
    local bad, seen = {}, 0
    for _, page in ipairs(ns.Workspace.Listed()) do
        if not LATER[page] then S.each(ns, page, function(name, c)
            local r = c.o.reset
            if not r or S.Hides(c) or S.Rests(c) or (S.RESTS[page] or {})[name] then return end
            seen = seen + 1
            if r.isDefault() ~= false then return end
            r.run()
            if r.isDefault() == false then bad[#bad + 1] = page .. ", " .. name end
        end) end
    end
    T.truthy(seen > 300, seen .. " settings")
    T.eq(table.concat(bad, "\n"), "", "still lit")
end

T.test("reset marks: a click puts every lit one out, in every color preset's colors", function() clicked("full") end)

T.test("reset marks: a color at its default has none in a color preset, and a click on one a player picked gives the preset's", function()
    local ns = S.world(nil, true)
    ns.Palette.Choose("full")
    ns.Palette.Sync()
    local paper
    S.each(ns, "buffs", function(name, c) if name == "General / Tag color" then paper = c end end)
    T.truthy(paper, "fixture: the buffs' Tag color")
    local at = { unpack(paper.o.get()) }
    T.truthy(math.abs(at[3] - ns.DEFAULTS.buffs.paperColor[3]) > 0.01, "fixture: the preset has a paper of its own")
    T.eq(paper.o.reset.isDefault(), true, "no mark")
    paper.o.set({ 0.2, 0.4, 0.6 })
    T.eq(paper.o.reset.isDefault(), false, "a mark on a picked color")
    paper.o.reset.run()
    T.rgb(paper.o.get(), at, "the preset's again")
    T.eq(paper.o.reset.isDefault(), true, "and no mark")
end)
