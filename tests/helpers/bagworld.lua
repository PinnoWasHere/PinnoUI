local stub = require("stub")

-- A small fake bag and bank world for Daylight UI's Bags module (DaylightUI_Bags): the container
-- reads, the game's bag windows and their open and close calls, an item button template with
-- the methods the game's ContainerFrameItemButtonTemplate gives, and a bank with two tabs. It
-- holds only what the Bags module reads to build and open its windows. BW.calls counts the
-- container calls the windows make (SortBags, item use). A bag's and the bank's slot buttons are
-- protected, so in a secure fight (stub.secure) the window shows by the game's own code alone
-- (BW.OpenBagsInFight).

local BW = {}

local function item(icon, quality, n)
    return { iconFileID = icon, stackCount = n or 1, quality = quality, hyperlink = "|Hitem:" .. icon .. "|h",
        itemID = icon }
end

local function itemButton(f)
    f.icon = f:CreateTexture()
    f.Count = f:CreateFontString()
    f.IconBorder = f:CreateTexture()
    f.JunkIcon = f:CreateTexture()
    f.UpgradeIcon = f:CreateTexture()
    f.flash = f:CreateTexture()
    f.NewItemTexture = f:CreateTexture()
    f.IconQuestTexture = f:CreateTexture()
    f.Cooldown = CreateFrame("Cooldown", nil, f)
    local countdown = f.Cooldown:CreateFontString()
    f.Cooldown.GetCountdownFontString = function() return countdown end
    for _, k in ipairs({ "flashAnim", "newitemglowAnim" }) do
        local a = { playing = false }
        function a:Play() self.playing = true end
        function a:Stop() self.playing = false end
        function a:IsPlaying() return self.playing end
        f[k] = a
    end
    f.buttonContext = "ButtonContext_ContainerFrameItemButton"
    for _, m in ipairs({ "SetItemButtonTexture", "UpdateExtended", "UpdateQuestItem", "UpdateNewItem", "UpdateJunkItem",
                         "UpdateItemContextMatching", "CheckUpdateTooltip", "SetMatchesSearch" }) do
        f[m] = function() end
    end
    function f:SetHasItem(has) self.hasItem = has and 1 or nil end
    function f:UpdateCooldown(...) self:SetHasItem(...) end
    function f:SetReadable(v) self.readable = v end
    function f:HasItem() return self.hasItem end
    function f:IsReadable() return self.readable end
    function f:GetBagID() return self.bagID or self:GetParent():GetID() end
end

-- open: the slot buttons are plain, so Daylight UI lays the bags out in a fight too (ns.CanLayout).
function BW.world(open)
    return function()
        local w = {
            sizes = { [0] = 16, [1] = 12, [2] = 0, [3] = 0, [4] = 0, [5] = 4, [6] = 8, [7] = 4, [12] = 10 },
            items = { [0] = { [1] = item(101, 3, 5), [2] = item(102, 0), [4] = item(104, 2) }, [1] = {}, [5] = {},
                [6] = { [1] = item(601, 2, 3) }, [12] = { [2] = item(1201, 4) } },
            calls = {},
        }
        BW.state = w
        local function record(name, ...) w.calls[name] = (w.calls[name] or 0) + 1 end
        _G.Constants = _G.Constants or {}
        Constants.InventoryConstants = { NumBagSlots = 4, NumReagentBagSlots = 1 }
        _G.GetCVarBool = function() return true end
        _G.C_Container = {
            GetContainerNumSlots = function(id) return w.sizes[id] or 0 end,
            GetContainerItemInfo = function(bag, slot) return w.items[bag] and w.items[bag][slot] end,
            GetContainerItemQuestInfo = function() return {} end,
            GetContainerNumFreeSlots = function(bag)
                local n = 0
                for s = 1, w.sizes[bag] or 0 do if not (w.items[bag] and w.items[bag][s]) then n = n + 1 end end
                return n, 0
            end,
            HasContainerItem = function(bag, slot) return w.items[bag] and w.items[bag][slot] ~= nil end,
            GetContainerItemCooldown = function() return 0, 0, 1 end,
            SetItemSearch = function() end,
            SortBags = function() record("SortBags") end,
            SortBank = function() record("SortBank") end,
            ContainerIDToInventoryID = function(id) return 30 + id end,
            GetContainerItemEquipmentSetInfo = function() return false, "" end,
        }
        _G.C_Item = _G.C_Item or {}
        C_Item.GetItemInfo = function(link) return "name", link, 2, 10, 1, "Armor", "Cloth", 1, "", 1, 1, 4, 1, 1 end
        C_Item.GetItemQualityColor = function(q) return 0.1 * q, 0.5, 0.9 end
        -- Retail asks whether a slot's item stays with the account until it is worn. None here does.
        _G.ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
        C_Item.DoesItemExist = function(at) return C_Container.GetContainerItemInfo(at.bag, at.slot) ~= nil end
        C_Item.IsBoundToAccountUntilEquip = function() return false end
        _G.GetMoney = function() return 9592 end
        _G.GetMoneyString = function(m) return "money:" .. m end
        _G.NUM_CONTAINER_FRAMES = 7
        local combined = CreateFrame("Frame", "ContainerFrameCombinedBags", UIParent)
        combined:Hide()
        for i = 1, 7 do CreateFrame("Frame", "ContainerFrame" .. i, UIParent) end
        _G.IsAnyBagOpen = function() return combined:IsShown() end
        _G.OpenAllBags = function() combined:Show() end
        _G.CloseAllBags = function() combined:Hide() end
        _G.ToggleAllBags = function() combined:SetShown(not combined:IsShown()) end
        for _, n in ipairs({ "OpenBackpack", "CloseBackpack", "ToggleBackpack", "OpenBag", "CloseBag", "ToggleBag" }) do
            _G[n] = function() end
        end
        local create = CreateFrame
        _G.CreateFrame = function(kind, name, parent, template)
            local f = create(kind, name, parent, template)
            if template == "ContainerFrameItemButtonTemplate" then
                itemButton(f)
                rawset(f, "__protected", not open)
            end
            return f
        end
        _G.StackSplitFrame = _G.StackSplitFrame or CreateFrame("Frame", "StackSplitFrame", UIParent)
        _G.SetItemButtonQuality = function() end
        _G.SetItemButtonCount = function(b, n) b.count = n end
        _G.SetItemButtonDesaturated = function() end
        _G.ClearItemButtonOverlay = function() end
        _G.CooldownFrame_Set = function() end
        _G.GameTooltip = _G.GameTooltip or CreateFrame("GameTooltip", "GameTooltip", UIParent)
        function GameTooltip:SetOwner() end
        function GameTooltip:SetInventoryItem() return true end

        -- The bank: two character tabs and an account tab (C_Bank), and the game's bank frame.

        local tabs = { [0] = { { ID = 6 }, { ID = 7 } }, [2] = { { ID = 12 } } }
        _G.Enum.BankType = { Character = 0, Account = 2 }
        _G.Enum.BagIndex = { Characterbanktab = -8, CharacterBankTab_1 = 6 }
        _G.C_Bank = {
            CanViewBank = function(t) return tabs[t] ~= nil end,
            FetchPurchasedBankTabData = function(t) return tabs[t] end,
            FetchNumPurchasedBankTabs = function(t) return #(tabs[t] or {}) end,
            FetchMaxNumBankTabs = function() return 6 end,
            CloseBankFrame = function() record("CloseBankFrame") end,
            CanPurchaseBankTab = function() return false end,
            FetchNextPurchasableBankTabData = function() return { tabCost = 10000 } end,
            DoesBankTypeSupportMoneyTransfer = function(t) return t == 2 end,
            FetchDepositedMoney = function() return 5000 end,
            CanDepositMoney = function() return true end,
            CanWithdrawMoney = function() return true end,
            AutoDepositItemsIntoBank = function() record("AutoDepositItemsIntoBank") end,
            DoesBankTypeSupportAutoDeposit = function(t) return t == 0 end,
        }
        local bank = CreateFrame("Frame", "BankFrame", UIParent)
        local panel = CreateFrame("Frame", nil, bank)
        panel:Hide()
        bank.BankPanel = panel
        function panel:SetBankType(t) self.bankType = t end
        function panel:GetActiveBankType() return self.bankType end
        function bank:GetActiveBankType() return self.BankPanel:IsShown() and self.BankPanel:GetActiveBankType() or nil end
        bank:SetScript("OnShow", function()
            panel:Show()
            panel.bankType = 0
        end)
        bank:SetScript("OnHide", function() panel:Hide() end)
        bank:Hide()
    end
end

-- The player opens the bags (B), and a banker's bank as the game does (BankFrame_Open).
function BW.OpenBags()
    OpenAllBags()
    stub.RunTimers()
end

-- Frame f shown by the game through show, its own method: the show alone passes the lockdown. Every script
-- it runs, f's and those of the shown frames under it, and every hook on it are addons' and stay bound.
local function anything() return true end

local function gameShow(f, show)
    local was, hooked = f:IsShown(), stub.Hooked
    rawset(f, "__shown", true)
    local function run(w)
        local scripts = rawget(w, "__scripts")
        if scripts and scripts.OnShow then scripts.OnShow(w) end
        for _, kid in ipairs(stub.Children(w, anything, {})) do
            if rawget(kid, "__shown") then run(kid) end
        end
    end
    if not was then run(f) end
    stub.Hooked = function(...)
        stub.inSecure = stub.inSecure - 1
        hooked(...)
        stub.inSecure = stub.inSecure + 1
    end
    stub.inSecure = (stub.inSecure or 0) + 1
    show(f)
    stub.inSecure, stub.Hooked = stub.inSecure - 1, hooked
end

-- The bags opened in a fight, Daylight UI's window shown by the game.
function BW.OpenBagsInFight()
    local f = DaylightUIBag
    local own, show = rawget(f, "Show"), f.Show
    rawset(f, "Show", function(self) gameShow(self, show) end)
    BW.OpenBags()
    rawset(f, "Show", own)
end

function BW.OpenBank()
    BankFrame:Show()
    stub.FireEvent("BANKFRAME_OPENED")
    stub.RunTimers()
end

function BW.Calls(name) return BW.state.calls[name] or 0 end

return BW
