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

-- what an item (stack) is worth to you: the best of AH / vendor / disenchant.
-- Returns nil when we don't know. An unbound item (not junk) needs an AH or
-- disenchant price: its vendor price alone would make a BoE blue look like 8c.
local function Worth(e)
    if not e then return nil, "unknown" end
    if e.questDone then return 0, "quest done" end   -- zero-ok: its quests are finished, it can't be sold
    if e.quality == 0 then return e.vendorTotal, "vendor" end
    local ah, de, vendor = e.netAH, e.deValue, e.vendorTotal or 0
    if not e.bound and not ah and not de then return nil, "no AH price" end
    local value, how = vendor, "vendor"
    if de and de > value then value, how = de, "disenchant" end
    if ah and ah >= value then value, how = ah, "AH" end
    return value, how
end
ns.ItemWorth = Worth

-- items you could toss, cheapest first (never upgrades, kept items,
-- class reagents, profession tools or soulbound gear that isn't junk)
function ns.TossCandidates(n)
    local list = {}
    for key, e in pairs(ns.results or {}) do
        local protected = e.upgrade or e.kept or e.reagent or e.tool or e.inBank
            or e.questNeed or e.questTool or e.learn or e.upgradePending or e.startsQuest   -- quest items, recipes to learn, gear still being checked
        -- only items with a known value (an unknown price is not "worth nothing")
        local value, how = Worth(e)
        if not protected and value and (e.quality == 0 or not e.bound or e.questDone) then
            local bag, slot = key:match("^(%-?%d+):(%d+)$")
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
    local maxStack = select(8, ns.GetItemInfo(itemID)) or 1   -- zero-ok: stack size unknown = assume it needs its own slot (the safe side)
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
    for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do   -- zero-ok: no API = no loot slots to read
        local link = GetLootSlotLink(slot)
        local itemID = link and tonumber(link:match("item:(%d+)"))
        if itemID then
            local _, _, qty = GetLootSlotInfo(slot)
            qty = qty or 1
            if not FitsOnStack(itemID, qty) then
                local name, _, _, _, _, _, _, _, _, _, _, _, _, bindType = ns.GetItemInfo(itemID)
                -- Bind on pickup: it will be soulbound, so no AH price is expected
                local e = name and ns.EvaluateItem(itemID, { count = qty, link = link, isBound = bindType == 1 })
                local value, how = Worth(e)
                local r = { link = link, itemID = itemID, name = (e and e.name) or name or link,
                            value = value, how = how }
                -- not loaded yet: no verdict until it is (ITEM_INFO redraws the card)
                if not name then r.loading, r.how = true, "loading..." end
                if bindType == 4 then r.quest, r.how = true, "quest item" end
                if e and e.upgrade then r.upgradePct, r.how = e.upgrade.pct, "upgrade" end
                out[#out + 1] = r
            end
        end
    end
    table.sort(out, function(a, b)
        local pa = (a.quest or a.upgradePct) and 2 or (a.value and 1) or 0   -- unknown values last
        local pb = (b.quest or b.upgradePct) and 2 or (b.value and 1) or 0
        if pa ~= pb then return pa > pb end
        if a.value and b.value and a.value ~= b.value then return a.value > b.value end
        return tostring(a.link) < tostring(b.link)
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

local function Money(v) return v and ns.Money(v, true) or "unknown" end

-- The items the card offers to toss are marked in your bags (skull + glow,
-- Overlays.lua) while the card is open.
local function RedrawBags()
    if ns.Overlays and ns.Overlays.RefreshAll then ns.Overlays.RefreshAll() end
    if ns.Bags and ns.Bags.RequestRefresh then ns.Bags.RequestRefresh() end
end
local function SetTossKeys(cheap)
    local keys, changed = {}, false
    for i, c in ipairs(cheap or {}) do keys[ns.Key(c.bag, c.slot)] = i end
    local old = ns.tossKeys or {}
    for k in pairs(keys) do if not old[k] then changed = true end end
    for k in pairs(old) do if not keys[k] then changed = true end end
    ns.tossKeys = next(keys) and keys or nil
    if changed then RedrawBags() end
end
card:HookScript("OnHide", function() SetTossKeys(nil) end)

function ns.UpdateLootCard()
    if not (ns.db and ns.db.bagsFullHelper ~= false and ns.Feature("lootCard")) then card:Hide(); return end
    if not (LootFrame and LootFrame:IsShown()) and not ns.lootOpen then card:Hide(); return end
    if FreeSlots() > 0 then card:Hide(); return end
    local loot = LootNeedingSlots()
    if #loot == 0 then card:Hide(); return end      -- everything fits on your stacks
    local cheap = ns.TossCandidates(3)
    SetTossKeys(cheap)
    local best, worst = loot[1], cheap[1]
    -- loot we can't price yet: never say "Leave it" or "Toss" based on a guess
    local loading, unpriced
    for _, r in ipairs(loot) do
        if r.loading then loading = true elseif r.value == nil and not r.quest then unpriced = unpriced or r end
    end

    if best.quest then
        advice:SetText(format("%s is a |cffffd100quest item|r - make room for it.", best.link))
    elseif best.upgradePct then
        advice:SetText(format("%s is an |cff4cd964upgrade (+%d%%)|r - make room for it.", best.link, math.floor(best.upgradePct + 0.5)))
    elseif loading then
        advice:SetText("|cffaaaaaaLoading item data...|r checking what the loot is worth.")
    elseif worst and best.value and best.value > worst.value then
        advice:SetText(format("Toss %s (%s) to take %s (%s, %s).",
            worst.e.link or worst.e.name, Money(worst.value), best.link, Money(best.value), best.how))
    elseif unpriced then
        advice:SetText(format("No price known for %s - your call.%s", unpriced.link,
            worst and format(" Cheapest in your bags: %s (%s).", worst.e.link or worst.e.name, Money(worst.value)) or ""))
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

-- Item data arrived (Core.lua coalesces GET_ITEM_INFO_RECEIVED into "ITEM_INFO"):
-- redraw the card so "Loading item data..." turns into a real verdict.
ns.On("ITEM_INFO", function()
    if card:IsShown() then ns.UpdateLootCard() end
end)
