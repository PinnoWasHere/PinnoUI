local R = require("reach")
local P = require("parity")
local QW = require("questworld")
local Q = require("quests_world")
local W = require("window_parity")

-- The Quest tracker section's preview against the live tracker and its card (window_parity.lua).

W.test("parity windows: the tracker sample's body, header, rows, tag, progress bar and card are the live ones", function()
    local quests = { unpack(Q.QUESTS) }
    quests[4] = QW.quest(4, "Defias", { zone = "Westfall", level = 12, pct = 45, objs = { { text = "Driven back: 45%", type = "progressbar" } } })
    local _, ns, qns = Q.load({ quests = quests })
    Q.settle()
    local Tr = qns.Tracker
    Q.layoutBox(ns, Tr)
    qns.Clicks.Do("details", Q.trackerRow(Tr, 1).block.quest)
    Q.settle()
    local card, holder, header = qns.Details.card, Tr.holder, Q.header(Tr)
    local native = W.native(holder)
    for r in pairs(W.native(card)) do native[r] = true end
    Q.set(ns, "enabled", true)
    Q.layoutBox(ns, Tr)

    -- The row with the progress bar: Daylight UI dims the others, their bars too (3.1).

    local row = Q.trackerRow(Tr, 4)
    row:GetScript("OnEnter")(row)
    Q.settle()
    local over = ns.Windows.StandIn(row.hi)

    -- The fake game gives the scrolled list no room, so its clip would leave nothing of a row.

    local p = row:GetParent()
    while p do
        if p.SetClipsChildren then p:SetClipsChildren(false) end
        p = p:GetParent()
    end
    local tint
    for _, r in ipairs({ header:GetRegions() }) do if not native[r] then tint = r end end
    T.truthy(tint, "fixture: the header's tint")
    local body = ns.Windows.Body(holder)
    local rules = {}
    for _, r in ipairs({ card:GetRegions() }) do
        local _, at = r:GetPoint(1)
        if not native[r] and at and at.__type == "FontString" then rules[#rules + 1] = r end
    end
    T.eq(#rules, 2, "fixture: a rule under each heading")
    local tag, bar = Q.trackerRow(Tr, 1).lines.title.tag, nil
    for _, l in pairs(Q.trackerRow(Tr, 4).lines) do if l.kind == "bar" then bar = l.bar end end
    T.truthy(bar, "fixture: a progress bar")

    -- The client crops a status bar's texture to its value; the fake game does not.

    bar:GetStatusBarTexture():SetTexCoord(0, 0.45, 0, 1)
    local cases = {
        { name = "body", frame = holder, box = body, only = W.of(holder), part = "shell", state = { tracker = true } },
        { name = "header rule", frame = header, box = header.rule, takes = { header.rule }, only = W.just(header.rule), flat = true,
            part = "top", state = { key = "rule", tracker = true, color = function(v) return v.tracker.quests.color end } },
        { name = "header tint", frame = header, box = tint, only = W.just(tint), flat = true, part = "tint", state = { x = 99, y = 99 } },
        { name = "hovered row", frame = row, box = over, only = W.just(over), flat = true, part = "row", state = { hot = true } },
        { name = "card", frame = card, only = W.of(card, rules[1], rules[2]), part = "shell", state = { tracker = true } },
        { name = "card's section rule", frame = card, box = rules[1], only = W.just(rules[1]), flat = true, part = "bottom",
            state = { key = "section" } },
        { name = "progress bar", frame = bar, takes = { bar:GetStatusBarTexture() }, part = "objective", state = { share = 0.45 } },
    }
    local layers = {}
    for _, l in ipairs(ns.Style.WINDOW.layers) do layers[#layers + 1] = l end
    for _, l in ipairs(ns.Style.WINDOW.tracker) do layers[#layers + 1] = l end

    -- A quest's tag is one box of Daylight UI's, leaned by masks, and a strip a pixel in the sample. Its corners are
    -- the live box's, leaned by Daylight UI's own cut, and each strip has the live box's paint.

    local box = CreateFrame("Frame", nil, UIParent)
    box:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    box:SetScale(tag:GetEffectiveScale() / UIParent:GetEffectiveScale())
    box:SetSize(tag:GetWidth(), tag:GetHeight())
    local paint = ns.WindowPreview.Parts.tag(box, {})
    local function lean()
        paint(ns.WindowPreview.Values())
        local out = {}
        local live, strips = R.vc(tag.fill), P.Pieces({ frames = { box } })
        if live[4] <= 0 then return #strips > 0 and { "tag: drawn at 0" } or out end
        local px, w, h, cut = ns.Geometry.Px(box, 1), box:GetWidth(), box:GetHeight(), qns.Look.TagCut(tag)
        if math.abs(#strips * px - h) > px then out[1] = ("tag: %d strips for %.2f"):format(#strips, h) end
        for i, p in ipairs(strips) do
            local at = cut * (1 - (i - 0.5) / #strips)
            if math.abs(p.at[1] - at) > 0.51 * px or math.abs(p.at[1] + p.at[3] - (w - cut + at)) > 0.51 * px then
                out[#out + 1] = ("tag: strip %d from %.2f, %.2f wide, not from %.2f"):format(i, p.at[1], p.at[3], at)
            end
            for c = 1, 4 do
                if math.abs(p.color[c] - live[c]) > 1e-4 then out[#out + 1] = "tag: strip " .. i .. " in another paint" break end
            end
        end
        return out
    end
    W.check(ns, native, cases, layers, function() Q.settle(2) end, lean)
end)
