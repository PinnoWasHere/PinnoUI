local stub = require("stub")
local W = require("import_world")

-- A player's first login with PenUltimate UI and Daylight UI's setup guide (test_first_login, test_first_login_shapes).

local F = { NAME = "PenUltimateUI" }        -- the ready-made profile's

local function press(b) b:GetScript("OnClick")(b, "LeftButton") end

function F.login(file)
    W.asShipped = true
    local DUI, ns = W.load(file)
    W.asShipped = nil
    stub.FireEvent("EDIT_MODE_LAYOUTS_UPDATED")
    W.settle()
    return DUI, ns
end

-- Presses the guide's button and goes on until it has saved. The file after the reload's logout.
function F.playNow(DUI)
    local I = DUI.Installer
    press(I.pages.welcome.go)
    for _ = 1, 20 do
        if I.flow.page == "finish" then break end
        I.Next()
    end
    T.eq(I.flow.page, "finish")
    return W.logout()
end

-- A profile the player set up in Daylight UI before PenUltimate UI came.
function F.daylightOnly()
    return W.without(function(D)
        D.Installer.Install("DPS/Tank")
        D:Set("ActionBars", "look.border", 4)
        D.Installer.MarkSeen()
    end, {})
end

return F
