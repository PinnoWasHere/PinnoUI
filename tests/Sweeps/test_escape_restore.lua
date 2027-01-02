local D = require("lag_drag")
local stub = require("stub")

-- Escape in a Settings number box (docs/tasks/bug-escape-restore.yaml): a value typed live (D15)
-- goes back exactly. The stored value, the live frame and the preview are as they were, and a
-- key that followed its default or a global still follows it.

local function rawOf(id, key)
    return function(ns)
        local s = ns.Layout.Peek(id)
        return s and rawget(s, key)
    end
end

local function check(module, name, raw, setup)
    local r = D.escape(module, name, raw, setup)
    T.truthy(r.typed ~= r.start, name .. ": the typing changed the value " .. tostring(r.start) .. " " .. tostring(r.typed))
    T.eq(r.after, r.start, name .. ": Escape puts the stored value back")
    T.eq(r.raw1, r.raw0, name .. ": the saved key is as it was (nothing stored stays nothing stored)")
    T.eq(table.concat(r.stale, ", "), "", name .. ": the live frame and the preview draw the start value")
end

T.test("escape restore: Party Width, typed then Escape, is back exactly", function()
    check("party", "party / General / Width", rawOf("party", "width"))
end)

T.test("escape restore: Player Angle size, typed then Escape, is back exactly", function()
    check("player", "player / Appearance / Angle size (px)")
end)

T.test("escape restore: Party Width stored at 190 is back at 190, and one stored nowhere stays stored nowhere", function()
    local r = D.escape("party", "party / General / Width", rawOf("party", "width"), function(ns)
        ns.Party.Set("width", 190)
    end)
    T.eq(r.start, 190)
    T.eq(r.after, 190, "the stored value is back")
    T.eq(r.raw1, 190)
    local f = D.escape("party", "party / General / Width", rawOf("party", "width"))
    T.isnil(f.raw0, "no value stored at the start")
    T.isnil(f.raw1, "none stored after Escape, so the key follows its default")
end)

-- The first Party color swatch, with its page open. Its key's saved value is read raw.
local function swatch()
    local DUI, ns = stub.LoadPlugin({ module = true })
    ns.Workspace.Open("party")
    for tab = 1, #T.sections(ns.Workspace.Window()) do
        ns.Workspace.SelectTab(tab)
        for _, row in ipairs(ns.Workspace.Window().page.rows or {}) do
            for _, c in ipairs(row.controls or {}) do
                if type(c) == "table" and c.kind == "swatch" and c.o.key and c.o.keep and not (c.o.disabled and c.o.disabled())
                    and not (c.o.hidden and c.o.hidden()) then return ns, c, DUI end
            end
        end
    end
end

local function savedRaw(ns, c)
    local s = ns.Layout.Peek("party")
    return s and rawget(s, c.o.key)
end

T.test("escape restore: Escape in a swatch's hex field puts the color and a followed key back", function()
    local ns, c = swatch()
    T.truthy(c, "a Party swatch")
    local start = c.o.get()
    T.isnil(savedRaw(ns, c), "stored nowhere at the start")
    c.field:SetFocus()
    c.field:SetText("#123456")
    c.field:GetScript("OnTextChanged")(c.field, true)
    T.truthy(savedRaw(ns, c), "typing stored it")
    c.field:GetScript("OnEscapePressed")(c.field)
    T.isnil(savedRaw(ns, c), "stored nowhere again")
    T.eq(table.concat(c.o.get(), ","), table.concat(start, ","), "the color is as it was")
end)

T.test("escape restore: the color picker's Cancel (the start color picked back) puts a followed key back", function()
    local ns, c, DUI = swatch()
    local start = c.o.get()
    DUI.Widgets.OpenColorPicker = function(from, onChange, onClose)
        onChange({ 0.1, 0.2, 0.3 })
        T.truthy(savedRaw(ns, c), "a pick is stored as it is made")
        onChange({ from[1], from[2], from[3] })
        if onClose then onClose() end
    end
    c.hit:GetScript("OnClick")(c.hit)
    T.isnil(savedRaw(ns, c), "stored nowhere after Cancel")
    T.eq(table.concat(c.o.get(), ","), table.concat(start, ","))
end)

-- Raid (docs/tasks/raid-escape-follow.yaml): the page reads a view whose saved table is Raid 40's
-- until the first write splits the sizes. Escape leaves a followed key following and a stored key
-- stored, at every size and across the split.

local function raidRaw(store)
    return function(ns)
        local s = ns.Layout.Peek(store)
        return s and rawget(s, "width")
    end
end

local WIDTH = "raid / General / Width"

for _, size in ipairs({ 10, 20, 40 }) do
    local store = size == 40 and "raid" or "raid" .. size
    T.test("escape restore: Raid " .. size .. " Width followed stays following after Escape", function()
        local r = D.escape("raid", WIDTH, raidRaw(store), function(ns) ns.Raid.SetEditing(size) end)
        T.eq(r.after, r.start, "the value is back")
        T.isnil(r.raw1, "stored nowhere, so it follows its default")
    end)

    T.test("escape restore: Raid " .. size .. " Width stored stays stored at its value", function()
        local r = D.escape("raid", WIDTH, raidRaw(store), function(ns)
            ns.Raid.SetEditing(size)
            ns.Raid.Set("width", 120, size)
        end)
        T.eq(r.start, 120)
        T.eq(r.after, 120, "the value is back")
        T.eq(r.raw1, 120, "still stored")
    end)
end

T.test("escape restore: Raid 20 Width read from an unsplit profile's Raid 40 comes back at that value, not split", function()
    local r = D.escape("raid", WIDTH, raidRaw("raid20"), function(ns)
        ns.Raid.SetEditing(20)
        ns.Layout.Store("raid").width = 120
    end)
    T.eq(r.start, 120)
    T.eq(r.after, 120)
    T.isnil(r.raw1, "Raid 20 has no table of its own again")
end)
