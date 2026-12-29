local L = require("banners_parity")

for _, id in ipairs(require("banner_world").IDS) do
    T.test("parity: text banners, every control, " .. id, function()
        local w = L.load()
        w.id = id
        w:whole("banners", L.TAB[id], { { "PinnoUI's look$", "off, the preview is dimmed and draws what on would" },
            { "duration$", "how long it stays" }, { "pop%-up time$", "how long it stays" } })
        w:told(L.KNOWN)
        w:clean(id)
    end)
end
