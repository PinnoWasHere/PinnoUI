local check = require("files_on_disk")

for _, class in ipairs({ "PALADIN", "DEATHKNIGHT", "DEMONHUNTER", "MONK", "EVOKER" }) do
    T.test("files on disk: a retail " .. class .. " finds every texture and font it asks for", function()
        check("retail", class, class == "PALADIN")
    end)
end
