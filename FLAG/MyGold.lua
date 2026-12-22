-- =====================================================================
--  FLAG - MyGold.lua
--  1) Session tracker: gold looted, vendored, from the AH (mail), spent,
--     value of items looted, and gold per hour.
--  2) Auction history: what you posted, what sold (and for how much),
--     what expired. Learns from your AH mail.
--  3) Records AH mail (sales, expiries) however you open it; /fgr mail
--     opens only AH mail. (The old mailbox button is off: the game's Open All does it.)
--  4) The "My Gold" tab (tab 6).
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local floor, max, format = math.floor, math.max, string.format

-- ---------------------------------------------------------------------
--  1. Session tracker (resets on login or with the Reset button)
-- ---------------------------------------------------------------------
local S = {}
ns.sessionGold = S

local function ResetSession()
    S.start = time()
    S.lastMoney = GetMoney()
    S.looted, S.vendor, S.mail, S.other, S.spent = 0, 0, 0, 0, 0
    S.lootValue = 0
    S.items = {}          -- [itemID] = count looted this session
    ns.Fire("SCAN_DONE")  -- refresh the window
end
ns.ResetSession = ResetSession

local lootOpen, mailOpen = false, false

-- "You receive loot: %s" -> pattern, so only real loot counts (not quest rewards)
local function LootPattern(fmt)
    if not fmt then return nil end
    local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")   -- escape magic characters
    p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")          -- %s -> (.+), %d -> (%d+)
    return "^" .. p
end
local LOOT_ONE = LootPattern(LOOT_ITEM_SELF)                  -- "You receive loot: [item]."
local LOOT_MULTI = LootPattern(LOOT_ITEM_SELF_MULTIPLE)       -- "You receive loot: [item]x2."

local function OnMoney()
    local now = GetMoney()
    local delta = now - (S.lastMoney or now)
    S.lastMoney = now
    if delta > 0 then
        if lootOpen then S.looted = S.looted + delta
        elseif ns.atMerchant then S.vendor = S.vendor + delta
        elseif mailOpen then S.mail = S.mail + delta
        else S.other = S.other + delta end
    elseif delta < 0 then
        S.spent = S.spent - delta
    end
end

local function OnLootMessage(msg)
    local link, qty
    if LOOT_MULTI then link, qty = msg:match(LOOT_MULTI) end
    if not link and LOOT_ONE then link = msg:match(LOOT_ONE) end
    if not link then return end
    local itemID = tonumber(link:match("item:(%d+)"))
    if not itemID then return end
    qty = tonumber(qty) or 1
    S.items[itemID] = (S.items[itemID] or 0) + qty
    -- the value is worked out when it's shown (LootValue): a fresh loot is often
    -- not loaded yet, and freezing it now would count it as 0 for the session
end

-- What the items looted this session are worth now (AH after cut, or vendor).
-- Items with no known price are left out and counted in the second value.
local function LootValue()
    local total, unknown = 0, 0
    for itemID, count in pairs(S.items) do
        local each = ns.ItemValue(itemID)
        if each then total = total + each * count else unknown = unknown + 1 end
    end
    return total, unknown
end

-- Gold per hour = coins gained (all sources) + value of items looted
ns.GPH_MIN_MINUTES = 10   -- shorter sessions give wild numbers
function ns.SessionSummary()
    local hours = max(1 / 60, (time() - (S.start or time())) / 3600)
    local minutes = floor((time() - (S.start or time())) / 60)
    local earned = S.looted + S.vendor + S.mail + S.other
    local lootValue, unpriced = LootValue()
    S.lootValue = lootValue
    return {
        minutes = minutes,
        earned = earned, lootValue = lootValue, unpriced = unpriced, spent = S.spent,
        -- nil (unknown) for the first 10 minutes: one vendor trip in minute 2 is not "157g per hour"
        perHour = minutes >= ns.GPH_MIN_MINUTES and floor((earned + lootValue) / hours) or nil,
    }
end

-- ---------------------------------------------------------------------
--  2. Auction history
--  db.auctions[itemName] = { posted, sold, expired, soldCopper, lastPrice, lastSold,
--                             pu, su, eu, suCopper }
--  posted / sold / expired count events (posts and mails). A stack can sell in
--  parts (one mail each), so those don't add up: pu / su / eu count UNITS
--  (items) and suCopper is the gold from the su units (avg per item).
--  Units are recorded from 1.5.2 on; older records only have the event counts.
-- ---------------------------------------------------------------------
local function History(name)
    local h = ns.db.auctions[name]
    if not h then
        h = { posted = 0, sold = 0, expired = 0, soldCopper = 0 }
        ns.db.auctions[name] = h
    end
    return h
end

local function Log(kind, name, qty, copper)
    local log = ns.db.auctionLog
    table.insert(log, 1, { t = time(), kind = kind, name = name, qty = qty, copper = copper })
    for i = #log, 201, -1 do log[i] = nil end
end

-- Core fires POSTED from PostNext
ns.On("POSTED", function(e, qty, total)
    if not (ns.db and e and e.name) then return end
    local h = History(e.name)
    h.itemID = e.itemID   -- (the post itself is counted by the PostItem/PostCommodity hook below)
    Log("posted", e.name, qty, total)
end)

-- Every post counts, FLAG's Post button and the game's own auction window alike
local function CountPost(loc, quantity)
    if not (ns.db and loc and C_Item and C_Item.GetItemName) then return end
    local ok, name = pcall(C_Item.GetItemName, loc)
    if not ok or not name then return end
    local h = History(name)
    h.posted = h.posted + 1
    h.pu = (h.pu or 0) + (tonumber(quantity) or 1)
    local okID, id = pcall(C_Item.GetItemID, loc)
    if okID and id then h.itemID = id end
end
if C_AuctionHouse and C_AuctionHouse.PostItem then
    hooksecurefunc(C_AuctionHouse, "PostItem", function(loc, _, quantity) CountPost(loc, quantity) end)
end
if C_AuctionHouse and C_AuctionHouse.PostCommodity then
    hooksecurefunc(C_AuctionHouse, "PostCommodity", function(loc, _, quantity) CountPost(loc, quantity) end)
end

-- Mail subjects -> patterns ("Auction successful: %s")
local function SubjectPattern(fmt)
    if not fmt then return nil end
    local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%s", "(.+)")
    return "^" .. p .. "$"
end
local SOLD = SubjectPattern(AUCTION_SOLD_MAIL_SUBJECT)
local EXPIRED = SubjectPattern(AUCTION_EXPIRED_MAIL_SUBJECT)
local CANCELLED = SubjectPattern(AUCTION_REMOVED_MAIL_SUBJECT)
local WON = SubjectPattern(AUCTION_WON_MAIL_SUBJECT)
local OUTBID = SubjectPattern(AUCTION_OUTBID_MAIL_SUBJECT)

-- Inbox snapshot (refreshed on every inbox update) so we can record a
-- mail at the moment it is opened.
local inbox = {}
local function ReadInbox()
    wipe(inbox)
    if not GetInboxNumItems then return end
    for i = 1, GetInboxNumItems() do
        local _, _, _, subject, money, cod, _, itemCount = GetInboxHeaderInfo(i)
        local kind, name
        subject = subject or ""
        if SOLD and subject:match(SOLD) then kind, name = "sold", subject:match(SOLD)
        elseif EXPIRED and subject:match(EXPIRED) then kind, name = "expired", subject:match(EXPIRED)
        elseif CANCELLED and subject:match(CANCELLED) then kind, name = "cancelled", subject:match(CANCELLED)
        elseif WON and subject:match(WON) then kind, name = "won", subject:match(WON)
        elseif OUTBID and subject:match(OUTBID) then kind, name = "outbid", subject:match(OUTBID) end
        if kind then
            -- "Superior Healing Potion (3)" -> "Superior Healing Potion", 3 units
            local qty = tonumber(name:match("%((%d+)%)$"))
            name = name:gsub("%s*%(%d+%)$", "")
            if not qty and kind == "expired" and GetInboxItem then
                -- returned items: count what's attached
                for a = 1, itemCount or 0 do
                    local ok, _, _, _, count = pcall(GetInboxItem, i, a)
                    if ok and count then qty = (qty or 0) + count end
                end
            end
            inbox[i] = { kind = kind, name = name, money = money or 0, cod = cod or 0, items = itemCount or 0, qty = qty or 1 }
        end
    end
    -- gold from sold auctions still waiting in the mailbox
    local copper, count = 0, 0
    for _, m in pairs(inbox) do
        if m.kind == "sold" and m.money > 0 then copper, count = copper + m.money, count + 1 end
    end
    if ns.db then
        ns.db.waiting = ns.db.waiting or {}
        local w = ns.db.waiting[ns.CharKey()] or {}
        w.mail, w.mailCount, w.mailTime = copper, count, time()
        -- sales seen at the AH more than an hour ago have arrived by now: they're
        -- in the mailbox count above, so don't count them as "on its way" too
        for _, side in ipairs({ "home", "bw" }) do
            local a = w[side]
            if a and a.time and time() - a.time > 3600 then a.sold, a.soldCount = 0, 0
            elseif a and (a.sold or 0) > 0 then
                -- sale mail that arrived since the AH snapshot: it's counted in the mailbox now
                local arrived = math.max(0, copper - (a.mailBase or copper))
                a.sold = math.max(0, a.sold - arrived)
                if a.sold == 0 then a.soldCount = 0 end
                a.mailBase = copper
            end
        end
        ns.db.waiting[ns.CharKey()] = w
    end
end

-- ---------------------------------------------------------------------
--  Your auctions on the AH right now (read when you open the AH, after a
--  post, and whenever Blizzard's own Auctions tab refreshes the list).
-- ---------------------------------------------------------------------
local AH = C_AuctionHouse
local function ReadOwnedAuctions()
    if not (ns.db and AH and AH.GetNumOwnedAuctions) then return end
    local cut = 1 - ns.GetCut()
    local active, activeCount, sold, soldCount = 0, 0, 0, 0
    local soldStatus = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
    local owned = {}   -- active auctions, for the undercut check
    for i = 1, AH.GetNumOwnedAuctions() or 0 do
        local a = AH.GetOwnedAuctionInfo(i)
        if a and a.buyoutAmount and a.buyoutAmount > 0 then
            if a.status == soldStatus then
                -- a SOLD row's buyoutAmount is already the whole stack's
                -- "Incoming Amount" (cut taken): no x quantity, no cut again
                sold, soldCount = sold + a.buyoutAmount, soldCount + 1
            else
                -- an active row's buyoutAmount is the price of ONE (the AH's "Unit Price")
                local value = floor(a.buyoutAmount * (a.quantity or 1) * cut)
                active, activeCount = active + value, activeCount + (a.quantity or 1)
                local id = a.itemKey and a.itemKey.itemID
                if id then
                    owned[#owned + 1] = { itemID = id, price = a.buyoutAmount, qty = a.quantity or 1,
                                          itemKey = a.itemKey, link = a.itemLink, auctionID = a.auctionID }
                end
            end
        end
    end
    ns.db.waiting = ns.db.waiting or {}
    local w = ns.db.waiting[ns.CharKey()] or {}
    local side = ns.neutralAH and "bw" or "home"
    -- mailBase: sold-auction gold already in the mailbox now (mail arriving later is THIS "sold" money)
    w[side] = { active = active, activeUnits = activeCount, sold = sold, soldCount = soldCount, time = time(),
                mailBase = w.mail or 0 }
    ns.db.waiting[ns.CharKey()] = w
    ns.ownedActive = owned
    ns.ownedSide = ns.neutralAH and "Blackwater" or "home"   -- which AH these auctions are on
    ns.Fire("AH_SOLD_SEEN", soldCount, sold)   -- (Effects.lua: "sold while you were away")
    if ns.LiveQueueOwned then ns.LiveQueueOwned() end   -- check them for undercuts
    ns.Fire("WAITING_CHANGED")
end

local function QueryOwned()
    if ns.atAH and AH and AH.QueryOwnedAuctions then
        pcall(AH.QueryOwnedAuctions, {})
    end
end
ns.QueryOwnedAuctions = QueryOwned   -- LivePrices.lua: refresh the list after a cancel
ns.On("AH_SHOW", function() C_Timer.After(0.2, QueryOwned) end)
ns.On("POSTED", function() C_Timer.After(2, QueryOwned) end)

-- Totals for the UI: mail + sold (mail on its way) + still listed
function ns.WaitingGold()
    local w = (ns.db and ns.db.waiting and ns.db.waiting[ns.CharKey()]) or {}
    local t = { mail = w.mail or 0, mailCount = w.mailCount or 0, mailTime = w.mailTime,
                sold = 0, soldCount = 0, active = 0, activeUnits = 0, time = nil }
    for _, side in ipairs({ "home", "bw" }) do
        local a = w[side]
        if a then
            -- AH mail arrives within an hour: older "sold" snapshots are in the mailbox now
            if a.time and time() - a.time <= 3600 then
                t.sold, t.soldCount = t.sold + a.sold, t.soldCount + a.soldCount
            elseif (a.sold or 0) > 0 then
                t.soldArrived = (t.soldArrived or 0) + a.sold
            end
            t.active, t.activeUnits = t.active + a.active, t.activeUnits + a.activeUnits
            t.time = math.max(t.time or 0, a.time or 0)
        end
    end
    t.total = t.mail + t.sold
    return t
end

local function RecordMail(index)
    local m = inbox[index]
    if not m or m.recorded then return end
    m.recorded = true
    local h = History(m.name)
    if m.kind == "sold" then
        h.sold = h.sold + 1
        h.soldCopper = h.soldCopper + m.money
        h.su, h.suCopper = (h.su or 0) + m.qty, (h.suCopper or 0) + m.money
        h.lastPrice, h.lastSold = m.money, time()
        Log("sold", m.name, nil, m.money)
        ns.Fire("SALE_COLLECTED", m.name, m.money, m.qty)   -- (Effects.lua: the sale banner)
    elseif m.kind == "expired" then
        h.expired = h.expired + 1
        h.eu = (h.eu or 0) + m.qty
        Log("expired", m.name)
    end
end

-- Record when you open AH mail yourself, too.
if TakeInboxMoney then hooksecurefunc("TakeInboxMoney", RecordMail) end
if AutoLootMailItem then hooksecurefunc("AutoLootMailItem", RecordMail) end
if TakeInboxItem then hooksecurefunc("TakeInboxItem", function(i) RecordMail(i) end) end

-- How an item has done on the AH for you: "sold 4/5", "expired 3x"
function ns.AuctionRecord(name)
    return ns.db and name and ns.db.auctions[name]
end

-- Your results with an item, in UNITS when they were recorded (1.5.2+), else
-- in mails (older records). nil = no results yet.
--   sold, expired, posted (nil = not known), avg = gold per item (nil = not known),
--   results = number of sale/expiry mails (how much evidence there is), units = true/false
function ns.AuctionStats(name)
    local h = ns.AuctionRecord(name)
    if not h then return nil end
    if (h.su or 0) + (h.eu or 0) > 0 then
        return { sold = h.su or 0, expired = h.eu or 0, posted = h.pu,
                 avg = (h.su or 0) > 0 and h.suCopper / h.su or nil,
                 results = (h.sold or 0) + (h.expired or 0), units = true }
    end
    if (h.sold or 0) + (h.expired or 0) == 0 then return nil end
    return { sold = h.sold, expired = h.expired, posted = nil, avg = nil,
             perSale = h.sold > 0 and h.soldCopper / h.sold or nil,
             results = h.sold + h.expired, units = false }
end

-- ---------------------------------------------------------------------
--  3. Open all AH mail
-- ---------------------------------------------------------------------
local opening = false
local function OpenAllAHMail(button)
    if opening then return end
    ReadInbox()
    local queue = {}
    for i = GetInboxNumItems(), 1, -1 do   -- from the bottom, so indexes don't shift
        local m = inbox[i]
        if m and m.cod == 0 and (m.money > 0 or m.items > 0) then queue[#queue + 1] = i end
    end
    if #queue == 0 then ns.Print("No auction house mail to open."); return end
    opening = true
    local n, gold = 0, 0
    local function Step()
        n = n + 1
        local i = queue[n]
        if not i or not (MailFrame and MailFrame:IsShown()) then
            opening = false
            ns.Print(format("Opened %d auction mail(s), collected %s.", n - 1, ns.Money(gold)))
            if button then button:Refresh() end
            return
        end
        ReadInbox()
        local m = inbox[i]
        if m then
            RecordMail(i)
            if m.money > 0 then gold = gold + m.money; TakeInboxMoney(i) end
            if m.items > 0 and AutoLootMailItem then AutoLootMailItem(i) end
        end
        C_Timer.After(0.5, Step)   -- gentle pace, the mail server needs a moment
    end
    Step()
end

ns.OpenAllAHMail = OpenAllAHMail   -- also used by /fgr mail

-- The mailbox button is gone: the game's own "Open All" does the same, and
-- FLAG still records every sale and expiry it opens (TakeInboxMoney /
-- AutoLootMailItem hooks above). /fgr mail still opens only AH mail.
local mailButton
local SHOW_MAIL_BUTTON = false
local function CreateMailButton()
    if not SHOW_MAIL_BUTTON or mailButton or not InboxFrame then return end
    mailButton = ns.UI.Button(InboxFrame, "Open all AH mail", 150, 24, "primary", function(self) OpenAllAHMail(self) end)
    mailButton:SetPoint("TOP", InboxFrame, "TOP", 10, -42)
    mailButton:SetFrameStrata("HIGH")
    mailButton.tooltip = "Collects gold and items from all Auction House mail (sold, expired, won). Also records what sold for your history."
    function mailButton:Refresh()
        ReadInbox()
        local count = 0
        for _ in pairs(inbox) do count = count + 1 end
        self:SetLabel(opening and "Opening..." or (count > 0 and format("Open all AH mail (%d)", count) or "No AH mail"))
        self:SetActive(count > 0 and not opening)
    end
end

-- ---------------------------------------------------------------------
--  Events
-- ---------------------------------------------------------------------
local f = CreateFrame("Frame")
for _, ev in ipairs({ "PLAYER_MONEY", "LOOT_OPENED", "LOOT_CLOSED", "MAIL_SHOW", "MAIL_CLOSED",
                      "MAIL_INBOX_UPDATE", "CHAT_MSG_LOOT", "OWNED_AUCTIONS_UPDATED" }) do
    pcall(f.RegisterEvent, f, ev)
end
f:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_MONEY" then OnMoney()
    elseif event == "LOOT_OPENED" then lootOpen = true
    elseif event == "LOOT_CLOSED" then C_Timer.After(0.5, function() lootOpen = false end)  -- money arrives a moment later
    elseif event == "CHAT_MSG_LOOT" then
        local msg = ...
        if not ns.IsSecret(msg) then pcall(OnLootMessage, ...) end
    elseif event == "MAIL_SHOW" then
        mailOpen = true
        CreateMailButton()
        ReadInbox()
        if mailButton then mailButton:Refresh() end
    elseif event == "MAIL_CLOSED" then mailOpen = false
    elseif event == "OWNED_AUCTIONS_UPDATED" then
        pcall(ReadOwnedAuctions)
    elseif event == "MAIL_INBOX_UPDATE" then
        ReadInbox()
        if mailButton then mailButton:Refresh() end
    end
end)

ns.On("READY", ResetSession)

-- ---------------------------------------------------------------------
--  4. The "My Gold" tab
-- ---------------------------------------------------------------------
local UI = ns.UI
local L = UI.Layout
local page = UI.NewPage(8)
local filter = "session"
local stats = UI.StatRow(page, 4)

local list = UI.PageList(page, {
    { title = "What" },
    { title = "Details", width = 220, justify = "LEFT" },
    { title = "Gold",    width = 140, tip = "Copper/silver/gold for this line." },
}, function(row, e)
    row.cols[1]:SetText(e.itemID and UI.ItemName(e) or (e.name or ""))
    row.cols[2]:SetText(ns.ColorText(e.detail or "", T.muted))
    row.cols[3]:SetText(e.value and ns.ColorText(e.value, e.color or T.text) or "")
end, "Nothing yet - loot, sell or post something and it shows up here.", nil, nil, L.PAD + L.STATS_H + 48)

local chips = UI.Segmented(page, {
    { label = "This session", value = "session" },
    { label = "My auctions", value = "auctions" },
    { label = "Recent AH activity", value = "log" },
}, function() return filter end, function(v) filter = v; list.offset = 0; page:Refresh() end, 170)
chips:SetPoint("TOPLEFT", L.PAD, -L.PAD - L.STATS_H - 10)

local footer = UI.Footer(page)
local resetBtn = UI.Button(footer, "Reset session", 140, 34, "ghost", function() ResetSession() end)
resetBtn:SetPoint("RIGHT", -L.PAD, 0)
local goalBtn = UI.Button(footer, "Goal planner", 130, 34, "primary", function() ns.ShowGoal() end)
goalBtn:SetPoint("RIGHT", resetBtn, "LEFT", -8, 0)
goalBtn.tooltip = "Saving up for something? Pick a goal and FLAG plans how to get the gold."
local briefBtn = UI.Button(footer, "Today's best moves", 160, 34, "ghost", function() ns.ShowBriefing() end)
briefBtn:SetPoint("RIGHT", goalBtn, "LEFT", -8, 0)
briefBtn.tooltip = "The daily briefing: your best money moves today."
local info = UI.Text(footer, C.fontSize.normal, T.muted)
info:SetPoint("LEFT", L.PAD, 0)
info:SetPoint("RIGHT", briefBtn, "LEFT", -12, 0)
info:SetWordWrap(true)

local function Header(text, color) return { isHeader = true, text = text, color = color or T.accent } end

function page:Refresh()
    local s = ns.SessionSummary()
    stats[1]:Set("Session time", format("%dh %02dm", floor(s.minutes / 60), s.minutes % 60))
    stats[2]:SetMoney("Gold earned", s.earned, T.accent)
    stats[3]:SetMoney("Loot value", s.lootValue, T.positive)
    -- arrow: this session against your usual (blended at each logout)
    if s.perHour then stats[4]:SetMoney("Gold per hour", s.perHour, T.positive, nil, UI.Trend(s.perHour, ns.db and ns.db.goldRate))
    else stats[4]:Set("Gold per hour", format("after %d min", ns.GPH_MIN_MINUTES), T.muted) end

    local rows = {}
    if filter == "session" then
        rows[#rows + 1] = Header("WHERE YOUR GOLD CAME FROM")
        rows[#rows + 1] = { name = "Looted coins", detail = "from mobs and chests", value = ns.Money(S.looted, true), color = T.accent }
        rows[#rows + 1] = { name = "Vendor sales", detail = "sold to NPC vendors", value = ns.Money(S.vendor, true), color = T.accent }
        rows[#rows + 1] = { name = "Mail (AH sales)", detail = "collected from your mailbox", value = ns.Money(S.mail, true), color = T.accent }
        rows[#rows + 1] = { name = "Other", detail = "quests and anything else", value = ns.Money(S.other, true), color = T.accent }
        rows[#rows + 1] = { name = "Spent", detail = "repairs, buys, AH deposits", value = "-" .. ns.Money(S.spent, true), color = T.negative }
        rows[#rows + 1] = Header("ITEMS LOOTED  -  worth at your AH / vendor prices", T.positive)
        local items = {}
        for itemID, count in pairs(S.items) do
            local each = ns.ItemValue(itemID)   -- nil = no price known (shown as "no price", sorted last)
            items[#items + 1] = { itemID = itemID, count = count, worth = each and each * count }
        end
        table.sort(items, function(a, b)
            if (a.worth ~= nil) ~= (b.worth ~= nil) then return a.worth ~= nil end
            if a.worth and a.worth ~= b.worth then return a.worth > b.worth end
            return a.itemID < b.itemID
        end)
        if #items == 0 then rows[#rows + 1] = { isHeader = true, text = "     Nothing looted yet this session.", color = T.muted } end
        for _, it in ipairs(items) do
            rows[#rows + 1] = { itemID = it.itemID, detail = "x" .. it.count,
                value = it.worth and ns.Money(it.worth, true) or "no price", color = it.worth and T.positive or T.muted }
        end
        info:SetText("Gold per hour = coins earned + value of looted items, divided by session time. Resets when you log in.")
    elseif filter == "auctions" then
        local wg = ns.WaitingGold()
        local function Ago(t)
            if not t then return "open the AH once" end
            local m = floor((time() - t) / 60)
            return m < 60 and (m .. " min ago") or (floor(m / 60) .. "h ago")
        end
        local cuts = ns.Undercuts and ns.Undercuts() or {}
        if #cuts > 0 then
            rows[#rows + 1] = Header("UNDERCUT  -  cheaper listings are ahead of your auction", T.negative)
            for _, u in ipairs(cuts) do
                rows[#rows + 1] = { itemID = u.itemID,
                    detail = format("yours %s  -  %d listed cheaper", ns.Money(u.mine, true), u.below),
                    value = "cheapest " .. ns.Money(u.cheapest, true), color = T.negative }
            end
        end
        rows[#rows + 1] = Header("GOLD WAITING FOR YOU  -  after the AH cut")
        rows[#rows + 1] = { name = "In your mailbox", detail = format("%d sold auction mail(s)  -  checked %s", wg.mailCount,
            wg.mailTime and Ago(wg.mailTime) or "at the mailbox"), value = ns.Money(wg.mail, true), color = T.positive }
        if (wg.soldArrived or 0) > 0 and wg.sold == 0 then
            rows[#rows + 1] = { name = "Sold earlier", detail = "should be in your mailbox now - open it to update",
                value = ns.ColorText("~" .. ns.Money(wg.soldArrived, true), T.muted) }
        else
            rows[#rows + 1] = { name = "Sold, mail on its way", detail = format("%d auction(s)  -  arrives within ~1h  -  checked %s",
                wg.soldCount, Ago(wg.time)), value = ns.Money(wg.sold, true), color = T.positive }
        end
        rows[#rows + 1] = { name = "Total to collect", detail = "mailbox + on its way", value = ns.Money(wg.total, true), color = T.accent }
        rows[#rows + 1] = { name = "Still listed on the AH", detail = format("%d item(s)  -  only if they all sell  -  checked %s",
            wg.activeUnits, Ago(wg.time)), value = ns.Money(wg.active, true), color = T.muted }
        rows[#rows + 1] = Header("EACH ITEM  -  your posting history")
        local all = {}
        for name, h in pairs(ns.db.auctions) do all[#all + 1] = { name = name, h = h } end
        table.sort(all, function(a, b) return (a.h.soldCopper or 0) > (b.h.soldCopper or 0) end)
        for _, a in ipairs(all) do
            local h, st = a.h, ns.AuctionStats(a.name)
            local verdict, detail, value = "", nil, "-"
            if st then
                if st.results >= 3 and st.sold == 0 then verdict = ns.ColorText("  - vendor it next time", T.negative)
                elseif st.sold > 0 and st.expired == 0 then verdict = ns.ColorText("  - sells well", T.positive) end
            end
            if st and st.units then
                -- items, not auctions: a stack that sold in 3 parts is still one stack of N items
                detail = format("items: %ssold %d, expired %d", st.posted and format("posted %d, ", st.posted) or "",
                    st.sold, st.expired)
                value = st.avg and (ns.Money(st.avg, true) .. " each") or "-"
            elseif st then
                -- older record (before 1.5.2): counted per mail, not per item
                detail = ns.ColorText(format("older record: %d sale mail(s), %d expired", st.sold, st.expired), T.muted)
                value = st.perSale and (ns.Money(st.perSale, true) .. " per sale") or "-"
            else
                detail = format("items: posted %d  -  no results yet", h.pu or 0)
            end
            rows[#rows + 1] = { itemID = h.itemID, name = a.name, detail = detail .. verdict, value = value, color = T.accent }
        end
        info:SetText("Your own AH results. Sales and expiries are learned from your mail - open them at the mailbox (the game's Open All works).")
    else
        for _, ev in ipairs(ns.db.auctionLog) do
            local color = ev.kind == "sold" and T.positive or (ev.kind == "expired" and T.negative or T.text)
            rows[#rows + 1] = {
                name = ev.name,
                detail = format("%s  -  %s", ev.kind:upper(), date("%d %b %H:%M", ev.t)),
                value = ev.copper and ns.Money(ev.copper, true) or "",
                color = color,
            }
        end
        info:SetText("Your latest posts, sales and expired auctions (newest first).")
    end
    list:SetData(rows)
    chips:Refresh()
end

-- refresh the tab when new auction / mail totals arrive
ns.On("WAITING_CHANGED", function() if page:IsShown() then page:Refresh() end end)
