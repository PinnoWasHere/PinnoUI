local stub = require("stub")

-- A fake game for Daylight UI's Tooltip module: the game's GameTooltip with its lines, the
-- compare tooltips beside it, its status bar and fonts, the data processor's post-calls, and
-- the default anchor. A tooltip is filled as the game fills one: a new owner clears it, the
-- lines go in, the post-calls run, then it shows.

local W = {}

local post = {}

-- The game's own line texts, <name>TextLeft<i> and <name>TextRight<i>, made as they are used.
local function lineText(tip, side, i)
    local key = tip:GetName() .. "Text" .. side .. i
    local fs = rawget(_G, key)
    if not fs then
        fs = tip:CreateFontString(key)

        -- SharedTooltipTemplates.xml: the first line in the header's font, the others in the text's.

        fs:SetFontObject(_G[i == 1 and "GameTooltipHeaderText" or "GameTooltipText"])
        _G[key] = fs
    end
    return fs
end

function W.lines(tip)
    tip.__n = 0
    function tip:NumLines() return self.__n end
    function tip:ClearLines()
        for i = 1, self.__n do
            for _, side in ipairs({ "Left", "Right" }) do
                local fs = lineText(self, side, i)
                fs:SetText(nil)
                fs.__secretAspect = nil
            end
        end
        self.__n = 0
    end
    function tip:AddDoubleLine(l, r, lr, lg, lb, rr, rg, rb)
        self.__n = self.__n + 1
        local left, right = lineText(self, "Left", self.__n), lineText(self, "Right", self.__n)
        left:SetText(l)
        left:SetTextColor(lr or 1, lg or 1, lb or 1)
        right:SetText(r)
        right:SetTextColor(rr or 1, rg or 1, rb or 1)
    end
    function tip:AddLine(t, r, g, b) self:AddDoubleLine(t, nil, r, g, b) end
    function tip:SetOwner(owner, anchor)
        self.__owner, self.__anchor = owner, anchor
        self:ClearLines()
        local cleared = self:GetScript("OnTooltipCleared")
        if cleared then cleared(self) end
    end
    function tip:GetOwner() return self.__owner end
    function tip:GetAnchorType() return self.__anchor end
    stub.TooltipSizes(tip)
    return tip
end

-- The data a fill hands the post-calls, and its kind.
local function postCalls(tip, kind, data)
    data = data or { type = kind }
    for _, f in ipairs(post.ALL or {}) do f(tip, data) end
    for _, f in ipairs(post[kind] or {}) do f(tip, data) end
end

function W.world()
    post = {}
    Enum.TooltipDataType = { Item = 0, Spell = 1, Unit = 2 }
    _G.TooltipDataProcessor = {
        AllTypes = "ALL",
        AddTooltipPostCall = function(kind, f)
            post[kind] = post[kind] or {}
            table.insert(post[kind], f)
        end,
    }
    local tip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
    tip.NineSlice = CreateFrame("Frame", nil, tip)
    W.lines(tip)
    function tip:GetUnit() return self.__unitName, self.__unit end
    function tip:GetItem() return nil, self.__link end
    -- The game's SetUnit and SetHyperlink fill the tooltip and run the post-calls; the caller
    -- shows it.
    function tip:SetUnit(unit)
        local u = stub.units[unit] or {}
        self:ClearLines()
        self.__unit, self.__unitName = unit, u.name
        self:AddLine(u.name or unit)
        self:AddLine("Level 60")
        postCalls(self, Enum.TooltipDataType.Unit)
    end
    function tip:SetHyperlink(link)
        self:ClearLines()
        self:AddLine(link)
        self:AddLine("Instant")
        postCalls(self, Enum.TooltipDataType.Spell)
    end
    tip:SetScript("OnShow", function(self) self:ClearPadding() end)
    tip:SetScript("OnHide", function(self) self:ClearPadding(); GameTooltip_ClearMoney(self) end)
    tip:SetScript("OnTooltipCleared", function(self) GameTooltip_ClearMoney(self) end)
    tip:Hide()
    tip.shoppingTooltips = { W.lines(stub.CompareTooltip("ShoppingTooltip1")),
        W.lines(stub.CompareTooltip("ShoppingTooltip2")) }
    CreateFrame("StatusBar", "GameTooltipStatusBar", tip)
    for _, n in ipairs({ "GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall" }) do
        local f = stub.NewWidget("Font", n)
        function f:SetFont(file, size, flags) self.__font = { file, size, flags } end
    end
    local spot = CreateFrame("Frame", "GameTooltipDefaultContainer", UIParent)
    spot:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -100, 100)
    _G.GameTooltip_SetDefaultAnchor = function(t, parent)
        t:SetOwner(parent, "ANCHOR_NONE")
        t:ClearAllPoints()
        t:SetPoint("BOTTOMRIGHT", spot)
    end
    stub.units = stub.units or {}
    stub.units.player = stub.units.player or { name = "Pinno", class = "WARRIOR", isPlayer = true }
    stub.units.mouseover = { name = "Jaina", class = "MAGE", isPlayer = true }
end

-- Fills GameTooltip as the game does and shows it: lines (text, or { left, right, ... }), then
-- set(tip) for anything else, the post-calls (data: the client's own, its type alone when nil), the Show.
function W.fill(kind, lines, set, data)
    local tip = GameTooltip
    tip:SetOwner(UIParent, "ANCHOR_NONE")
    for _, t in ipairs(lines) do
        if type(t) == "table" then tip:AddDoubleLine(unpack(t)) else tip:AddLine(t) end
    end
    if set then set(tip) end
    postCalls(tip, kind, data)
    tip:Show()
    return tip
end

-- One frame of GameTooltip's own update (Daylight UI's card follows its lines there).
function W.update(tip)
    tip = tip or GameTooltip
    local f = tip:GetScript("OnUpdate")
    if f then f(tip, 0.02) end
end

-- Loads Daylight UI with its Tooltip module and PenUltimate UI. style: the saved tooltip look
-- ("rich", "simple", "verysimple"; nil: a new profile, Rich). o.version: Daylight UI's version;
-- o.before: more of the world.
function W.load(style, o)
    o = o or {}
    local DUI, ns = stub.LoadPlugin({ module = true, tooltip = true, before = function()
        stub.addonMeta.DaylightUI = { Version = o.version or "3.4" }
        W.world()
        if o.before then o.before() end
    end })
    stub.RunTimers()
    if style then
        DUI:Set("Tooltip", "style", style)
        stub.RunTimers()
    end
    W.ns = ns
    return DUI, ns, stub.tooltip
end

-- PenUltimate UI's own pieces on shell s (Daylight.Tooltips.Own), or nil.
function W.own(s)
    local T = W.ns and W.ns.Daylight and W.ns.Daylight.Tooltips
    return T and T.Own(s) or nil
end

-- PenUltimate UI's ring pieces on shell s (edges, corners, the cut's line) and skirt pieces, as
-- name -> region, and every region and mask of its own as a set.
function W.ownPieces(s)
    local o = W.own(s)
    local ring, skirt, set = {}, {}, {}
    if not o then return ring, skirt, set end
    for k, t in pairs(o.ring) do ring["ring." .. k] = t end
    for k, t in pairs(o.rim) do ring["rim." .. k] = t end
    for k, t in pairs(o.soft) do ring["soft." .. k] = t end
    if o.line then ring.line = o.line end
    for k, t in pairs(o.skirt) do skirt["skirt." .. k] = t end
    for k, b in pairs(o.bars) do
        skirt["bar." .. k .. ".1"], skirt["bar." .. k .. ".2"] = b[1], b[2]
    end
    for _, t in ipairs(o.all) do set[t] = true end
    set[o.at] = true
    for _, m in pairs(o.holes) do set[m] = true end
    if o.outer then set[o.outer], set[o.inner] = true, true end
    local print = o.print
    if print then
        for _, t in pairs(print.line) do set[t] = true end
        for _, t in pairs(print.drop) do set[t] = true end
        if print.leanLine then set[print.leanLine] = true end
        if print.leanDrop then set[print.leanDrop] = true end
    end
    return ring, skirt, set
end

-- == What the tests read ==

-- Daylight UI's border pieces on shell s (Style.lua 1286-1337, 2206-2225): the outline's (with the
-- cut's line and an edge's gradient stop pieces) and the band's (with its lit line and the cut's
-- band line), each as name -> texture.
function W.pieces(s)
    local outline, band = {}, {}
    local S = _G.DaylightUI.Style
    local function add(into, name, set)
        for k, t in pairs(set or {}) do
            into[name .. "." .. tostring(k)] = t
            for i, piece in ipairs(S.EdgePieces(t) or {}) do into[name .. "." .. tostring(k) .. ".stop" .. i] = piece end
        end
    end
    for _, name in ipairs({ "border", "fillet", "slantFill" }) do add(outline, name, s[name]) end
    for _, name in ipairs({ "band", "bandCap", "bandSlant", "lineSlant" }) do add(band, name, s[name]) end
    if s.lit then band.lit = s.lit end
    if s.cutEdge then
        outline["cut.outline"] = s.cutEdge.outline
        band["cut.band"] = s.cutEdge.band
    end
    return outline, band
end

local function visible(t) return t:IsShown() and t:GetAlpha() > 0 end

-- Shell s's border as drawn, Daylight UI's outline and PenUltimate UI's ring together: n pieces
-- showing at alpha over 0, the first's color, their strongest and weakest alpha, whether all are
-- one color and alpha, the band's strongest alpha, and ring: how many of them are PenUltimate UI's.
-- matches(c, a): the border in color c at alpha a and the band clear.
function W.edge(s)
    local outline, band = W.pieces(s)
    local ring = W.ownPieces(s)
    for k, t in pairs(ring) do if not k:find("^soft") then outline["own." .. k] = t end end   -- the rows it fills
    local e = { n = 0, alpha = 0, low = 1, band = 0, uniform = true, ring = 0 }
    for k, t in pairs(outline) do
        if visible(t) and (select(4, t:GetVertexColor()) or 1) > 0 then
            if k:find("^own%.") then e.ring = e.ring + 1 end
            local r, g, b, a = t:GetVertexColor()
            a = a or 1
            e.n = e.n + 1
            if e.color then
                local c = e.color
                if math.abs(c[1] - r) + math.abs(c[2] - g) + math.abs(c[3] - b) + math.abs(e.alpha - a) > 1e-4 then
                    e.uniform = false
                end
            else
                e.color = { r, g, b }
            end
            e.alpha, e.low = math.max(e.alpha, a), math.min(e.low, a)
        end
    end
    for _, t in pairs(band) do
        if visible(t) then e.band = math.max(e.band, select(4, t:GetVertexColor()) or 1) end
    end
    function e.matches(c, a)
        if e.n == 0 or not e.uniform or e.band ~= 0 then return false end
        for i = 1, 3 do if math.abs(e.color[i] - c[i]) > 1e-4 then return false end end
        return math.abs(e.alpha - a) < 1e-6
    end
    return e
end

-- Every border piece's color and shown state on shell s, and each of PenUltimate UI's pieces that
-- shows: name -> text.
function W.colors(s)
    local out = {}
    local outline, band = W.pieces(s)
    for _, set in ipairs({ outline, band }) do
        for k, t in pairs(set) do
            out[k] = table.concat({ t:GetVertexColor() }, ",") .. "|" .. tostring(t:IsShown()) .. "|" .. tostring(t:GetAlpha())
        end
    end
    local ring, skirt = W.ownPieces(s)
    for _, set in ipairs({ ring, skirt }) do
        for k, t in pairs(set) do
            if t:IsShown() then out["own." .. k] = "shown" end
        end
    end
    return out
end

-- The light Daylight UI draws along the top of shell s's tooltip, and the run of light over it: a list.
function W.light(s)
    local out = { s.tipLight }
    local f = s:GetParent()
    if rawget(f, "shell") == s and f.light then
        for _, t in ipairs(f.light.SetParent and { f.light } or f.light) do out[#out + 1] = t end
        for _, t in ipairs(f.sweep and f.sweep.halves or {}) do out[#out + 1] = t end
    end
    return out
end

local function gradient(t)
    local g = t.__gradient
    if type(g) ~= "table" then return "" end
    local out = {}
    for i = 1, 3 do
        local v = g[i]
        out[#out + 1] = type(v) == "table" and table.concat({ v.r or 0, v.g or 0, v.b or 0, v.a or 1 }, ",") or tostring(v)
    end
    return table.concat(out, ";")
end

-- What frame f shows apart from its border's colors: every region and child under it (shown
-- state, alpha, anchors, texture asset, layer, blend, mask count, text), and every color but those
-- of a shell's border pieces. A heavy band's lit line (the band's own top light, which goes with
-- the band) counts as a color. skip: frames left out.
-- PenUltimate UI's own pieces and masks are left out, so mask counts are of Daylight UI's. So is the light along
-- the top, which goes with the border (W.light, test_tooltips_white_edge.lua). A plain tooltip's first line is out of sight while
-- PenUltimate UI writes its words (test_tip_title.lua): it is read as shown.
function W.look(f, skip)
    skip = skip or {}
    local border, mine = {}, {}
    for s in _G.DaylightUI.Style.Shells() do
        local outline, band = W.pieces(s)
        for _, t in pairs(outline) do border[t] = true end
        for _, t in pairs(band) do border[t] = true end
        if s.lit then border[s.lit] = "lit" end
        local _, _, set = W.ownPieces(s)
        for t in pairs(set) do mine[t] = true end
        for _, t in ipairs(W.light(s)) do mine[t] = true end
    end
    local own = W.ns and W.ns.TipTitle.Of(f)
    local written = {}
    if own then
        mine[own.name], mine[own.side], mine[own.line] = true, true, true
        if own.up then written[own.left], written[own.right] = true, true end
    end
    local function masks(r)
        if not r.GetNumMaskTextures then return "nil" end
        local n = 0
        for i = 1, r:GetNumMaskTextures() do
            if not mine[r:GetMaskTexture(i)] then n = n + 1 end
        end
        return tostring(n)
    end
    local out = {}
    local function anchors(r)
        local a = {}
        for i = 1, r:GetNumPoints() do
            local p, rel, relP, x, y = r:GetPoint(i)
            a[#a + 1] = table.concat({ tostring(p), tostring(rel), tostring(relP), tostring(x), tostring(y) }, ",")
        end
        return table.concat(a, ";")
    end
    local function walk(frame, path)
        if skip[frame] then return end
        out[path] = table.concat({ tostring(frame:IsShown()), tostring(frame:GetAlpha()), anchors(frame),
            tostring(frame.GetFrameLevel and frame:GetFrameLevel()) }, "|")
        local i = 0
        for _, r in ipairs({ frame:GetRegions() }) do
            if mine[r] then goto next end
            i = i + 1
            local e = { r:GetObjectType(), border[r] == "lit" and "" or tostring(r:IsShown()),
                written[r] and "1" or tostring(r:GetAlpha()), anchors(r) }
            if r:GetObjectType() == "FontString" then
                e[#e + 1] = tostring(stub.Text(r))
                e[#e + 1] = table.concat({ r:GetTextColor() }, ",")
            elseif r:GetObjectType() == "Texture" then
                e[#e + 1] = tostring(r:GetTexture())
                e[#e + 1] = table.concat({ r:GetDrawLayer() }, ",")
                e[#e + 1] = tostring(r:GetBlendMode())
                e[#e + 1] = masks(r)
                if not border[r] then
                    e[#e + 1] = table.concat({ r:GetVertexColor() }, ",")
                    e[#e + 1] = r.__color and table.concat(r.__color, ",") or ""
                    e[#e + 1] = gradient(r)
                end
            end
            out[path .. "/r" .. i] = table.concat(e, "|")
            ::next::
        end
        for i, c in ipairs({ frame:GetChildren() }) do walk(c, path .. "/c" .. i) end
    end
    walk(f, "")
    return out
end

-- Counts calls PenUltimate UI's own files make into Daylight UI's internals the tooltips' border could
-- reach: Style, Pixel, ShellGlow, SafeReturn, SafeCall and the Tooltip module's tables. stop() puts
-- them back.
function W.spyInternals(DUI)
    local H = require("pu_harness")
    local spy = { n = 0, seen = {} }
    local undo = {}
    local function note(name)
        local i = debug.getinfo(3, "S")
        if i and H.IsPluginFile(i.source) then
            spy.n = spy.n + 1
            spy.seen[name] = true
        end
    end
    local function wrap(t, prefix)
        if type(t) ~= "table" then return end
        for k, f in pairs(t) do
            if type(f) == "function" then
                undo[#undo + 1] = { t, k, f }
                t[k] = function(...)
                    note(prefix .. k)
                    return f(...)
                end
            end
        end
    end
    wrap(DUI.Style, "Style.")
    wrap(DUI.Pixel, "Pixel.")
    wrap(DUI.ShellGlow, "ShellGlow.")
    for _, k in ipairs({ "SafeReturn", "SafeCall" }) do
        local f = DUI[k]
        undo[#undo + 1] = { DUI, k, f }
        DUI[k] = function(...) note(k); return f(...) end
    end
    local TT = stub.tooltip
    for _, name in ipairs({ "Tooltip", "RichPanel", "RichPill", "TipGhost" }) do wrap(TT[name], name .. ".") end
    function spy.stop()
        for i = #undo, 1, -1 do
            local u = undo[i]
            u[1][u[2]] = u[3]
        end
    end
    function spy.names()
        local n = {}
        for k in pairs(spy.seen) do n[#n + 1] = k end
        table.sort(n)
        return table.concat(n, " ")
    end
    return spy
end

-- The Tooltips page opened: its controls by label.
function W.page(ns)
    ns.Workspace.Open("tooltips")
    local byLabel = {}
    local sw = ns.Workspace.Window().switch
    if sw then byLabel[sw.o.label] = sw end
    for _, row in ipairs(ns.Workspace.Window().page.rows) do
        for _, c in ipairs(row.controls or {}) do
            local label = c and (c.o.label or c.text and c.text:GetText())
            if label then byLabel[type(label) == "function" and label() or label] = c end
        end
    end
    return byLabel
end

-- Lua instructions f runs, every VM instruction counted with the JIT off: all of them, and those in
-- PenUltimate UI's own files. PU_PROFILE prints PenUltimate UI's busiest functions.
function W.cost(f)
    local H = require("pu_harness")
    local hasJit = type(jit) == "table"
    if hasJit then
        jit.off()
        jit.flush()
    end
    local all, ours = 0, 0
    local mine = {}
    debug.sethook(function()
        all = all + 1
        local i = debug.getinfo(2, "S")
        local src = i and i.source
        if src then
            local m = mine[src]
            if m == nil then
                m = H.IsPluginFile(src)
                mine[src] = m
            end
            if m then
                ours = ours + 1
                if os.getenv("PU_PROFILE") then
                    local k = src:match("[^/\\]+$") .. ":" .. tostring(i.linedefined)
                    mine[k] = (mine[k] or 0) + 1
                end
            end
        end
    end, "", 1)
    f()
    debug.sethook()
    if hasJit then jit.on() end
    if os.getenv("PU_PROFILE") then
        local keys = {}
        for k, v in pairs(mine) do if type(v) == "number" then keys[#keys + 1] = k end end
        table.sort(keys, function(x, y) return mine[x] > mine[y] end)
        for i = 1, math.min(20, #keys) do print("        ", keys[i], mine[keys[i]]) end
    end
    return all, ours
end

return W
