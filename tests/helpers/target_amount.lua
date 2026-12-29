local stub = require("stub")
local W = require("target_world")
local clip = require("chat_clip")
local Face = require("rail_face")
local mob, load, retarget = W.mob, W.load, W.retarget

-- The Target's amount against its rails, for test_target_rail_amount and _b
-- (docs/tasks/p1-target-rail-two.yaml, corrections round two, findings 1, 2 and 7). It measures
-- the amount's displayed text with its own width model, the fake's metric of 7 units a letter
-- (DUI-pin tests/stub.lua), on the plain text the font string shows, secret or not. It never
-- asks the frame for a width.

local M = {}
local LETTER = 7

function M.rect(r)
    local l, rr, t, b = clip.Screen(r)
    if not l then return nil end
    return { l = l, r = rr, t = t, b = b }
end

function M.unit(ns, f) return ns.Geometry.Px(f.frame, 1) * f.frame:GetEffectiveScale() end

-- The strings that draw the amount: its font string, and the gradient twin over it when the text
-- color is a Gradient. Each draws the whole text, so each is measured.
local function drawers(ns, f)
    local list = { f.text.amount }
    local g = ns.Render.TextGradientState(f.text.amount)
    if g.on and g.top then list[2] = g.top end
    return list
end

-- One drawing string's box on screen: its anchor and its displayed text's width by the model. A
-- font string with a set width and word wrap off draws at most that width, one line: the client
-- cuts a longer text inside it with "...".
local function amountBox(ns, f, fs)
    if not fs:IsShown() then return nil end
    local text = stub.Text(fs) or ""
    local w = #text * LETTER * fs:GetEffectiveScale()
    local set = fs:GetWidth()
    if not fs:CanWordWrap() and type(set) == "number" and set > 0 then w = math.min(w, set * fs:GetEffectiveScale()) end
    local a = M.rect(fs)
    local point = rawget(fs, "__points")[1][1]
    local l
    if point:find("RIGHT") then l = a.r - w elseif point:find("LEFT") then l = a.l else l = (a.l + a.r) / 2 - w / 2 end
    return { l = l, r = l + w, t = a.t, b = a.t - f.boxes.amount.px * M.unit(ns, f), text = text }
end

local function overlap(a, b)
    return a.l < b.r - 1e-6 and b.l < a.r - 1e-6 and a.b < b.t - 1e-6 and b.b < a.t - 1e-6
end

-- Each overlap of the amount with a shown rail, as lines.
function M.faults(ns, f, what, out)
    for i, fs in ipairs(drawers(ns, f)) do
        local a = amountBox(ns, f, fs)
        if a then
            for _, it in ipairs({ { f.rail, "name" }, { f.rankRail, "rank" } }) do
                local rail = it[1]
                if rail.frame:IsShown() then
                    local r = Face.rect(ns, f, rail)
                    if overlap(a, r) then
                        out[#out + 1] = ("%s: the amount's %s %q [%.2f %.2f] over the %s rail [%.2f %.2f]"):format(what,
                            i == 1 and "string" or "gradient twin", a.text, a.l, a.r, it[2], r.l, r.r)
                    end
                end
            end
        end
    end
end

local SECRET = 7654321

-- A unit whose maximum and health the client keeps secret, at full health when full.
function M.secretMob(c, max, full)
    local u = mob({ classification = c, level = c == "worldboss" and -1 or 58 })
    max = max or SECRET
    u.maxHealth, u.health = stub.Secret(max), stub.Secret(full and max or 7000000)
    u.guid = "Creature-0-1-1-1-2-0000SECRET"
    return u
end

-- The drawn width of each shown rail on f, as "name=w rank=w" in screen px.
local function railWidths(ns, f)
    local out = {}
    for _, it in ipairs({ { f.rail, "name" }, { f.rankRail, "rank" } }) do
        if it[1].frame:IsShown() then
            local r = Face.rect(ns, f, it[1])
            out[#out + 1] = ("%s=%.3f"):format(it[2], r.r - r.l)
        end
    end
    return table.concat(out, " ")
end

-- Every width 368 to 40 for rank c and amount alignment align, in four cases at each width:
-- alive, laid out dead and revived through UNIT_HEALTH with its maximum unchanged, a switch
-- from a maximum of 100 to a secret maximum of 7,654,321, and a full secret 999,999,999, the
-- widest text the format shows. The rails draw as set (D14 U4): in each case both rails show at
-- every width at the width they have at 368, whatever the amount; where the body is too narrow
-- they overlap it. Each break of that goes into out.
function M.sweep(c, align, out, step)
    local u0 = mob({ classification = c, level = c == "worldboss" and -1 or 58 })
    local _, ns = load({ target = u0 })
    local inst = ns.Player.Target
    retarget(u0)
    inst.Set("showAmount", true)
    inst.Set("amount.align", align)
    local f = inst.Frame()
    local revived, overlaps, first = 0, {}, {}
    local function check(what, case)
        local got = railWidths(ns, f)
        first[case] = first[case] or got
        if got ~= first[case] then out[#out + 1] = ("%s: rails %s, at 368 %s"):format(what, got, first[case]) end
        if c ~= "normal" and not f.rankRail.frame:IsShown() then out[#out + 1] = what .. ": no rank rail" end
        if not f.rail.frame:IsShown() then out[#out + 1] = what .. ": no name rail" end
        M.faults(ns, f, what, overlaps)
    end
    for w = 368, 40, -(step or 1) do
        local what = ("%s %s width %d"):format(c, align, w)
        inst.Set("w", w)
        check(what .. " alive", "alive")

        stub.units.target.dead, stub.units.target.health = true, 0
        stub.FireEvent("UNIT_HEALTH", "target")
        inst.Set("w", w + 1)
        inst.Set("w", w)
        stub.units.target.dead, stub.units.target.health = nil, 64
        stub.FireEvent("UNIT_HEALTH", "target")
        if f.text.amount:IsShown() then revived = revived + 1 end
        check(what .. " revived", "alive")

        retarget(M.secretMob(c))
        check(what .. " secret maximum", "secret")
        retarget(M.secretMob(c, 999999999, true))
        check(what .. " widest", "widest")
        retarget(u0)
    end
    T.truthy(revived > 0, c .. " " .. align .. ": the revived amount shows")
    print(("%s %s: %d cases with the amount over a rail"):format(c, align, #overlaps))
    T.eq(table.concat(stub.errors, "\n"), "")
end


M.SECRET = SECRET
return M
