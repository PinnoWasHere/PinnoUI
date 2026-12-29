local W = require("secondary_world")
local S = require("swatch_world")
local world, hex, open, put, sample, letters, fill, compare, noErrors = S.world, S.hex, S.open, S.put, S.sample, S.letters, S.fill, S.compare, S.noErrors

-- A color that follows the unit until it is picked shows, in its swatch, the color the page's preview draws
-- (docs/DECISIONS.md D25). The live units here are other classes than the previews' samples, so a swatch that
-- read the live unit would differ.

local CLASSES = { "own", "SHAMAN", "WARLOCK", "ROGUE" }

-- The texts of a secondary page: tab, title, font string.
local TEXTS = {
    { "Text", "Percent", function(f) return f.text.percent end },
    { "Text", "Name", function(f) return f.text.name end },
    { "Rail", "Rail name", function(f) return f.rail.name end },
    { "Power", "Power value", function(f) return f.text.powerText end },
}

for _, page in ipairs({ "focus", "targettarget", "pet" }) do
    T.test("swatches follow: " .. page .. ": each text's colors and the power's ends are the preview's, for each class", function()
        local ns = world({ focus = W.ally({ class = "WARRIOR" }), targettarget = W.ally({ class = "PRIEST" }), pet = W.beast() })
        local inst = ({ focus = ns.Player.Focus, targettarget = ns.Player.TargetTarget, pet = ns.Player.Pet })[page]
        local pet, bad = page == "pet", {}
        inst.Set("showPower", true)
        inst.Set("showPowerText", true)
        local function check(...) bad[#bad + 1] = compare(ns, ...) end
        for _, t in ipairs(TEXTS) do
            local tab, title, find = t[1], t[2], t[3]
            if not (pet and tab == "Rail") then
                if not pet then inst.Set("rail.on", title ~= "Name") end
                open(ns, page, tab)
                for _, class in ipairs(pet and { "own" } or CLASSES) do
                    put(ns, title .. " color", "class")
                    ns.WorkspacePreview.SetClass(class)
                    local f = sample(ns)
                    local from, to = letters(ns, find(f))
                    check(class, { [title .. " gradient start"] = from, [title .. " gradient end"] = to })
                    put(ns, title .. " color", "custom")
                    check(class, { [title .. " solid color"] = select(2, letters(ns, find(f))) })
                    if tab == "Text" then
                        put(ns, title .. " color", "classdark")
                        check(class .. " dark", { [title .. " solid color"] = select(2, letters(ns, find(f))) })
                    end
                    for _, source in ipairs(tab == "Power" and { "power", "class" } or {}) do
                        put(ns, "Power color", source)
                        local a, b = fill(f.power)
                        check(class .. " " .. source, { ["Power start color"] = a, ["Power end color"] = b })
                    end
                end
            end
        end
        T.eq(table.concat(bad), "")
        noErrors()
    end)
end

for _, page in ipairs({ "player", "target" }) do
    T.test("swatches follow: " .. page .. ": the texts' and the rail's colors are the preview's", function()
        local ns = world({ target = W.ally({ class = "PRIEST" }) })
        local inst = page == "player" and ns.Player or ns.Player.Target
        local WP = page == "player" and ns.WorkspacePlayer or ns.WorkspacePlayer.Target
        local bad = {}
        inst.Set("showClassLabel", true)
        open(ns, page, "Appearance")
        for _, class in ipairs(page == "player" and CLASSES or { "own" }) do
            ns.WorkspacePreview.SetClass(class)
            local f = sample(ns)
            local function check(what, want) bad[#bad + 1] = compare(ns, class .. " " .. what, want) end
            for _, t in ipairs({ "level", "name" }) do
                local title = "Rail " .. t
                put(ns, title .. " color", "class")
                local from, to = letters(ns, f.rail[t])
                check(title, { [title .. " gradient start"] = from, [title .. " gradient end"] = to })
                put(ns, title .. " color", "custom")
                check(title, { [title .. " solid color"] = select(2, letters(ns, f.rail[t])) })
            end
            inst.Set("rail.on", false)
            for _, t in ipairs(ns.Player.BAR_TEXTS) do
                WP.SelectText(t)
                ns.Workspace.Refresh()
                put(ns, "Text color", "class")
                local from, to = letters(ns, f.text[t])
                if f.text[t]:IsShown() then check(t, { ["Gradient start"] = from, ["Gradient end"] = to }) end
                put(ns, "Text color", "custom")
                check(t, { ["Solid color"] = select(2, letters(ns, f.text[t])) })
                put(ns, "Text color", "classdark")
                check(t .. " dark", { ["Solid color"] = select(2, letters(ns, f.text[t])) })
            end
            inst.Set("rail.on", true)
        end
        T.eq(table.concat(bad), "")
        noErrors()
    end)
end

T.test("the live focus's power value fades in the focus's own class pair, for each new focus", function()
    local _, ns = W.load({ on = "focus", focus = W.ally({ class = "MAGE" }) })
    local inst = ns.Player.Focus
    inst.Set("showPower", true)
    inst.Set("showPowerText", true)
    inst.Set("powerText.source", "class")
    for _, class in ipairs({ "MAGE", "WARLOCK", "ROGUE" }) do
        W.refocus(W.ally({ class = class, guid = "Player-1-" .. class }))
        local from, to = letters(ns, inst.Frame().text.powerText)
        local pair = ns.Style.MaterialPair("class", class)
        T.eq(hex(ns, from) .. " " .. hex(ns, to), hex(ns, pair[1]) .. " " .. hex(ns, pair[2]), class)
    end
end)
