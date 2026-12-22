-- =====================================================================
--  FLAG - Overlays.lua
--  1) Colored badges on Blizzard bag & bank item slots
--  2) Extra lines on item tooltips
--
--  Badge look (icon / border / both, sizes) is set in Config.lua.
--  Works with Blizzard's default bags and with bag addons that fill their
--  slots through the game's item button functions (Bagnon, Baganator,
--  BetterBags, BagSmith ...) - see "Bag addons" below.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config

local Overlays = {}
ns.Overlays = Overlays

-- ---------------------------------------------------------------------
--  Badge drawing
-- ---------------------------------------------------------------------
-- items that begin a quest: cyan, a colour no other marker uses
local START_COLOR = (C.markers and C.markers.START and C.markers.START.color) or { 0.20, 0.90, 1.00 }

local function GetBadge(button)
    if rawget(button, "fgrBadge") then return button.fgrBadge end
    local b = CreateFrame("Frame", nil, button)
    b:SetAllPoints()
    b:SetFrameLevel(button:GetFrameLevel() + 5)

    -- thin border made of 4 edges
    local s = C.borderSize
    b.edges = {}
    local function Edge(p1, p2, w, h)
        local t = b:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(1, 1, 1, 1)
        t:SetPoint(p1); t:SetPoint(p2)
        if w then t:SetWidth(w) else t:SetHeight(h) end
        b.edges[#b.edges + 1] = t
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, s)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, s)
    Edge("TOPLEFT", "BOTTOMLEFT", s, nil)
    Edge("TOPRIGHT", "BOTTOMRIGHT", s, nil)

    -- corner icon (raid marker shape)
    b.icon = b:CreateTexture(nil, "OVERLAY", nil, 7)
    b.icon:SetSize(C.badgeSize, C.badgeSize)
    b.icon:SetPoint("TOPRIGHT", 3, 3)   -- tucked into the corner, clear of the tag on the left

    -- short text tag in the TOP-left corner ("AH", "UP", "DE"...) on a dark chip.
    -- The bottom of the slot is left to the game's stack count ("20"), so
    -- the two never overlap.
    b.tagBg = b:CreateTexture(nil, "OVERLAY", nil, 6)
    b.tagBg:SetColorTexture(0, 0, 0, 0.75)
    b.tag = b:CreateFontString(nil, "OVERLAY")
    b.tag:SetFont(C.font, 8, "OUTLINE")
    b.tag:SetPoint("TOPLEFT", 3, -3)
    b.tagBg:SetPoint("TOPLEFT", b.tag, "TOPLEFT", -2, 1)
    b.tagBg:SetPoint("BOTTOMRIGHT", b.tag, "BOTTOMRIGHT", 2, -1)

    -- second, smaller tag right under the first: what the market says about an
    -- item that is held back (QUEST + HOT, KEEP + AH)
    b.tag2Bg = b:CreateTexture(nil, "OVERLAY", nil, 6)
    b.tag2Bg:SetColorTexture(0, 0, 0, 0.75)
    b.tag2 = b:CreateFontString(nil, "OVERLAY")
    b.tag2:SetFont(C.font, 8, "OUTLINE")
    b.tag2:SetPoint("TOPLEFT", b.tag, "BOTTOMLEFT", 0, -3)
    b.tag2Bg:SetPoint("TOPLEFT", b.tag2, "TOPLEFT", -2, 1)
    b.tag2Bg:SetPoint("BOTTOMRIGHT", b.tag2, "BOTTOMRIGHT", 2, -1)

    -- finished quest items (quiet markers): the slot is dimmed - "this can go"
    b.dim = b:CreateTexture(nil, "OVERLAY", nil, 4)
    b.dim:SetColorTexture(0, 0, 0, 0.55)
    b.dim:SetAllPoints()
    b.dim:Hide()

    -- pulsing glow: the items the bags-full card says to toss
    b.glow = b:CreateTexture(nil, "OVERLAY", nil, 5)
    b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    b.glow:SetBlendMode("ADD")
    b.glow:SetVertexColor(1.0, 0.35, 0.25, 1)
    b.glow:SetPoint("CENTER")
    local w = button:GetWidth() or 37
    b.glow:SetSize(w * 1.85, w * 1.85)
    b.glowAnim = b.glow:CreateAnimationGroup()
    b.glowAnim:SetLooping("BOUNCE")
    local fade = b.glowAnim:CreateAnimation("Alpha")
    fade:SetFromAlpha(1); fade:SetToAlpha(0.25); fade:SetDuration(0.6)
    b.glow:Hide()

    -- items that begin a quest: a thick cyan BORDER that pulses (the icon
    -- itself stays clear). Inner 3px frame + a softer 2px rim just outside.
    b.rim = CreateFrame("Frame", nil, b)
    b.rim:SetPoint("TOPLEFT", -2, 2); b.rim:SetPoint("BOTTOMRIGHT", 2, -2)
    b.rim:SetFrameLevel(b:GetFrameLevel() + 1)
    local function Frame(inset, size, alpha)
        for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, size }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, size },
                                { "TOPLEFT", "BOTTOMLEFT", size, nil }, { "TOPRIGHT", "BOTTOMRIGHT", size, nil } }) do
            local t = b.rim:CreateTexture(nil, "OVERLAY")
            t:SetColorTexture(START_COLOR[1], START_COLOR[2], START_COLOR[3], alpha)
            t:SetPoint(side[1], inset * (side[1]:find("LEFT") and 1 or -1), inset * (side[1]:find("TOP") and -1 or 1))
            t:SetPoint(side[2], inset * (side[2]:find("LEFT") and 1 or -1), inset * (side[2]:find("TOP") and -1 or 1))
            if side[3] then t:SetWidth(side[3]) else t:SetHeight(side[4]) end
        end
    end
    Frame(0, 2, 0.55)   -- soft outer rim (outside the slot)
    Frame(2, 3, 1.0)    -- bright 3px border on the slot edge
    b.rim:Hide()
    b.rimAnim = b.rim:CreateAnimationGroup()
    b.rimAnim:SetLooping("BOUNCE")
    local pulse = b.rimAnim:CreateAnimation("Alpha")
    pulse:SetFromAlpha(1); pulse:SetToAlpha(0.3); pulse:SetDuration(0.7)

    button.fgrBadge = b
    return b
end

-- glow colours: red = toss this (bags full), gold = this item begins a quest
local GLOW = { toss = { 1.0, 0.35, 0.25 }, quest = { 1.0, 0.82, 0.15 } }
local function SetGlow(badge, on, kind)
    if not badge.glow then return end
    -- quest starters: the pulsing gold border
    local quest = on and kind == "quest"
    if badge.rim then
        badge.rim:SetShown(quest)
        if quest then
            if not badge.rimAnim:IsPlaying() then badge.rimAnim:Play() end
        else
            badge.rimAnim:Stop()
        end
        if quest then badge.glowAnim:Stop(); badge.glow:Hide(); return end   -- border only, no soft glow
    end
    if on then
        local c = GLOW[kind or "toss"] or GLOW.toss
        badge.glow:SetVertexColor(c[1], c[2], c[3], 1)
        badge.glow:Show()
        if not badge.glowAnim:IsPlaying() then badge.glowAnim:Play() end
    else
        badge.glowAnim:Stop(); badge.glow:Hide()
    end
end

local function HideBadge(button)
    if rawget(button, "fgrBadge") then button.fgrBadge:Hide() end
end

-- The game's own yellow "upgrade" arrow only compares item level (a caster staff
-- gets it for a Feral druid). With FLAG's badges on, it's hidden so only FLAG's
-- spec-based UP marker shows; badges off = the game's arrow is back. Alpha, not
-- Hide(): the game shows/hides the arrow itself on every bag update.
local function GameUpgradeArrow(button, hide)
    local icon = rawget(button, "UpgradeIcon")
    if type(icon) == "table" and type(icon.SetAlpha) == "function" then
        pcall(icon.SetAlpha, icon, hide and 0 or 1)   -- never let the game's arrow block FLAG's badge
    end
end

function Overlays.Apply(button, bag, slot)
    if not button or not bag or not slot then return end
    GameUpgradeArrow(button, ns.db and ns.db.showBadges)
    if not (ns.db and ns.db.showBadges) then HideBadge(button); return end

    local key = ns.Key(bag, slot)
    local e = ns.results[key]
    local bucket = e and e.bucket and C.buckets[e.bucket]
    if not bucket and e and C.markers then
        bucket = (e.startsQuest and C.markers.START) or ((e.questNeed or e.questTool) and C.markers.QUEST) or (e.questDone and (e.questUnused and C.markers.TOSS or C.markers.DONE)) or (e.kept and C.markers.KEEP)
            or (e.learn and C.markers.LEARN) or nil
    end
    -- bags full: the items the loot card offers to toss get the skull and glow
    local toss = ns.tossKeys and ns.tossKeys[key]
    if toss or key == ns.lowestKey then   -- (lowestKey: bags almost full, the item to drop/sell)
        bucket = { color = { 0.60, 0.60, 0.60 }, icon = C.bagsFullIcon, tag = "DROP" }
    end
    if not bucket then HideBadge(button); return end

    -- Quiet markers (default): the slot shows the item's rarity (the game's
    -- own quality border) and nothing else, unless it needs you: an upgrade,
    -- a hot price, a quest to start, a finished quest item (dimmed), or an
    -- item whose group doesn't already say what to do with it (gear to sell
    -- in Gear, anything in the game's own bags). In FLAG Bags the Sell group's
    -- sub-headings (Auction house / Disenchant / Vendor) say the rest.
    if not (ns.db and ns.db.boldMarkers) then
        local group = rawget(button, "fgrGroup")       -- FLAG Bags: the group this slot is in
        local icon, soft
        if toss or key == ns.lowestKey then icon = C.bagsFullIcon
        elseif e and e.startsQuest then icon = C.markers.START.icon
        elseif e and e.questDone then icon = C.markers.DONE.icon
        elseif e and e.bucket == "UPGRADE" then icon = group ~= "UPGRADE" and bucket.icon or nil
        elseif e and e.bucket == "HOLD_TREND" then icon = bucket.icon
        elseif e and e.bucket then icon = group ~= "SELL" and bucket.icon or nil
        elseif e and e.learn then icon = C.markers.LEARN.icon
        elseif e and e.kept then icon, soft = C.markers.KEEP.icon, true end   -- you chose to keep it: a small, faint mark
        local dim = e and e.questDone and not toss
        if not icon and not dim then HideBadge(button); return end
        local badge = GetBadge(button)
        SetGlow(badge, toss and true or false, "toss")
        for _, edge in ipairs(badge.edges) do edge:Hide() end
        badge.tag:Hide(); badge.tagBg:Hide(); badge.tag2:Hide(); badge.tag2Bg:Hide()
        badge.icon:SetTexture(icon)
        badge.icon:SetSize(soft and 10 or C.badgeSize, soft and 10 or C.badgeSize)
        badge.icon:SetAlpha(soft and 0.8 or 1)
        badge.icon:SetShown(icon ~= nil)
        badge.dim:SetShown(dim and true or false)
        badge:Show()
        return
    end

    local badge = GetBadge(button)
    badge.dim:Hide()
    badge.icon:SetSize(C.badgeSize, C.badgeSize); badge.icon:SetAlpha(1)
    -- toss (bags full) wins over the quest glow; quest starters pulse gold
    local startsQuest = e and e.startsQuest
    SetGlow(badge, (toss or startsQuest) and true or false, toss and "toss" or "quest")
    local r, g, b = bucket.color[1], bucket.color[2], bucket.color[3]
    local showBorder = C.badgeStyle == "border" or C.badgeStyle == "both"
    local showIcon   = C.badgeStyle == "icon" or C.badgeStyle == "both"
    -- the frame shows the item's QUALITY (green / blue / purple / orange), as
    -- the game's own border would - it sits on top of it. The marker colour
    -- stays on the tag (UP, AH, VEND...). Grey and white items: marker colour.
    local br, bg, bb = r, g, b
    local q = e and e.quality
    if q and not ns.IsSecret(q) and q >= 2 then
        local qc = (ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q])
        if qc and qc.r then br, bg, bb = qc.r, qc.g, qc.b
        elseif C_Item and C_Item.GetItemQualityColor then
            local ok, qr, qg, qb = pcall(C_Item.GetItemQualityColor, q)
            if ok and qr then br, bg, bb = qr, qg, qb end
        end
    end
    for _, edge in ipairs(badge.edges) do
        edge:SetVertexColor(br, bg, bb, 0.9)
        edge:SetShown(showBorder)
    end
    badge.icon:SetTexture(bucket.icon)
    badge.icon:SetShown(showIcon)
    badge.tag:SetText(bucket.tag or "")
    badge.tag:SetTextColor(r, g, b)
    badge.tag:SetShown(bucket.tag ~= nil)
    badge.tagBg:SetShown(bucket.tag ~= nil)
    -- held back (quest / keep) but the market has an opinion: show it small
    local market = e and (e.questNeed or e.kept) and e.marketBucket and C.buckets[e.marketBucket]
    if market and market.tag then
        badge.tag2:SetText(market.tag)
        badge.tag2:SetTextColor(market.color[1], market.color[2], market.color[3])
        badge.tag2:Show(); badge.tag2Bg:Show()
    else
        badge.tag2:Hide(); badge.tag2Bg:Hide()
    end
    badge:Show()
end

-- ---------------------------------------------------------------------
--  Finding Blizzard's item buttons
-- ---------------------------------------------------------------------
local function ButtonBagSlot(button, fallbackBag)
    local bag = fallbackBag
    if button.GetBagID then bag = button:GetBagID()
    elseif button.GetBankTabID then bag = button:GetBankTabID() end
    local slot = button.GetContainerSlotID and button:GetContainerSlotID() or button:GetID()
    return bag, slot
end

local function ForContainerFrame(frame, fn)
    if not frame or not frame:IsShown() then return end
    -- a game bag window FLAG Bags has made invisible (alpha 0): no badges or
    -- keep-mode click catchers on its hidden buttons
    if frame.GetAlpha and frame:GetAlpha() == 0 then return end
    if frame.EnumerateValidItems then
        for _, button in frame:EnumerateValidItems() do
            button.fgrBlizzard = true
            fn(button, ButtonBagSlot(button))
        end
    else
        local name, bag = frame:GetName(), frame:GetID()
        for i = 1, (frame.size or 36) do
            local button = _G[name .. "Item" .. i]
            if button and button:IsShown() then button.fgrBlizzard = true; fn(button, bag, button:GetID()) end
        end
    end
end

-- Which bag + slot a bank item button shows (works for old and new bank windows)
local function BankButtonBagSlot(b)
    local ok, bag, slot
    if b.GetBankTabID and b.GetContainerSlotID then
        ok, bag = pcall(b.GetBankTabID, b)
        local ok2, s = pcall(b.GetContainerSlotID, b)
        if ok and ok2 then return bag, s end
    end
    if b.GetBagID then
        ok, bag = pcall(b.GetBagID, b)
        if ok and bag then return bag, b:GetID() end
    end
    local name = b.GetName and b:GetName() or ""
    if name:match("^BankFrameItem%d+$") then return BANK_CONTAINER or -1, b:GetID() end
end

-- Walk every frame inside the bank window and find the item buttons,
-- whatever this client's bank layout looks like.
local function WalkBank(frame, fn, depth, seen)
    if depth > 7 or not frame or not frame.GetChildren then return end
    for _, child in ipairs({ frame:GetChildren() }) do
        if not seen[child] and child.IsShown and child:IsShown() then
            seen[child] = true
            local bag, slot = BankButtonBagSlot(child)
            if bag and slot and slot > 0 then
                child.fgrBlizzard = true
                fn(child, bag, slot)
            else
                WalkBank(child, fn, depth + 1, seen)
            end
        end
    end
end

local function ForEachItemButton(fn)
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        ForContainerFrame(_G["ContainerFrame" .. i], fn)
    end
    ForContainerFrame(_G.ContainerFrameCombinedBags, fn)

    -- slots drawn by bag addons (see "Bag addons" below)
    if Overlays.foreignButtons and Overlays.ForeignBagSlotOf then
        for button in pairs(Overlays.foreignButtons) do
            if button:IsVisible() then
                local bag, slot = Overlays.ForeignBagSlotOf(button)
                if bag then fn(button, bag, slot) end
            end
        end
    end

    -- Bank (classic bank, modern bank, tabbed bank panel)
    local seen = {}
    if BankFrame and BankFrame:IsShown() then WalkBank(BankFrame, fn, 0, seen) end
    if BankPanel and BankPanel:IsShown() then WalkBank(BankPanel, fn, 0, seen) end
end

-- /fgr debugbank: what does the addon see in the bank?
function ns.DebugBank()
    local scanned = 0
    for _, e in pairs(ns.results) do if e.inBank then scanned = scanned + 1 end end
    local found, sample = 0, {}
    local ok, err = pcall(ForEachItemButton, function(b, bag, slot)
        if bag == (BANK_CONTAINER or -1) or (bag and bag > (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4)) then
            found = found + 1
            if #sample < 4 then sample[#sample + 1] = tostring(b.GetName and b:GetName() or "?") .. "=" .. tostring(bag) .. ":" .. tostring(slot) end
        end
    end)
    ns.Print(string.format("Bank open: %s | bank items priced: %d | bank slots found: %d | %s%s",
        tostring(ns.atBank), scanned, found, table.concat(sample, ", "), ok and "" or (" | error: " .. tostring(err))))
    -- every container the game has, with slots and items: shows which numbers this client's bank uses
    local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local mine = {}
    for _, bag in ipairs(ns.BankBags and ns.BankBags() or {}) do mine[bag] = true end
    local parts = {}
    for bag = -5, 30 do
        local okN, n = pcall(ns.ContainerSize or numSlots, bag)
        if okN and n and n > 0 then
            local items = 0
            for slot = 1, n do if ns.GetSlotInfo(bag, slot) then items = items + 1 end end
            parts[#parts + 1] = format("%d:%d/%d%s", bag, items, n, mine[bag] and "*" or "")
        end
    end
    ns.Print("Containers (bag:items/slots, * = FLAG reads it as bank): " .. table.concat(parts, "  "))
    local learned = {}
    for k, v in pairs(ns.db.bankTabSize or {}) do learned[#learned + 1] = tostring(k) .. "=" .. tostring(v) end
    local direct = {}
    for _, tab in ipairs(ns.BankTabIDs and ns.BankTabIDs() or {}) do
        local okN, n = pcall(numSlots, tab)
        local items = 0
        for slot = 1, 98 do if ns.GetSlotInfo(tab, slot) then items = items + 1 end end
        direct[#direct + 1] = format("%d: game says %s slots, %d items found", tab, tostring(okN and n), items)
    end
    ns.Print("Tab sizes learned: " .. (#learned > 0 and table.concat(learned, " ") or "none") .. " | " .. table.concat(direct, "; "))
    if C_Bank and C_Bank.FetchPurchasedBankTabIDs and Enum and Enum.BankType then
        local okT, tabs = pcall(C_Bank.FetchPurchasedBankTabIDs, Enum.BankType.Character)
        ns.Print("Bank tabs: " .. (okT and type(tabs) == "table" and table.concat(tabs, ", ") or "none"))
    end
end

-- Refresh all visible buttons (coalesced to once per frame).
local pending = false
function Overlays.RefreshAll()
    if pending then return end
    pending = true
    C_Timer.After(0.05, function()
        pending = false
        -- each slot on its own: one odd button can't stop the others
        local ok, err = pcall(ForEachItemButton, function(b, bag, slot)
            if Overlays.foreignButtons and Overlays.foreignButtons[b] and not rawget(b, "fgrBlizzard") then
                pcall(Overlays.ApplyForeign, b)   -- checks it's the live item, not an alt's
            else
                pcall(Overlays.Apply, b, bag, slot)
                if Overlays.ItemLevelOnButton then pcall(Overlays.ItemLevelOnButton, b, bag, slot) end
                if Overlays.UpdateCatcher then pcall(Overlays.UpdateCatcher, b, bag, slot) end
            end
        end)
        if not ok and ns.debug then ns.Print("Overlay error: " .. tostring(err)) end
    end)
end

local function HookFrames()
    local function Hook(frame)
        if not frame or frame.fgrHooked then return end
        frame.fgrHooked = true
        frame:HookScript("OnShow", Overlays.RefreshAll)
        if frame.UpdateItems then hooksecurefunc(frame, "UpdateItems", Overlays.RefreshAll) end
    end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do Hook(_G["ContainerFrame" .. i]) end
    Hook(_G.ContainerFrameCombinedBags)
    Hook(_G.BankFrame)
    Hook(_G.BankPanel)
    if type(ContainerFrame_Update) == "function" then
        hooksecurefunc("ContainerFrame_Update", Overlays.RefreshAll)
    end
end


-- ---------------------------------------------------------------------
--  Bag addons (Bagnon, Baganator, BetterBags, BagSmith ...)
--  They draw their own item slots, but every one of them fills a slot
--  through the game's shared SetItemButtonCount / SetItemButtonTexture.
--  FLAG listens to those two, works out which bag + slot the button shows,
--  and puts the same badge on it.
--  A bag addon can also show an alt's bags or a closed bank from its cache:
--  the badge only shows when the button's item really is the item in that
--  bag slot right now.
-- ---------------------------------------------------------------------
local MAX_BAG = 20   -- bags, bank bags and bank tabs all fit under this; negative = special bank containers

-- Which bag + slot a bag addon's button shows (nil = not a bag item button)
local function ForeignBagSlot(button)
    if type(button) ~= "table" or rawget(button, "fgrBlizzard") or not button.GetID then return end
    local bag
    local raw = rawget(button, "fgrBag") or rawget(button, "bagID")      -- FLAG Bags; BetterBags, Blizzard template
    if type(raw) == "number" then bag = raw end
    if not bag and type(rawget(button, "bag")) == "number" and button.GetBag then bag = button.bag end   -- Bagnon
    if not bag and type(rawget(button, "BGR")) == "table" then                                        -- Baganator
        local ok, b = false, nil
        if button.GetBagID then ok, b = pcall(button.GetBagID, button) end
        if ok and type(b) == "number" then bag = b
        else
            local parent = button:GetParent()
            bag = parent and parent.GetID and parent:GetID()
        end
    end
    local bname = button.GetName and button:GetName()
    if type(bname) ~= "string" then bname = "" end
    if not bag and button.GetBagID and not bname:match("^Merchant") then
        local ok, b = pcall(button.GetBagID, button)          -- other bag addons built on the game's bag button
        if ok and type(b) == "number" then bag = b end
    end
    if type(bag) ~= "number" or bag > MAX_BAG or bag < -5 then return end
    local ok, slot = pcall(button.GetID, button)
    if not ok or type(slot) ~= "number" or slot < 1 then return end
    return bag, slot
end

-- The item the bag addon says this button shows, when it tells us
local function ShownItemID(button)
    if rawget(button, "fgrFlagBags") then return rawget(button, "fgrItemID") end   -- FLAG Bags / FLAG Bank
    local bgr = rawget(button, "BGR")
    if type(bgr) == "table" then return bgr.itemID or (bgr.itemLink and tonumber(tostring(bgr.itemLink):match("item:(%d+)"))) end
    local info = rawget(button, "info")
    if type(info) == "table" then return info.itemID end
end

local foreign = setmetatable({}, { __mode = "k" })   -- bag addon buttons seen so far
Overlays.foreignButtons = foreign

local function ApplyForeign(button)
    local bag, slot = ForeignBagSlot(button)
    if not bag then return end
    local live = ns.GetSlotInfo(bag, slot)
    local shown = ShownItemID(button)
    if not (live and live.itemID) or (shown and shown ~= live.itemID) then
        -- empty, or an alt's / cached bag: no badge
        if rawget(button, "fgrBadge") then button.fgrBadge:Hide() end
        if rawget(button, "fgrCatch") then button.fgrCatch:Hide() end
        return
    end
    Overlays.Apply(button, bag, slot)
    if Overlays.UpdateCatcher then Overlays.UpdateCatcher(button, bag, slot) end
    -- the bag addon's window gets the FLAG Keep button too (once)
    if not rawget(button, "fgrWindowDone") and not rawget(button, "fgrFlagBags") and Overlays.AddKeepButton then
        button.fgrWindowDone = true
        local f, depth = button, 0
        while f.GetParent and f:GetParent() and f:GetParent() ~= UIParent and depth < 12 do
            f, depth = f:GetParent(), depth + 1
        end
        -- the game's own bag windows (and their holder ContainerFrameContainer)
        -- have the icon in their title bar already: never a second button
        local fname = f.GetName and f:GetName()
        local gameBags = f == _G.ContainerFrameContainer or (type(fname) == "string" and fname:find("^ContainerFrame"))
        if f ~= button and f ~= BankFrame and not gameBags and f.GetParent and f:GetParent() == UIParent then pcall(Overlays.AddKeepButton, f, true) end
    end
end
Overlays.ApplyForeign = ApplyForeign

-- Coalesced: many slots update at once, badges are drawn once a moment later
local queue, queued = {}, false
-- Checked a moment later, not right away: Baganator fills the slot first and
-- only then records which item it holds.
local function Flush()
    queued = false
    for button in pairs(queue) do
        queue[button] = nil
        if ForeignBagSlot(button) then
            foreign[button] = true
            pcall(ApplyForeign, button)
        elseif foreign[button] then
            if rawget(button, "fgrBadge") then button.fgrBadge:Hide() end
            if rawget(button, "fgrCatch") then button.fgrCatch:Hide() end
        end
    end
end
local function OnSlotFilled(button)
    if type(button) ~= "table" or rawget(button, "fgrBlizzard") then return end
    queue[button] = true
    if not queued then queued = true; C_Timer.After(0, Flush) end
end
if type(SetItemButtonCount) == "function" then hooksecurefunc("SetItemButtonCount", OnSlotFilled) end
if type(SetItemButtonTexture) == "function" then hooksecurefunc("SetItemButtonTexture", OnSlotFilled) end
Overlays.ForeignBagSlotOf = ForeignBagSlot


ns.On("READY", HookFrames)
ns.On("SCAN_DONE", Overlays.RefreshAll)
ns.On("SETTINGS_CHANGED", Overlays.RefreshAll)

-- ---------------------------------------------------------------------
--  Keep mode: a "Keep/Unkeep" button in your bags. Click it, then click any
--  item in your bags or bank to keep it (green KEEP marker) - click it again
--  to unkeep. Click "Done", close your bags or enter combat to stop.
--  The clicks land on FLAG's own invisible layer over each slot, so the
--  game's item buttons are never touched (nothing is used or picked up).
-- ---------------------------------------------------------------------
local keepMode = false
local keepButtons = {}

local function CatcherFor(button)
    if rawget(button, "fgrCatch") then return button.fgrCatch end
    local c = CreateFrame("Button", nil, button)
    c:SetAllPoints()
    c:SetFrameLevel(button:GetFrameLevel() + 20)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c.hl = c:CreateTexture(nil, "HIGHLIGHT")
    c.hl:SetAllPoints()
    c.hl:SetColorTexture(0.3, 0.9, 0.4, 0.35)
    c:SetScript("OnClick", function(self)
        local info = self.bag and ns.GetSlotInfo(self.bag, self.slot)
        local itemID = info and info.itemID
        if not itemID then return end
        local name = info.hyperlink or (ns.GetItemInfo(itemID)) or "item"
        ns.ToggleKeep(itemID, name, info.hyperlink)
    end)
    c:SetScript("OnEnter", function(self)
        if not self.bag then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetBagItem then pcall(GameTooltip.SetBagItem, GameTooltip, self.bag, self.slot) end
        local info = ns.GetSlotInfo(self.bag, self.slot)
        local kept = info and info.itemID and ns.IsKept(info.itemID, info.hyperlink)
        GameTooltip:AddLine(kept and "Keep mode: click to unkeep" or "Keep mode: click to keep", 0.3, 0.9, 0.4)
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c:Hide()
    button.fgrCatch = c
    return c
end

local function UpdateCatcher(button, bag, slot)
    if keepMode then
        local c = CatcherFor(button)
        c.bag, c.slot = bag, slot
        c:Show()
    elseif rawget(button, "fgrCatch") then
        button.fgrCatch:Hide()
    end
end
Overlays.UpdateCatcher = UpdateCatcher

local function StyleKeepButtons()
    for _, kb in ipairs(keepButtons) do
        if rawget(kb, "fgrIcon") then
            -- the small icon on the game's bags: lit green while keep mode is on
            kb.ring:SetVertexColor(keepMode and 0.3 or 1, keepMode and 0.95 or 0.82, keepMode and 0.4 or 0.25, 1)
            kb.glow:SetShown(keepMode)
        else
            kb:SetText(keepMode and "|cffffc840FLAG|r |cff4cd964Done|r" or "|cffffc840FLAG|r Keep")
        end
    end
end

local function HideAllCatchers(frame)
    if frame and frame.EnumerateValidItems then
        for _, b in frame:EnumerateValidItems() do if rawget(b, "fgrCatch") then b.fgrCatch:Hide() end end
    end
end

function Overlays.SetKeepMode(on)
    on = on and true or false
    if on and InCombatLockdown and InCombatLockdown() then
        ns.Print("Keep mode can't start in combat.")
        return
    end
    if keepMode == on then return end
    keepMode = on
    StyleKeepButtons()
    if ns.Bags and ns.Bags.ShowKeepMode then pcall(ns.Bags.ShowKeepMode, on) end   -- FLAG Bags' header button
    if on then
        ns.Print("Keep mode: click items in your bags or bank to keep them (green KEEP marker) - click again to unkeep. Click Done when finished.")
    else
        ns.Print("Keep mode off.")
    end
    -- show or hide the click layer on every visible slot now
    pcall(ForEachItemButton, UpdateCatcher)
    if not on then
        for button in pairs(Overlays.foreignButtons or {}) do
            if rawget(button, "fgrCatch") then button.fgrCatch:Hide() end
        end
        -- slots of bags that are closed now too
        for i = 1, (NUM_CONTAINER_FRAMES or 13) do pcall(HideAllCatchers, _G["ContainerFrame" .. i]) end
        pcall(HideAllCatchers, _G.ContainerFrameCombinedBags)
    end
    Overlays.RefreshAll()
end
function Overlays.IsKeepMode() return keepMode end

-- The game's own bags: a small round Keep icon INSIDE the bag's title bar,
-- next to its close button - it never sticks out over the bag beside it.
local function GameBagKeepIcon(frame)
    local kb = CreateFrame("Button", nil, frame)
    kb:SetSize(20, 20)
    kb.fgrIcon = true
    kb.icon = kb:CreateTexture(nil, "ARTWORK")
    kb.icon:SetPoint("TOPLEFT", 3, -3); kb.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    kb.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_4")   -- green triangle (FLAG's KEEP mark)
    kb.ring = kb:CreateTexture(nil, "OVERLAY")
    kb.ring:SetAllPoints()
    kb.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    kb.ring:SetTexCoord(0, 0.6, 0, 0.6)
    kb.glow = kb:CreateTexture(nil, "BACKGROUND")
    kb.glow:SetPoint("TOPLEFT", -3, 3); kb.glow:SetPoint("BOTTOMRIGHT", 3, -3)
    kb.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); kb.glow:SetBlendMode("ADD")
    kb.glow:SetVertexColor(0.3, 1, 0.4, 0.9); kb.glow:Hide()
    kb:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    return kb
end

local function AddKeepButton(frame, fromBagAddon)
    if not frame or rawget(frame, "fgrKeepBtn") then return end
    local kb
    if fromBagAddon then
        kb = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        kb:SetSize(84, 18)
        kb:SetText("|cffffc840FLAG|r Keep")
    else
        kb = GameBagKeepIcon(frame)
    end
    -- In the title bar, in the empty space between the bag portrait and the
    -- centred title. A bag too narrow for that (one small bag) gets it just
    -- outside its top-left corner instead.
    local function Place()
        kb:ClearAllPoints()
        -- above every part of the bag window (title bar, borders, money row),
        -- or the bag's own art hides the button
        local top = frame:GetFrameLevel()
        for _, child in ipairs({ frame:GetChildren() }) do
            if child ~= kb and child.GetFrameLevel then top = math.max(top, child:GetFrameLevel()) end
        end
        kb:SetFrameStrata(frame:GetFrameStrata())
        kb:SetFrameLevel(math.min(top + 5, 9000))
        if fromBagAddon then
            -- a bag addon's window has its own buttons on the title bar:
            -- sit just above its top-left corner instead
            kb:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 4, 2)
        else
            -- inside the title bar, just left of the bag's close button
            local fname = frame.GetName and frame:GetName()
            local close = rawget(frame, "CloseButton") or (type(fname) == "string" and _G[fname .. "CloseButton"]) or nil
            if type(close) == "table" and close.GetObjectType then
                kb:SetPoint("RIGHT", close, "LEFT", 0, 0)
            else
                kb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -26, -4)
            end
        end
    end
    Place()
    -- again a moment after the bag opens, once the game has laid it out
    frame:HookScript("OnShow", function() Place(); C_Timer.After(0.1, Place) end)
    kb:SetScript("OnClick", function() Overlays.SetKeepMode(not keepMode) end)
    kb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(keepMode and "FLAG Keep: click when Done" or "FLAG: Keep / unkeep items")
        GameTooltip:AddLine("Click, then click items in your bags or bank to keep them - they're never posted, sold or disenchanted. Click a kept item again to unkeep it.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    kb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- bags closed: keep mode ends
    frame:HookScript("OnHide", function() Overlays.SetKeepMode(false) end)
    frame.fgrKeepBtn = kb
    keepButtons[#keepButtons + 1] = kb
    StyleKeepButtons()
end

Overlays.AddKeepButton = AddKeepButton   -- bag addons' windows too (see "Bag addons")

ns.On("READY", function()
    AddKeepButton(_G.ContainerFrame1)
    AddKeepButton(_G.ContainerFrameCombinedBags)
end)

local keepEvents = CreateFrame("Frame")
keepEvents:RegisterEvent("PLAYER_REGEN_DISABLED")   -- normal event: combat starts, keep mode ends
keepEvents:SetScript("OnEvent", function() Overlays.SetKeepMode(false) end)

-- ---------------------------------------------------------------------
--  Tooltips
-- ---------------------------------------------------------------------
-- Stack size and soulbound state of the bag slot the tooltip belongs to.
local function StackCountFromOwner(tooltip)
    local owner = tooltip:GetOwner()
    if not owner then return 1 end
    if owner.fgrCount then return owner.fgrCount, owner.fgrBound end -- rows in our own window

    local bag, slot
    local name = owner.GetName and owner:GetName() or ""
    if owner.GetBagID or owner.GetBankTabID then
        bag, slot = ButtonBagSlot(owner)
    elseif name:match("^ContainerFrame%d+Item%d+$") then
        bag, slot = owner:GetParent():GetID(), owner:GetID()
    elseif name:match("^BankFrameItem%d+$") then
        bag, slot = BANK_CONTAINER or -1, owner:GetID()
    end
    if bag and slot then
        local ok, info = pcall(ns.GetSlotInfo, bag, slot)
        if ok and info and info.stackCount then return info.stackCount, info.isBound end
    end
    return 1
end

local T = C.colors
local function Line(tooltip, left, right, rc)
    rc = rc or T.text
    tooltip:AddDoubleLine(left, right, T.muted[1], T.muted[2], T.muted[3], rc[1], rc[2], rc[3])
end

-- A stack: the price of one goes with the label ("Worth (2 x 18s 99c)") and the
-- total stands alone on the right - two amounts side by side were hard to read
local function PerLabel(label, total, count)
    if not total or (count or 1) <= 1 then return label end
    return label .. " (" .. count .. " x " .. ns.Money(math.floor(total / count + 0.5)) .. ")"
end

local function AddTooltipLines(tooltip, itemID)
    if not (ns.db and ns.db.showTooltip) or not itemID then return end
    local count, isBound = StackCountFromOwner(tooltip)
    -- the exact item shown ("...of Agility" has stats, the plain item ID doesn't):
    -- without it an upgrade could be advised as "Vendor"
    local link
    if tooltip.GetItem then
        local ok, _, l = pcall(tooltip.GetItem, tooltip)
        if ok and type(l) == "string" and not ns.IsSecret(l) and tonumber(l:match("item:(%d+)")) == itemID then link = l end
    end
    local e = ns.EvaluateItem(itemID, { count = count, isBound = isBound, link = link })
    if not e then return end

    tooltip:AddLine(" ")
    local full = ns.TooltipFull()
    if full then
        tooltip:AddLine("FLAG", T.accent[1], T.accent[2], T.accent[3])
    else
        -- the Shift hint right next to the title, where the eye lands first
        tooltip:AddDoubleLine("FLAG", "Hold SHIFT for details", T.accent[1], T.accent[2], T.accent[3], 0.95, 0.95, 0.95)
    end

    -- Short version (default): the advice and what it's worth - Shift shows everything
    if not full then
        if e.bucket then
            local b = C.buckets[e.bucket]
            Line(tooltip, "Advice", b.label, b.color)
        elseif e.startsQuest then
            tooltip:AddLine(e.reason, 0.20, 0.90, 1.00, true)
        elseif e.questDone then
            tooltip:AddLine(e.reason, 0.95, 0.55, 0.45, true)
        elseif e.questTool then
            tooltip:AddLine(e.reason, 1, 0.82, 0.1, true)
        elseif e.questNeed then
            local q = e.questNeed
            tooltip:AddLine(format(q.done and "For %s (%d/%d) - kept until you hand it in" or "Needed for %s (%d/%d) - kept",
                q.quest, q.have, q.need), 1, 0.82, 0.1, true)
        elseif e.learn and e.reason then
            tooltip:AddLine(e.reason, 1.00, 0.45, 0.78, true)
        elseif e.kept or e.tool or e.reagent then
            tooltip:AddLine(e.reason or "Kept", 0.3, 0.85, 0.45, true)
        elseif e.reason then
            tooltip:AddLine("No advice: " .. e.reason, 0.6, 0.62, 0.68, true)
        end
        local worth = e.netAH and e.netAH > (e.vendorTotal or 0) and e.netAH or (e.vendorTotal > 0 and e.vendorTotal) or nil
        if worth then
            local n = count or 1
            Line(tooltip, PerLabel("Worth", worth, n),
                ns.Money(worth) .. (e.netAH and worth == e.netAH and "  (AH)" or "  (vendor)"))
        end
        if e.heldBack then tooltip:AddLine(e.heldBack == "skipped" and "Skipped this session" or "Already posted from this slot", 0.95, 0.75, 0.3) end
        tooltip:Show()
        return
    end

    -- Where you have it: this character and your alts (bags, bank, worn)
    if ns.db.showOwned ~= false and ns.WhoHas then
        local who, total = ns.WhoHas(itemID)
        if total > 0 then
            Line(tooltip, "You have", tostring(total), T.positive)
            for i = 1, math.min(6, #who) do
                local w = who[i]
                local parts = {}
                if w.bags > 0 then parts[#parts + 1] = w.bags .. " bags" end
                if w.bank > 0 then parts[#parts + 1] = w.bank .. " bank" end
                if w.worn > 0 then parts[#parts + 1] = "worn" end
                local cc = w.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[w.class]
                local name = "   " .. w.name .. (w.me and " (you)" or "")
                tooltip:AddDoubleLine(name, table.concat(parts, ", "),
                    cc and cc.r or 0.8, cc and cc.g or 0.8, cc and cc.b or 0.8, 0.85, 0.85, 0.85)
            end
            if #who > 6 then tooltip:AddLine(format("   ... and %d more characters", #who - 6), 0.6, 0.6, 0.6) end
        end
    end

    local suffix = count > 1 and (" (x" .. count .. ")") or ""   -- Disenchant line below
    if e.vendorTotal > 0 then
        Line(tooltip, PerLabel("Vendor", e.vendorTotal, count), ns.Money(e.vendorTotal))
    else
        Line(tooltip, "Vendor", "can't be sold to vendors", T.muted)
    end

    if e.netAH then
        local cutPct = math.floor(ns.GetCut() * 100 + 0.5)
        Line(tooltip, PerLabel("AH", e.netAH, count) .. " after " .. cutPct .. "% cut", ns.Money(e.netAH))
        if (e.deposit or 0) > 0 then
            Line(tooltip, C.includeDeposit and "Deposit (counted as cost)" or "Deposit (refunded when sold)",
                ns.Money(e.deposit), T.muted)
        end
        -- Always show a positive amount and say WHO pays more.
        if e.extraGold > 0 then
            Line(tooltip, "AH pays more", ns.Money(e.extraGold) .. " more" .. (e.profitPct and ("  (+" .. ns.Pct(e.profitPct) .. ")") or ""), T.positive)
        elseif e.extraGold < 0 then
            Line(tooltip, "Vendor pays more", ns.Money(-e.extraGold) .. " more  (AH " .. ns.Pct(e.profitPct) .. ")", T.negative)
        else
            Line(tooltip, "AH vs vendor", "Same price", T.muted)
        end
        if (e.smartAdj or 0) ~= 0 or (e.manualAdj or 0) ~= 0 then
            Line(tooltip, "Posts at (each)", ns.Money(e.ahUnit) .. "  vs market " .. ns.Money(e.marketUnit))
        end
        local trendColor = (e.trendPct or 0) >= C.trendHotPct and C.buckets.HOLD_TREND.color
            or ((e.trendPct or 0) < 0 and T.negative or T.text)
        Line(tooltip, "24h trend" .. (e.mixedTrend and " (all versions)" or ""), (e.trendPct or 0) == 0 and "- (needs a day of syncs)" or ns.Pct(e.trendPct, true), trendColor)
        -- How often it sells, and is it worth the deposit risk?
        local mk = ns.GetMarket(itemID) or {}
        if mk.sold then
            local early = (mk.soldHours or 0) < 12 and format("  (early: %sh of data)", mk.soldHours) or ""
            Line(tooltip, "Sells per day", format("~%s%s", mk.sold, early), mk.sold > 0 and T.text or T.negative)
            if mk.added then   -- how fast competitors post (Sure sell expects some to undercut you)
                Line(tooltip, "New listings per day", format("~%s (%d%% at or under market)", mk.added,
                    math.floor((mk.addedLow or 0) * 100 + 0.5)), T.muted)
            end
            if e.sellChance then
                local hours = ({ 12, 24, 48 })[ns.db.duration] or 24
                Line(tooltip, format("Chance to sell in %dh", hours), format("~%d%%", math.floor(e.sellChance * 100 + 0.5)),
                    e.sellChance >= 0.5 and T.positive or (e.sellChance >= 0.2 and T.accent or T.negative))
                Line(tooltip, "Expected gain vs vendor", (e.expectedGain >= 0 and "+" or "-") .. ns.Money(math.abs(e.expectedGain)),
                    e.expectedGain > 0 and T.positive or T.negative)
            end
        else
            Line(tooltip, "Sells per day", "unknown (needs 3h of syncs)", T.muted)
            if e.sellChance then   -- known from your own history only
                Line(tooltip, "Chance to sell", format("~%d%%", math.floor(e.sellChance * 100 + 0.5)),
                    e.sellChance >= 0.5 and T.positive or (e.sellChance >= 0.2 and T.accent or T.negative))
            end
        end
        -- Your own results with this item (from AH mail)
        local st = ns.AuctionStats and ns.AuctionStats(e.name)
        if st then
            local text
            if st.units then
                text = format("%d of %d items sold%s", st.sold, st.sold + st.expired,
                    st.avg and ("  -  " .. ns.Money(st.avg) .. " each") or "")
            else
                text = format("%d sale(s), %d expired%s", st.sold, st.expired,
                    st.perSale and ("  -  " .. ns.Money(st.perSale) .. " per sale") or "")
            end
            Line(tooltip, "Your AH history", text,
                st.sold == 0 and T.negative or (st.expired > st.sold and T.accent or T.positive))
        end
        local m = ns.GetMarket(itemID) or {}
        local cheaper = ns.CheaperText(itemID, e.ahUnit)
        if cheaper then Line(tooltip, "At your price", cheaper) end
        if m.expiring then
            Line(tooltip, "Supply dropping", m.expiring .. "% expires within 2h", T.accent)
        end
        if m.shock and ns.Feature("marketWarnings") then
            Line(tooltip, "Market right now", m.shock == "buyout"
                and format("bought out (%d listed, usually %d) - likely going up", m.qty or 0, m.shockUsual or 0)
                or format("flooded (%d listed, usually %d) - prices dropping", m.qty or 0, m.shockUsual or 0),
                m.shock == "buyout" and T.positive or T.negative)
        end
        if m.fc then
            -- learned from this AH's history; fcHit = how often forecasts this size were right
            local dir = m.fc > 0 and "up" or "down"
            Line(tooltip, "Next 24h (forecast)", format("%s%d%%  %s  (right %d%% of the time)",
                m.fc > 0 and "+" or "", m.fc, dir, m.fcHit or 0), m.fc > 0 and T.positive or T.negative)
            if m.fc >= 15 then Line(tooltip, " ", "Selling? Wait a day.  Buying? Buy today.", T.positive)
            elseif m.fc <= -15 then Line(tooltip, " ", "Selling? Sell today.  Buying? Wait a day.", T.negative) end
        end
        if m.bestHour or m.bestDay then
            local when = m.bestHour and format("around %02d:00", ns.LocalHour(m.bestHour)) or ""
            if m.bestDay then when = ns.DayName(m.bestDay) .. (m.bestHour and ", " or "") .. when end
            Line(tooltip, "Best time to post", when, T.positive)
        end
    else
        tooltip:AddLine("No AH data for this item", T.muted[1], T.muted[2], T.muted[3])
    end

    -- Disenchant: average value of the materials (green/blue/epic gear)
    if e.deValue then
        local need = e.canDE == false and format("  (needs Enchanting %d)", e.deSkill or 1) or ""
        Line(tooltip, "Disenchant (avg)" .. suffix, ns.Money(e.deValue) .. need, C.buckets.DISENCHANT.color)
        -- what it gives: material, chance, how many, AH value each
        for _, m in ipairs(ns.DisenchantBreakdown(itemID) or {}) do
            local name = ns.UI and ns.UI.ItemName({ itemID = m.itemID }) or (ns.GetItemInfo(m.itemID) or ("Item #" .. m.itemID))
            local amount = (m.avg % 1 == 0) and format("%d", m.avg) or format("~%.1f", m.avg)
            local price = (m.unit and m.unit > 0) and (ns.Money(m.unit) .. " each") or "no price"
            tooltip:AddDoubleLine(format("   %s  %s%%  x%s", name, m.chance % 1 == 0 and format("%d", m.chance) or format("%.1f", m.chance), amount),
                price, 0.8, 0.8, 0.8, 0.9, 0.9, 0.9)
        end
    end

    local owner = tooltip:GetOwner()
    if ns.lowestEntry and owner and owner.GetID and ns.lowestEntry.itemID == itemID then
        tooltip:AddLine("Least valuable item in your bags (bags almost full)", 0.95, 0.95, 0.95)
    end

    -- Protected items: say so, so nobody wonders why it isn't listed
    if e.refused then
        tooltip:AddLine("Can't be auctioned (the AH refused it)", 0.95, 0.5, 0.3)
    end
    if e.tool then
        tooltip:AddLine("Profession tool - never sold or disenchanted", 0.3, 0.85, 0.45)
    elseif e.kept then
        tooltip:AddLine("You chose to keep this - never sold or disenchanted (FLAG Keep button on your bags to undo)", 0.3, 0.85, 0.45, true)
    end
    if e.learn and e.reason then
        tooltip:AddLine(e.reason, 1.00, 0.45, 0.78, true)
    end
    if e.startsQuest then tooltip:AddLine(e.reason, 0.20, 0.90, 1.00, true) end
    if e.questDone then tooltip:AddLine(e.reason, 0.95, 0.55, 0.45, true) end
    if e.questTool then tooltip:AddLine(e.reason, 1, 0.82, 0.1, true) end
    if e.questNeed then
        local q = e.questNeed
        tooltip:AddLine(format(q.done and "For %s (%d/%d) - kept until you hand the quest in"
            or "Needed for %s (%d/%d) - kept until the quest is done", q.quest, q.have, q.need), 1, 0.82, 0.1, true)
        local market = e.marketBucket and C.buckets[e.marketBucket]
        if market then
            tooltip:AddLine(format("Market says %s - sell any extras after the quest", market.label), market.color[1], market.color[2], market.color[3], true)
        end
    end

    -- Soulbound and the "Include soulbound items" box is off: say why it isn't listed
    if e.bound and e.isGear and not e.tool and e.quality ~= 0 and not ns.db.includeSoulbound then
        tooltip:AddLine("Soulbound - tick \"Include soulbound items\" in Vendor & DE to list it", 0.55, 0.65, 1, true)
    end

    if e.heldBack == "skipped" then
        tooltip:AddLine("Skipped this session - not in Post to AH (Settings > Reset Session Skips brings it back)", 0.95, 0.75, 0.3, true)
    elseif e.heldBack == "posted" then
        tooltip:AddLine("Already posted from this bag slot this session - not in Post to AH until you get more", 0.95, 0.75, 0.3, true)
    end

    -- no marker: say why ("AH value under 2s - not worth posting"), so an empty slot isn't a mystery
    if not e.bucket and e.reason and not (e.questNeed or e.questTool or e.startsQuest or e.questDone or e.kept or e.learn or e.tool or e.reagent) then
        tooltip:AddLine("No advice: " .. e.reason .. ((e.reason:find("not worth posting", 1, true)) and " (/flag minpost to change)" or ""), 0.6, 0.62, 0.68, true)
    end

    if e.bucket then
        local b = C.buckets[e.bucket]
        Line(tooltip, "Advice", b.label, b.color)
        -- the real reason, e.g. "AH value under 5s - not worth posting"
        if e.reason and e.bucket ~= "POST_AH" then
            tooltip:AddLine("   " .. e.reason, b.color[1], b.color[2], b.color[3], true)
        end
    end
    tooltip:Show()
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        local ok, err = pcall(AddTooltipLines, tooltip, data and data.id)
        if not ok then ns.ReportError("tooltip", err) end
    end)
else
    local function OnSetItem(tooltip)
        local _, link = tooltip:GetItem()
        local itemID = link and tonumber(link:match("item:(%d+)"))
        AddTooltipLines(tooltip, itemID)
    end
    GameTooltip:HookScript("OnTooltipSetItem", OnSetItem)
    ItemRefTooltip:HookScript("OnTooltipSetItem", OnSetItem)
end

-- =====================================================================
--  Item level where it helps: item tooltips (and the compare tooltips),
--  the character sheet and inspect (each slot + your average), and the
--  game's own bags. FLAG Bags draws its own (Bags.lua).
--  Settings > Gear > "Item level everywhere" (ns.db.itemLevelEverywhere)
--  and Settings > Bags > "Item level on gear" (ns.db.bagItemLevel).
--  Only text is added on the game's frames, kept in FLAG's own table:
--  no fields on the game's buttons, nothing moved or hidden.
-- =====================================================================
do
    local ilvlText = setmetatable({}, { __mode = "k" })
    local function On() return ns.db and ns.db.itemLevelEverywhere ~= false end

    -- item level of armour or a weapon (nil for anything else, shirts and tabards)
    local function LevelOf(link)
        if type(link) ~= "string" then return nil end
        local _, _, quality, baseLvl, _, _, _, _, equipLoc, _, _, classID = ns.GetItemInfo(link)
        if classID ~= 2 and classID ~= 4 then return nil end
        if equipLoc == "INVTYPE_BODY" or equipLoc == "INVTYPE_TABARD" or equipLoc == "" then return nil end
        local lvl
        if C_Item and C_Item.GetDetailedItemLevelInfo then
            local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, link)
            if ok and type(l) == "number" then lvl = l end
        end
        lvl = lvl or baseLvl
        if type(lvl) ~= "number" or lvl <= 1 then return nil end
        return lvl, quality
    end
    ns.ItemLevelOfLink = LevelOf

    -- the number in a slot's corner, coloured by rarity
    local function Show(button, lvl, quality, size)
        local fs = ilvlText[button]
        if not lvl then if fs then fs:Hide() end; return end
        if not fs then
            fs = button:CreateFontString(nil, "OVERLAY")
            fs:SetFont(STANDARD_TEXT_FONT or C.font, size or 10, "OUTLINE")
            fs:SetPoint("BOTTOMLEFT", 3, 3)
            ilvlText[button] = fs
        end
        fs:SetText(tostring(lvl))
        local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        if qc and qc.r then fs:SetTextColor(qc.r, qc.g, qc.b) else fs:SetTextColor(1, 1, 1) end
        fs:Show()
    end

    -- game bags and bank (called for each of the game's item buttons)
    function Overlays.ItemLevelOnButton(button, bag, slot)
        if rawget(button, "fgrFlagBags") then return end   -- FLAG Bags draws its own
        local link
        if ns.db and ns.db.bagItemLevel ~= false and bag and slot and C_Container and C_Container.GetContainerItemLink then
            link = C_Container.GetContainerItemLink(bag, slot)
        end
        local lvl, q = LevelOf(link)
        Show(button, lvl, q)
    end

    -- tooltips: "Item Level 62" when the game's tooltip doesn't say it already
    local LABEL = (ITEM_LEVEL and ITEM_LEVEL:gsub("%s*%%d.*$", "")) or "Item Level"
    local function AddLevel(tooltip)
        if not On() or not tooltip.GetItem then return end
        local _, link = tooltip:GetItem()
        local lvl = LevelOf(link)
        if not lvl then return end
        local name = tooltip:GetName()
        for i = 1, math.min(tooltip:NumLines() or 0, 6) do
            local fs = name and _G[name .. "TextLeft" .. i]
            local t = fs and fs:GetText()
            if type(t) == "string" and t:find(LABEL, 1, true) then return end   -- the game shows it already
        end
        tooltip:AddLine(format("%s %d", LABEL, lvl), 1, 0.82, 0)
        tooltip:Show()
    end
    local wanted = {}
    for _, n in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }) do
        if _G[n] then wanted[_G[n]] = true end
    end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
            if wanted[tooltip] then pcall(AddLevel, tooltip) end   -- a hidden (secret) item in a battleground just shows nothing
        end)
    else
        for tip in pairs(wanted) do tip:HookScript("OnTooltipSetItem", function(t) pcall(AddLevel, t) end) end
    end

    -- character sheet and inspect: each slot, and the average at the top
    local SLOTS = { Head = 1, Neck = 2, Shoulder = 3, Chest = 5, Waist = 6, Legs = 7, Feet = 8, Wrist = 9, Hands = 10,
        Finger0 = 11, Finger1 = 12, Trinket0 = 13, Trinket1 = 14, Back = 15, MainHand = 16, SecondaryHand = 17, Ranged = 18 }
    local averages = {}

    -- average over the 16 main slots (the 2nd hand counts as the two-hander
    -- when you wear one; the ranged/relic slot is left out, like the game does)
    local function Average(unit)
        local total, count, twoHand = 0, 0, false
        for _, id in pairs(SLOTS) do
            if id ~= 18 then
                local link = GetInventoryItemLink(unit, id)
                local lvl = LevelOf(link)
                if link and not lvl then return nil end   -- an item not loaded yet: no (too low) average
                if id == 16 and link and select(9, ns.GetItemInfo(link)) == "INVTYPE_2HWEAPON" then twoHand = lvl end
                if lvl then total = total + lvl end
                count = count + 1
            end
        end
        if twoHand and not GetInventoryItemLink(unit, 17) then total = total + twoHand end
        if total <= 0 then return nil end   -- zero-ok: nothing worn (or not loaded yet) shows no average
        return total / count
    end

    local function Paint(prefix, unit, anchor, parent)
        if not unit or not UnitExists(unit) then return end
        for name, id in pairs(SLOTS) do
            local b = _G[prefix .. name .. "Slot"]
            if b then
                local lvl, q
                if On() then lvl, q = LevelOf(GetInventoryItemLink(unit, id)) end
                Show(b, lvl, q, 11)
            end
        end
        local fs = averages[prefix]
        if not fs and parent then
            fs = parent:CreateFontString(nil, "OVERLAY")
            fs:SetFont(STANDARD_TEXT_FONT or C.font, 11, "OUTLINE")
            averages[prefix] = fs
        end
        if not fs then return end
        fs:ClearAllPoints()
        if anchor then fs:SetPoint("TOP", anchor, "BOTTOM", 0, -2) else fs:SetPoint("TOP", parent, "TOP", 0, -52) end
        local avg = On() and Average(unit)
        if avg then
            fs:SetText(format("Item level  |cffffd100%.1f|r", avg))
            fs:SetTextColor(0.8, 0.8, 0.8)
            fs:Show()
        else
            fs:Hide()
        end
    end

    local function PaintCharacter()
        if CharacterFrame and CharacterFrame:IsShown() then
            pcall(Paint, "Character", "player", _G.CharacterLevelText, _G.PaperDollFrame or CharacterFrame)
        end
    end
    local function PaintInspect()
        local f = _G.InspectFrame
        if f and f:IsShown() then
            pcall(Paint, "Inspect", f.unit or "target", _G.InspectLevelText, _G.InspectPaperDollFrame or f)
        end
    end
    Overlays.RefreshItemLevels = function() PaintCharacter(); PaintInspect() end

    local hookedInspect = false
    local function HookInspect()
        if hookedInspect or not _G.InspectFrame then return end
        hookedInspect = true
        InspectFrame:HookScript("OnShow", function() C_Timer.After(0.2, PaintInspect) end)
    end

    local pending = false
    local function Soon()
        if pending then return end
        pending = true
        C_Timer.After(0.3, function() pending = false; PaintCharacter(); PaintInspect() end)
    end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    ev:RegisterEvent("INSPECT_READY")
    ev:RegisterEvent("ADDON_LOADED")
    ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    ev:SetScript("OnEvent", function(_, event, arg1)
        if event == "PLAYER_LOGIN" then
            if CharacterFrame then CharacterFrame:HookScript("OnShow", function() C_Timer.After(0.05, PaintCharacter) end) end
            HookInspect()
        elseif event == "ADDON_LOADED" then
            if arg1 == "Blizzard_InspectUI" then HookInspect() end
        elseif event == "GET_ITEM_INFO_RECEIVED" then
            if (CharacterFrame and CharacterFrame:IsShown()) or (_G.InspectFrame and InspectFrame:IsShown()) then Soon() end
        else
            Soon()
        end
    end)
    ns.On("SETTINGS_CHANGED", function() Soon(); if Overlays.RefreshAll then Overlays.RefreshAll() end end)
end
