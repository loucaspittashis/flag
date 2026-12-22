-- =====================================================================
--  FLAG - LivePrices.lua
--  Live prices for the Post Queue.
--
--  When you open the Auction House, the addon searches the AH for each
--  item in your Post Queue (one search at a time, respecting the AH's
--  throttle) and remembers the cheapest price other players ask right now.
--  Posting then uses that live price instead of the hourly synced one.
--  Only your own queue is checked (usually 5-30 searches), so it stays light.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local format = string.format

local LIVE_MAX_AGE = 30 * 60   -- a live price is trusted for 30 minutes
local MAX_ITEMS = 20           -- never check more than this many items per visit
local TIMEOUT = 2              -- seconds to wait for an answer before moving on

local GAP_MAX = 6              -- price-gap items checked per visit (on top of MAX_ITEMS)

-- Live prices are kept apart per auction house: your faction AH and Blackwater.
-- [itemID] = { price = cheapest copper, time = GetTime(), listed = units, ladder = {{price, qty}, ...} }
local liveHome, liveNeutral = {}, {}
ns.livePrices = liveHome

-- Live price on YOUR faction AH (used for posting and tooltips)
function ns.GetLivePrice(itemID)
    local p = liveHome[itemID]
    if p and p.price and GetTime() - p.time < LIVE_MAX_AGE then return p.price, p end
end

-- Checked live a moment ago and nobody else sells it here (only you, or no one)
function ns.LiveNobodyElse(itemID)
    local p = liveHome[itemID]
    return p and p.price == nil and GetTime() - p.time < LIVE_MAX_AGE or false
end

-- Live data for one side of a price gap ("Blackwater" or anything else = your AH)
function ns.GetGapLive(itemID, side)
    local p = (side == "Blackwater" and liveNeutral or liveHome)[itemID]
    if p and GetTime() - p.time < LIVE_MAX_AGE then return p end
end

local AH = C_AuctionHouse
local supported = AH and AH.SendSearchQuery and AH.MakeItemKey and true or false

local queue, index, waitingFor = {}, 0, nil
local postEnd = 0   -- the Post queue is queue[1..postEnd]: re-priced as soon as those are done
local postPriced = false
local FRESH = 5 * 60   -- checked less than 5 minutes ago (this visit or the last): not searched again
-- One check at a time: "running" is true from start to finish (also while it
-- waits or pauses). Every new start bumps "gen", so timers left over from an
-- older check do nothing.
local running, gen = false, 0
local retried = {}  -- itemID -> true: already searched again after no answer
local slotOf = {}   -- itemID -> { bag, slot } so we can build an exact item key
local keyOf = {}    -- itemID -> exact item key of YOUR auction (gear versions)
ns.liveStatus = nil

local warned = {}
local function Finish()
    waitingFor = nil
    running = false
    ns.liveStatus = nil
    ns.Scan()   -- re-price everything with the live prices
    ns.Fire("LIVE_STATUS")
    ns.Fire("LIVE_DONE")   -- House.lua: which auction house is this?
    -- Tell you once per AH visit which of your auctions got undercut
    local cuts = ns.Undercuts and ns.Undercuts() or {}
    local new = {}
    for _, u in ipairs(cuts) do
        if not warned[u.itemID] then
            warned[u.itemID] = true
            new[#new + 1] = format("%s (%d cheaper, lowest %s)", u.link or ns.GetItemInfo(u.itemID) or ("#" .. u.itemID),
                u.below, ns.Money(u.cheapest, true))
        end
    end
    if #new > 0 then
        ns.Print("|cffff5555Undercut:|r " .. table.concat(new, ", ") .. ". Cancel them with \"Cancel undercut\" in FLAG's Post tab (one click each).")
        if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
    end
    ns.Fire("WAITING_CHANGED")
end

-- Your active auctions where others now ask less (live-checked at the AH).
function ns.Undercuts()
    local out = {}
    for _, a in ipairs(ns.ownedActive or {}) do
        -- compare with the AH those auctions are on, also after you left it
        local p = ns.GetGapLive(a.itemID, (ns.ownedSide or (ns.neutralAH and "Blackwater" or "home")))
        if p and p.price and p.price < a.price then
            local below = 0
            for _, step in ipairs(p.ladder or {}) do
                if step[1] < a.price then below = below + step[2] end
            end
            out[#out + 1] = { itemID = a.itemID, link = a.link, mine = a.price, cheapest = p.price, below = below }
        end
    end
    table.sort(out, function(x, y) return x.below > y.below end)
    return out
end

-- Called when your auction list arrives: add them to a running check, or
-- start one (the list can arrive after the check has begun).
function ns.LiveQueueOwned()
    if not (ns.atAH and ns.db and ns.db.liveCheck) then return end
    if not running then
        -- no check running: start one if any of your auctions has no fresh live price
        local side = ns.neutralAH and "Blackwater" or "home"
        for _, a in ipairs(ns.ownedActive or {}) do
            local p = ns.GetGapLive(a.itemID, side)
            if not p or GetTime() - p.time > 60 then ns.CheckLivePrices(); return end
        end
        return
    end
    local inQueue = {}
    for _, id in ipairs(queue) do inQueue[id] = true end
    for _, a in ipairs(ns.ownedActive or {}) do
        keyOf[a.itemID] = a.itemKey
        if not inQueue[a.itemID] then queue[#queue + 1] = a.itemID; inQueue[a.itemID] = true end
    end
end

-- ---------------------------------------------------------------------
--  Price gaps recalculated with live prices. Same rules as the sync:
--  sell at the other AH's cheapest price after its cut, only buy units
--  that still earn 15%+, never more units than the gap allowed.
--  Returns nil when neither side has been live-checked yet.
-- ---------------------------------------------------------------------
-- A flip deal re-checked live (stackable items only: gear comes in versions
-- the live search can't tell apart). nil = not checked yet.
function ns.LiveFlip(f)
    if f.gear == 1 then return nil end
    local p = ns.GetGapLive(f.itemID, "home")
    if not p then return nil end
    local net = f.sell * (1 - (C.ahCut or 0.05))
    local units, cost, profit = 0, 0, 0
    for _, step in ipairs(p.ladder or {}) do
        local price, q = step[1], step[2]
        if price > f.maxBuy then break end
        local take = math.min(q, f.qty - units)
        if take <= 0 then break end
        units, cost, profit = units + take, cost + price * take, profit + (net - price) * take
    end
    return { qty = units, buy = units > 0 and math.floor(cost / units) or f.buy, profit = math.floor(profit),
             ok = units > 0 and profit >= 5000, age = math.floor((GetTime() - p.time) / 60) }
end

local GAP_MIN_MARGIN, GAP_MIN_PROFIT = 0.15, 10000
function ns.LiveGap(g)
    local buyLive, sellLive = ns.GetGapLive(g.itemID, g.buyAt), ns.GetGapLive(g.itemID, g.sellAt)
    if not (buyLive or sellLive) then return nil end
    local cut = g.sellAt == "Blackwater" and (C.neutralAHCut or 0.15) or (C.ahCut or 0.05)
    local sell = (sellLive and sellLive.price) or g.sell   -- nobody selling there: synced price
    local net = sell * (1 - cut)
    local maxBuy = net / (1 + GAP_MIN_MARGIN)
    local units, cost, profit = 0, 0, 0
    if buyLive then
        for _, step in ipairs(buyLive.ladder or {}) do
            local p, q = step[1], step[2]
            if p > maxBuy then break end
            local take = math.min(q, g.qty - units)
            if take <= 0 then break end
            units, cost, profit = units + take, cost + p * take, profit + (net - p) * take
        end
    elseif g.buy <= maxBuy then
        units, cost, profit = g.qty, g.buy * g.qty, (net - g.buy) * g.qty
    end
    local checked = buyLive or sellLive
    return {
        buy = units > 0 and math.floor(cost / units) or (buyLive and buyLive.price) or g.buy,
        sell = sell, qty = units, profit = math.floor(profit),
        ok = units > 0 and profit >= GAP_MIN_PROFIT,
        buyChecked = buyLive ~= nil, sellChecked = sellLive ~= nil,
        age = math.floor((GetTime() - checked.time) / 60),
    }
end

local SendNext
local throttledGen   -- set while waiting for the AH's throttle to lift

local function Store(itemID, price, listed, ladder)
    local store = ns.neutralAH and liveNeutral or liveHome
    if not (price and price > 0) then
        -- nobody else is selling it here right now
        store[itemID] = { price = nil, time = GetTime(), listed = 0, ladder = {} }
        return
    end
    -- Safety: a "live" price far below (or far above) the synced one is almost
    -- surely a misread (e.g. a whole stack's buyout read as the price of one),
    -- so keep the synced price instead (your own AH only).
    local m = not ns.neutralAH and ns.GetMarket(itemID)
    if m and m.price and (price < m.price * 0.3 or price > m.price * 5) then return end
    ladder = ladder or {}
    table.sort(ladder, function(a, b) return a[1] < b[1] end)
    store[itemID] = { price = price, time = GetTime(), listed = listed, ladder = ladder }
    -- a detection item came back: maybe there's already enough evidence
    if ns.IsFingerprintItem and ns.IsFingerprintItem(itemID) and ns.DetectHouse then pcall(ns.DetectHouse) end
end

-- run SendNext later, but only if no newer check has started meanwhile
-- (and only the newest wake-up counts, so two never both start a search)
local wake = 0
local function Later(sec)
    local g = gen
    wake = wake + 1
    local w = wake
    C_Timer.After(sec, function() if g == gen and w == wake and running then SendNext() end end)
end

local function NextSoon()
    waitingFor = nil
    -- next search on the next frame: the AH's own throttle check
    -- (IsThrottledMessageSystemReady, below) holds us back when it must
    Later(0)
end

-- Are you posting right now? Every search makes the AH briefly grey out its
-- own "Create Auction" button, so we wait while you use the Sell tab or the
-- Post button.
local function SellFrameShown()
    local function Shown(f) return type(f) == "table" and type(f.IsShown) == "function" and f:IsShown() or false end
    local ah = _G.AuctionHouseFrame
    return Shown(_G.AuctionFrameAuctions)                                   -- classic Auctions/Sell tab
        or (type(ah) == "table" and (Shown(ah.ItemSellFrame) or Shown(ah.CommoditiesSellFrame)))  -- modern Sell tab
end
local function UserPosting()
    return SellFrameShown() or GetTime() - (ns.lastPostClick or 0) < 8
end

function SendNext()
    if not ns.atAH then waitingFor = nil; running = false; ns.liveStatus = nil; return end
    -- every Post item has its answer: re-price them NOW (before any pause below)
    if not postPriced and postEnd > 0 and index >= postEnd then
        postPriced = true
        ns.Scan(); ns.Fire("LIVE_POST_DONE")
    end
    -- your own Post items are searched even while you post (that's when you need
    -- them); only the background market checks wait for you
    if UserPosting() and index >= postEnd then
        local msg = "Your items are priced - market check paused while you post..."
        if ns.liveStatus ~= msg then ns.liveStatus = msg; ns.Fire("LIVE_STATUS") end
        Later(1)
        return
    end
    if AH.IsThrottledMessageSystemReady and not AH.IsThrottledMessageSystemReady() then
        -- the AH asked us to slow down: go on the moment it says it's ready
        -- (AUCTION_HOUSE_THROTTLED_SYSTEM_READY below), 0.5 s as a fallback
        throttledGen = gen
        Later(0.5)
        return
    end
    index = index + 1
    local itemID = queue[index]
    if not itemID then Finish(); return end
    if index <= postEnd then
        ns.liveStatus = format("Checking your items to post %d/%d...", index, postEnd)
    else
        ns.liveStatus = format("%sChecking the market %d/%d in the background...",
            postEnd > 0 and "Your items are priced.\n" or "", index - postEnd, #queue - postEnd)
    end
    ns.Fire("LIVE_STATUS")
    waitingFor = itemID
    local sorts = { { sortOrder = Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0, reverseSort = false } }
    -- Non-stackable items (gear, writs) need the exact item key from the bag item;
    -- stackable items work with the plain item ID.
    local key = keyOf[itemID]
    local where = not key and slotOf[itemID] and slotOf[itemID][1] and slotOf[itemID]
    if where and AH.GetItemKeyFromItem and ItemLocation then
        local okKey, k = pcall(AH.GetItemKeyFromItem, ItemLocation:CreateFromBagAndSlot(where[1], where[2]))
        if okKey and k then key = k end
    end
    key = key or AH.MakeItemKey(itemID)
    local ok = pcall(AH.SendSearchQuery, key, sorts, true)
    if not ok then
        NextSoon()   -- this search failed: go on with the next item
        return
    end
    C_Timer.After(TIMEOUT, function()
        if waitingFor == itemID and running then
            -- no answer: one of your items to post gets one more try at the
            -- end (a busy AH can be slow), anything else is skipped
            if index <= postEnd and not retried[itemID] then
                retried[itemID] = true
                queue[#queue + 1] = itemID
            end
            NextSoon()
        end
    end)
end

-- Start checking when the AH opens (after the bag scan built the queue).
function ns.CheckLivePrices()
    if not supported or not ns.atAH or not (ns.db and ns.db.liveCheck) then return end
    gen, running = gen + 1, true
    queue, index, postEnd, postPriced = {}, 0, 0, false
    wipe(retried)
    local seen = {}
    local side = ns.neutralAH and "Blackwater" or "home"
    local function Add(e, limit)
        if not seen[e.itemID] and #queue < limit then
            seen[e.itemID] = true
            local p = ns.GetGapLive(e.itemID, side)
            if p and GetTime() - p.time < FRESH then return end   -- fresh enough already
            queue[#queue + 1] = e.itemID
            slotOf[e.itemID] = { e.bag, e.slot }
        end
    end
    -- FIRST your Post queue: that's what you're waiting for. Everything else
    -- (your auctions, which AH this is, flips, gaps) comes after it.
    if not ns.neutralAH then
        for _, e in ipairs(ns.lists.post) do Add(e, MAX_ITEMS) end
    end
    postEnd = #queue
    -- 0) Not sure which auction house this is? Check that next (a few seconds)
    local detecting = ns.HouseNeedsCheck and ns.HouseNeedsCheck() and not (ns.HouseConfirmed and ns.HouseConfirmed())
    if detecting then
        local fpFirst = #queue + 8
        for _, id in ipairs(ns.FingerprintItems(8)) do Add({ itemID = id }, fpFirst) end
        if #queue > 0 then ns.Print("checking which auction house this is...", "detail") end
    end
    -- 1) Your active auctions: are you still the cheapest? (own budget)
    wipe(keyOf)
    local ownLimit = #queue + 15
    for _, a in ipairs(ns.ownedActive or {}) do
        keyOf[a.itemID] = a.itemKey
        Add({ itemID = a.itemID }, ownLimit)
    end
    local postLimit = #queue + MAX_ITEMS
    -- Your own items only matter on your faction AH (that's where you post)
    if not ns.neutralAH then
        -- 2) Vendor / Disenchant items that DO have an AH price: if the synced
        --    price was old or too low, the live price can move them back to Post.
        for _, list in ipairs({ ns.lists.vendor, ns.lists.disenchant }) do
            for _, e in ipairs(list) do
                if e.netAH and e.quality ~= 0 and not e.bound then Add(e, postLimit) end
            end
        end
    end
    -- 3) Which auction house is this? A few busy materials to compare (House.lua)
    if ns.HouseNeedsCheck and ns.HouseNeedsCheck() then
        local fpLimit = #queue + 8
        for _, id in ipairs(ns.FingerprintItems(8)) do Add({ itemID = id }, fpLimit) end
    end
    -- 4) Flip deals (stackable items) on your own AH
    if not ns.neutralAH then
        local flipLimit = #queue + 4
        for _, f in ipairs((ns.MarketData and ns.MarketData().ahFlips) or {}) do
            if f.gear ~= 1 then Add({ itemID = f.itemID }, flipLimit) end
        end
        -- 4b) Sell-to-a-vendor deals: is the cheap listing still there?
        local vendorLimit = #queue + 3
        for _, f in ipairs((ns.MarketData and ns.MarketData().flips) or {}) do
            Add({ itemID = f.itemID }, vendorLimit)
        end
    end
    -- 5) Price-gap items: this AH's side of every gap is re-checked
    local limit = #queue + GAP_MAX
    for _, g in ipairs((ns.MarketData and ns.MarketData().gaps) or {}) do
        Add({ itemID = g.itemID }, limit)
    end
    ns.lastLiveStart = GetTime()
    -- nothing to search (all fresh): finish anyway, so the check isn't left
    -- "running" (that blocked your auctions' check and the undercut warning)
    if #queue == 0 then Finish(); return end
    SendNext()
end

-- ---------------------------------------------------------------------
--  Reading the search results
-- ---------------------------------------------------------------------
local function OnCommodityResults(itemID)
    if itemID ~= waitingFor then return end
    local best, listed, ladder = nil, 0, {}
    for i = 1, (AH.GetNumCommoditySearchResults(itemID) or 0) do
        local r = AH.GetCommoditySearchResultInfo(itemID, i)
        if r then
            local others = (r.quantity or 0) - (r.numOwnerItems or 0)   -- ignore your own auctions
            if others > 0 then
                listed = listed + others
                if #ladder < 40 then ladder[#ladder + 1] = { r.unitPrice, others } end
                if not best or r.unitPrice < best then best = r.unitPrice end
            end
        end
    end
    Store(itemID, best, listed, ladder)
    NextSoon()
end

local function OnItemResults(itemKey)
    local itemID = itemKey and itemKey.itemID
    if not itemID or itemID ~= waitingFor then return end
    -- Stack size decides if a buyout is the price of one or of a whole stack.
    -- Not loaded yet: skip this live check (the synced price stays) rather
    -- than guess and read a stack's buyout as the price of one.
    local maxStack = select(8, ns.GetItemInfo(itemID))
    if not maxStack then
        if ns.RequestItem then ns.RequestItem(itemID) end
        NextSoon()
        return
    end
    local best, listed, ladder = nil, 0, {}
    for i = 1, (AH.GetNumItemSearchResults(itemKey) or 0) do
        local r = AH.GetItemSearchResultInfo(itemKey, i)
        if r and not r.containsOwnerItem and r.buyoutAmount and r.buyoutAmount > 0 then
            -- Items that don't stack are grouped by the AH ("Available: 416"):
            -- the buyout is already the price of ONE, so don't divide it.
            local unit = maxStack <= 1 and r.buyoutAmount or r.buyoutAmount / math.max(1, r.quantity or 1)
            listed = listed + (r.quantity or 1)
            if #ladder < 40 then ladder[#ladder + 1] = { math.floor(unit), r.quantity or 1 } end
            if not best or unit < best then best = math.floor(unit) end
        end
    end
    Store(itemID, best, listed, ladder)
    NextSoon()
end

local f = CreateFrame("Frame")
for _, ev in ipairs({ "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_ADDED" }) do
    pcall(f.RegisterEvent, f, ev)
end
pcall(f.RegisterEvent, f, "AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
f:SetScript("OnEvent", function(_, event, arg)
    if event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if throttledGen == gen and running and not waitingFor then
            throttledGen = nil
            wake = wake + 1   -- the 0.5 s fallback is no longer needed
            SendNext()
        end
        return
    end
    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then pcall(OnCommodityResults, arg)
    else pcall(OnItemResults, arg) end
end)

ns.On("AH_SHOW", function() C_Timer.After(0, ns.CheckLivePrices) end)

-- Standing at the AH for a while? Check again every 10 minutes so prices
-- never go back to the hourly data while you're still there.
local REFRESH = 10 * 60
local lastRun = 0
local refresher = CreateFrame("Frame")
refresher:SetScript("OnUpdate", function(_, elapsed)
    lastRun = lastRun + elapsed
    if lastRun < 15 then return end      -- look only every 15 s
    lastRun = 0
    if not (ns.atAH and ns.db and ns.db.liveCheck) or running then return end
    if GetTime() - (ns.lastLiveStart or 0) >= REFRESH then ns.CheckLivePrices() end
end)
ns.On("AH_CLOSED", function() waitingFor = nil; running = false; gen = gen + 1; ns.liveStatus = nil; queue, index = {}, 0; wipe(warned) end)

-- Stop an ongoing check (used by /fgr live off)
function ns.StopLiveCheck()
    queue, index, waitingFor = {}, 0, nil
    running, gen = false, gen + 1
    ns.liveStatus = nil
    ns.Fire("LIVE_STATUS")
end

-- =====================================================================
--  Cancel undercut auctions - one per click or key press (the game needs
--  a real click/key for every cancel, like posting).
--  Only auctions where another seller's LOWER price came from a fresh live
--  search are offered. No live price for an item = it is never cancelled.
-- =====================================================================
local CANCEL_FRESH = 15 * 60   -- the live price must be younger than this
local cancelSent = {}          -- auctionID -> GetTime() we asked the AH to cancel it
local cancelWait = 0           -- no new cancel before this (waiting for the AH's answer)

-- What cancelling costs you (the deposit is not refunded). nil = unknown.
local function CancelCost(auctionID)
    if not (AH and AH.GetCancelCost and auctionID) then return nil end
    local ok, cost = pcall(AH.GetCancelCost, auctionID)
    if ok and type(cost) == "number" and cost >= 0 then return cost end   -- zero-ok: the AH itself says 0 = costs nothing
    return nil
end
ns.CancelCost = CancelCost

-- What cancelling costs, as the AH itself reports it. nil = the AH didn't say.
function ns.CancelCostText(cost)
    if cost == nil then return "|cffff5555cost unknown|r" end
    if cost == 0 then return "|cff55ff55costs nothing|r" end   -- zero-ok: the AH says 0
    return "|cffff5555costs " .. ns.Money(cost) .. "|r"
end

-- Your auctions on THIS auction house that can be cancelled because someone
-- else asks less right now. Most-undercut first.
function ns.CancelCandidates()
    local out = {}
    if not (ns.atAH and AH and AH.CancelAuction) then return out end
    local side = ns.neutralAH and "Blackwater" or "home"
    local now = GetTime()
    for _, a in ipairs(ns.ownedActive or {}) do
        local id = a.auctionID
        local p = id and ns.GetGapLive(a.itemID, side)
        local sent = id and cancelSent[id]
        -- p.price == nil means "nobody else sells it": not undercut
        if p and p.price and a.price and now - p.time < CANCEL_FRESH and p.price < a.price
            and not (sent and now - sent < 30) then
            local can = true
            if AH.CanCancelAuction then
                local ok, res = pcall(AH.CanCancelAuction, id)
                can = ok and res and true or false
            end
            if can then
                local below = 0
                for _, step in ipairs(p.ladder or {}) do
                    if step[1] < a.price then below = below + step[2] end
                end
                out[#out + 1] = { auctionID = id, itemID = a.itemID, link = a.link, qty = a.qty or 1,
                                  mine = a.price, cheapest = p.price, below = below,
                                  age = now - p.time, cost = CancelCost(id) }
            end
        end
    end
    table.sort(out, function(x, y)
        if x.below ~= y.below then return x.below > y.below end
        return x.auctionID < y.auctionID
    end)
    return out
end

-- Tooltip text for the cancel button / key: the next auction and what it costs.
function ns.CancelNextText()
    local list = ns.CancelCandidates()
    local c = list[1]
    if not c then
        return "Cancel your auctions that someone undercut, one per click.\n\n"
            .. "None right now: only auctions where FLAG's live check (less than 15 min old) found another seller's lower price count. "
            .. "Unknown prices are never cancelled."
    end
    local name = c.link or ns.GetItemInfo(c.itemID) or ("#" .. c.itemID)
    return format("Next: %s x%d\nYours %s each  -  cheapest now %s (%d units listed cheaper, checked %d min ago)\n"
        .. "Cancelling %s\n\n"
        .. "One click = one cancelled auction (Blizzard rule). %d undercut auction%s in total.\n"
        .. "Tip: bind a key in Options > Keybindings > AddOns > FLAG.",
        name, c.qty, ns.Money(c.mine), ns.Money(c.cheapest), c.below, math.floor(c.age / 60),
        ns.CancelCostText(c.cost), #list, #list == 1 and "" or "s")
end

-- Cancel ONE undercut auction. Call it only from a click or key binding.
function ns.CancelNextUndercut()
    if not ns.atAH then ns.Print("Open the auction house to cancel undercut auctions."); return end
    if not (AH and AH.CancelAuction) then ns.Print("This auction house can't cancel auctions from addons."); return end
    if GetTime() < cancelWait then return end   -- the last cancel hasn't been answered yet
    local c = ns.CancelCandidates()[1]
    if not c then
        ns.Print("No undercut auctions to cancel (only ones with a fresh live price below yours count).")
        return
    end
    local ok, err = pcall(AH.CancelAuction, c.auctionID)
    if not ok then ns.Print("Couldn't cancel: " .. tostring(err)); return end
    cancelSent[c.auctionID] = GetTime()
    cancelWait = GetTime() + 1.5
    ns.Print(format("Cancelling %s x%d (yours %s, cheapest now %s) - %s.",
        c.link or ns.GetItemInfo(c.itemID) or ("#" .. c.itemID), c.qty, ns.Money(c.mine, true),
        ns.Money(c.cheapest, true), ns.CancelCostText(c.cost)))
    ns.Fire("UNDERCUTS_CHANGED")
end

local cancelFrame = CreateFrame("Frame")
pcall(cancelFrame.RegisterEvent, cancelFrame, "AUCTION_CANCELED")
cancelFrame:SetScript("OnEvent", function(_, _, auctionID)
    cancelWait = 0
    -- drop it from the list now; the AH's fresh list follows
    local owned = ns.ownedActive or {}
    for i = #owned, 1, -1 do
        if auctionID and owned[i].auctionID == auctionID then table.remove(owned, i) end
    end
    if ns.QueryOwnedAuctions then C_Timer.After(0.3, ns.QueryOwnedAuctions) end
    ns.Fire("UNDERCUTS_CHANGED")
end)
-- your auction list was re-read (MyGold.lua) or the AH closed: buttons update
ns.On("WAITING_CHANGED", function() ns.Fire("UNDERCUTS_CHANGED") end)
ns.On("AH_CLOSED", function() wipe(cancelSent); cancelWait = 0; ns.Fire("UNDERCUTS_CHANGED") end)
