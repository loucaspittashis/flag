-- =====================================================================
--  FLAG - LootHelper.lua
--  Bags full while looting: a small card next to the loot window that
--  compares the loot with the cheapest things in your bags, using the same
--  values as everywhere in FLAG (AH after the cut, vendor, disenchant).
--    "Toss Broken Fang (8c) to take Silk Cloth (45s)"  or  "Leave it".
--  Click an item in the list to pick it up - FLAG never deletes anything.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local UI = ns.UI
local T, FS = C.colors, C.fontSize
local format, max = string.format, math.max

-- what an item (stack) is worth to you: the best of AH / vendor / disenchant
local function Worth(e)
    if not e then return 0, "" end
    if e.quality == 0 then return e.vendorTotal or 0, "vendor" end
    local ah, vendor, de = e.netAH or 0, e.vendorTotal or 0, e.deValue or 0
    if ah >= vendor and ah >= de then return ah, "AH" end
    if de > vendor then return de, "disenchant" end
    return vendor, "vendor"
end
ns.ItemWorth = Worth

-- items you could toss, cheapest first (never upgrades, kept items,
-- class reagents, profession tools or soulbound gear that isn't junk)
function ns.TossCandidates(n)
    local list = {}
    for key, e in pairs(ns.results or {}) do
        local protected = e.upgrade or e.kept or e.reagent or e.tool or e.inBank
        -- only items with a known value (an unknown price is not "worth nothing")
        local known = e.quality == 0 or (e.netAH or 0) > 0 or (e.deValue or 0) > 0 or (e.vendorTotal or 0) > 0
        if not protected and known and (e.quality == 0 or not e.bound) then
            local bag, slot = key:match("^(%-?%d+):(%d+)$")
            local value, how = Worth(e)
            list[#list + 1] = { e = e, value = value, how = how, bag = e.bag or tonumber(bag), slot = e.slot or tonumber(slot) }
        end
    end
    table.sort(list, function(a, b)
        if a.value ~= b.value then return a.value < b.value end
        return (a.e.name or "") < (b.e.name or "")
    end)
    if n then for i = #list, n + 1, -1 do list[i] = nil end end
    return list
end

-- room for one more of this item on a stack you already have?
local function FitsOnStack(itemID, count)
    local maxStack = select(8, ns.GetItemInfo(itemID)) or 1
    if maxStack <= 1 then return false end
    for _, e in pairs(ns.results or {}) do
        if e.itemID == itemID and not e.inBank and (e.count or 1) + (count or 1) <= maxStack then return true end
    end
    return false
end

local function FreeSlots()
    local free = 0
    local GetFree = (C_Container and C_Container.GetContainerNumFreeSlots) or _G.GetContainerNumFreeSlots
    for _, bag in ipairs(ns.PlayerBags()) do
        local n, bagType = GetFree(bag)
        if (bagType or 0) == 0 then free = free + (n or 0) end
    end
    return free
end

-- the loot window's items that need a bag slot, best first
local function LootNeedingSlots()
    local out = {}
    for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
        local link = GetLootSlotLink(slot)
        local itemID = link and tonumber(link:match("item:(%d+)"))
        if itemID then
            local _, _, qty = GetLootSlotInfo(slot)
            qty = qty or 1
            if not FitsOnStack(itemID, qty) then
                local bindType = select(14, ns.GetItemInfo(itemID))
                local e = ns.EvaluateItem(itemID, { count = qty, link = link })
                local value, how = Worth(e)
                local r = { link = link, itemID = itemID, name = (e and e.name) or ns.GetItemInfo(itemID) or link,
                            value = value, how = how }
                if bindType == 4 then r.quest, r.how = true, "quest item" end
                if e and e.upgrade then r.upgradePct, r.how = e.upgrade.pct, "upgrade" end
                out[#out + 1] = r
            end
        end
    end
    table.sort(out, function(a, b)
        local pa = (a.quest or a.upgradePct) and 1 or 0
        local pb = (b.quest or b.upgradePct) and 1 or 0
        if pa ~= pb then return pa > pb end
        return a.value > b.value
    end)
    return out
end
ns.LootNeedingSlots = LootNeedingSlots

-- ---------------------------------------------------------------------
--  The card
-- ---------------------------------------------------------------------
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local card = CreateFrame("Frame", "FLAGLootCard", UIParent, BT)
card:SetSize(300, 160)
card:SetFrameStrata("DIALOG")
card:EnableMouse(true)
card:Hide()
UI.Skin(card, T.panel, T.accent)

local title = UI.Text(card, FS.normal + 1, T.accent, "LEFT")
title:SetPoint("TOPLEFT", 12, -10)
title:SetText("Bags full")
local closeBtn = UI.Button(card, "x", 20, 20, "ghost", function() card:Hide() end)
closeBtn:SetPoint("TOPRIGHT", -6, -6)

local advice = UI.Text(card, FS.normal, T.text, "LEFT")
advice:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
advice:SetPoint("RIGHT", -12, 0)
advice:SetWordWrap(true)
card.advice = advice

local sub = UI.Text(card, FS.small, T.muted, "LEFT")
sub:SetText("Cheapest in your bags  -  click to pick up, then drop it")

local rows = {}
local function Row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Button", nil, card)
    r:SetHeight(20)
    r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.07); r.hl:Hide()
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", 2, 0)
    r.name = UI.Text(r, FS.small, T.text, "LEFT"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.name:SetWordWrap(false)
    r.value = UI.Text(r, FS.small, T.muted, "RIGHT"); r.value:SetPoint("RIGHT", -2, 0)
    r.name:SetPoint("RIGHT", r.value, "LEFT", -6, 0)
    r:SetScript("OnEnter", function(self)
        self.hl:Show()
        if self.link then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        -- pick it up on the cursor; you choose to drop/delete it (the game asks to confirm)
        local pick = (C_Container and C_Container.PickupContainerItem) or _G.PickupContainerItem
        if self.bag and self.slot and pick then
            pick(self.bag, self.slot)
            ns.Print("Picked up " .. (self.link or "the item") .. " - click the ground to drop it, or put it back in a bag.")
        end
    end)
    rows[i] = r
    return r
end

local function Money(v) return ns.Money(v or 0, true) end

function ns.UpdateLootCard()
    if not (ns.db and ns.db.bagsFullHelper ~= false and ns.Feature("lootCard")) then card:Hide(); return end
    if not (LootFrame and LootFrame:IsShown()) and not ns.lootOpen then card:Hide(); return end
    if FreeSlots() > 0 then card:Hide(); return end
    local loot = LootNeedingSlots()
    if #loot == 0 then card:Hide(); return end      -- everything fits on your stacks
    local cheap = ns.TossCandidates(3)
    local best, worst = loot[1], cheap[1]

    if best.quest then
        advice:SetText(format("%s is a |cffffd100quest item|r - make room for it.", best.link))
    elseif best.upgradePct then
        advice:SetText(format("%s is an |cff4cd964upgrade (+%d%%)|r - make room for it.", best.link, math.floor(best.upgradePct + 0.5)))
    elseif worst and best.value > worst.value then
        advice:SetText(format("Toss %s (%s) to take %s (%s, %s).",
            worst.e.link or worst.e.name, Money(worst.value), best.link, Money(best.value), best.how))
    elseif worst then
        advice:SetText(format("|cffaaaaaaLeave it|r - nothing here is worth more than your cheapest item, %s (%s).",
            worst.e.link or worst.e.name, Money(worst.value)))
    else
        advice:SetText(format("No item in your bags is safe to toss. Best loot here: %s (%s).", best.link, Money(best.value)))
    end

    sub:ClearAllPoints()
    sub:SetPoint("TOPLEFT", advice, "BOTTOMLEFT", 0, -10)
    local y = 0
    for i, r in ipairs(rows) do r:Hide() end
    for i, c in ipairs(cheap) do
        local r = Row(i)
        r.bag, r.slot, r.link = c.bag, c.slot, c.e.link
        r.icon:SetTexture(c.e.icon or 134400)
        r.name:SetText((c.e.count or 1) > 1 and format("%s x%d", c.e.link or c.e.name, c.e.count) or (c.e.link or c.e.name))
        r.value:SetText(format("%s  |cff888888%s|r", Money(c.value), c.how))
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -4 - y)
        r:SetPoint("RIGHT", card, "RIGHT", -12, 0)
        r:Show()
        y = y + 21
    end
    sub:SetShown(#cheap > 0)
    local h = 10 + (title:GetStringHeight() or 14) + 6 + (advice:GetStringHeight() or 28) + 10
        + (#cheap > 0 and ((sub:GetStringHeight() or 12) + 4 + y) or 0) + 12
    card:SetHeight(max(90, h))
    card:ClearAllPoints()
    if LootFrame and LootFrame:IsShown() then
        card:SetPoint("TOPLEFT", LootFrame, "TOPRIGHT", 8, 0)
    else
        card:SetPoint("CENTER", UIParent, "CENTER", 260, 80)
    end
    card:Show()
end

-- ---------------------------------------------------------------------
--  Events: loot window open/close, bag changes, "Inventory is full"
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "LOOT_OPENED", "LOOT_CLOSED", "BAG_UPDATE_DELAYED", "UI_ERROR_MESSAGE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a, b)
    if event == "LOOT_OPENED" then
        ns.lootOpen = true
        C_Timer.After(0.15, ns.UpdateLootCard)   -- after the bag scan settles
    elseif event == "LOOT_CLOSED" then
        ns.lootOpen = false
        card:Hide()
    elseif event == "BAG_UPDATE_DELAYED" then
        if card:IsShown() then C_Timer.After(0.3, ns.UpdateLootCard) end
    elseif event == "UI_ERROR_MESSAGE" then
        local msg = type(b) == "string" and b or a
        if ns.lootOpen and not (ns.IsSecret and ns.IsSecret(msg)) and msg == ERR_INV_FULL then ns.UpdateLootCard() end
    end
end)
