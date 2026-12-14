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

-- Spells with ranks that use different reagents (Rebirth: Maple Seed ...
-- Ironwood Seed). Only the reagent of the rank you have now is wanted: FLAG
-- reads it from your spell's own tooltip ("Reagents: Wild Thornroot"), so it
-- follows WoW: Forever's ranks whatever their numbers.
local FAMILIES = {
    DRUID  = { { spell = "Rebirth", items = { 17034, 17035, 17036, 17037, 17038 } },
               { spell = "Gift of the Wild", items = { 17021, 17026 } } },
    PRIEST = { { spell = "Prayer of Fortitude", items = { 17028, 17029 } } },
}
local function ItemName(id)
    local n = ns.GetItemInfo and ns.GetItemInfo(id)
    if not n and ns.RequestItem then ns.RequestItem(id) end
    return n
end
-- the reagent your best known rank of this spell uses: item ID, false = you
-- don't know the spell, nil = can't tell (then the old rule decides)
local function FamilyReagent(fam)
    if not (C_Spell and C_Spell.GetSpellInfo) then return nil end
    local ok, info = pcall(C_Spell.GetSpellInfo, fam.spell)
    local id = ok and type(info) == "table" and info.spellID
    if not id or (ns.IsSecret and ns.IsSecret(id)) then return false end
    if not (C_TooltipInfo and C_TooltipInfo.GetSpellByID) then return nil end
    local okT, data = pcall(C_TooltipInfo.GetSpellByID, id)
    if not (okT and type(data) == "table" and data.lines) then return nil end
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if type(text) == "string" and not (ns.IsSecret and ns.IsSecret(text)) then
            for _, item in ipairs(fam.items) do
                local name = ItemName(item)
                if name and text:find(name, 1, true) then return item end
            end
        end
    end
    return nil
end
Restock._FamilyReagent = FamilyReagent   -- (tests)

-- What this character restocks: its class reagents it has owned (for ranked
-- spells: the current rank's reagent only), and its equipped ammo
local function Wanted()
    local want = {}
    local reagents = C.classReagents and C.classReagents[MY_CLASS] or {}
    local seen = ns.db.restockSeen or {}
    local off = ns.db.restockOff or {}
    local ruled = {}   -- reagents a family decided on (wanted or not)
    for _, fam in ipairs(FAMILIES[MY_CLASS] or {}) do
        local cur = FamilyReagent(fam)
        if cur ~= nil then
            for _, item in ipairs(fam.items) do ruled[item] = ruled[item] or false end
            if cur then ruled[cur] = true end
        end
    end
    for itemID in pairs(reagents) do
        local ok
        if ruled[itemID] ~= nil then ok = ruled[itemID] else ok = seen[itemID] end
        if ok and not off[itemID] and itemID ~= 6265 then want[itemID] = true end   -- Soul Shards aren't sold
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

-- layout: room for each part, nothing overlaps
local CARD_W, PADX, ROW_H, TOP = 380, 14, 42, 50
local BTN, GAP = 22, 4                -- the -, +, x buttons
local COST_W = 86                     -- the cost column, right-aligned before the buttons
local function Build()
    if card then return end
    local UI = ns.UI
    card = UI.Panel(UIParent, T.background, T.border)
    card:SetSize(CARD_W, 80)
    card:SetFrameStrata("HIGH")
    card:EnableMouse(true)
    card:Hide()
    local line = card:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(unpack(T.accent))
    line:SetPoint("TOPLEFT", 1, -1); line:SetPoint("TOPRIGHT", -1, -1); line:SetHeight(2)

    card.title = UI.Text(card, FS.normal + 2, T.accent)
    card.title:SetPoint("TOPLEFT", PADX, -12)
    card.title:SetText("Restock")
    card.sub = UI.Text(card, FS.small, T.muted)
    card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
    card.sub:SetText("You're low on these. Nothing is bought until you click Buy.")

    for r = 1, ROWS do
        local row = CreateFrame("Frame", nil, card)
        row:SetHeight(ROW_H - 4)
        row:SetPoint("TOPLEFT", PADX, -TOP - (r - 1) * ROW_H)
        row:SetPoint("RIGHT", card, "RIGHT", -PADX, 0)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints(); row.bg:SetColorTexture(1, 1, 1, r % 2 == 1 and 0.04 or 0)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(30, 30); row.icon:SetPoint("LEFT", 4, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local textRight = -(3 * BTN + 2 * GAP + 10 + COST_W + 10)   -- name and counts stop before the cost
        row.name = UI.Text(row, FS.normal, T.text)
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)
        row.name:SetPoint("RIGHT", row, "RIGHT", textRight, 0)
        row.counts = UI.Text(row, FS.small, T.muted)
        row.counts:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 1)
        row.counts:SetPoint("RIGHT", row, "RIGHT", textRight, 0)
        row.cost = UI.Text(row, FS.normal, T.text, "RIGHT")
        row.cost:SetWidth(COST_W)
        row.cost:SetPoint("RIGHT", row, "RIGHT", -(3 * BTN + 2 * GAP + 10), 0)
        local function Small(text, n, tip, onClick)
            local b = UI.Button(row, text, BTN, BTN, "ghost", onClick)
            b:SetPoint("RIGHT", row, "RIGHT", -(n * (BTN + GAP)), 0)
            b.tooltip = tip
            return b
        end
        row.minus = Small("-", 2, "Keep fewer", function() Restock.Adjust(r, -1) end)
        row.plus  = Small("+", 1, "Keep more", function() Restock.Adjust(r, 1) end)
        row.off   = Small("x", 0, "Stop suggesting this item (/flag restock reset brings it back)", function() Restock.Stop(r) end)
        rows[r] = row
    end

    card.sep = card:CreateTexture(nil, "ARTWORK")
    card.sep:SetColorTexture(T.border[1], T.border[2], T.border[3], 1); card.sep:SetHeight(1)
    card.totalLabel = UI.Text(card, FS.small, T.muted)
    card.totalLabel:SetText("Total")
    card.total = UI.Text(card, FS.normal + 1, T.text)
    card.buy = UI.Button(card, "Buy", 96, 28, "primary", function() Restock.BuyAll() end)
    card.buy.tooltip = "Buys everything listed. Nothing is bought until you click."
    card.later = UI.Button(card, "Not now", 96, 28, "ghost", function() dismissed = true; card:Hide() end)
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
            row.counts:SetText(format("have %d, keep %d  -  buy %d", p.have, p.target, amount))
            row.cost:SetText(ns.Money(p.cost, true))
            row:Show()
            total = total + p.cost
        else
            row:Hide()
        end
    end
    local shown = min(#current, ROWS)
    local money = GetMoney and GetMoney() or 0   -- zero-ok: GetMoney always exists in the game
    local footY = -TOP - shown * ROW_H - 6
    card.sep:ClearAllPoints()
    card.sep:SetPoint("TOPLEFT", PADX, footY); card.sep:SetPoint("TOPRIGHT", -PADX, footY)
    card.totalLabel:ClearAllPoints()
    card.totalLabel:SetPoint("TOPLEFT", PADX, footY - 12)
    card.total:ClearAllPoints()
    card.total:SetPoint("TOPLEFT", card.totalLabel, "BOTTOMLEFT", 0, -3)
    card.total:SetText(ns.Money(total))
    card.total:SetTextColor(unpack(total > money and T.negative or T.text))
    card.buy:ClearAllPoints()
    card.buy:SetPoint("TOPRIGHT", -PADX, footY - 12)
    card.later:ClearAllPoints()
    card.later:SetPoint("RIGHT", card.buy, "LEFT", -10, 0)
    card.buy:SetActive(total <= money and not buying)
    card.buy.tooltip = total <= money and "Buys everything listed. Nothing is bought until you click." or "Not enough gold for all of it - lower a target with -"
    card:SetHeight(TOP + shown * ROW_H + 6 + 52)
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
