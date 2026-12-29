local stub = require("stub")

-- Every page and section of Settings has a preview (owner, DECISIONS D15: none is left with "This page has no preview").

T.test("previews: every section of every page has one, and none says it has none", function()
    local _, ns = stub.LoadPlugin({ module = true, chat = true, infopanel = true, actionbars = true, before = function()
        stub.addonMeta.DaylightUI = { Version = "3.4" }
        stub.SetUnits({ player = { name = "Me", class = "SHAMAN", friend = true } })
        require("abworld").world()
    end })
    local WS = ns.Workspace
    WS.StepAhead = function() return false end
    local seen, without = 0, {}
    for _, id in ipairs(WS.Listed()) do
        WS.Open(id)
        for i, label in ipairs(WS.TabLabels(id)) do
            WS.SelectTab(i)
            local win = WS.Window()
            seen = seen + 1
            if not win.pageTab.specimen or win.inputs.note:GetText():find(ns.WorkspacePreview.NOTE.none, 1, true) then
                without[#without + 1] = id .. " / " .. label
            end
        end
    end
    T.truthy(seen > 60, seen .. " sections")
    T.eq(table.concat(without, ", "), "", "without a preview")
end)
