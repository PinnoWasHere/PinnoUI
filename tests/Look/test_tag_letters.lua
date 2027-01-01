local stub = require("stub")
local W = require("banner_world")

-- Dark letters in the title face are drawn twice (Render.TextColor), so a tag's words are as heavy as in the drawings.

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

-- The stub keeps a text's shadow and does not tell it.
local function told(fs)
    function fs:GetShadowOffset() return unpack(self.__shadowOffset or { 0, 0 }) end
    function fs:GetShadowColor() return unpack(self.__shadowColor or { 0, 0, 0, 0 }) end
    return fs
end

-- fs has its second drawing: a shadow in its own color, a px to the right.
local function heavy(ns, fs, what)
    told(fs)
    local r, g, b = fs:GetTextColor()
    local x, y = fs:GetShadowOffset()
    local sr, sg, sb, sa = fs:GetShadowColor()
    T.truthy(math.max(r, g, b) <= ns.Style.TAG_LETTERS.dark, what .. ": dark letters")
    T.near(x, ns.Geometry.Px(fs, 1), 0.001, what .. ": a px beside")
    T.eq(y, 0, what)
    T.near(sr + sg + sb, r + g + b, 0.001, what .. ": in their own color")
    T.truthy(sa > 0.9, what .. ": as strong")
end

T.test("tag letters: every banner's tag has them heavy", function()
    local w = W.load()
    for _, id in ipairs({ "level", "death", "zone", "pull", "rep" }) do
        w:show(id)
        local texts = w:part(id).texts
        heavy(w.ns, texts.Tagged or texts.Number, id)      -- the level up's tag has the level
    end
    noErrors()
end)

T.test("tag letters: light letters, another face and a chosen shadow keep their own", function()
    local ns = W.load().ns
    local R, S = ns.Render, ns.Style
    local fs = told(R.Text(CreateFrame("Frame", nil, UIParent)))
    R.Font(fs, S.TYPE.title.font, 14, { outline = "", shadow = false })
    R.TextColor(fs, S.COMIC.ink)
    heavy(ns, fs, "dark")
    R.Font(fs, S.TYPE.title.font, 11, { outline = "", shadow = false })
    heavy(ns, fs, "set smaller")
    R.TextColor(fs, S.COMIC.white)
    T.eq(R.Heavy(fs), false)
    T.eq((select(4, fs:GetShadowColor())), 0, "light: no shadow, as before")

    R.TextColor(fs, S.COMIC.ink)
    R.Font(fs, S.TYPE.body.font, 14, { outline = "", shadow = false })
    T.eq(R.Heavy(fs), false, "words to read are as light as they were")

    local look = { color = { 1, 0, 0 }, alpha = 0.5, x = 2, y = -2 }
    R.Font(fs, S.TYPE.title.font, 14, { outline = "", shadow = look })
    R.TextColor(fs, S.COMIC.ink)
    T.eq(R.Heavy(fs), false, "a shadow somebody chose")
    T.eq((fs:GetShadowColor()), 1)
    noErrors()
end)

T.test("tag letters: heavy again after Daylight UI cleared the shadow, or at another scale", function()
    local ns = W.load().ns
    local R, S = ns.Render, ns.Style
    local host = CreateFrame("Frame", nil, UIParent)
    local fs = told(R.Text(host))
    R.Font(fs, S.TYPE.title.font, 14, { outline = "", shadow = false })
    R.TextColor(fs, S.COMIC.ink)
    fs:SetShadowColor(0, 0, 0, 0)
    R.TextColor(fs, S.COMIC.ink)
    heavy(ns, fs, "cleared")
    host:SetScale(0.5)
    R.TextColor(fs, S.COMIC.ink)
    heavy(ns, fs, "smaller")
    noErrors()
end)

T.test("tag letters: the copies in a heavy line are drawn once", function()
    local w = W.load()
    w:show("pull")
    for _, t in ipairs(w.ns.Burst.LineOf(w:part("pull").texts.Number)) do T.eq(w.ns.Render.Heavy(t), false) end
    noErrors()
end)
