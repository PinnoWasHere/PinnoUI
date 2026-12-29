local stub = require("stub")
local W = require("party_world")

T.test("party S2: General explains the native raid preference and every new layer is editable and resettable", function()
    local _, ns = W.Load({ on = false })
    ns.Workspace.Open("party")
    local win, rows = ns.Workspace.Window(), {}
    local note = win.subtitle:GetText()
    for _, row in ipairs(win.page.rows) do
        if row.section then note = note .. " " .. row.section.heading:GetText() end
    end
    T.truthy(note:find("Show raid frames in party", 1, true), note)
    T.truthy(note:find("Daylight UI", 1, true))
    for _, tab in ipairs(T.sections(win)) do
        tab:GetScript("OnClick")(tab)
        for _, row in ipairs(win.page.rows) do
            for _, control in ipairs(row.controls or {}) do
                if control and control.o.key then
                    rows[control.o.key] = control.o
                    -- The authored offset must be reachable by
                    -- dragging. Landing on it at defaults is a passive edit.
                    if control.o.key == "aggro.offset" then
                        ns.Controls.Set(control, ns.Style.PARTY.aggro.offset)
                        T.near(control.o.get(), ns.Style.PARTY.aggro.offset)
                    end
                end
            end
        end
    end
    T.isnil(ns.Layout.Peek("party"))
    for _, key in ipairs({ "aggro.color", "aggro.alpha", "aggro.size", "aggro.offset",
            "state.color", "state.alpha", "state.size", "state.fillAlpha" }) do
        local o = rows[key]
        T.truthy(o and o.reset, key)
        T.truthy(o.reset.isDefault())
        T.truthy(ns.Party.SETTINGS[key])
        if key:find("color") then
            o.set({ 0.25, 0.42, 0.15 })
            T.near(ns.Party.Settings()[key][2], 0.42)
        elseif key:lower():find("alpha") then
            o.set(30)
            T.near(ns.Party.Settings()[key], 0.3)
        else
            o.set(7)
            T.near(ns.Party.Settings()[key], 7)
        end
        T.falsy(o.reset.isDefault())
        o.reset.run()
        T.truthy(o.reset.isDefault())
    end
    T.isnil(ns.Party.Header())
    T.falsy(ns.Party.StoodIn())
    ns.Workspace.Close()
    W.Clean()
end)
