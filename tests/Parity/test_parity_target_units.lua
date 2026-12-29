local U = require("unit_parity")

-- The Target type picker (D15, D28): every NPC and a player of every class on the Target's pages, against a live target
-- of that kind.

local ALL = {}
for _, rank in ipairs({ "normal", "rare", "elite", "rareelite", "worldboss" }) do
    for _, reaction in ipairs({ "hostile", "neutral", "friendly", "tapped" }) do
        ALL[#ALL + 1] = { type = "npc", reaction = reaction, rank = rank }
    end
end
ALL[#ALL + 1] = { type = "player" }
for _, class in ipairs(U.CLASSES) do ALL[#ALL + 1] = { type = "player", class = class } end

for _, at in ipairs({ { "target", "General" }, { "target", "Combo points" }, { "portraits", "Target" } }) do
    T.test(("parity: every target the picker offers, %s, %s"):format(at[1], at[2]), function()
        local w = U.load({ class = "ROGUE", combo = true, before = function(w)
            w.ns.Daylight.SetOwn("portraits.enabled", true)
            for k, v in pairs({ showPowerText = true, showAmount = true, ["rail.on"] = at[1] == "portraits", showClassLabel = true }) do
                w:key("target", k, v)
            end
        end })
        w:open(at[1], at[2])
        w.found, w.count = {}, 0
        for _, u in ipairs(ALL) do
            w:unit(u)
            for _, h in ipairs({ "full", "combat" }) do
                w:health(h)
                w.count = w.count + 1
                local d = w:diff("target")
                if #d > 0 then w.found[#w.found + 1] = { at = U.says(u) .. ", " .. h, d = d } end
            end
        end
        U.clean(w, at[2])
    end)
end
