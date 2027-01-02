local A = require("all_settings")
local HOME, OWN, HIDES, load, built = A.HOME, A.OWN, A.HIDES, A.load, A.built

-- Every page of Daylight UI's that lives in PenUltimate UI whole has each of its rows there once. part of 2: the pages this file takes.
return function(part)
    local ids = {}
    for id in pairs(HOME) do ids[#ids + 1] = id end
    table.sort(ids)
    for i, id in ipairs(ids) do
        local at = HOME[id]
        if i % 2 == part % 2 then
            T.test("all settings: " .. id .. ": each row is on PenUltimate UI's page once, hidden and at rest as it should be", function()
                local ns, DUI = load()
                local O, R = DUI.Options, ns.Daylight.Rows
                local times, controls = built(ns, at, id)
                local lacks, n = {}, 0
                for _, card in ipairs(R.Cards(id)) do
                    for _, row in ipairs(card.rows) do
                        local scope, path = R.Setting(row)
                        local label = tostring(O.Label(row.item))
                        local own = path and (ns.Workspace.Presented[scope .. "." .. path] or ns.WorkspaceTheirs.Left(scope, path)) or OWN[id] and OWN[id][label]
                        local made = times[row.item] or 0
                        if made ~= (own and 0 or 1) then lacks[#lacks + 1] = card.name .. " / " .. label .. ": " .. made end
                        local c = controls[row.item]
                        if c then
                            n = n + 1
                            local info = R.Read(row)
                            if not info then
                                lacks[#lacks + 1] = card.name .. " / " .. label .. ": cannot be read"
                            elseif row.item.type ~= "text" and c.o.hidden() ~= (info.hidden == true or (HIDES[id] or {})[label] ~= nil) then
                                lacks[#lacks + 1] = card.name .. " / " .. label .. ": hidden " .. tostring(info.hidden)
                            end
                        end
                    end
                end
                T.eq(table.concat(lacks, "\n"), "")
                T.truthy(n > 0, "rows")
            end)
        end
    end
end
