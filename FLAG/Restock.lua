-- =====================================================================
--  FLAG - Restock.lua
--  Restock reminder: at a vendor that sells what your class uses (Ankhs,
--  candles, runes, powders, Infernal Stones...) or the ammo you have
--  equipped, a small card next to the merchant window lists what you're
--  low on, how many to buy and what it costs. Nothing is bought until you
--  click Buy.
--
--  Only items you have had in your bags before are suggested (a new
--  character isn't nagged about reagents for spells it doesn't have yet).
--  -/+ change how many you want to keep; x stops suggesting an item.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local FS = C.fontSize

local Restock = {}
ns.Restock = Restock

local floor, max, min, format = math.floor, math.max, math.min, string.format
local MY_CLASS = select(2, UnitClass("player"))
local AMMO_SLOT = INVSLOT_AMMO or 0
local AMMO_TARGET = 1000
local ROWS = 8

-- items of one kind in your bags (looked up when used: works on old and new game versions)
local function GetItemCount(itemID)
    local f = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    return f and f(itemID) or 0   -- zero-ok: no count function means no items to count
end

-- How many of each reagent you want to keep (your own choice wins: -/+ on the card)
local function Target(itemID)
    local mine = ns.db.restockTarget and ns.db.restockTarget[itemID]
    if mine then return mine end
    if itemID == Restock.ammoID then return AMMO_TARGET end
    return (C.restockDefaults and C.restockDefaults[itemID]) or 10
end

-- What this character restocks: its class reagents it has owned, and its equipped ammo
local function Wanted()
    local want = {}
    local reagents = C.classReagents and C.classReagents[MY_CLASS] or {}
    local seen = ns.db.restockSeen or {}
    local off = ns.db.restockOff or {}
    for itemID in pairs(reagents) do
        if seen[itemID] and not off[itemID] and itemID ~= 6265 then want[itemID] = true end   -- Soul Shards aren't sold
    end
    local ok, ammo = pcall(GetInventoryItemID, "player", AMMO_SLOT)
    Restock.ammoID = ok and ammo or nil
    if Restock.ammoID and not off[Restock.ammoID] then want[Restock.ammoID] = true end
    return want
end

-- Remember the class reagents you carry (so they can be suggested later)
local function NoteSeen()
    local reagents = C.classReagents and C.classReagents[MY_CLASS]
    if not reagents or not ns.db then return end
    ns.db.restockSeen = ns.db.restockSeen or {}
    for itemID in pairs(reagents) do
        if (GetItemCount(itemID) or 0) > 0 then ns.db.restockSeen[itemID] = true end   -- zero-ok: none in bags
    end
end

-- One merchant item, the same way on old and new game versions
local function MerchantItem(i)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(i)
        if info then
            return info.name, info.texture, info.price, info.stackCount or 1, info.numAvailable, info.isPurchasable ~= false, info.hasExtendedCost
        end
    end
    local name, texture, price, quantity, numAvailable, isPurchasable, _, extendedCost = GetMerchantItemInfo(i)
    return name, texture, price, quantity or 1, numAvailable, isPurchasable ~= false, extendedCost
end

-- What to buy here: { index, itemID, name, icon, have, target, buys, perBuy, cost }
function Restock.Plan()
    local plan = {}
    if not (ns.db and ns.db.restockReminder ~= false) then return plan end
    if not (GetMerchantNumItems and GetMerchantItemID) then return plan end
    local want = Wanted()
    if not next(want) then return plan end
    for i = 1, GetMerchantNumItems() or 0 do   -- zero-ok: an empty merchant
        local itemID = GetMerchantItemID(i)
        if itemID and want[itemID] then
            local name, icon, price, perBuy, available, purchasable, extended = MerchantItem(i)
            if name and price and price > 0 and purchasable and not extended then
                local have = GetItemCount(itemID) or 0   -- zero-ok: none in bags
                local target = Target(itemID)
                local need = target - have
                if need > 0 then
                    local buys = math.ceil(need / perBuy)               -- the vendor sells perBuy at a time (200 arrows)
                    if available and available >= 0 then buys = min(buys, available) end
                    if buys > 0 then
                        plan[#plan + 1] = { index = i, itemID = itemID, name = name, icon = icon, have = have,
                                            target = target, buys = buys, perBuy = perBuy, cost = buys * price }
                    end
                end
            end
        end
    end
    return plan
end

-- ---------------------------------------------------------------------
--  The card
-- ---------------------------------------------------------------------
local card, rows, current = nil, {}, {}
local dismissed = false

local function Build()
    if card then return end
    local UI = ns.UI
    card = UI.Panel(UIParent, T.background, T.border)
    card:SetSize(290, 80)
    card:SetFrameStrata("HIGH")
    card:EnableMouse(true)
    card:Hide()
    local line = card:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(unpack(T.accent))
    line:SetPoint("TOPLEFT", 1, -1); line:SetPoint("TOPRIGHT", -1, -1); line:SetHeight(2)

    card.title = UI.Text(card, FS.normal + 1, T.accent)
    card.title:SetPoint("TOPLEFT", 12, -10)
    card.title:SetText("FLAG  Restock")
    card.sub = UI.Text(card, FS.small, T.muted)
    card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
    card.sub:SetText("You're low on:")

    for r = 1, ROWS do
        local row = CreateFrame("Frame", nil, card)
        row:SetSize(266, 22)
        row:SetPoint("TOPLEFT", 12, -44 - (r - 1) * 24)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20); row.icon:SetPoint("LEFT")
        row.name = UI.Text(row, FS.small, T.text)
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 4)
        row.name:SetWidth(120)
        row.counts = UI.Text(row, FS.small, T.muted)
        row.counts:SetPoint("LEFT", row.icon, "RIGHT", 6, -6)
        row.cost = UI.Text(row, FS.small, T.text, "RIGHT")
        row.cost:SetPoint("RIGHT", -58, 0)
        local function Small(text, x, tip, onClick)
            local b = UI.Button(row, text, 16, 16, "ghost", onClick)
            b:SetPoint("RIGHT", x, 0)
            b.tooltip = tip
            return b
        end
        row.minus = Small("-", -38, "Keep fewer", function() Restock.Adjust(r, -1) end)
        row.plus  = Small("+", -20, "Keep more", function() Restock.Adjust(r, 1) end)
        row.off   = Small("x", 0, "Stop suggesting this item (/flag restock reset brings it back)", function() Restock.Stop(r) end)
        rows[r] = row
    end

    card.total = UI.Text(card, FS.normal, T.text)
    card.buy = UI.Button(card, "Buy", 80, 24, "primary", function() Restock.BuyAll() end)
    card.buy.tooltip = "Buys everything listed. Nothing is bought until you click."
    card.later = UI.Button(card, "Not now", 74, 24, "ghost", function() dismissed = true; card:Hide() end)
end

local function Step(itemID)
    if itemID == Restock.ammoID then return 200 end
    local t = Target(itemID)
    return t >= 20 and 5 or 1
end

function Restock.Adjust(r, dir)
    local p = current[r]
    if not p then return end
    ns.db.restockTarget = ns.db.restockTarget or {}
    ns.db.restockTarget[p.itemID] = max(0, Target(p.itemID) + dir * Step(p.itemID))
    Restock.Update()
end

function Restock.Stop(r)
    local p = current[r]
    if not p then return end
    ns.db.restockOff = ns.db.restockOff or {}
    ns.db.restockOff[p.itemID] = true
    ns.Print("FLAG won't suggest " .. (p.name or "that item") .. " any more (/flag restock reset to undo).")
    Restock.Update()
end

local buying = false
function Restock.Update()
    if not (ns.atMerchant and MerchantFrame and MerchantFrame:IsShown()) or dismissed then
        if card then card:Hide() end
        return
    end
    current = Restock.Plan()
    if #current == 0 then if card then card:Hide() end return end
    Build()
    local total = 0
    for r = 1, ROWS do
        local row, p = rows[r], current[r]
        if p then
            row.icon:SetTexture(p.icon)
            row.name:SetText(p.name)
            local amount = p.buys * p.perBuy
            row.counts:SetText(format("have %d  ->  keep %d   (buy %d)", p.have, p.target, amount))
            row.cost:SetText(ns.Money(p.cost, true))
            row:Show()
            total = total + p.cost
        else
            row:Hide()
        end
    end
    local shown = min(#current, ROWS)
    local money = GetMoney and GetMoney() or 0   -- zero-ok: GetMoney always exists in the game
    card.total:ClearAllPoints()
    card.total:SetPoint("TOPLEFT", 12, -44 - shown * 24 - 8)
    card.total:SetText("Total  " .. ns.Money(total))
    card.total:SetTextColor(unpack(total > money and T.negative or T.text))
    card.buy:ClearAllPoints()
    card.buy:SetPoint("TOPRIGHT", -12, -44 - shown * 24 - 4)
    card.later:ClearAllPoints()
    card.later:SetPoint("RIGHT", card.buy, "LEFT", -6, 0)
    card.buy:SetActive(total <= money and not buying)
    card.buy.tooltip = total <= money and "Buys everything listed. Nothing is bought until you click." or "Not enough gold for all of it - lower a target with -"
    card:SetHeight(44 + shown * 24 + 40)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, -10)
    card:Show()
end

-- Buy what's listed. Vendors that sell in bundles (200 arrows) get one call per
-- bundle, a moment apart; single items in one call per stack.
function Restock.BuyAll()
    if not ns.atMerchant then return end
    local queue = {}
    for _, p in ipairs(current) do
        if p.perBuy > 1 then
            for _ = 1, p.buys do queue[#queue + 1] = { p.index, nil, p.itemID } end
        else
            local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(p.index)) or p.buys
            local left = p.buys
            while left > 0 do
                local n = min(left, max(1, maxStack))
                queue[#queue + 1] = { p.index, n, p.itemID }
                left = left - n
            end
        end
    end
    local bought = {}
    for _, p in ipairs(current) do bought[#bought + 1] = format("%d %s", p.buys * p.perBuy, p.name) end
    local i = 0
    local function Next()
        i = i + 1
        local q = queue[i]
        if not q or not ns.atMerchant then
            if #bought > 0 then ns.Print("Restocked: " .. table.concat(bought, ", ") .. ".") end
            -- the bag counts reach FLAG a moment after the last purchase
            C_Timer.After(1.0, function() buying = false; Restock.Update() end)
            return
        end
        -- the item can move in the vendor list: check it's still the same one
        if GetMerchantItemID(q[1]) == q[3] then
            if q[2] then BuyMerchantItem(q[1], q[2]) else BuyMerchantItem(q[1]) end
        end
        C_Timer.After(0.2, Next)
    end
    if buying then return end
    buying = true
    card.buy:SetActive(false)
    Next()
end

ns.On("MERCHANT_SHOW", function()
    dismissed = false
    NoteSeen()
    C_Timer.After(0.2, Restock.Update)   -- the vendor's list needs a moment to load
end)
ns.On("MERCHANT_CLOSED", function() if card then card:Hide() end end)
ns.On("SCAN_DONE", NoteSeen)

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "MERCHANT_UPDATE")
ev:SetScript("OnEvent", function() if card and card:IsShown() then Restock.Update() end end)
