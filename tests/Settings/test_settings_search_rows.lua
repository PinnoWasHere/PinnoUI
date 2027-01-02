local stub = require("stub")

-- The search's index (PenUltimateUI/Settings/WorkspaceSearch.lua) against the pages as they are built: every row
-- of every page, from any maker, is in it at its place (a line of text, with no name, is not), and reading them builds and saves nothing.

local function text(v, seen)
    if type(v) ~= "table" then return tostring(v) end
    seen = seen or {}
    if seen[v] then return "@" end
    seen[v] = true
    local out = {}
    for k, x in next, v do out[#out + 1] = tostring(k) .. "=" .. text(x, seen) end
    table.sort(out)
    return "{" .. table.concat(out, ",") .. "}"
end

T.test("search rows: every control of every page is in the index, read without making a frame", function()
    local _, ns = stub.LoadPlugin({ module = true })
    ns.Workspace.Open("general")
    local win = ns.Workspace.Window()
    local S = win.search
    local before = text(ns.mod.db)

    -- Stopped after each row, as a slow client would. The client cannot stop a coroutine inside a
    -- protected call, so none may lie between the job and a maker.
    local ix = ns.WorkspaceSearch.NewIndex(S.o.group)
    ix:Want(S.o.modules())
    local create, made = CreateFrame, 0
    CreateFrame = function(...) made = made + 1 return create(...) end
    local steps = 0
    while not ix:Step(0) do
        steps = steps + 1
        local trace = ix.co and debug.traceback(ix.co) or ""
        T.falsy(trace:find("pcall", 1, true), trace)
    end
    CreateFrame = create
    T.eq(made, 0, "frames made")
    T.truthy(steps > 2000, "it stops between rows: " .. steps)
    T.eq(text(ns.mod.db), before, "nothing saved")

    local at = {}
    for _, row in ipairs(ix.rows) do
        local p = row.place
        at[table.concat({ p.id, tostring(p.tab), tostring(row.r), tostring(row.c) }, ":")] = row
    end
    local seen, missing = 0, {}
    for _, m in ipairs(S.o.modules()) do
        if m.switch then T.truthy(at[m.id .. ":nil:nil:nil"], m.id .. "'s switch") end
        for t, tab in ipairs(m.tabs) do
            local child = CreateFrame("Frame", nil, win.scroll)
            for r, line in ipairs(tab.rows({ child = child })) do
                for c, ctl in ipairs(line.controls or {}) do
                    if ctl then
                        local label = ctl.o.label or ctl.text and ctl.text:GetText() or ""
                        if type(label) == "function" then label = label() end
                        local row = at[table.concat({ m.id, t, r, c }, ":")]
                        local name = ns.Controls.SplitUnit(label)
                        seen = seen + 1
                        if (row and row.label or "") ~= name then missing[#missing + 1] = m.id .. "/" .. tab.id .. "/" .. label end
                    end
                end
            end
        end
    end
    T.truthy(seen > 2500, seen .. " controls")
    T.eq(table.concat(missing, "; "), "")
end)
