-- =====================================================================
--  FLAG - Finder.lua
--  AH upgrade finder: the best gear on YOUR auction house for any spec of
--  your class, compared with the best you already own (worn, bags, bank).
--    * every version of an item counts ("of the Eagle", "of the Monkey"...):
--      the hourly data keeps the cheapest listing of each version and the
--      game gives us that exact version's stats
--    * Best per slot: biggest upgrades (or best value per gold)
--    * Build a set: the best combination for a budget (one item per slot)
--  The Gear tab shows it (Gear.lua).
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local format, floor = string.format, math.floor

-- AH gear you can wear NOW only: buying a level 54 cape at 52 is gold you
-- can't use yet (bag upgrades still look a few levels ahead: upgradeLevelsAhead)
local LEVELS_AHEAD = C.finderLevelsAhead or 0

-- inventory type number (GearInfo.lua) -> equip location name
local INVTYPE = {
    [1] = "INVTYPE_HEAD", [2] = "INVTYPE_NECK", [3] = "INVTYPE_SHOULDER", [5] = "INVTYPE_CHEST",
    [6] = "INVTYPE_WAIST", [7] = "INVTYPE_LEGS", [8] = "INVTYPE_FEET", [9] = "INVTYPE_WRIST",
    [10] = "INVTYPE_HAND", [11] = "INVTYPE_FINGER", [12] = "INVTYPE_TRINKET", [13] = "INVTYPE_WEAPON",
    [14] = "INVTYPE_SHIELD", [15] = "INVTYPE_RANGED", [16] = "INVTYPE_CLOAK", [17] = "INVTYPE_2HWEAPON",
    [20] = "INVTYPE_ROBE", [21] = "INVTYPE_WEAPONMAINHAND", [22] = "INVTYPE_WEAPONOFFHAND",
    [23] = "INVTYPE_HOLDABLE", [25] = "INVTYPE_THROWN", [26] = "INVTYPE_RANGEDRIGHT", [28] = "INVTYPE_RELIC",
}
-- equip location -> slot group shown in the finder (trinkets/relics skipped:
-- their value is in effects, not stats)
local GROUP = {
    INVTYPE_HEAD = "Head", INVTYPE_NECK = "Neck", INVTYPE_SHOULDER = "Shoulder", INVTYPE_CLOAK = "Back",
    INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest", INVTYPE_WRIST = "Wrist", INVTYPE_HAND = "Hands",
    INVTYPE_WAIST = "Waist", INVTYPE_LEGS = "Legs", INVTYPE_FEET = "Feet", INVTYPE_FINGER = "Ring",
    INVTYPE_WEAPON = "Main hand", INVTYPE_WEAPONMAINHAND = "Main hand", INVTYPE_2HWEAPON = "Two-hand",
    INVTYPE_WEAPONOFFHAND = "Off hand", INVTYPE_SHIELD = "Off hand", INVTYPE_HOLDABLE = "Off hand",
    INVTYPE_RANGED = "Ranged", INVTYPE_RANGEDRIGHT = "Ranged", INVTYPE_THROWN = "Ranged",
}
ns.FinderGroupOrder = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet",
                        "Ring", "Main hand", "Off hand", "Two-hand", "Ranged" }
local DUAL_WIELD = { WARRIOR = true, ROGUE = true, HUNTER = true }

local function ItemInfo(link) return ns.GetItemInfo(link) end

-- equip location, class and subclass: GetItemInfoInstant knows them even
-- before the item's data is loaded (GetItemInfo returns nil until then)
local function InstantInfo(link)
    local instant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    if instant then
        local ok, _, _, _, loc, _, classID, subID = pcall(instant, link)
        if ok and loc and loc ~= "" then return loc, classID, subID end
    end
    local _, _, _, _, _, _, _, _, loc, _, _, classID, subID = ItemInfo(link)
    return loc, classID, subID
end

-- Score of one item for these weights. nil = unknown: no stats found and
-- the item/tooltip isn't loaded yet (an unloaded cloak is not a 0-point cloak).
-- (Not ns.ItemScore: the finder scores any spec of your class, not just yours.)
local function Score(link, weights)
    local stats, complete = ns.ShortStats(link)
    if not complete and next(stats) == nil then return nil end
    local s = 0
    for k, v in pairs(stats) do s = s + v * (weights[k] or 0) end
    return s
end

-- An exact item version as a link the game understands:
-- item:ID:::::::: level ::: context : numBonus : bonus...
local function MakeLink(itemID, bonusText)
    local bonuses = {}
    for b in (bonusText or ""):gmatch("%d+") do bonuses[#bonuses + 1] = b end
    local parts = { "item", itemID, "", "", "", "", "", "", "", UnitLevel("player"), "", "", "", #bonuses }
    for _, b in ipairs(bonuses) do parts[#parts + 1] = b end
    return table.concat(parts, ":")
end

-- ---------------------------------------------------------------------
--  What you already own, per slot group (worn + bags + bank)
-- ---------------------------------------------------------------------
local function OwnedLinks()
    local links = {}
    for slot = 1, 18 do
        local l = GetInventoryItemLink("player", slot)
        if l then links[#links + 1] = l end
    end
    for _, bag in ipairs(ns.PlayerBags()) do
        local n = (C_Container and C_Container.GetContainerNumSlots(bag)) or (GetContainerNumSlots and GetContainerNumSlots(bag)) or 0
        for slot = 1, n do
            local info = ns.GetSlotInfo(bag, slot)
            if info and info.hyperlink then links[#links + 1] = info.hyperlink end
        end
    end
    local bank = ns.db and ns.db.bankCache and ns.CharKey and ns.db.bankCache[ns.CharKey()]
    for _, it in ipairs(bank and bank.items or {}) do
        if it.link then links[#links + 1] = it.link end
    end
    return links
end

-- Your best owned item per slot group. Groups with an owned item that isn't
-- loaded yet are "pending" (base.pending[group] = true): their baseline would be
-- too low (an unloaded cloak counted as 0 made every AH cloak "+100%").
local function Baselines(weights)
    local best = {}   -- group -> sorted list of { score, link }
    local pending = {}
    local dualWield = DUAL_WIELD[select(2, UnitClass("player"))]
    for _, link in ipairs(OwnedLinks()) do
        local loc, classID, subID = InstantInfo(link)
        local group = loc and GROUP[loc]
        local s = group and ns.CanUseGear(classID, subID, loc) and Score(link, weights)
        if not loc then
            pending.all = true                    -- can't even tell its slot yet
        elseif group and s == nil then
            pending[group] = true                 -- can use it, stats not loaded yet
            if loc == "INVTYPE_WEAPON" and dualWield then pending["Off hand"] = true end
        end
        if (not loc or (group and s == nil)) and ns.RequestItem then
            local id = tonumber(link:match("item:(%d+)"))
            ns.RequestItem(id)
        end
        if group and s then
            best[group] = best[group] or {}
            table.insert(best[group], { s, link })
            -- a one-hander can also be the off hand of a dual-wielder
            if loc == "INVTYPE_WEAPON" and dualWield then
                best["Off hand"] = best["Off hand"] or {}
                table.insert(best["Off hand"], { s, link })
            end
        end
    end
    for _, list in pairs(best) do table.sort(list, function(a, b) return a[1] > b[1] end) end
    local function Top(group, n) local l = best[group]; return l and l[n or 1] or { 0, nil } end
    local base = {}
    for _, g in ipairs(ns.FinderGroupOrder) do base[g] = Top(g) end
    base["Ring"] = Top("Ring", 2)                      -- two ring slots: beat your weaker ring
    local mh, oh, th = Top("Main hand"), Top("Off hand"), Top("Two-hand")
    if oh[2] and oh[2] == mh[2] then oh = Top("Off hand", 2) end   -- the same sword can't be in both hands
    base["Off hand"] = oh
    local pair = mh[1] + oh[1]
    base["Two-hand"] = th[1] >= pair and th or { pair, mh[2] }
    -- Your two-hander is better than your main + off hand: a new main hand
    -- must beat it TOGETHER with the off hand you have (and the other way round)
    if th[1] > pair then
        base["Main hand"] = { th[1] - oh[1], th[2], twoHand = true }
        base["Off hand"] = { th[1] - mh[1], th[2], twoHand = true }
    end
    -- main hand, off hand and two-hand baselines depend on each other
    if pending["Main hand"] or pending["Off hand"] or pending["Two-hand"] then
        pending["Main hand"], pending["Off hand"], pending["Two-hand"] = true, true, true
    end
    if pending.all then
        for _, g in ipairs(ns.FinderGroupOrder) do pending[g] = true end
    end
    base.pending = pending
    return base
end

-- ---------------------------------------------------------------------
--  Scan your AH's gear for a spec - in the BACKGROUND
--  Thousands of item versions: checking them all at once froze the game.
--  So the scan is a job that works a few milliseconds per frame, keeps its
--  results, and only starts over when the spec, your level or the prices
--  change. Items the game hasn't loaded yet are requested a few at a time
--  and filled in when they arrive.
-- ---------------------------------------------------------------------
local SLICE_MS = 4            -- work per frame (ms)
local REQUESTS_PER_FRAME = 15 -- item data requests per frame
local MAX_TRIES = 4           -- give up on a version after this many checks
local LEVELS_BELOW = 15       -- older gear than this is never an upgrade
local Now = debugprofilestop or function() return GetTime() * 1000 end

local job                     -- the scan being worked on / shown
local jobs, jobOrder = {}, {} -- finished scans by spec (a few kept)
local requested = {}
local driver = CreateFrame("Frame")
driver:Hide()

local lastNotify = 0
local function Notify(force)
    local t = GetTime()
    if force or t - lastNotify > 0.5 then
        lastNotify = t
        ns.Fire("FINDER_PROGRESS")
    end
end

-- All AH versions worth checking (cheap: no game item calls)
local function Candidates()
    local market = ns.MarketData().gearMarket or {}
    local info = FLAGGearInfo or {}
    local level = UnitLevel("player")
    local out = {}
    for itemID, rows in pairs(market) do
        local gi = info[itemID]
        if gi then
            local classID, subID, inv, req = gi:match("(%d+),(%d+),(%d+),(%d+)")
            classID, subID, req = tonumber(classID), tonumber(subID), tonumber(req)
            local loc = INVTYPE[tonumber(inv)]
            local group = loc and GROUP[loc]
            if group and req <= level + LEVELS_AHEAD and req >= level - LEVELS_BELOW
               and ns.CanUseGear(classID, subID, loc) then
                for price, qty, bonus in rows:gmatch("(%d+):(%d+):([%d%.]*)") do
                    out[#out + 1] = { itemID = itemID, link = MakeLink(itemID, bonus), group = group,
                                      price = tonumber(price), qty = tonumber(qty), req = req, tries = 0 }
                end
            end
        end
    end
    return out
end

-- Check one version: true = done with it (scored or given up)
local function Check(j, c)
    c.tries = c.tries + 1
    local name, _, quality, _, gameReq = ItemInfo(c.link)
    if name then
        -- the game's "Requires Level" wins over FLAG's item list
        if tonumber(gameReq) then
            c.req = tonumber(gameReq)
            if c.req > UnitLevel("player") + LEVELS_AHEAD then return true end   -- can't wear it yet: leave it out
        end
        local stats = ns.ShortStats(c.link)
        if next(stats) or c.tries >= MAX_TRIES then
            -- the slot the game itself gives the item wins over FLAG's item
            -- list (a ring once came up as a Head upgrade)
            local loc = InstantInfo(c.link)
            if loc and loc ~= "" then
                local g = GROUP[loc]
                if not g then return true end   -- not a slot the finder shows: leave it out
                c.group = g
            end
            c.name, c.quality, c.score = name, quality, Score(c.link, j.weights)
            -- still unknown after every try: leave it out (never ranked as 0)
            if c.score then j.scored[#j.scored + 1] = c end
            return true
        end
    end
    if c.tries >= MAX_TRIES then return true end
    if not requested[c.itemID] and j.asked < REQUESTS_PER_FRAME and C_Item and C_Item.RequestLoadItemDataByID then
        requested[c.itemID] = true
        j.asked = j.asked + 1
        pcall(C_Item.RequestLoadItemDataByID, c.itemID)
    end
    return false
end

local function Step()
    local j = job
    if not j then driver:Hide(); return end
    local start = Now()
    j.asked = 0
    -- first pass over every version
    while j.i <= #j.cands do
        local c = j.cands[j.i]
        j.i = j.i + 1
        j.checked = j.checked + 1
        if not Check(j, c) then j.waiting[#j.waiting + 1] = c end
        if Now() - start > SLICE_MS then Notify(); return end
    end
    -- then the ones that weren't loaded, again once new item data arrived
    if j.retry then
        while j.w <= #j.waiting do
            local c = j.waiting[j.w]
            j.w = j.w + 1
            if not Check(j, c) then j.stillWaiting[#j.stillWaiting + 1] = c end
            if Now() - start > SLICE_MS then Notify(); return end
        end
        j.waiting, j.stillWaiting, j.w, j.retry = j.stillWaiting, {}, 1, false
    end
    -- nothing left to do until more item data arrives - and a timed retry in
    -- case it all arrived while the first pass was still running
    driver:Hide()
    Notify(true)
    if #j.waiting > 0 and not j.retry then
        C_Timer.After(2, function()
            if job == j and not j.retry and #j.waiting > 0 then
                for _, c in ipairs(j.waiting) do requested[c.itemID] = nil end   -- ask the server again
                j.retry, j.w, j.stillWaiting = true, 1, {}
                driver:Show()
            end
        end)
    end
end
driver:SetScript("OnUpdate", function()
    local ok, err = pcall(Step)
    if not ok then driver:Hide(); if job then jobs[job.key] = nil end; job = nil; if ns.ReportError then ns.ReportError(err) end end
end)

-- New item data from the server: re-check the waiting versions (if any).
-- A short delay so a burst of arrivals is handled in one go.
local infoWatch = CreateFrame("Frame")
infoWatch:RegisterEvent("GET_ITEM_INFO_RECEIVED")
infoWatch:SetScript("OnEvent", function()
    local j = job
    if j and #j.waiting > 0 and not j.retry and j.i > #j.cands then
        j.retry, j.w, j.stillWaiting = true, 1, {}
        C_Timer.After(0.5, function() if job == j and j.retry then driver:Show() end end)
    end
end)

local function JobKey(specKey)
    local md = ns.MarketData()
    return table.concat({ tostring(specKey), UnitLevel("player"), tostring(md.house), tostring(md.dataTime or md.lastSync) }, "|")
end

-- What you own changes (bags, equipping): baselines are re-read every few seconds
local baseCache = { t = -99 }
local function CachedBaselines(j)
    local t = GetTime()
    if baseCache.job ~= j or t - baseCache.t > 5 then
        local base = Baselines(j.weights)
        -- an owned item still loading: don't keep this baseline, read it again next time
        if next(base.pending) then return base end
        baseCache = { job = j, t = t, base = base }
    end
    return baseCache.base
end

-- Current state of the scan for a spec (starts or continues it; never blocks)
function ns.FinderScan(specKey)
    local weights, specName = ns.WeightsForSpec(specKey)
    if not weights then return { results = {}, pending = 0, checked = 0, total = 0, done = true, specName = "?" } end
    local key = JobKey(specKey)
    if not job or job.key ~= key then
        -- each spec keeps its scan: switching back and forth never starts over
        job = jobs[key]
        if not job then
            job = { key = key, weights = weights, cands = Candidates(), i = 1, checked = 0,
                    scored = {}, waiting = {}, stillWaiting = {}, w = 1 }
            jobs[key] = job
            jobOrder[#jobOrder + 1] = key
            if #jobOrder > 6 then jobs[table.remove(jobOrder, 1)] = nil end
        end
        if job.i <= #job.cands or job.retry then driver:Show() end
    end
    local j = job
    local base = CachedBaselines(j)
    local results = {}
    local waitingGroups = 0
    for g in pairs(base.pending) do if g ~= "all" then waitingGroups = waitingGroups + 1 end end
    for _, c in ipairs(j.scored) do
        local b = base[c.group] or { 0 }
        local gain = c.score - b[1]
        -- slot whose owned item is still loading: no results yet (the list fills in)
        if not base.pending[c.group] and c.score > 0 and gain > 0.05 then
            results[#results + 1] = {
                itemID = c.itemID, link = c.link, name = c.name, quality = c.quality, group = c.group,
                price = c.price, qty = c.qty, score = c.score, gain = gain, req = c.req,
                pct = b[1] > 0 and gain / b[1] * 100 or 100, vs = b[2], vsScore = b[1], vsTwoHand = b.twoHand,
            }
        end
    end
    return { results = results, pending = #j.waiting, checked = math.min(j.checked, #j.cands), total = #j.cands,
             done = j.i > #j.cands, specName = specName, waitingOwned = waitingGroups }
end

-- Best few per slot, sorted by gain or by gain per gold
function ns.FinderBestPerSlot(scan, byValue, perSlot)
    local groups = {}
    for _, r in ipairs(scan.results) do
        groups[r.group] = groups[r.group] or {}
        table.insert(groups[r.group], r)
    end
    local function Key(r) return byValue and r.gain / math.max(1, r.price) or r.gain end
    local out = {}
    for _, g in ipairs(ns.FinderGroupOrder) do
        local list = groups[g]
        if list then
            table.sort(list, function(a, b) return Key(a) > Key(b) end)
            for i = 1, math.min(perSlot or 3, #list) do out[#out + 1] = list[i] end
        end
    end
    return out
end

-- Best SET within a budget: at most one item per slot, most total gain.
-- (multiple-choice knapsack on a coarse money grid - instant even for big budgets)
function ns.FinderBuildSet(scan, budget)
    local groups = {}
    for _, r in ipairs(scan.results) do
        if r.price <= budget then
            groups[r.group] = groups[r.group] or {}
            table.insert(groups[r.group], r)
        end
    end
    -- a two-hander replaces main + off hand: never buy both kinds
    local units = 300
    local step = math.max(1, budget / units)
    local function Cost(r) return math.max(1, math.ceil(r.price / step)) end
    local dp, choice = { [0] = 0 }, {}
    for u = 1, units do dp[u] = 0 end
    local order = {}
    for _, g in ipairs(ns.FinderGroupOrder) do
        if groups[g] then
            table.sort(groups[g], function(a, b) return a.gain > b.gain end)
            order[#order + 1] = g
        end
    end
    for gi, g in ipairs(order) do
        local new, pick = {}, {}
        for u = 0, units do new[u] = dp[u]; pick[u] = false end
        for i = 1, math.min(12, #groups[g]) do
            local r = groups[g][i]
            local c = Cost(r)
            for u = units, c, -1 do
                local v = dp[u - c] + r.gain
                if v > new[u] then new[u] = v; pick[u] = i end
            end
        end
        choice[gi] = pick
        dp = new
    end
    -- walk back to find the chosen items
    local set, u = {}, units
    for gi = #order, 1, -1 do
        local i = choice[gi][u]
        if i then
            local r = groups[order[gi]][i]
            set[#set + 1] = r
            u = u - Cost(r)
        end
    end
    -- drop the weaker of "two-hander" vs "main + off hand" if both got picked
    local two, mainOff = nil, 0
    for _, r in ipairs(set) do
        if r.group == "Two-hand" then two = r elseif r.group == "Main hand" or r.group == "Off hand" then mainOff = mainOff + r.gain end
    end
    if two then
        local keep = {}
        for _, r in ipairs(set) do
            local isPair = r.group == "Main hand" or r.group == "Off hand"
            if (two.gain >= mainOff and not isPair) or (two.gain < mainOff and r.group ~= "Two-hand") then keep[#keep + 1] = r end
        end
        set = keep
    end
    local total, gain = 0, 0
    for _, r in ipairs(set) do total = total + r.price; gain = gain + r.gain end
    table.sort(set, function(a, b)
        local ia, ib = 0, 0
        for i, g in ipairs(ns.FinderGroupOrder) do if g == a.group then ia = i end; if g == b.group then ib = i end end
        return ia < ib
    end)
    return set, total, gain
end

-- =====================================================================
--  Second spec kit (shown by Talent Compass): for another spec of your
--  class, the best gear you own per slot and where it is, plus the best
--  piece to buy on your auction house for each slot. Gear picked for your
--  second spec is kept (never offered for sale) - see Core.lua.
-- =====================================================================

-- Everything you own that could be gear, with where it is
local function OwnedWithWhere()
    local out = {}
    for slot = 1, 18 do
        local l = GetInventoryItemLink("player", slot)
        if l then out[#out + 1] = { link = l, where = "worn" } end
    end
    for _, bag in ipairs(ns.PlayerBags()) do
        local n = ns.ContainerSize and ns.ContainerSize(bag) or 0   -- zero-ok: an empty bag slot
        for slot = 1, n do
            local info = ns.GetSlotInfo(bag, slot)
            if info and info.hyperlink then out[#out + 1] = { link = info.hyperlink, where = "bags" } end
        end
    end
    local me = ns.CharKey and ns.CharKey()
    local bank = ns.db and ns.db.bankCache and me and ns.db.bankCache[me]
    for _, it in ipairs(bank and bank.items or {}) do
        if it.link then out[#out + 1] = { link = it.link, where = "bank" } end
    end
    -- your alts: what they carry (mail it over if it isn't soulbound)
    for key, inv in pairs(ns.db and ns.db.inventory or {}) do
        if key ~= me then
            local alt = key:match("^([^%-]+)") or key
            for itemID in pairs(inv.bags or {}) do out[#out + 1] = { link = "item:" .. itemID, where = "alt", alt = alt } end
            local altBank = ns.db.bankCache and ns.db.bankCache[key]
            for _, it in ipairs(altBank and altBank.items or {}) do
                if it.link then out[#out + 1] = { link = it.link, where = "alt", alt = alt } end
            end
        end
    end
    return out
end

-- Best owned piece per slot group for a spec: group -> { score, link, where, alt }
-- second value: true while some owned item is still loading (the list fills in)
-- Does an item really suit a spec, or does it only score through stats every
-- spec gets something from (Stamina, Armor, resistances)? A Feral helm with
-- Agility, Strength and Stamina still scores a little for Balance through its
-- Stamina; it must not count as Balance gear (or be kept for Balance). Tanks
-- live on Stamina and Armor, so for them everything counts.
local TANK_SPECS = { DRUID_2_BEAR = true, WARRIOR_3 = true, PALADIN_2 = true }
local function Generic(stat)
    return stat == "STA" or stat:find("ARMOR", 1, true) ~= nil or stat:find("_STA$") ~= nil or stat:find("RES$") ~= nil
end
local function Suits(link, weights, specKey)
    if TANK_SPECS[specKey] then return true end
    local stats = ns.ShortStats(link)
    local total, core = 0, 0
    for k, v in pairs(stats or {}) do
        local val = v * (weights[k] or 0)
        if val > 0 then
            total = total + val
            if not Generic(k) then core = core + val end
        end
    end
    return total > 0 and core >= total * 0.5
end

ns.SuitsSpec = Suits   -- (tests)
local function BestOwned(specKey)
    local weights = ns.WeightsForSpec(specKey)
    if not weights then return {}, false end
    local best, loading = {}, false
    local dualWield = DUAL_WIELD[select(2, UnitClass("player"))]
    for _, o in ipairs(OwnedWithWhere()) do
        local loc, classID, subID = InstantInfo(o.link)
        local group = loc and GROUP[loc]
        if group and ns.CanUseGear(classID, subID, loc) then
            local s = Score(o.link, weights)
            if s == nil then
                loading = true
                local id = tonumber(o.link:match("item:(%d+)"))
                if id and ns.RequestItem then ns.RequestItem(id) end
            elseif s > 0 and Suits(o.link, weights, specKey) then
                local groups = { group }
                if loc == "INVTYPE_WEAPON" and dualWield then groups[2] = "Off hand" end
                for _, g in ipairs(groups) do
                    local cur = best[g]
                    -- same score: the one on this character wins over an alt's
                    if not cur or s > cur.score or (s == cur.score and cur.where == "alt" and o.where ~= "alt") then
                        best[g] = { score = s, link = o.link, where = o.where, alt = o.alt }
                    end
                end
            end
        end
    end
    return best, loading
end

-- budget (copper, optional): the buys become the best SET you can afford
-- (most gain for the money, one per slot); slot.best is still the best piece
-- per slot, whatever it costs. kit.budget / kit.spent tell what was used.
function ns.SecondSpecKit(specKey, budget)
    local weights, specName = ns.WeightsForSpec(specKey)
    if not weights then return nil end
    local owned, loading = BestOwned(specKey)
    local scan = ns.FinderScan(specKey)
    local best, buy = {}, {}
    for _, r in ipairs(ns.FinderBestPerSlot(scan, false, 1)) do best[r.group] = r end
    budget = tonumber(budget)
    if budget and budget > 0 then
        for _, r in ipairs((ns.FinderBuildSet(scan, budget))) do buy[r.group] = r end
    else
        budget, buy = nil, best
    end
    local kit = { specName = specName, slots = {}, ready = 0, total = 0, cost = 0, loading = loading,
                  scanDone = scan.done, checked = scan.checked, toCheck = scan.total,
                  budgetSupported = true, budget = budget, spent = 0 }
    -- vs: the owned piece it replaces (rings: your weaker ring, not the best one shown)
    local function Piece(r) return r and { link = r.link, name = r.name, price = r.price, gain = r.gain, pct = r.pct, vs = r.vs } or nil end
    for _, g in ipairs(ns.FinderGroupOrder) do
        local o, b, top = owned[g], buy[g], best[g]
        if o or top then
            kit.slots[#kit.slots + 1] = {
                group = g,
                owned = o and { link = o.link, where = o.where, alt = o.alt } or nil,
                buy = Piece(b), best = Piece(top),
            }
            kit.total = kit.total + 1
            if o then kit.ready = kit.ready + 1 end
            if top and top.price then kit.cost = kit.cost + top.price end
            if b and b.price then kit.spent = kit.spent + b.price end
        end
    end
    return kit
end

-- The spec whose gear this CHARACTER keeps (it was one account-wide setting:
-- a druid's "DRUID_1" then applied to every alt). The old value is adopted
-- once by characters of that class.
function ns.SecondSpec()
    local db = ns.db
    if not db then return nil end
    db.secondSpecBy = db.secondSpecBy or {}
    local who = ns.CharKey()
    local v = db.secondSpecBy[who]
    if v == nil then
        local old, class = db.secondSpec, select(2, UnitClass("player"))
        v = (type(old) == "string" and class and old:find("^" .. class .. "_")) and old or false
        db.secondSpecBy[who] = v
    end
    return v or nil
end

-- The pieces you own that your second spec wears: kept, never sold.
-- Cached for a few seconds (asked for every item of every bag scan).
local keepCache = { t = -99 }
function ns.SecondSpecKeep(link)
    local key = ns.SecondSpec()
    if not key or not link then return nil end
    local t = GetTime()
    if keepCache.key ~= key or t - keepCache.t > 10 then
        local set = {}
        local owned = BestOwned(key)
        for _, o in pairs(owned) do
            if o.where ~= "alt" then set[o.link] = true end
        end
        local _, specName = ns.WeightsForSpec(key)
        keepCache = { key = key, t = t, set = set, specName = specName }
    end
    return keepCache.set[link] and (keepCache.specName or "second spec") or nil
end

-- For Talent Compass
function FLAG_SecondSpecKit(specKey, budget) return ns.SecondSpecKit(specKey, budget) end
function FLAG_SetSecondSpec(specKey)
    if not ns.db then return end
    ns.SecondSpec()   -- (adopts the old setting first, so it isn't re-adopted later)
    ns.db.secondSpecBy[ns.CharKey()] = specKey or false
    keepCache.t = -99
    if ns.RequestScan then ns.RequestScan() end
end
function FLAG_GetSecondSpec() return ns.SecondSpec() end
