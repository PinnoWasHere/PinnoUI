-- Small boxes of the settings window in draw lists: the search field with its sweep, and the line round a part of the preview. The window
-- itself is Sheet's (Look/Sheet.lua). Each builder returns a list for Render.Execute, its colors in the list's own context.

local _, ns = ...
if not ns.ready then return end

local Style = ns.Style

local Shell = {}
ns.Shell = Shell

-- A new list with its colors by name; host names the view that draws it.
local function begin(host)
    local ctx = Style.PanelContext()
    ctx.host, ctx.n = host, 0
    return ctx
end

-- Adds an item in color c.
local function put(ctx, key, x, y, w, h, c, alpha, sub, o)
    if w <= 0 or h <= 0 then return end
    local it = { key = key, host = ctx.host, role = "body", layer = o and o.layer or "BACKGROUND", sub = sub or 0,
        x = x, y = y, w = w, h = h, alpha = alpha or 1, tint = { a = key }, grad = o and o.grad, file = o and o.file }
    ctx.colors[key] = c
    ctx[#ctx + 1] = it
    return it
end

-- == Search ==

function Shell.SearchField(host, w, h)
    local ctx, ink = begin(host), Style.COMIC.ink
    put(ctx, "fill", 0, 0, w, h, Style.SHELL.field, 1, 0)
    put(ctx, "rimT", 0, 0, w, 1, ink, 1, 1)
    put(ctx, "rimB", 0, h - 1, w, 1, ink, 1, 1)
    put(ctx, "rimL", 0, 0, 1, h, ink, 1, 1)
    put(ctx, "rimR", w - 1, 0, 1, h, ink, 1, 1)
    return ctx
end

-- The Inset Sweep over the field, whole: its rim and its wash in the accent.
function Shell.SearchSweep(host, w, h, accent)
    local W = Style.SHELL.search.wash
    local ctx = begin(host)
    put(ctx, "wash", 1, 1, w - 2, h - 2, accent, 1, 0, { grad = { "HORIZONTAL", 1, 1, W[1], W[2] } })
    put(ctx, "rimT", 0, 0, w, 1, accent, 1, 1)
    put(ctx, "rimB", 0, h - 1, w, 1, accent, 1, 1)
    put(ctx, "rimL", 0, 1, 1, h - 2, accent, 1, 1)
    put(ctx, "rimR", w - 1, 1, 1, h - 2, accent, 1, 1)
    return ctx
end

-- The line, t px wide, round the part of a preview under the pointer.
function Shell.Reveal(host, w, h, t, accent)
    local ctx = begin(host)
    put(ctx, "top", 0, 0, w, t, accent)
    put(ctx, "bottom", 0, h - t, w, t, accent)
    put(ctx, "left", 0, t, t, h - 2 * t, accent)
    put(ctx, "right", w - t, t, t, h - 2 * t, accent)
    return ctx
end
