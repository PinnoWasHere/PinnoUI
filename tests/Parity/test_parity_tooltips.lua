local L = require("tooltips_parity")

-- The Tooltips page's preview is what a live tooltip draws in PinnoUI's border (D17; tooltips_parity.lua): every
-- control in each of Daylight UI's three looks, and its own tooltip settings with them.

local GONE = "hidden: PinnoUI draws the border"
for _, style in ipairs({ "rich", "simple", "verysimple" }) do
    T.test("parity: tooltips, every control, " .. style, function()
        local w = L.load(style)
        w:whole("tooltips", "General", { { "^Borders and background / Heavy border$", GONE }, { "^Borders and background / Accent gradient border$", GONE },
            { "^Borders and background / Border opacity$", GONE }, { "^Borders and background / Border color$", GONE },
            { "^Borders and background / Custom border color$", GONE } })
        w:told(L.KNOWN)
        w:clean(style)
    end)
end

local function tip(key, v)
    return { key .. " = " .. tostring(v), function(w) w.DUI:Set("Tooltip", key, v) end }
end
local function page(label, v)
    return { label .. " = " .. tostring(v), function(w) w:put("tooltips", "General", label, v) end }
end

T.test("parity: tooltips, Daylight UI's tooltip settings one after another, thin and thick", function()
    local w = L.load("rich")
    w:open("tooltips", "General")
    w:pairsOf("tooltips", { page("Border size (px)", 1), page("Border size (px)", 5) }, {
        tip("scale", 0.7), tip("scale", 1.5), tip("scale", 1), tip("textSize", 16), tip("titleSize", 20), tip("smallSize", 8),
        tip("cardLight", false), tip("cardWash", false), tip("cardCut", false), tip("cardCut", true), tip("cardRows", "compact"),
        tip("cardWidth", 1.3), tip("pieces.item.quote", false), tip("layout.item", "stats|numbers,effects|foot"),
        tip("frameStyle.global", false), tip("frameStyle.borderPx", 1), tip("frameStyle.borderPx", 8),
        tip("style", "simple"), tip("style", "verysimple"), tip("qualityBorder", false), tip("style", "rich"),
        tip("frameStyle.global", true), tip("qualityBorder", true),
    })
    w:clean("tooltips")
end)

T.test("parity: tooltips, the plain looks with each size, their lines short or whole, on both borders", function()
    for _, style in ipairs({ "simple", "verysimple" }) do
        local w = L.load(style)
        w:open("tooltips", "General")
        w:pairsOf(style, { page("Border size (px)", 1), page("Border size (px)", 4) }, {
            tip("titleSize", 20), tip("titleSize", 10), tip("textSize", 17), tip("textSize", 9), tip("greenStats", false), tip("itemLevel", true),
            tip("greenStats", true), tip("scale", 1.4), tip("qualityBorder", false), tip("frameStyle.global", false),
            tip("frameStyle.borderPx", 7), tip("media.title", "friz"), tip("qualityBorder", true),
        })
        w:clean(style)
    end
end)

T.test("parity: tooltips, classes and windows of other scales", function()
    for _, class in ipairs({ "MAGE", "PRIEST" }) do
        local w = L.load("rich", { class = class })
        w:open("tooltips", "General")
        for _, k in ipairs({ 0.8, 1, 1.25 }) do
            w:windowAt(k)
            w:check(class .. " in a window at " .. k)
        end
        w:clean(class)
    end
end)

T.test("tooltips preview: off and with the windows off it says so, and makes no live shell", function()
    local w = L.load("rich", { on = false })
    w:open("tooltips", "General")
    T.eq(w.ns.Tooltips.State(), "off")
    T.eq(w.ns.Tooltips.Dressed(), 0, "no live shell dressed")
    T.truthy(w.ns.Daylight.Tooltips.Own(w.ns.WorkspaceTooltipPreview.Last().shell), "the sample wears the border")
    T.truthy(w:note():find("Off:", 1, true), w:note())
    w.ns.Daylight.SetOwn("tooltips.enabled", true)
    w.ns.Daylight.SetOwn("windows.enabled", false)
    w:open("tooltips", "General")
    T.truthy(w:note():find("PinnoUI windows are off", 1, true), w:note())
    T.eq(w.ns.Workspace.Window().world.frame:GetAlpha(), w.ns.Workspace.OFF.alpha, "dimmed")
end)

T.test("parity: tooltips, Daylight UI's General scale, in each look", function()
    for _, style in ipairs({ "rich", "simple", "verysimple" }) do
        L.load(style):generalScale("tooltips", nil, function() return GameTooltip:GetEffectiveScale() end)
    end
end)
