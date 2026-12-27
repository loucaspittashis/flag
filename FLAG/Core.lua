-- =====================================================================
--  FLAG - Core.lua
--  Pricing math, bag/bank scanner, saved settings, posting & vendoring,
--  and the /fgr slash command.
--
--  Other files talk to Core through the shared "ns" table:
--    ns.db                 saved settings
--    ns.lists.post         items to post   (sorted, best first)
--    ns.lists.vendor       items to vendor
--    ns.lists.bankAlerts   bank items whose price is spiking
--    ns.results["bag:slot"] evaluation for every scanned slot
--    ns.On("SCAN_DONE", fn) get notified when anything changes
-- =====================================================================
local ADDON, ns = ...

-- In dungeons and combat the game hands addons some values as "secrets"
-- (chat text, unit names/GUIDs, aura timers). Reading one is an error, so
-- every place that reads such data checks this first.
function ns.IsSecret(v)
    return issecretvalue ~= nil and v ~= nil and issecretvalue(v) or false
end
local C = ns.Config

_G.ForeverGoldRouter = ns -- handy for /dump and other addons

local floor, max, format = math.floor, math.max, string.format
local tinsert, tsort, wipe = table.insert, table.sort, wipe

-- ---------------------------------------------------------------------
--  State
-- ---------------------------------------------------------------------
ns.BUCKET = { POST_AH = "POST_AH", HOLD_TREND = "HOLD_TREND", VENDOR = "VENDOR", BANK_ALERT = "BANK_ALERT",
              DISENCHANT = "DISENCHANT", UPGRADE = "UPGRADE" }

ns.results = {}                       -- ["bag:slot"] = evaluation
ns.lists   = { post = {}, vendor = {}, bankAlerts = {}, disenchant = {} }
ns.totals  = {}
ns.session = { skipped = {}, posted = {}, priceAdj = {}, priceMode = {} }

ns.atAH, ns.atMerchant, ns.atBank = false, false, false
ns.neutralAH  = false
ns.postBusy   = false
ns.selling    = false

-- ---------------------------------------------------------------------
--  Tiny event bus so UI and Overlays can react to scans
-- ---------------------------------------------------------------------
local listeners = {}
function ns.On(event, fn)
    listeners[event] = listeners[event] or {}
    tinsert(listeners[event], fn)
end
function ns.Fire(event, ...)
    local list = listeners[event]
    if not list then return end
    for i = 1, #list do list[i](...) end
end

-- level (optional): "info" = short news (hidden with Messages: Few),
-- "detail" = every little thing (only with Messages: All). No level =
-- always shown (errors, answers to what you just did, things that need you).
function ns.Print(msg, level)
    local chat = ns.db and ns.db.chatLevel or "normal"
    if level == "detail" and chat ~= "all" then return end
    if level == "info" and chat == "few" then return end
    print("|cffffc840FLAG:|r " .. tostring(msg))
end

-- ---------------------------------------------------------------------
--  API wrappers (modern C_ API first, legacy globals as fallback)
-- ---------------------------------------------------------------------
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots
local UseItem     = (C_Container and C_Container.UseContainerItem) or _G.UseContainerItem

function ns.GetSlotInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        return C_Container.GetContainerItemInfo(bag, slot)
    end
    local icon, count, locked, quality, _, _, link, _, noValue, itemID, isBound = GetContainerItemInfo(bag, slot)
    if not icon then return nil end
    return { iconFileID = icon, stackCount = count, isLocked = locked, quality = quality,
             hyperlink = link, hasNoValue = noValue, itemID = itemID, isBound = isBound }
end

function ns.GetItemInfo(item)
    return GetItemInfo(item)
end

-- Bags --------------------------------------------------------------
-- Your bags: backpack (0) and bags 1-4, plus bag 5 when it's yours (the
-- reagent bag on newer clients). On a client without a reagent bag, number 5
-- is the FIRST BANK BAG - so it's decided once at login, when you're never at
-- the bank: bag 5 is yours if it has slots then, or the game has a reagent-bag slot.
local bag5Mine = nil
local function DecideBag5()
    if bag5Mine ~= nil then return end
    -- Best answer: which equipment slot holds bag 5. Your bag slots are low
    -- numbers (about 20-24); bank bag slots are far higher (60+).
    local toInv = (C_Container and C_Container.ContainerIDToInventoryID) or _G.ContainerIDToInventoryID
    if toInv then
        local ok, inv = pcall(toInv, 5)
        if ok and type(inv) == "number" and inv > 0 then bag5Mine = inv < 40; return end
    end
    if _G.CharacterReagentBag0Slot ~= nil then bag5Mine = true; return end
    -- Fallback: bag 5 has slots while you're away from the bank. Only a YES is
    -- final - right after login a bag can still read 0 slots, so "no" is asked again.
    if ns.atBank then return end
    local numSlots = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots
    local ok, n = pcall(numSlots, 5)
    if ok and (n or 0) > 0 then bag5Mine = true end   -- zero-ok: no bag 5 (yet)
end
local function LastPlayerBag()
    DecideBag5()
    local four = NUM_BAG_SLOTS or 4
    -- bag 5 counts as yours unless it's known to be a bank bag
    if (NUM_TOTAL_EQUIPPED_BAG_SLOTS or four) > four and bag5Mine ~= false then return NUM_TOTAL_EQUIPPED_BAG_SLOTS end
    return four
end
function ns.IsPlayerBag(id) return type(id) == "number" and id >= 0 and id <= LastPlayerBag() end

function ns.PlayerBags()
    local t = {}
    for bag = 0, LastPlayerBag() do t[#t + 1] = bag end
    return t
end

function ns.BankBags()
    local t, seen = {}, {}
    local function Add(bag) if bag and not seen[bag] then seen[bag] = true; t[#t + 1] = bag end end
    Add(BANK_CONTAINER or -1)
    local first = LastPlayerBag() + 1
    for bag = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do Add(bag) end
    -- Newer clients use bank tabs instead of bank bags. Their IDs can be the
    -- same numbers as the old bank bags, so each one is only added once.
    if Enum and Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1 then
        for i = 1, 6 do Add(Enum.BagIndex["CharacterBankTab_" .. i]) end
    end
    if ns.BankTabIDs then for _, id in ipairs(ns.BankTabIDs()) do Add(id) end end
    -- At the bank: every other container with slots that isn't one of your
    -- bags (or the keyring) is bank too - whatever numbers this client uses.
    return t
end

-- ---------------------------------------------------------------------
--  Money formatting:  12g 34s 05c  with coin icons
-- ---------------------------------------------------------------------
local GOLD   = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"

function ns.Money(copper, short)
    copper = floor((copper or 0) + 0.5)
    local negative = copper < 0
    if negative then copper = -copper end
    local g = floor(copper / 10000)
    local s = floor((copper % 10000) / 100)
    local c = copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = BreakUpLargeNumbers and BreakUpLargeNumbers(g) .. GOLD or g .. GOLD end
    if s > 0 and not (short and g >= 100) then parts[#parts + 1] = s .. SILVER end
    if (c > 0 and not (short and g > 0)) or #parts == 0 then parts[#parts + 1] = c .. COPPER end
    return (negative and "-" or "") .. table.concat(parts, " ")
end

-- Price data times are UTC: show them on the player's clock
function ns.LocalHour(utcHour)
    local now = time()
    local offset = 0
    local ok, l, u = pcall(function() return date("*t", now), date("!*t", now) end)
    if ok and l and u then
        local ahead = l.day == u.day + 1 or (l.day == 1 and u.day > 27)   -- local clock is already "tomorrow"
        offset = (l.hour - u.hour) + (l.day ~= u.day and (ahead and 24 or -24) or 0)
    end
    return (utcHour + offset) % 24
end
local DAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
function ns.DayName(wday) return DAYS[wday] or "?" end
function ns.Today() local ok, t = pcall(date, "*t"); return ok and t and t.wday or 0 end

-- Is a staged feature switched on? (released, or previewed on this PC)
function ns.Feature(name)
    if ns.db and ns.db.preview then return true end
    for one in tostring(name):gmatch("[^,%s]+") do   -- "a,b" = all of them
        if not (C.features and C.features[one]) then return false end
    end
    return true
end

function ns.Pct(value, withSign)
    if not value then return "-" end
    local sign = (withSign and value > 0) and "+" or ""
    return format("%s%d%%", sign, floor(value + 0.5))
end

function ns.ColorText(text, color)
    return format("|cff%02x%02x%02x%s|r", color[1] * 255, color[2] * 255, color[3] * 255, text)
end

-- ---------------------------------------------------------------------
--  Market data (from MarketTrends.lua)
-- ---------------------------------------------------------------------
function ns.MarketData()
    return ForeverGoldRouter_MarketData or { items = {}, flips = {} }
end

function ns.GetMarket(itemID)
    local items = ns.MarketData().items
    return items and items[itemID]
end

-- Ask the game to load an item's data (name, vendor price, stats) once.
-- GET_ITEM_INFO_RECEIVED then fires "ITEM_INFO" (see the handler below), and
-- every view that showed "loading..." redraws itself.
local requestedItems = {}
function ns.RequestItem(itemID)
    if not itemID or requestedItems[itemID] then return end
    requestedItems[itemID] = true
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
end

-- ---------------------------------------------------------------------
--  Items your active quests still need ("Wastewander Water Pouch: 2/10"):
--  never offered for sale while the quest needs them.
--  { [item name] = { quest = title, have = 2, need = 10 } }
-- ---------------------------------------------------------------------
local questNeeds, questNeedsAt = {}, -1
local function ReadQuestNeeds()
    local out = {}
    local function Add(text, have, need, done, title)
        -- a finished objective (10/10) still needs its items until you hand the quest in
        if type(text) ~= "string" then return end
        local item = text:match("^(.-):%s*%d+%s*/%s*%d+") or text:match("^%d+%s*/%s*%d+%s+(.+)$")
        if not item or item == "" then return end
        need = tonumber(need) or tonumber(text:match("/%s*(%d+)")) or 1
        have = tonumber(have) or tonumber(text:match("(%d+)%s*/")) or 0
        local cur = out[item]
        if not cur or need - have > cur.need - cur.have then
            out[item] = { quest = title or "a quest", have = have, need = need, done = done and true or nil }
        end
    end
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo and C_QuestLog.GetQuestObjectives then
        local n = C_QuestLog.GetNumQuestLogEntries() or 0   -- zero-ok: an empty quest log
        for i = 1, n do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID then
                for _, o in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
                    if o.type == "item" then Add(o.text, o.numFulfilled, o.numRequired, o.finished, info.title) end
                end
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogLeaderBoard then
        local n = GetNumQuestLogEntries() or 0   -- zero-ok: an empty quest log
        for i = 1, n do
            local title, _, _, isHeader = GetQuestLogTitle(i)
            if not isHeader then
                for j = 1, GetNumQuestLeaderBoards(i) or 0 do   -- zero-ok: a quest with no objectives
                    local text, kind, done = GetQuestLogLeaderBoard(j, i)
                    if kind == "item" then Add(text, nil, nil, done, title) end
                end
            end
        end
    end
    return out
end
-- The quest an item in your bags begins, if you haven't started or finished it
-- (nil otherwise, or when the game can't tell).
local announcedStart = {}
function ns.QuestStartOf(bag, slot)
    if not (bag and slot) then return nil end
    local qi
    if C_Container and C_Container.GetContainerItemQuestInfo then
        -- a table on newer clients, three values (isQuestItem, questID, isActive) on older ones
        local ok, a, b, c = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
        if ok then qi = type(a) == "table" and a or { isQuestItem = a, questID = b, isActive = c } end
    end
    if qi and qi.isActive then return nil end            -- you already have the quest
    if not (qi and qi.questID) then
        -- no quest ID from the game: the tooltip's own "This Item Begins a Quest"
        -- line (the game's text, so any language) still tells us
        local marker = _G.ITEM_STARTS_QUEST
        if marker and C_TooltipInfo and C_TooltipInfo.GetBagItem then
            local okT, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
            for _, line in ipairs(okT and type(data) == "table" and data.lines or {}) do
                if line.leftText == marker then return true end
            end
        end
        return nil
    end
    local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    if done then
        local okD, isDone = pcall(done, qi.questID)
        if okD and isDone then return nil end
    end
    -- say it once per item per session, so a new quest starter isn't missed
    if not announcedStart[qi.questID] and ns.Print then
        announcedStart[qi.questID] = true
        local link = C_Container.GetContainerItemLink and C_Container.GetContainerItemLink(bag, slot)
        C_Timer.After(0, function()
            ns.Print((link or "An item") .. " begins a quest - right-click it in your bags to start it.")
        end)
    end
    return qi.questID
end

-- A quest item whose quests are all finished on this character: safe to
-- destroy. ns.QuestItemQuests (QuestItems.lua, from QuestieDB) lists every
-- quest that uses the item; quests for another faction or class don't count,
-- and a quest you did the alternative of is as good as done. Returns the
-- finished quests' names, or nil: not a quest item FLAG knows, a quest still
-- to do or in your log - unknown is never "done".
local function QuestDoneFlag(q)
    local f = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    if f then
        local ok, v = pcall(f, q)
        if ok and v == true then return true end
    end
    local key = ns.CharKey and ns.CharKey()
    local mine = key and ns.db and ns.db.questsDone and ns.db.questsDone[key]
    return mine and mine[q] and true or false
end
local function QuestInLog(q)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, q)
        if ok and i and i ~= 0 then return true end
    end
    if C_QuestLog and C_QuestLog.IsOnQuest then
        local ok, on = pcall(C_QuestLog.IsOnQuest, q)
        if ok and on == true then return true end
    end
    return false
end
local function MaskFits(mask, id)
    if not mask or mask == 0 or not id then return true end
    return floor(mask / 2 ^ (id - 1)) % 2 == 1
end
-- A quest in your log uses this item (an objective, a tool you use, a
-- provided item): the quest's name, or nil. Such items are never sold.
function ns.QuestItemInLog(itemID)
    local qs = itemID and ns.QuestItemQuests and ns.QuestItemQuests[itemID]
    if not qs then return nil end
    local info = ns.QuestItemQuestInfo or {}
    for _, q in ipairs(qs) do
        if QuestInLog(q) then return (info[q] and info[q][1]) or ("quest " .. q) end
    end
    return nil
end

function ns.QuestItemDone(itemID)
    local qs = itemID and ns.QuestItemQuests and ns.QuestItemQuests[itemID]
    if not qs then return nil end
    local info = ns.QuestItemQuestInfo or {}
    local race = select(3, UnitRace("player"))
    local class = select(3, UnitClass("player"))
    local names = {}
    for _, q in ipairs(qs) do
        local qi = info[q]
        if not qi or (MaskFits(qi[2], race) and MaskFits(qi[3], class)) then
            if QuestInLog(q) then return nil end
            local done = QuestDoneFlag(q)
            if not done then
                for _, alt in ipairs(qi and qi[4] or {}) do
                    if QuestDoneFlag(alt) then done = true; break end
                end
            end
            if not done then return nil end
            names[#names + 1] = (qi and qi[1]) or ("quest " .. q)
        end
    end
    return #names > 0 and names or nil
end

-- A quest item no quest in your log uses (and that starts no quest): left over
-- from a quest you dropped or never finished. It does nothing unless you take
-- that quest again. Returns the names of the quests it was for, or nil.
-- Keys and summoning items are never in the list (tools/build_quest_items.py
-- KEEP), and an item a quest objective still counts is caught by the caller.
function ns.QuestItemUnused(itemID)
    local qs = itemID and ns.QuestItemQuests and ns.QuestItemQuests[itemID]
    if not qs or #qs == 0 then return nil end
    -- only one-time quest items (not Marks of Honor, vendor items or repeatable turn-ins)
    if not (ns.QuestItemLeftoverOK and ns.QuestItemLeftoverOK[itemID]) then return nil end
    if ns.QuestItemInLog(itemID) then return nil end
    local info = ns.QuestItemQuestInfo or {}
    local race = select(3, UnitRace("player"))
    local class = select(3, UnitClass("player"))
    local names = {}
    for _, q in ipairs(qs) do
        local qi = info[q]
        if not qi or (MaskFits(qi[2], race) and MaskFits(qi[3], class)) then
            names[#names + 1] = (qi and qi[1]) or ("quest " .. q)
        end
    end
    return #names > 0 and names or nil
end

-- /flag questitems: every quest item in your bags and why FLAG keeps or tosses it
function ns.QuestItemsReport()
    local seen, n = {}, 0
    ns.Print("quest items in your bags - what FLAG decided and why:", "always")
    for bag = 0, 4 do
        for slot = 1, (ns.ContainerSize and ns.ContainerSize(bag) or 0) do   -- zero-ok: no bag = no slots
            local info = ns.GetSlotInfo and ns.GetSlotInfo(bag, slot)
            local id = info and info.itemID
            if id and not seen[id] then
                local name, _, _, _, _, _, _, _, _, _, _, classID = GetItemInfo(id)
                local mapped = ns.QuestItemQuests and ns.QuestItemQuests[id]
                if classID == 12 or mapped then
                    seen[id] = true; n = n + 1
                    local e = ns.results and ns.results[ns.Key(bag, slot)]
                    local verdict = not e and "no verdict"
                        or e.questUnused and "|cffff6050TOSS - not needed|r"
                        or e.questDone and "|cffff6050TOSS - quests done|r"
                        or e.startsQuest and "keep - starts a quest"
                        or e.questTool and ("keep - in your log: " .. tostring(e.questTool))
                        or e.questNeed and ("keep - objective " .. tostring(e.questNeed.quest))
                        or "keep"
                    local inLog = ns.QuestItemInLog(id)
                    local need = ns.QuestNeed(name)
                    print(format("  %s: %s  |cff999999(list %s, one-time %s, in log %s, objective %s, starts %s)|r",
                        name or ("item " .. id), verdict, mapped and (#mapped .. " quest" .. (#mapped == 1 and "" or "s")) or "no",
                        tostring(ns.QuestItemLeftoverOK and ns.QuestItemLeftoverOK[id] or false), inLog and ("yes: " .. inLog) or "no",
                        need and (need.quest .. " " .. need.have .. "/" .. need.need) or "no", e and e.startsQuest and "yes" or "no"))
                end
            end
        end
    end
    if n == 0 then print("  none") end
end

function ns.QuestNeed(name)
    if not name then return nil end
    if questNeedsAt ~= ns.questLogStamp then
        local ok, t = pcall(ReadQuestNeeds)
        questNeeds, questNeedsAt = ok and t or {}, ns.questLogStamp
    end
    return questNeeds[name]
end
ns.questLogStamp = 0

-- What one of an item is worth to you: AH (after cut) or vendor, whichever is more.
-- Returns nil when we don't know: no AH price and the item isn't loaded yet,
-- or no AH price and no vendor price. Unknown is NOT "worth nothing" - every
-- caller must skip (or say "unknown") instead of counting it as 0.
-- link (optional): the exact item. Gear on WoW: Forever comes in item-level
-- versions whose vendor price differs from the base item's, so a quest reward
-- or a bag item is valued from its own link when there is one.
function ns.ItemValue(itemID, link)
    if not itemID then return nil end
    local m = ns.GetMarket(itemID)
    local ah = (m and m.price) and floor(m.price * (1 - C.ahCut)) or nil
    local name, _, _, _, _, _, _, _, _, _, vendor = GetItemInfo(link or itemID)
    if not name then
        ns.RequestItem(itemID)
        -- The AH price is still a real value. The vendor price only beats it for
        -- items that hardly trade, and it arrives in a moment (ITEM_INFO).
        if ah then return ah, "AH" end
        return nil
    end
    vendor = vendor or 0
    if ah and ah >= vendor then return ah, "AH" end
    if vendor > 0 then return vendor, "vendor" end
    return nil      -- no AH data and the vendor won't buy it: unknown
end

-- ---------------------------------------------------------------------
--  Disenchanting
-- ---------------------------------------------------------------------
-- Classic disenchant rules, used for items missing from the synced tables
-- (e.g. WoW: Forever-only items). Each row: max item level, then
-- materials { itemID, chance %, average count }.
local DE_RULES = {
    -- Green (uncommon) ARMOR: mostly dust. Weapons swap dust/essence chances.
    [2] = {
        { 15, { 10940, 80, 1.5 }, { 10938, 20, 1.5 } },
        { 20, { 10940, 75, 2.5 }, { 10939, 20, 1.5 }, { 10978, 5, 1 } },
        { 25, { 10940, 75, 5 },   { 10998, 15, 1.5 }, { 10978, 10, 1 } },
        { 30, { 11083, 75, 1.5 }, { 11082, 20, 1.5 }, { 11084, 5, 1 } },
        { 35, { 11083, 75, 3.5 }, { 11134, 20, 1.5 }, { 11138, 5, 1 } },
        { 40, { 11137, 75, 1.5 }, { 11135, 20, 1.5 }, { 11139, 5, 1 } },
        { 45, { 11137, 75, 3.5 }, { 11174, 20, 1.5 }, { 11177, 5, 1 } },
        { 50, { 11176, 75, 1.5 }, { 11175, 20, 1.5 }, { 11178, 5, 1 } },
        { 55, { 11176, 75, 3.5 }, { 16202, 20, 1.5 }, { 14343, 5, 1 } },
        { 60, { 16204, 75, 1.5 }, { 16203, 20, 1.5 }, { 14344, 5, 1 } },
        { 99, { 16204, 75, 3.5 }, { 16203, 20, 2.5 }, { 14344, 5, 1 } },
    },
    -- Blue (rare): shards
    [3] = {
        { 25, { 10978, 100, 1 } }, { 30, { 11084, 100, 1 } }, { 35, { 11138, 100, 1 } },
        { 40, { 11139, 100, 1 } }, { 45, { 11177, 100, 1 } }, { 50, { 11178, 100, 1 } },
        { 55, { 14343, 100, 1 } }, { 99, { 14344, 99.5, 1 }, { 20725, 0.5, 1 } },
    },
    -- Purple (epic): several shards, Nexus Crystals at high level
    [4] = {
        { 45, { 11177, 100, 3 } }, { 50, { 11178, 100, 3 } }, { 55, { 14343, 100, 3 } },
        { 60, { 20725, 100, 1 } }, { 99, { 20725, 100, 1.5 } },
    },
}
local function SkillForLevel(itemLevel)
    local steps = { { 20, 1 }, { 25, 25 }, { 30, 50 }, { 35, 75 }, { 40, 100 }, { 45, 125 },
                    { 50, 150 }, { 55, 175 }, { 60, 200 }, { 65, 225 } }
    for _, s in ipairs(steps) do if itemLevel <= s[1] then return s[2] end end
    return 250
end

local function RuleMaterials(itemID)
    local _, _, quality, itemLevel, _, _, _, _, _, _, _, classID = GetItemInfo(itemID)
    if not (quality and itemLevel) or (classID ~= 2 and classID ~= 4) then return nil end
    local rules = DE_RULES[quality]
    if not rules then return nil end
    for _, row in ipairs(rules) do
        if itemLevel <= row[1] then
            local mats = {}
            for i = 2, #row do mats[#mats + 1] = { row[i][1], row[i][2], row[i][3] } end
            if quality == 2 and classID == 2 and #mats >= 2 then
                mats[1][2], mats[2][2] = mats[2][2], mats[1][2]   -- weapons: essence is the likely one
            end
            return mats, SkillForLevel(itemLevel)
        end
    end
end

-- Expected value of disenchanting ONE item (materials at AH prices).
-- Returns value (copper), required Enchanting skill, materials list
-- materials = { { matItemID, chancePercent, averageCount }, ... }
function ns.DisenchantValue(itemID)
    local d = ns.MarketData().disenchant
    local entry = d and d.items and d.items[itemID]
    local mats = entry and d.groups and d.groups[entry[1]]
    if not mats then
        local skill
        mats, skill = RuleMaterials(itemID)        -- not in the tables: use the Classic rules
        if not mats then return nil end
        entry = { 0, skill }
    end
    -- One material without a price makes the total unknown (nil), not smaller:
    -- a missing price is not "worth 0". The skill and materials are still
    -- returned so tooltips can list what it gives.
    local total = 0
    for _, m in ipairs(mats) do
        local unit = ns.ItemValue(m[1])
        if not unit then return nil, entry[2], mats end
        total = total + (m[2] / 100) * m[3] * unit
    end
    return floor(total), entry[2], mats
end

-- What disenchanting ONE item gives, material by material (best value first):
-- { { itemID, chance %, avgCount, unitValue (AH after cut, or vendor), expected value }, ... }
function ns.DisenchantBreakdown(itemID)
    local _, _, mats = ns.DisenchantValue(itemID)
    if not mats then return nil end
    local out = {}
    for _, m in ipairs(mats) do
        local unit = ns.ItemValue(m[1])     -- nil = no price known (shown as "no price")
        out[#out + 1] = { itemID = m[1], chance = m[2], avg = m[3], unit = unit,
                          value = unit and (m[2] / 100) * m[3] * unit }
    end
    -- priced materials first (best value first), then the unpriced ones by chance
    table.sort(out, function(a, b)
        if (a.value ~= nil) ~= (b.value ~= nil) then return a.value ~= nil end
        if a.value and a.value ~= b.value then return a.value > b.value end
        return a.chance > b.chance
    end)
    return out
end

-- Your Enchanting skill: a number, 0 if you don't have Enchanting,
-- or nil if this client doesn't tell us.
-- Your skill in a profession (skillLine: 333 Enchanting, 186 Mining,
-- 182 Herbalism, 393 Skinning). 0 = you don't have it, nil = unknown.
function ns.GetProfessionSkill(skillLine, englishName)
    if GetProfessions and GetProfessionInfo then
        local p1, p2 = GetProfessions()
        for _, idx in pairs({ p1, p2 }) do
            local _, _, rank, _, _, _, line = GetProfessionInfo(idx)
            if line == skillLine then return rank end
        end
        return 0
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, _, _, rank = GetSkillLineInfo(i)
            if name == englishName then return rank end
        end
        return 0
    end
    return nil
end

-- Show FLAG's full tooltip details? Always when chosen, otherwise only while Shift is held
function ns.TooltipFull()
    return (ns.db and ns.db.tooltipFull) or (IsShiftKeyDown and IsShiftKeyDown()) or false
end

-- Is this a "random suffix" item ("Darkmist Wizard Hat of the Owl")? The link
-- carries a suffix number, or its name differs from the plain item's name.
function ns.IsRandomSuffix(link, itemID)
    if type(link) ~= "string" then return false end
    local suffix = link:match("item:%-?%d+:%-?%d*:%-?%d*:%-?%d*:%-?%d*:%-?%d*:(%-?%d+)")
    if suffix and tonumber(suffix) and tonumber(suffix) ~= 0 then return true end
    local linkName = link:match("%[(.-)%]")
    local baseName = itemID and (GetItemInfo(itemID))
    return linkName ~= nil and baseName ~= nil and linkName ~= baseName
end

function ns.GetEnchantingSkill() return ns.GetProfessionSkill(333, "Enchanting") end

-- A recipe item: "known", "learn" (yours, skill high enough), "later" (yours,
-- skill too low), "notmine" (not your profession), or nil (can't tell).
-- Second to fourth values: the profession, skill needed, your skill.
local KNOWN_TEXT = ITEM_SPELL_KNOWN or "Already known"
function ns.RecipeStatus(link)
    if not (link and ns.TooltipLines and ns.GetMyProfessions) then return nil end
    local ok, lines = pcall(ns.TooltipLines, link)
    if not ok or type(lines) ~= "table" or #lines == 0 then return nil end
    local prof, need
    for _, raw in ipairs(lines) do
        local line = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if line == KNOWN_TEXT then return "known" end
        local p, n = line:match("^Requires (.+) %((%d+)%)$")
        if p and not prof then prof, need = p, tonumber(n) end
    end
    if not prof then return nil end
    local mine = ns.GetMyProfessions()
    if type(mine) ~= "table" or next(mine) == nil then return nil end    -- professions not readable yet: can't tell
    local my = mine[prof]
    if not my then
        -- only the main crafts can be called "not yours"; Cooking and First Aid
        -- aren't always listed by the game, and gathering skills aren't tracked
        local crafts = { Alchemy = 1, Blacksmithing = 1, Enchanting = 1, Engineering = 1, Leatherworking = 1, Tailoring = 1 }
        if crafts[prof] then return "notmine", prof, need, 0 end
        return nil
    end
    if (my.rank or 0) >= need then return "learn", prof, need, my.rank end   -- zero-ok: unknown rank reads as too low
    return "later", prof, need, my.rank or 0                                  -- zero-ok: shown as "you have 0"
end

-- A class book ("Book: Gift of the Wild", "Classes: Druid"): "known", "learn"
-- (your class, level high enough), "later" (your class, level too low),
-- "notmine" (another class), or nil (not a class book / can't tell).
-- Second value: the level needed (nil = not listed).
local CLASSES_PATTERN = "^" .. (ITEM_CLASSES_ALLOWED or "Classes: %s"):gsub("%%s", "(.+)") .. "$"
local LEVEL_PATTERN = "^" .. (ITEM_MIN_LEVEL or "Requires Level %d"):gsub("%%d", "(%%d+)") .. "$"
function ns.ClassBookStatus(link)
    if not (link and ns.TooltipLines) then return nil end
    local ok, lines = pcall(ns.TooltipLines, link)
    if not ok or type(lines) ~= "table" or #lines == 0 then return nil end
    local classes, need, known
    for _, raw in ipairs(lines) do
        local line = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if line == KNOWN_TEXT then known = true end
        classes = classes or line:match(CLASSES_PATTERN)
        need = need or tonumber(line:match(LEVEL_PATTERN) or "")
    end
    if not classes then return nil end
    local myName = UnitClass("player")
    if not myName then return nil end
    local mine = false
    for c in classes:gmatch("[^,]+") do
        if c:match("^%s*(.-)%s*$") == myName then mine = true end
    end
    if not mine then return "notmine", need end
    if known then return "known", need end
    local level = UnitLevel("player")
    if not level or level <= 0 then return nil end
    if need and level < need then return "later", need end
    return "learn", need
end

function ns.CanDisenchant(skillNeeded)
    local mine = ns.GetEnchantingSkill()
    if mine == nil then return nil end
    return mine >= (skillNeeded or 1)
end

function ns.GetCut()
    return ns.neutralAH and C.neutralAHCut or C.ahCut
end

-- Price adjustments in %: smart (from sales speed) and manual (from the
-- price buttons in the Post Queue, remembered per item for this session).
-- Pricing mode for one item: its own button choice, else the "All items" switch
function ns.ItemPriceMode(itemID)
    local own = ns.session.priceMode[itemID]
    if own then return own ~= "smart" and own or nil end
    local all = ns.db and ns.db.priceMode
    if all == "match" or all == "undercut" or all == "sure" then return all end
end

function ns.GetPriceAdjust(itemID, velocity)
    -- Match / Undercut: exact market price, no smart %. Your own -5%/+5% clicks still apply.
    if ns.ItemPriceMode(itemID) then return 0, ns.session.priceAdj[itemID] or 0 end
    local smart = 0
    if ns.db and ns.db.smartPricing and velocity then
        smart = C.smartPricing[velocity] or 0
    end
    return smart, ns.session.priceAdj[itemID] or 0
end

-- Called by the price buttons: change the next item's price by delta %.
function ns.AdjustNextPrice(delta)
    local e = ns.lists.post[1]
    if not e then return end
    local limit = C.maxManualAdjust
    local v = (ns.session.priceAdj[e.itemID] or 0) + delta
    ns.session.priceAdj[e.itemID] = math.max(-limit, math.min(limit, v))
    ns.Scan()
end

-- "Sure sell": the highest price that should still sell before the auction ends.
--   safe sales  = sells per day x auction hours / 24 x safety (0.5)
--   for each price step (high to low): units listed cheaper + your stack
--   take the highest step that fits inside the safe sales; else undercut by 1c.
function ns.SureSellPrice(itemID, count, cheapest)
    local m = ns.GetMarket(itemID)
    local undercut = max(1, (cheapest or 1) - 1)
    -- Gear has no hourly price ladder, but at the AH the live listings work
    -- just as well - so only sales data is required here.
    if not (m and m.sold and m.price and m.price > 0) then
        return undercut, "no sales data - 1c under cheapest"
    end
    local hours = ({ 12, 24, 48 })[ns.db and ns.db.duration or 2] or 24
    local live = ns.livePrices and ns.livePrices[itemID]
    local listed = (live and live.listed) or ((m.qty or 0) > 0 and m.qty) or nil   -- nil = not known
    local safe = m.sold * hours / 24 * C.sureSellSafety
    if listed then safe = math.min(safe, listed * C.sureSellListedCap) end
    -- Others keep posting: expect some new, cheaper auctions to jump ahead of
    -- yours while it is up (measured by the sync: new units/day and how many
    -- of them are at or below market).
    local newcomers = 0
    if m.added and m.added > 0 then
        newcomers = floor(m.added * hours / 24 * (m.addedLow or 0.5) * (C.sureSellNewcomerShare or 0.5) + 0.5)
    end
    local function NewText() return newcomers > 0 and format(", ~%d new undercutters expected", newcomers) or "" end

    -- At the AH with a live check: use the REAL listings right now, not the
    -- hourly snapshot. Pick the highest price level where the units listed
    -- cheaper than you (plus yours) still fit in the safe daily sales.
    local lp = ns.livePrices and ns.GetLivePrice(itemID) and ns.livePrices[itemID]
    if lp and lp.ladder and #lp.ladder > 0 then
        local maxPrice = floor((cheapest or lp.price) * C.sureSellSteps[#C.sureSellSteps])
        local below, best, bestAhead = 0, nil, nil
        for _, step in ipairs(lp.ladder) do
            local price, qty = step[1], step[2]
            if price > maxPrice then break end
            if below + newcomers + (count or 1) > safe then break end
            if price - 1 > undercut then best, bestAhead = price - 1, below + (count or 1) end
            below = below + qty
        end
        if best then
            return best, format("live: %d listed cheaper%s, ~%d safe sales", bestAhead - (count or 1), NewText(), floor(safe))
        end
        return undercut, format("live: 1c under cheapest (~%d safe sales%s)", floor(safe), NewText())
    end

    if not m.ladder then
        return undercut, "gear: open the AH for a live check - 1c under cheapest"
    end
    local steps = C.sureSellSteps
    for i = #steps, 1, -1 do
        local ahead = (m.ladder[i] or 0) + newcomers + (count or 1)
        if ahead <= safe then
            local price = max(1, floor(m.price * steps[i]) - 1)   -- just under that price level
            -- if that would put you under the cheapest anyway, ask 1c under the cheapest
            if price <= undercut then
                return undercut, format("1c under cheapest - you'd be first (~%d safe sales)", floor(safe))
            end
            local pct = floor((steps[i] - 1) * 100 + 0.5)
            return price, format("%s (%d ahead of ~%d safe sales)", pct > 0 and ("+" .. pct .. "%") or "market",
                ahead, floor(safe))
        end
    end
    return undercut, format("busy market - 1c under cheapest (~%d safe sales)", floor(safe))
end

-- "match" = same as the cheapest listing, "undercut" = 1 copper cheaper
function ns.SetNextPriceMode(mode)
    local e = ns.lists.post[1]
    if not e then return end
    ns.session.priceMode[e.itemID] = mode
    ns.session.priceAdj[e.itemID] = nil
    ns.Scan()
end

function ns.ResetNextPrice()
    local e = ns.lists.post[1]
    if not e then return end
    ns.session.priceMode[e.itemID] = nil
    ns.session.priceAdj[e.itemID] = nil
    ns.Scan()
end

-- Deposit: exact value from the game while the AH is open, else estimate.
function ns.EstimateDeposit(itemID, count, vendorUnit, bag, slot, isCommodity)
    local duration = ns.db and ns.db.duration or 2
    if ns.atAH and C_AuctionHouse and bag and slot then
        local ok, value = pcall(function()
            if isCommodity and C_AuctionHouse.CalculateCommodityDeposit then
                return C_AuctionHouse.CalculateCommodityDeposit(itemID, duration, count)
            elseif C_AuctionHouse.CalculateItemDeposit and ItemLocation then
                local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
                return C_AuctionHouse.CalculateItemDeposit(loc, duration, count)
            end
        end)
        if ok and value then return value end
    end
    -- Away from the AH the deposit comes from the vendor price. No vendor price
    -- (0 or not loaded) = we can't estimate it: unknown (nil), not "free".
    if not vendorUnit or vendorUnit <= 0 then return nil end
    local mult = C.durationMultiplier[duration] or 1
    local rate = ns.neutralAH and C.depositRate * 5 or C.depositRate -- neutral AH deposits are much higher
    return floor(vendorUnit * count * rate * mult)
end

-- ---------------------------------------------------------------------
--  THE PRICING ENGINE
--  Returns a table describing one stack, or nil if we should ignore it.
--  opts = { count, link, quality, isBound, inBank, bag, slot }
-- ---------------------------------------------------------------------
-- Is this a PvP reward? Rank-set names (Blood Guard's, Knight-Lieutenant's,
-- Warlord's...), battleground reputation gear (Warsong, Arathi Basin,
-- Alterac Valley) and the item's own "Requires <PvP rank / faction>" line.
local PVP_PREFIX = { "Private's", "Scout's", "Grunt's", "Corporal's", "Sergeant's", "Senior Sergeant's", "Master Sergeant's",
    "First Sergeant's", "Sergeant Major's", "Stone Guard's", "Knight's", "Blood Guard's", "Knight-Lieutenant's", "Legionnaire's",
    "Knight-Captain's", "Centurion's", "Knight-Champion's", "Champion's", "Lieutenant Commander's", "Lieutenant General's",
    "Commander's", "General's", "Marshal's", "Warlord's", "Field Marshal's", "High Warlord's", "Grand Marshal's" }
local PVP_WORDS = { "Insignia of the", "Medallion of the", "Sentinel's", "Outrider's", "Defiler's", "Highlander's", "Arathor",
    "Frostwolf", "Stormpike", "Warsong", "Silverwing", "Battle Standard", "of the Horde", "of the Alliance" }
local PVP_REQUIRES = { "Silverwing Sentinels", "Warsong Outriders", "League of Arathor", "The Defilers", "Frostwolf Clan",
    "Stormpike Guard", "Private", "Scout", "Corporal", "Grunt", "Sergeant", "Stone Guard", "Knight", "Blood Guard", "Legionnaire",
    "Centurion", "Champion", "Lieutenant Commander", "Lieutenant General", "Commander", "General", "Marshal", "Warlord" }
local pvpCache = {}
function ns.IsPvPItem(itemID, name)
    if not itemID then return false end
    if pvpCache[itemID] ~= nil then return pvpCache[itemID] end
    local found = false
    if type(name) == "string" then
        for _, p in ipairs(PVP_PREFIX) do if name:sub(1, #p) == p then found = true; break end end
        if not found then for _, w in ipairs(PVP_WORDS) do if name:find(w, 1, true) then found = true; break end end end
    end
    if not found and C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, line in ipairs(data.lines) do
                local t = line.leftText
                if type(t) == "string" and not ns.IsSecret(t) then
                    local req = t:match("^Requires (.+)$")
                    if req then
                        for _, r in ipairs(PVP_REQUIRES) do
                            if req:sub(1, #r) == r then found = true; break end   -- "Knight-Lieutenant", "Warsong Outriders - Honored"
                        end
                    end
                end
                if found then break end
            end
        end
    end
    pvpCache[itemID] = found
    return found
end

function ns.EvaluateItem(itemID, opts)
    opts = opts or {}
    if not itemID then return nil end
    -- Soulbound items can't go on the AH, but can be disenchanted (never suggested for the vendor).

    local name, link, q, _, _, _, _, maxStack, _, icon, sellPrice = GetItemInfo(opts.link or itemID)
    if not name then ns.needsItemInfo = true; return nil end

    -- An item that BEGINS a quest you haven't started: checked before anything
    -- else, because such items usually can't be sold or auctioned at all (and
    -- would be skipped below). Kept, marked START, never sold or tossed.
    local qs = ns.QuestStartOf(opts.bag, opts.slot)
    if qs then
        return {
            itemID = itemID, name = name, link = opts.link or link, icon = icon, quality = opts.quality or q or 1,
            count = opts.count or 1, bag = opts.bag, slot = opts.slot, inBank = opts.inBank, bound = opts.isBound,
            vendorUnit = sellPrice or 0, vendorTotal = (sellPrice or 0) * (opts.count or 1),
            startsQuest = qs, reason = "Begins a quest - right-click it to start the quest",
        }
    end
    -- No vendor price (e.g. enchanting dusts/essences): still worth checking
    -- the AH. Only skip it if the AH has no price either (quest items etc.).
    -- Items bound to a quest can't be sold anywhere: ignore them.
    -- (Some "Quest" type items ARE tradeable, e.g. the Green Hills of
    -- Stranglethorn pages, so only the quest binding counts.)
    local classID, subClassID, bindType = select(12, GetItemInfo(itemID))
    -- a quest item whose quests are all finished: safe to destroy (DONE marker)
    if classID == 12 then
        local done = ns.QuestItemDone(itemID)
        if done then
            local names = table.concat(done, ", ", 1, math.min(#done, 2)) .. (#done > 2 and format(" and %d more", #done - 2) or "")
            return {
                itemID = itemID, name = name, link = opts.link or link, icon = icon, quality = opts.quality or q or 1,
                count = opts.count or 1, bag = opts.bag, slot = opts.slot, inBank = opts.inBank, bound = opts.isBound,
                vendorUnit = sellPrice or 0, vendorTotal = (sellPrice or 0) * (opts.count or 1),
                questDone = done,
                reason = format("Quest done (%s) - no quest needs it, safe to destroy", names),
            }
        end
        -- left over from a quest you dropped or never did: same "toss it" marker,
        -- unless a quest you're on still counts it ("2/10") or uses it
        local unused = not ns.QuestNeed(name) and ns.QuestItemUnused(itemID)
        if unused then
            local names = table.concat(unused, ", ", 1, math.min(#unused, 2)) .. (#unused > 2 and format(" and %d more", #unused - 2) or "")
            return {
                itemID = itemID, name = name, link = opts.link or link, icon = icon, quality = opts.quality or q or 1,
                count = opts.count or 1, bag = opts.bag, slot = opts.slot, inBank = opts.inBank, bound = opts.isBound,
                vendorUnit = sellPrice or 0, vendorTotal = (sellPrice or 0) * (opts.count or 1),
                questDone = unused, questUnused = true,
                reason = format("Not needed - no quest in your log uses it (it was for %s). Only keep it if you'll take that quest again; otherwise safe to destroy", names),
            }
        end
    end
    if bindType == 4 then return nil end

    sellPrice = sellPrice or 0
    if sellPrice <= 0 and not ((ns.GetLivePrice and ns.GetLivePrice(itemID)) or (ns.GetMarket(itemID) or {}).price) then
        return nil
    end

    local count   = opts.count or 1
    local quality = opts.quality or q or 1
    local e = {
        itemID      = itemID,
        bound       = opts.isBound,
        name        = name,
        link        = opts.link or link,
        icon        = icon,
        quality     = quality,
        count       = count,
        bag         = opts.bag,
        slot        = opts.slot,
        inBank      = opts.inBank,
        isCommodity = (maxStack or 1) > 1,
        vendorUnit  = sellPrice,
        vendorTotal = sellPrice * count,
    }

    local m = ns.GetMarket(itemID)
    -- A live price (checked at the AH a moment ago, LivePrices.lua) beats the synced one.
    local live = ns.GetLivePrice and ns.GetLivePrice(itemID)
    local ownPrice = false
    -- Checked live and nobody else sells it, but you already have it up: the
    -- hourly price is older than what you can see, so price like your own
    -- auction instead of undercutting yourself with it.
    if not live and ns.LiveNobodyElse and ns.LiveNobodyElse(itemID) then
        for _, a in ipairs(ns.ownedActive or {}) do
            if a.itemID == itemID and a.price and a.price > 0 and (not live or a.price < live) then live = a.price end
        end
        if live then ownPrice = true end
    end
    local base = live or (m and m.price)
    if base and base > 0 and not opts.isBound then
        e.marketUnit = base
        e.live       = live ~= nil
        e.ownPrice   = ownPrice   -- priced like your own auction: never undercut it
        e.trendPct   = m and m.trend or 0
        e.velocity   = m and m.velocity
        -- The price we will actually post at (smart + manual adjustments).
        e.smartAdj, e.manualAdj = ns.GetPriceAdjust(itemID, e.velocity)
        e.ahUnit = floor(base * (1 + e.smartAdj / 100) * (1 + e.manualAdj / 100))
        e.priceMode = ns.ItemPriceMode(itemID)
        if e.priceMode == "undercut" then e.ahUnit = max(1, base - 1) end   -- 1 copper below
        if e.priceMode == "sure" then e.ahUnit, e.sureNote = ns.SureSellPrice(itemID, count, base) end
        local gross  = e.ahUnit * count
        e.ahCut      = floor(gross * ns.GetCut())
        e.deposit    = ns.EstimateDeposit(itemID, count, sellPrice, opts.bag, opts.slot, e.isCommodity)
        -- Deposit comes back when the item sells, so only subtract it if
        -- Config.includeDeposit is on.
        e.netAH      = gross - e.ahCut - (C.includeDeposit and e.deposit or 0)
        e.profitPct  = e.vendorTotal > 0 and (e.netAH - e.vendorTotal) / e.vendorTotal * 100 or nil
        e.extraGold  = e.netAH - e.vendorTotal
    end

    local db = ns.db or C.defaults
    local needed = e.vendorTotal * (1 + db.minProfitPct / 100)

    -- Gear with a random suffix ("of the Owl", "of the Eagle"): the AH data puts
    -- every version of the item together, so its price trend mixes them all and
    -- doesn't say much about YOUR version - no "Price rising" advice for it.
    e.mixedTrend = ns.IsRandomSuffix(e.link, itemID)

    if quality == 0 then
        e.bucket, e.reason = ns.BUCKET.VENDOR, "Gray junk"
    elseif not e.netAH then
        e.bucket, e.reason = nil, "No AH data" -- unknown: never auto-vendor it
    elseif e.netAH >= needed then
        if e.trendPct >= C.trendHotPct and not e.mixedTrend then
            e.bucket, e.reason = ns.BUCKET.HOLD_TREND, "Price rising"
        else
            e.bucket, e.reason = ns.BUCKET.POST_AH, "Beats vendor"
        end
    else
        e.bucket = ns.BUCKET.VENDOR
        -- say exactly how close it is (e.g. +19.7% when you need +20%)
        e.reason = e.profitPct and format("AH only %+.1f%% vs vendor - you need +%d%% (Settings)", e.profitPct, db.minProfitPct)
            or format("AH only %s vs vendor", ns.Pct(e.profitPct, true))
    end

    -- The AH refused this item before (e.g. quest-bound writs): never suggest posting it
    if db.notAuctionable and db.notAuctionable[itemID]
        and (e.bucket == ns.BUCKET.POST_AH or e.bucket == ns.BUCKET.HOLD_TREND) then
        e.refused = true
        if e.vendorTotal > 0 then e.bucket, e.reason = ns.BUCKET.VENDOR, "Can't be auctioned (the AH refused it)"
        else e.bucket, e.reason = nil, "Can't be auctioned (the AH refused it)" end
    end

    -- Too cheap to bother? (e.g. lore books people dump at 1s)
    if (e.bucket == ns.BUCKET.POST_AH or e.bucket == ns.BUCKET.HOLD_TREND) and e.netAH < (db.minPostValue or 0) then
        local reason = "AH value under " .. ns.Money(db.minPostValue, true) .. " - not worth posting"
        if e.vendorTotal > 0 then e.bucket, e.reason = ns.BUCKET.VENDOR, reason
        else e.bucket, e.reason = nil, reason end
    end

    -- Worth posting? If the item rarely sells, the deposit you lose on
    -- expired auctions can eat the small extra profit -> vendor it instead.
    if e.bucket == ns.BUCKET.POST_AH or e.bucket == ns.BUCKET.HOLD_TREND then
        local chance, gain = ns.SellChance(e)
        e.sellChance, e.expectedGain = chance, gain
        if chance and db.useSellChance and gain <= 0 then
            e.bucket = ns.BUCKET.VENDOR
            e.reason = format("Rarely sells (%d%% chance%s) - expected loss", floor(chance * 100 + 0.5),
                e.ownResults and format("; you sold %d of %d", e.ownSold, e.ownResults) or "")
        end
    end

    -- Soulbound items can't be auctioned. They are only listed (vendor or
    -- disenchant) when "Include soulbound items" is ticked in the Vendor & DE tab.
    -- Only soulbound ARMOR and WEAPONS can be listed. Tools (enchanting rods,
    -- fishing poles, keys...) are always kept.
    e.isGear = (classID == 4) or (classID == 2 and subClassID ~= 20)   -- 20 = fishing pole
    -- soulbound trinkets (the PvP trinket, quest and raid trinkets) are worth
    -- their use effect, not their stats or vendor price: always kept
    local equipLoc = select(9, GetItemInfo(itemID))
    if equipLoc == "INVTYPE_TRINKET" then e.isGear = false end
    -- PvP gear (honor rank sets, battleground reputation rewards) is kept too:
    -- it took honor or marks to get, and a vendor pays next to nothing for it
    local pvp = e.isGear and ns.IsPvPItem(itemID, name)
    if pvp then e.isGear = false end
    if opts.isBound and quality ~= 0 then
        if db.includeSoulbound and e.isGear then
            e.bucket, e.reason = ns.BUCKET.VENDOR, "Soulbound - vendor pays most"
        else
            e.bucket, e.reason = nil, e.isGear and "Soulbound" or (pvp and "PvP item - kept" or equipLoc == "INVTYPE_TRINKET" and "Soulbound trinket - kept" or "Soulbound tool - kept")
        end
    end

    -- Disenchant: green/blue/epic gear whose materials beat both AH and vendor
    if quality >= 2 and quality <= 4 then
        local de, skill = ns.DisenchantValue(itemID)
        if de and de > 0 then
            e.deValue, e.deSkill = de * count, skill
            e.canDE = ns.CanDisenchant(skill)   -- true / false / nil (unknown)
            -- Compare with the best other option. An unbound item with no AH price
            -- could be worth far more on the AH (a BoE blue), so we don't know if
            -- disenchanting wins: no suggestion. Soulbound items can't be
            -- auctioned, so for them it is disenchant vs vendor.
            local best = e.netAH and max(e.netAH, e.vendorTotal) or e.vendorTotal
            local known = opts.isBound or e.netAH ~= nil
            local worthIt = known and e.deValue >= needed and e.deValue > best * 1.1
            e.deWorthIt = worthIt
            if db.suggestDisenchant and e.canDE ~= false and worthIt and (not opts.isBound or (db.includeSoulbound and e.isGear)) then
                e.bucket = ns.BUCKET.DISENCHANT
                e.reason = format("Mats ~%s (best other: %s)", ns.Money(e.deValue, true), ns.Money(best, true))
            end
        end
    end

    -- Profession tools (Config.protectedItems + all fishing poles): never list them
    if C.protectedItems[itemID] or (classID == 2 and subClassID == 20) then
        e.bucket, e.reason, e.tool = nil, "Profession tool - always kept", true
    end

    -- Your class's spell reagent (Rebirth seeds, Ankhs, candles...): always kept
    local myReagents = C.classReagents and C.classReagents[select(2, UnitClass("player"))]
    if myReagents and myReagents[itemID] then
        e.bucket, e.reason, e.reagent = nil, "Reagent for " .. myReagents[itemID] .. " - always kept", true
    end
    -- your class's other supplies: a Hunter's arrows and bullets, a Rogue's poisons
    local myClass = select(2, UnitClass("player"))
    if (myClass == "HUNTER" and classID == 6)
        or (myClass == "ROGUE" and type(name) == "string" and name:find("Poison", 1, true)) then
        e.bucket, e.reason, e.reagent = nil, (myClass == "HUNTER" and "Your ammo" or "Your poison") .. " - always kept", true
    end

    -- what the market says, kept for the marker even when the item is held back below
    e.marketBucket = e.bucket

    -- Recipes, plans, patterns, formulas: learn it (your profession, skill high
    -- enough), keep it (your profession, skill not there yet), or sell it
    -- (already known, or not your profession - soulbound ones go to a vendor).
    if classID == 9 and ns.RecipeStatus then
        local st, prof, need, have = ns.RecipeStatus(e.link)
        if st == "learn" then
            e.bucket, e.learn = nil, "now"
            e.reason = format("Learn it: %s %d needed, you have %d - right-click to learn", prof, need, have)
        elseif st == "later" then
            e.bucket, e.learn = nil, "later"
            e.reason = format("Learn it later: %s %d needed, you have %d - kept", prof, need, have)
        elseif (st == "known" or st == "notmine") and opts.isBound then
            if sellPrice > 0 then
                e.bucket = ns.BUCKET.VENDOR
                e.reason = st == "known" and "Already known - soulbound, so sell it to a vendor" or ("Not your profession (" .. tostring(prof) .. ") - soulbound, so sell it to a vendor")
            end
        elseif st == "known" and not e.bucket then
            e.reason = "Already known - sell it"
        end
        -- class books (spells for your class): learn it, or keep it until your level is there
        if not st and ns.ClassBookStatus then
            local cs, lvl = ns.ClassBookStatus(e.link)
            if cs == "learn" then
                e.bucket, e.learn = nil, "now"
                e.reason = "Your class's spell book - right-click to learn"
            elseif cs == "later" then
                e.bucket, e.learn = nil, "later"
                e.reason = format("Your class's spell book - learn it at level %d, kept", lvl)
            elseif cs == "known" and opts.isBound and sellPrice > 0 then
                e.bucket, e.reason = ns.BUCKET.VENDOR, "Spell already known - soulbound, so sell it to a vendor"
            elseif cs == "known" and not e.bucket then
                e.reason = "Spell already known - sell it"
            end
        end
    end

    -- You chose to keep this item (right-click it in Post to AH or Vendor & DE):
    -- never on any sell list - AH, vendor or disenchant
    if db.keep and db.keep[itemID] then
        e.bucket, e.reason, e.kept = nil, "You chose to keep this (FLAG Keep button on your bags to undo)", true
    end
    -- gear your second spec wears (picked in Talent Compass > Second spec): kept
    -- (unless you released it with the FLAG Keep button: db.unkeep)
    if not e.kept and e.isGear and ns.SecondSpecKeep and not (db.unkeep and db.unkeep[itemID]) then
        local spec = ns.SecondSpecKeep(e.link)
        if spec then
            e.bucket, e.reason, e.kept = nil, "Gear for your second spec (" .. spec .. ") - kept (FLAG Keep button on your bags to release it)", true
        end
    end

    -- A quest in your log uses it (a tool like Draco-Incarcinatrix 900, an
    -- item you hand in): kept, however well it sells
    local tool = classID == 12 and ns.QuestItemInLog(itemID)
    if tool then
        e.bucket, e.questTool = nil, tool
        e.reason = format("For %s (in your quest log) - kept", tool)
    end

    -- An active quest still needs it ("2/10"): kept until the quest is done,
    -- however well it sells
    local q = ns.QuestNeed(name)
    if q then
        e.bucket, e.questNeed = nil, q
        e.reason = q.done and format("For %s (%d/%d) - kept until you hand the quest in", q.quest, q.have, q.need)
            or format("Needed for %s (%d/%d) - kept until the quest is done", q.quest, q.have, q.need)
    end

    -- An upgrade for you is never put on the vendor/AH/disenchant lists
    if not opts.inBank and (classID == 2 or classID == 4) and ns.IsUpgrade then
        local ok, up, u, pending = pcall(ns.IsUpgrade, opts.link or link)
        if ok and up then
            e.bucket, e.upgrade = ns.BUCKET.UPGRADE, u
            e.reason = format("Upgrade +%d%% for you - kept", math.floor(u.pct + 0.5))
        elseif ok and pending then
            -- can't tell yet (this item or what you wear isn't loaded): never put a
            -- possible upgrade on a sell list; the scan runs again when data arrives
            ns.needsItemInfo = true
            e.bucket, e.reason, e.upgradePending = nil, "Checking if it's an upgrade (loading)", true
        end
    end

    -- Bank item whose price is spiking: take it out and sell. Only for items that
    -- are worth posting anyway - never cheap stacks ("AH value under 2s"), and never
    -- quest, kept, reagent, tool or upgrade items (their bucket is nil or UPGRADE).
    if opts.inBank and e.trendPct and e.trendPct >= C.bankAlertPct and not e.mixedTrend
        and (e.bucket == ns.BUCKET.POST_AH or e.bucket == ns.BUCKET.HOLD_TREND) then
        e.bucket, e.reason = ns.BUCKET.BANK_ALERT, format("Price up %d%% in 24h - withdraw & sell", floor(e.trendPct + 0.5))
    end
    return e
end

-- ---------------------------------------------------------------------
--  Scanner
-- ---------------------------------------------------------------------
local function Key(bag, slot) return bag .. ":" .. slot end
ns.Key = Key

-- Each real item has a unique ID (GUID). The bank can be reachable through two
-- bag numbers (old bank bags + new bank tabs), so we skip items already seen.
local function ItemGUID(bag, slot)
    if not (C_Item and C_Item.GetItemGUID and ItemLocation) then return nil end
    local ok, guid = pcall(function() return C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, slot)) end)
    return ok and guid or nil
end

-- Your purchased character bank tabs (newer clients), or {}
function ns.BankTabIDs()
    if not (C_Bank and C_Bank.FetchPurchasedBankTabIDs and Enum and Enum.BankType) then return {} end
    local ok, tabs = pcall(C_Bank.FetchPurchasedBankTabIDs, Enum.BankType.Character)
    return ok and type(tabs) == "table" and tabs or {}
end

-- How many slots a bag or bank part has. Some clients report 0 for bank tabs
-- through the usual call; then the size comes from the game's own bank window
-- (learned while it's open), and every slot that holds an item is counted.
local TAB_MAX = 98
function ns.ContainerSize(bag)
    local ok, n = pcall(GetNumSlots, bag)
    n = ok and n or 0   -- zero-ok: no such container
    if n > 0 then return n end
    local isTab = false
    for _, id in ipairs(ns.BankTabIDs()) do if id == bag then isTab = true end end
    if not isTab or not ns.atBank then return 0 end   -- zero-ok: not a bank tab, or away from the bank
    local learned = ns.db and ns.db.bankTabSize and (ns.db.bankTabSize[bag] or ns.db.bankTabSize.any) or 0   -- zero-ok: not learned yet
    local highest = 0
    for slot = 1, TAB_MAX do if ns.GetSlotInfo(bag, slot) then highest = slot end end
    return math.max(learned, highest)
end

-- While the bank is open: learn each tab's size from the game's own bank buttons
function ns.LearnBankTabSizes()
    if not (ns.db and (BankFrame or BankPanel)) then return end
    ns.db.bankTabSize = ns.db.bankTabSize or {}
    local found = {}
    local function Walk(f, depth)
        if depth > 8 or type(f) ~= "table" or not f.GetChildren then return end
        for _, child in ipairs({ f:GetChildren() }) do
            if child.GetBankTabID and child.GetContainerSlotID then
                local okT, tab = pcall(child.GetBankTabID, child)
                local okS, slot = pcall(child.GetContainerSlotID, child)
                if okT and okS and type(tab) == "number" and type(slot) == "number" then
                    found[tab] = math.max(found[tab] or 0, slot)
                end
            else
                Walk(child, depth + 1)
            end
        end
    end
    if BankFrame then Walk(BankFrame, 0) end
    if BankPanel then Walk(BankPanel, 0) end                       -- newer clients: the tab panel is its own frame
    if BankFrame and type(rawget(BankFrame, "BankPanel")) == "table" then Walk(BankFrame.BankPanel, 0) end
    for tab, size in pairs(found) do
        ns.db.bankTabSize[tab] = size
        ns.db.bankTabSize.any = math.max(ns.db.bankTabSize.any or 0, size)
    end
end

local function ScanBag(bag, inBank, out, seen)
    local numSlots = ns.ContainerSize(bag)
    for slot = 1, numSlots do
        local info = ns.GetSlotInfo(bag, slot)
        local guid = seen and info and info.itemID and ItemGUID(bag, slot)
        if guid and seen[guid] then info = nil elseif guid then seen[guid] = true end
        if info and info.itemID then
            local e = ns.EvaluateItem(info.itemID, {
                count = info.stackCount, link = info.hyperlink, quality = info.quality,
                isBound = info.isBound, inBank = inBank, bag = bag, slot = slot,
            })
            if e then
                e.locked = info.isLocked
                e.key = Key(bag, slot)
                -- At the AH, ask the game if this item can really be posted
                if ns.atAH and (e.bucket == "POST_AH" or e.bucket == "HOLD_TREND")
                    and C_AuctionHouse and C_AuctionHouse.IsSellItemValid and ItemLocation then
                    local ok, valid = pcall(C_AuctionHouse.IsSellItemValid, ItemLocation:CreateFromBagAndSlot(bag, slot), false)
                    if ok and valid == false then e.bucket, e.reason = nil, "Can't be auctioned" end
                end
                ns.results[e.key] = e
                if out then out[#out + 1] = { itemID = e.itemID, link = e.link, count = e.count, bound = info.isBound or nil } end
            end
        end
    end
end

-- ---------------------------------------------------------------------
--  Your items on every character (bags + worn; banks come from bankCache)
-- ---------------------------------------------------------------------
function ns.SaveInventory()
    if not ns.db then return end
    local bags, worn = {}, {}
    for _, bag in ipairs(ns.PlayerBags()) do
        for slot = 1, GetNumSlots(bag) or 0 do
            local info = ns.GetSlotInfo(bag, slot)
            if info and info.itemID then bags[info.itemID] = (bags[info.itemID] or 0) + (info.stackCount or 1) end
        end
    end
    for slot = 1, 19 do
        local id = GetInventoryItemID and GetInventoryItemID("player", slot)
        if id and not ns.IsSecret(id) then worn[id] = (worn[id] or 0) + 1 end
    end
    ns.db.inventory = ns.db.inventory or {}
    ns.db.inventory[ns.CharKey()] = { bags = bags, worn = worn, time = time(),
                                      class = select(2, UnitClass("player")) }
end

-- Who has this item? { { char = "Name-Realm", name = "Name", class = "DRUID",
--   bags = n, bank = n, worn = n, total = n, me = true/false }, ... }, total
function ns.WhoHas(itemID)
    local out, total = {}, 0
    if not (ns.db and itemID) then return out, 0 end
    local chars = {}
    for char in pairs(ns.db.inventory or {}) do chars[char] = true end
    for char in pairs(ns.db.bankCache or {}) do chars[char] = true end
    local me = ns.CharKey()
    for char in pairs(chars) do
        local inv = ns.db.inventory and ns.db.inventory[char] or {}
        local bank = 0
        local cache = ns.db.bankCache[char]
        for _, it in ipairs(cache and cache.items or {}) do
            if it.itemID == itemID then bank = bank + (it.count or 1) end
        end
        local bags = inv.bags and inv.bags[itemID] or 0
        local worn = inv.worn and inv.worn[itemID] or 0
        local n = bags + bank + worn
        if n > 0 then
            out[#out + 1] = { char = char, name = char:match("^([^-]+)") or char, class = inv.class,
                              bags = bags, bank = bank, worn = worn, total = n, me = char == me }
            total = total + n
        end
    end
    table.sort(out, function(a, b)
        if a.me ~= b.me then return a.me end
        return a.total > b.total
    end)
    return out, total
end

local function CharKey()
    return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end
ns.CharKey = CharKey

local function SortBy(field)
    return function(a, b) return (a[field] or 0) > (b[field] or 0) end
end

function ns.Scan()
    if not ns.db then return end
    ns.needsItemInfo = false
    wipe(ns.results)

    for _, bag in ipairs(ns.PlayerBags()) do ScanBag(bag, false) end
    ns.SaveInventory()

    if ns.atBank then
        local cache, seen = {}, {}
        for _, bag in ipairs(ns.BankBags()) do ScanBag(bag, true, cache, seen) end
        ns.db.bankCache[CharKey()] = { time = time(), items = cache }
    end

    -- Forget "already posted" for slots that now hold something else (or
    -- nothing): new loot in a reused bag slot must show up again.
    -- ...or more of the same item: a slot that got more after posting is new stock
    -- ...or the SAME item still sitting there, unlocked, a few seconds after the
    -- click: the AH dropped the post (it does that silently when busy, e.g.
    -- during live price checks), so it goes back on the list.
    -- A post still unsettled (the item is still there, locked or just clicked)
    -- is looked at again every 2 s while you're at the AH: a slow AH can keep
    -- the item locked past the first check, and its unlocking changes nothing
    -- in your bags - without this the item was left out of the queue.
    local unsettled = false
    for key, posted in pairs(ns.session.posted) do
        local r = ns.results[key]
        local id, count, at = posted, nil, nil
        if type(posted) == "table" then id, count, at = posted.id, posted.count, posted.time end
        if not r or r.itemID ~= id or (count and (r.count or 0) > count) then   -- zero-ok: an empty count
            ns.session.posted[key] = nil
        elseif at and not r.locked and GetTime() - at > 4 then
            ns.session.posted[key] = nil
            ns.Print(format("%s wasn't posted (the auction house didn't take it) - it's back in Post to AH.", r.link or r.name or "An item"))
        elseif at and GetTime() - at < 60 then
            unsettled = true
        end
    end
    if unsettled and ns.atAH and not ns.postRecheck then
        ns.postRecheck = true
        C_Timer.After(2, function() ns.postRecheck = false; if ns.atAH then ns.RequestScan() end end)
    end

    -- Build the lists the UI shows ------------------------------------
    local post, vendor, alerts, de = ns.lists.post, ns.lists.vendor, ns.lists.bankAlerts, ns.lists.disenchant
    wipe(post); wipe(vendor); wipe(alerts); wipe(de)
    local t = { postCount = 0, postNet = 0, postExtra = 0, vendorCount = 0, vendorTotal = 0, junk = 0, deCount = 0, deValue = 0 }

    for key, e in pairs(ns.results) do
        -- held back from the Post list this session (the tooltip says so)
        e.heldBack = nil
        if (e.bucket == "POST_AH" or e.bucket == "HOLD_TREND") and not e.inBank then
            if ns.session.skipped[e.itemID] then e.heldBack = "skipped"
            elseif ns.session.posted[key] then e.heldBack = "posted" end
            if e.heldBack then t.heldBack = (t.heldBack or 0) + 1 end
        end
        if not e.inBank and not e.locked then
            if (e.bucket == "POST_AH" or e.bucket == "HOLD_TREND")
                and not ns.session.skipped[e.itemID] and not ns.session.posted[key] then
                post[#post + 1] = e
                t.postCount, t.postNet, t.postExtra = t.postCount + 1, t.postNet + e.netAH, t.postExtra + e.extraGold
            elseif e.tool then
                t.tools = (t.tools or 0) + 1
                t.toolNames = t.toolNames or {}
                t.toolNames[#t.toolNames + 1] = e.name
            elseif e.kept then
                t.kept = (t.kept or 0) + 1
            elseif e.upgrade then
                t.upgrades = (t.upgrades or 0) + 1
            elseif e.bound and e.isGear and not ns.db.includeSoulbound and e.quality ~= 0 and (e.deWorthIt or e.vendorTotal > 0) then
                t.hiddenBound = (t.hiddenBound or 0) + 1
                if e.deWorthIt then t.hiddenBoundDE = (t.hiddenBoundDE or 0) + 1 end
            elseif e.bucket == "DISENCHANT" then
                de[#de + 1] = e
                t.deCount, t.deValue = t.deCount + 1, t.deValue + e.deValue
            elseif e.bucket == "VENDOR" then
                vendor[#vendor + 1] = e
                t.vendorCount, t.vendorTotal = t.vendorCount + 1, t.vendorTotal + e.vendorTotal
                if e.bound then t.vendorBound = (t.vendorBound or 0) + 1 end
                if e.quality == 0 then t.junk = t.junk + 1 end
            end
        end
    end

    -- Bank alerts come from the cached bank contents, re-priced live.
    local bank = ns.db.bankCache[CharKey()]
    if bank then
        -- one row per item, with all its bank stacks added together
        local counts, links, order = {}, {}, {}
        local bound = {}
        for _, item in ipairs(bank.items) do
            if not counts[item.itemID] then order[#order + 1] = item.itemID; links[item.itemID] = item.link end
            counts[item.itemID] = (counts[item.itemID] or 0) + (item.count or 1)
            if item.bound then bound[item.itemID] = true end
        end
        for _, id in ipairs(order) do
            local e = not bound[id] and ns.EvaluateItem(id, { count = counts[id], link = links[id], inBank = true, isBound = false })
            if e and e.bucket == "BANK_ALERT" then alerts[#alerts + 1] = e end
        end
    end

    ns.UpdateBagsFull()
    tsort(post, SortBy("extraGold"))
    tsort(vendor, SortBy("vendorTotal"))
    tsort(de, SortBy("deValue"))
    tsort(alerts, SortBy("trendPct"))
    ns.totals = t
    ns.Fire("SCAN_DONE")
end

-- ---------------------------------------------------------------------
--  "Bags full" helper: when you have few free slots, find the item that is
--  worth the least (gray junk first) so you know what to drop or sell.
-- ---------------------------------------------------------------------
local GetFreeSlots = (C_Container and C_Container.GetContainerNumFreeSlots) or _G.GetContainerNumFreeSlots
function ns.UpdateBagsFull()
    local wasFull = ns.lowestKey ~= nil
    ns.lowestKey, ns.lowestEntry = nil, nil
    if not (ns.db and ns.db.bagsFullHelper) then return end
    local free = 0
    for _, bag in ipairs(ns.PlayerBags()) do
        local n, bagType = GetFreeSlots(bag)
        if (bagType or 0) == 0 then free = free + (n or 0) end
    end
    ns.freeSlots = free
    if free > C.bagsFullSlots + 2 then ns.bagsAnnounced = false end
    if free > C.bagsFullSlots then return end
    local lowest, lowestValue
    for key, e in pairs(ns.results) do
        -- only items we can price; never soulbound gear (unless it is gray junk)
        local protected = e.upgrade or e.kept or e.reagent or e.tool   -- never suggest tossing these
            or e.questNeed or e.learn or e.upgradePending or e.startsQuest
        if not e.inBank and not protected and (e.quality == 0 or not e.bound) then
            -- same value as the loot card (LootHelper.lua): nil = unknown, never "the cheapest"
            local value = ns.ItemWorth and ns.ItemWorth(e)
            if value and (not lowestValue or value < lowestValue) then lowest, lowestValue = e, value end
        end
    end
    if lowest then
        ns.lowestKey, ns.lowestEntry = lowest.key, lowest
        lowest.lowestValue = lowestValue
        if not wasFull and not ns.bagsAnnounced then
            ns.bagsAnnounced = true
            ns.Print(format("Bags almost full (%d free). Least valuable: %s (worth %s).",
                free, lowest.link or lowest.name, ns.Money(lowestValue)), "info")
        end
    end
end

-- Coalesce many bag events into one scan.
local scanPending = false
function ns.RequestScan()
    if ns.BagsBusy and ns.BagsBusy() then return end   -- FLAG Bags is tidying: it asks for one scan when done
    if scanPending then return end
    scanPending = true
    C_Timer.After(0.25, function()
        scanPending = false
        ns.Scan()
    end)
end

-- Trending items across the whole market (for the Market tab).
function ns.GetTrendingItems(limit)
    local list = {}
    for itemID, m in pairs(ns.MarketData().items or {}) do
        if (m.trend or 0) >= C.trendHotPct then
            list[#list + 1] = { itemID = itemID, trendPct = m.trend, ahUnit = m.price, velocity = m.velocity, qty = m.qty, name = m.name }
        end
    end
    tsort(list, SortBy("trendPct"))
    for i = #list, (limit or 15) + 1, -1 do list[i] = nil end
    return list
end

-- Items where many listings expire soon (for the Market tab).
function ns.GetExpiringItems(limit)
    local list = {}
    for itemID, m in pairs(ns.MarketData().items or {}) do
        if m.expiring then
            list[#list + 1] = { itemID = itemID, name = m.name, trendPct = m.trend, expiringPct = m.expiring,
                detail = format("%d%% of %d listed expire in 2h", m.expiring, m.qty or 0),
                value = ns.Money(m.price, true) .. " each",
                sortValue = m.expiring * m.price * (m.qty or 1) }
        end
    end
    tsort(list, SortBy("sortValue"))
    for i = #list, (limit or 12) + 1, -1 do list[i] = nil end
    return list
end

-- "Undercut wall": roughly how many units are listed cheaper than unitPrice.
-- Uses the price ladder from sync_trends.py (stackable items only).
-- Returns count, isUpperBound (true = "fewer than count").
local LADDER_STEPS = { 1.00, 1.05, 1.10, 1.20, 1.50 }
function ns.CheaperCount(itemID, unitPrice)
    -- Live listings (checked at the AH a moment ago): exact count
    local lp = ns.livePrices and ns.GetLivePrice and ns.GetLivePrice(itemID) and ns.livePrices[itemID]
    if lp and lp.ladder and #lp.ladder > 0 and unitPrice then
        local n = 0
        for _, step in ipairs(lp.ladder) do
            if step[1] < unitPrice then n = n + step[2] end
        end
        return n, false, true
    end
    local m = ns.GetMarket(itemID)
    if not (m and m.ladder and m.price and m.price > 0 and unitPrice) then return nil end
    local ratio = unitPrice / m.price
    local count
    for i, step in ipairs(LADDER_STEPS) do
        if ratio >= step then count = m.ladder[i] end
    end
    if not count then return m.ladder[1], true end
    return count, false
end

function ns.CheaperText(itemID, unitPrice)
    local n, upper, live = ns.CheaperCount(itemID, unitPrice)
    if not n then return nil end
    if live then return n == 0 and "you're the cheapest" or (n .. " listed cheaper") end
    if upper then return n == 0 and "you're the cheapest" or ("fewer than " .. n .. " listed cheaper") end
    return "~" .. n .. " listed cheaper"
end

-- Chance that your auction sells before it expires, and the expected gain
-- compared with vendoring it now. Returns chance (0-1), gain (copper) or nil
-- when we don't know the sales rate yet.
--   sold per day x auction length = units that will sell
--   units ahead of you = listed cheaper than your price (+ your own stack)
--   gain = chance x (AH - vendor) - (1 - chance) x deposit
function ns.SellChance(e)
    if not e.netAH then return nil end
    local chance

    -- 1) the market: how fast it sells vs how many are cheaper than yours
    local m = ns.GetMarket(e.itemID)
    if m and m.sold then
        local hours = ({ 12, 24, 48 })[ns.db and ns.db.duration or 2] or 24
        local willSell = m.sold * hours / 24
        local ahead = ns.CheaperCount(e.itemID, e.ahUnit)
        if not ahead and (m.qty or 0) > 0 then ahead = floor(m.qty / 2) end   -- gear: assume half are cheaper
        if ahead then chance = math.min(1, willSell / max(1, ahead + (e.count or 1))) end   -- unknown listings: no guess
    end

    -- 2) YOUR results: sold vs expired from your AH mail (needs 2+ results)
    -- (share of ITEMS sold when known; the weight comes from the number of results)
    local st = ns.AuctionStats and ns.AuctionStats(e.name)
    local results = st and st.results or 0
    if results >= 2 and st.sold + st.expired > 0 then
        local own = st.sold / (st.sold + st.expired)
        e.ownSold, e.ownResults = st.sold, st.sold + st.expired
        -- the more results you have, the more your own history counts (max 60%):
        -- a few expiries (bad price, AH outage) shouldn't outweigh a busy market
        local weight = math.min(0.6, results / (results + 5))
        chance = chance and (chance * (1 - weight) + own * weight) or own
    end

    if not chance then return nil end
    local gain = chance * (e.netAH - e.vendorTotal) - (1 - chance) * (e.deposit or 0)
    return chance, floor(gain)
end

-- ---------------------------------------------------------------------
--  1-CLICK POSTING  (must be called from a button click!)
-- ---------------------------------------------------------------------
local function RoundPrice(copper)
    copper = floor(copper)
    if C.roundToSilver then copper = max(100, floor(copper / 100) * 100) end
    return max(1, copper)
end

function ns.CanPost()
    return ns.atAH and not ns.postBusy and ns.lists.post[1] ~= nil
end

-- The extra 1c gear undercut (Settings), only when the price came from
-- another seller and the price mode hasn't undercut already.
function ns.GearUndercut(e)
    if e.ownPrice or e.priceMode == "undercut" or e.priceMode == "sure" then return 0 end   -- zero-ok: no extra undercut
    return ns.db.undercutCopper or 0   -- zero-ok: the setting's "Off"
end

function ns.PostNext()
    ns.lastPostClick = GetTime()   -- live price checks pause while you post
    if not ns.atAH then ns.Print("Open an Auction House first."); return end
    if ns.postBusy then return end
    local e = ns.lists.post[1]
    if not e then ns.Print("Nothing left to post. Nice!"); return end
    -- Blackwater: the queue's prices are your faction AH's, and the cut is 15% - ask once
    if ns.neutralAH and not ns.session.neutralOk and ns.UI and ns.UI.Confirm then
        ns.UI.Confirm("|cffff5544You're at the NEUTRAL auction house.|r\n\nFLAG's prices are for your faction's AH, and this one takes 15%. "
            .. "Post here anyway?", function() ns.session.neutralOk = true; ns.PostNext() end)
        return
    end

    -- Make sure the item is still where we think it is.
    local info = ns.GetSlotInfo(e.bag, e.slot)
    if not info or info.itemID ~= e.itemID or info.isLocked then
        ns.RequestScan(); return
    end

    local loc = ItemLocation:CreateFromBagAndSlot(e.bag, e.slot)
    local duration = ns.db.duration
    local count = info.stackCount or 1

    local isCommodity = e.isCommodity
    if C_AuctionHouse.GetItemCommodityStatus and Enum.ItemCommodityStatus then
        local status = C_AuctionHouse.GetItemCommodityStatus(loc)
        if status == Enum.ItemCommodityStatus.Commodity then isCommodity = true
        elseif status == Enum.ItemCommodityStatus.Item then isCommodity = false end
    end

    if isCommodity then
        local unit = RoundPrice(e.ahUnit)
        C_AuctionHouse.PostCommodity(loc, duration, count, unit)
        ns.Print(format("Posted %s x%d at %s each.", e.link, count, ns.Money(unit)), "detail")
    else
        local buyout = RoundPrice((e.ahUnit - ns.GearUndercut(e)) * count)
        C_AuctionHouse.PostItem(loc, duration, count, nil, buyout)
        ns.Print(format("Posted %s x%d for %s.", e.link, count, ns.Money(buyout)), "detail")
    end

    ns.lastPost = { itemID = e.itemID, name = e.link or e.name, key = e.key, time = GetTime() }
    ns.Fire("POSTED", e, count, isCommodity and RoundPrice(e.ahUnit) * count or RoundPrice((e.ahUnit - ns.GearUndercut(e)) * count))
    -- this slot's item was posted; remember what was left, so a bigger stack later shows again
    ns.session.posted[e.key] = { id = e.itemID, count = e.count or count, time = GetTime() }
    -- look again shortly: if the item is still there, the post didn't happen
    C_Timer.After(4.5, function() if ns.atAH then ns.RequestScan() end end)
    ns.postBusy = true
    table.remove(ns.lists.post, 1)
    ns.Fire("SCAN_DONE")

    -- Safety net in case the AH never confirms.
    C_Timer.After(3, function()
        if ns.postBusy then ns.postBusy = false; ns.RequestScan() end
    end)
end

function ns.SkipNext()
    local e = ns.lists.post[1]
    if not e then return end
    ns.session.skipped[e.itemID] = true
    ns.Print("Skipping " .. (e.link or e.name) .. " until you leave the auction house.")
    ns.Scan()
end

-- Is this item kept right now? By you (db.keep) or as gear for your second
-- spec (unless you released it: db.unkeep).
function ns.IsKept(itemID, link)
    local db = ns.db
    if not (db and itemID) then return false end
    if db.keep and db.keep[itemID] then return true, "you" end
    if not (db.unkeep and db.unkeep[itemID]) and link and ns.SecondSpecKeep and ns.SecondSpecKeep(link) then
        return true, "spec"
    end
    return false
end

-- Keep / unkeep an item (FLAG Keep button, or right-click it in Post to AH or Vendor & DE).
-- link: the item's link, so gear kept for your second spec can be released too.
function ns.ToggleKeep(itemID, name, link)
    local db = ns.db
    db.keep, db.unkeep = db.keep or {}, db.unkeep or {}
    local kept, by = ns.IsKept(itemID, link)
    if kept then
        db.keep[itemID] = nil
        -- second-spec gear: remember you released it, or it's kept again on the next scan
        if by == "spec" or (link and ns.SecondSpecKeep and ns.SecondSpecKeep(link)) then db.unkeep[itemID] = true end
        ns.Print((name or "Item") .. " is no longer kept - it can be listed again.")
    else
        db.keep[itemID], db.unkeep[itemID] = true, nil
        ns.Print("Keeping " .. (name or "item") .. " - it won't be posted, sold or disenchanted.")
    end
    ns.Scan()
end

function ns.ResetSkips()
    wipe(ns.session.skipped)
    wipe(ns.session.posted)
    wipe(ns.session.priceAdj)
    wipe(ns.session.priceMode)
    ns.Print("Session skips cleared.")
    ns.Scan()
end

-- ---------------------------------------------------------------------
--  VENDOR CLEANUP
-- ---------------------------------------------------------------------
-- "At a vendor" comes from the game's merchant events, not from MerchantFrame being
-- visible: the frame may not be shown yet when we check, and other addons
-- can replace it.
function ns.CanVendor()
    return ns.atMerchant and not ns.selling and #ns.lists.vendor > 0
end

function ns.VendorAll()
    if not (ns.atMerchant) then ns.Print("Talk to a vendor first."); return end
    if ns.selling then return end

    local queue, i, earned, sold = {}, 0, 0, 0
    local startMoney = GetMoney()
    for _, e in ipairs(ns.lists.vendor) do
        if (e.quality or 0) < C.neverSellQualityAtOrAbove then queue[#queue + 1] = e end
    end
    ns.selling = true
    ns.Fire("SCAN_DONE")

    local function Step()
        i = i + 1
        local e = queue[i]
        if not e or not (ns.atMerchant) then
            ns.selling = false
            ns.RequestScan()
            -- Report what really landed in your bags (the last sale needs a moment).
            C_Timer.After(1, function()
                local real = GetMoney() - startMoney
                local msg = format("Sold %d item(s) for %s.", sold, ns.Money(real))
                if real < earned - 1 then
                    msg = msg .. format(" |cffaaaaaa(items were worth %s - the rest went to a repair, a purchase, or an item the vendor refused)|r",
                        ns.Money(earned))
                end
                ns.Print(msg)
                ns.Fire("VENDOR_SOLD", sold, real)   -- (Effects.lua: the coin banner)
            end)
            return
        end
        local info = ns.GetSlotInfo(e.bag, e.slot)
        if info and info.itemID == e.itemID and not info.isLocked then
            UseItem(e.bag, e.slot)
            earned, sold = earned + e.vendorTotal, sold + 1
        end
        C_Timer.After(C.vendorSellDelay, Step)
    end
    Step()
end

-- ---------------------------------------------------------------------
--  Neutral AH detection
-- ---------------------------------------------------------------------
local function DetectNeutralAH()
    local faction = UnitExists("npc") and UnitFactionGroup("npc")
    if faction == "Neutral" then return true end
    if faction == "Alliance" or faction == "Horde" then return false end
    return C.neutralZones[GetZoneText() or ""] or C.neutralZones[GetSubZoneText() or ""] or false
end

-- ---------------------------------------------------------------------
--  Saved variables
-- ---------------------------------------------------------------------
local function InitDB()
    ForeverGoldRouterDB = ForeverGoldRouterDB or {}
    local db = ForeverGoldRouterDB
    for k, v in pairs(C.defaults) do
        if db[k] == nil then db[k] = v end
    end
    -- the CC alert was removed (the game hides enemy casts in battlegrounds): forget its data
    db.ccAlert, db.ccAlertSound, db.ccAlertEverywhere, db.ccAlertLanded, db.ccLog, db.ccStats = nil, nil, nil, nil, nil, nil
    db.bankCache = db.bankCache or {}
    db.inventory = db.inventory or {}       -- what each character carries and wears (tooltips: "You have")
    db.loot = db.loot or {}        -- your own loot records (Farming.lua)
    db.alerts = db.alerts or {}    -- price alerts (Alerts.lua)
    db.auctions = db.auctions or {}        -- your AH results per item (MyGold.lua)
    db.auctionLog = db.auctionLog or {}    -- recent posts / sales / expiries
    db.levelHistory = db.levelHistory or {} -- how long each level took, per character (XP.lua)
    db.keep = db.keep or {}                 -- items you never want sold or disenchanted
    db.notAuctionable = db.notAuctionable or {}  -- items the AH refused (never suggest posting)
    -- one-time update: the minimum post value default changed from 5s to 2s
    if not db.minPost2s then
        if db.minPostValue == 500 then db.minPostValue = 200 end
        db.minPost2s = true
    end
    ns.db = db
    ns.LoadCharProfile()
end

-- ---------------------------------------------------------------------
--  Settings for one character only ("This character" in Settings).
--  FLAG's settings are shared by all your characters. A character that
--  turns this on gets its own copy: while it's logged in its values are
--  used (and changed), and at logout the shared ones are put back before
--  the game saves, so the other characters never see them.
--  Data (prices, auctions, bags, history) is never part of it.
-- ---------------------------------------------------------------------
local PROFILE_EXTRA = { "flagBags", "questRewards", "ahOpen", "vendorOpen", "dailyBriefing", "gatherSource", "showOwned",
    "xpBarPos", "xpBarHeight", "presets", "theme", "effects", "windowOpacity", "gatherNodeIcons", "meleeRange", "saleBanners", "liveCheck" }
local function ProfileKeys()
    local keys, seen = {}, {}
    for k in pairs(C.defaults) do keys[#keys + 1] = k; seen[k] = true end
    for _, k in ipairs(PROFILE_EXTRA) do if not seen[k] then keys[#keys + 1] = k; seen[k] = true end end
    return keys
end
local function CopyValue(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = CopyValue(x) end
    return t
end
local function Snapshot(db)
    local s = {}
    for _, k in ipairs(ProfileKeys()) do s[k] = CopyValue(db[k]) end
    return s
end
local function ApplySnapshot(db, snap)
    for _, k in ipairs(ProfileKeys()) do
        local v = snap[k]
        if v == nil then v = C.defaults[k] end
        db[k] = CopyValue(v)
    end
end
local shared = nil          -- the shared settings, kept aside while this character uses its own
local function MyKey()
    local name = UnitName("player")
    if not name or name == "" or name == UNKNOWNOBJECT then return nil end
    return name .. "-" .. (GetRealmName() or "?")
end
function ns.CharProfileOn()
    local key = MyKey()
    return key and ns.db and ns.db.charProfileOn and ns.db.charProfileOn[key] and true or false
end
-- at load: a character with its own settings swaps them in
function ns.LoadCharProfile()
    local db, key = ns.db, MyKey()
    if not (db and key) or shared then return end
    db.charProfiles = db.charProfiles or {}
    db.charProfileOn = db.charProfileOn or {}
    if db.charProfileOn[key] and db.charProfiles[key] then
        shared = Snapshot(db)
        ApplySnapshot(db, db.charProfiles[key])
    end
end
-- the Settings switch
function ns.SetCharProfile(on)
    local db, key = ns.db, MyKey()
    if not (db and key) then return end
    db.charProfiles = db.charProfiles or {}
    db.charProfileOn = db.charProfileOn or {}
    if on and not shared then
        shared = Snapshot(db)
        db.charProfiles[key] = db.charProfiles[key] or Snapshot(db)   -- starts as a copy of what you have now
        db.charProfileOn[key] = true
        ApplySnapshot(db, db.charProfiles[key])
        ns.Print(format("%s now has its own settings. Changes you make here stay on this character; your other characters keep the shared ones.", UnitName("player")))
    elseif not on and shared then
        db.charProfiles[key] = Snapshot(db)                          -- kept, in case you turn it back on
        db.charProfileOn[key] = nil
        ApplySnapshot(db, shared)
        shared = nil
        ns.Print(format("%s uses the shared settings again (its own are kept if you turn this back on).", UnitName("player")))
    else
        return
    end
    if ns.ApplyXPBar then pcall(ns.ApplyXPBar) end
    if ns.Theme and ns.Theme.Set and db.theme then pcall(ns.Theme.Set, db.theme) end
    ns.Fire("SETTINGS_CHANGED")
end
-- logout (and /reload): this character's values go to its profile, the shared ones back into place
local profileSaver = CreateFrame("Frame")
profileSaver:RegisterEvent("PLAYER_LOGOUT")
profileSaver:RegisterEvent("PLAYER_LOGIN")
profileSaver:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        if ns.db and not shared then ns.LoadCharProfile(); if shared then ns.Fire("SETTINGS_CHANGED") end end   -- name wasn't known at load
        return
    end
    local db, key = ns.db, MyKey()
    if db and key and shared then
        db.charProfiles = db.charProfiles or {}
        db.charProfiles[key] = Snapshot(db)
        ApplySnapshot(db, shared)
        shared = nil
    end
end)

function ns.SetOption(key, value)
    ns.db[key] = value
    ns.RequestScan()
end

-- ---------------------------------------------------------------------
--  Events
-- ---------------------------------------------------------------------
local events = CreateFrame("Frame")
local handlers = {}

-- Backup for the AH events: also watch the Auction House window itself
-- (covers a /reload while the AH is open, or a client that skips the event).
local function AHFrame() return _G.AuctionHouseFrame or _G.AuctionFrame end
local ahHooked = {}
local function HookAHFrame()
    local f = AHFrame()
    if not f or ahHooked[f] or not f.HookScript then return end
    ahHooked[f] = true
    f:HookScript("OnShow", function() if not ns.atAH then handlers.AUCTION_HOUSE_SHOW() end end)
    f:HookScript("OnHide", function() if ns.atAH then handlers.AUCTION_HOUSE_CLOSED() end end)
end

function handlers.ADDON_LOADED(name)
    if name == ADDON then InitDB() end
    HookAHFrame()   -- the Blizzard AH window loads only when first opened
end

function handlers.PLAYER_LOGIN()
    -- Also watch the bank window itself, in case this client's bank event differs
    if BankFrame and BankFrame.HookScript then
        BankFrame:HookScript("OnShow", function() ns.atBank = true; ns.RequestScan() end)
        BankFrame:HookScript("OnHide", function()
            -- FLAG Bank hides the game's bank window by parking it under a hidden
            -- frame: it is still open (IsShown), you're still at the bank
            if BankFrame:IsShown() then return end
            ns.atBank = false; ns.RequestScan()
        end)
    end
    ns.Fire("READY")
    -- backup for the vendor events too (e.g. a /reload while talking to a vendor)
    if MerchantFrame and MerchantFrame.HookScript then
        MerchantFrame:HookScript("OnShow", function() if not ns.atMerchant then handlers.MERCHANT_SHOW() end end)
        MerchantFrame:HookScript("OnHide", function() if ns.atMerchant then handlers.MERCHANT_CLOSED() end end)
        if MerchantFrame:IsShown() then ns.atMerchant = true end
    end
    HookAHFrame()
    local ah = AHFrame()
    if ah and ah.IsShown and ah:IsShown() then handlers.AUCTION_HOUSE_SHOW() else ns.Scan() end
end

function handlers.BAG_UPDATE_DELAYED() ns.RequestScan() end
function handlers.PLAYERBANKSLOTS_CHANGED() ns.RequestScan() end

local itemInfoPending = false
function handlers.GET_ITEM_INFO_RECEIVED()
    if ns.needsItemInfo then ns.RequestScan() end
    -- item data arrives in bursts (dozens per second): refresh the window once
    if itemInfoPending then return end
    itemInfoPending = true
    C_Timer.After(0.3, function() itemInfoPending = false; ns.Fire("ITEM_INFO") end)
end

function handlers.BANKFRAME_OPENED()
    ns.atBank = true
    ns.RequestScan()
    -- learn the bank tabs' sizes from the game's bank window once it has drawn
    C_Timer.After(0.5, function() if ns.atBank and ns.LearnBankTabSizes then ns.LearnBankTabSizes(); ns.RequestScan() end end)
end
function handlers.BANKFRAME_CLOSED() ns.atBank = false; ns.RequestScan() end

function handlers.AUCTION_HOUSE_SHOW()
    ns.atAH = true
    ns.neutralAH = DetectNeutralAH()
    if ns.neutralAH then
        ns.Print("|cffff5544Warning: this is a NEUTRAL auction house (15% cut, higher deposits).|r")
    end
    ns.Scan()
    ns.Fire("AH_SHOW")
end

function handlers.AUCTION_HOUSE_CLOSED()
    ns.session.neutralOk = nil   -- ask again next time at Blackwater
    -- "posted" / "skipped" only hold for this visit: items that come back by
    -- mail (expired, cancelled) or that you skipped show again next time
    wipe(ns.session.posted); wipe(ns.session.skipped)
    ns.atAH, ns.neutralAH, ns.postBusy = false, false, false
    ns.Scan()
    ns.Fire("AH_CLOSED")
end

-- A red error right after "Post Next Item" means the AH refused that item:
-- remember it so it's never suggested for posting again.
-- Errors that mean "this item can never be auctioned" (others - no money for
-- the deposit, AH busy, an unrelated macro - must not block the item)
local REFUSALS = {}
for _, g in ipairs({ "ERR_AUCTION_BOUND_ITEM", "ERR_AUCTION_QUEST_ITEM", "ERR_AUCTION_CONJURED_ITEM",
                     "ERR_AUCTION_LIMITED_DURATION_ITEM", "ERR_AUCTION_WRAPPED_ITEM", "ERR_AUCTION_LOOT_ITEM",
                     "ERR_AUCTION_USED_CHARGES", "ERR_AUCTION_ENCHANTED_ITEM" }) do
    if type(_G[g]) == "string" then REFUSALS[_G[g]] = true end
end
-- Temporary problems: try again later, never block the item
local TRANSIENT = {}
for _, g in ipairs({ "ERR_NOT_ENOUGH_MONEY", "ERR_AUCTION_DATABASE_ERROR", "ERR_AUCTION_HOUSE_BUSY",
                     "ERR_ITEM_LOCKED", "ERR_AUCTION_ITEM_LOCKED", "ERR_INV_FULL", "ERR_AUCTION_NOT_ENOUGH_MONEY" }) do
    if type(_G[g]) == "string" then TRANSIENT[_G[g]] = true end
end
local function IsRefusal(message)
    if type(message) ~= "string" or TRANSIENT[message] then return false end
    if REFUSALS[message] then return true end
    local m = message:lower()   -- other "can't be auctioned" texts this client may use
    return (m:find("auction", 1, true) ~= nil) and not m:find("money", 1, true) and not m:find("busy", 1, true)
end
function handlers.UI_ERROR_MESSAGE(_, message)
    if ns.IsSecret(message) then return end
    local p = ns.lastPost
    if not (p and ns.atAH and GetTime() - p.time < 2) then return end
    ns.lastPost = nil
    if not IsRefusal(message) then
        -- a temporary problem: let the user try again, don't block anything
        ns.postBusy = false
        ns.session.posted[p.key] = nil
        ns.Print((p.name or "That item") .. " was not posted" .. (message and (" (" .. message .. ")") or "") .. " - try again.")
        ns.Scan()
        return
    end
    ns.db.notAuctionable[p.itemID] = true
    ns.session.posted[p.key] = nil
    ns.postBusy = false
    ns.Print((p.name or "That item") .. " can't be auctioned" .. (message and (" (" .. message .. ")") or "")
        .. " - it won't be suggested again. (/fgr resetblocked to undo)")
    ns.Scan()
end

local function PostConfirmed()
    ns.lastPost = nil   -- it worked, so a later error isn't about this item
    if ns.postBusy then
        ns.postBusy = false
        ns.RequestScan()
        ns.Fire("SCAN_DONE")
    end
end
handlers.AUCTION_HOUSE_THROTTLED_SYSTEM_READY = PostConfirmed
handlers.AUCTION_MULTISELL_UPDATE = PostConfirmed
handlers.AUCTION_HOUSE_AUCTION_CREATED = PostConfirmed
-- an item unlocking at the AH (a post the AH dropped): look again
function handlers.ITEM_LOCK_CHANGED()
    if ns.atAH and next(ns.session.posted) then ns.RequestScan() end
end

function handlers.MERCHANT_SHOW()
    ns.atMerchant = true
    ns.Scan()
    ns.Fire("MERCHANT_SHOW")
end

function handlers.MERCHANT_CLOSED()
    ns.atMerchant = false
    ns.Fire("MERCHANT_CLOSED")
    ns.Fire("SCAN_DONE")
end

-- quest log changed (picked up, progress, turned in): re-read what quests need
function handlers.QUEST_LOG_UPDATE()
    ns.questLogStamp = (ns.questLogStamp or 0) + 1
    if ns.RequestScan then ns.RequestScan() end
end

for event in pairs(handlers) do
    pcall(events.RegisterEvent, events, event) -- pcall: skip events this client lacks
end
events:SetScript("OnEvent", function(_, event, ...)
    local ok, err = pcall(handlers[event], ...)
    if not ok then ns.ReportError(event, err) end
end)

-- Show an addon error once (not hundreds of times), so the game's
-- "too many errors" warning never comes from us.
local reported = {}
function ns.ReportError(where, err)
    if ns.LogError then pcall(ns.LogError, where, err, debugstack and debugstack(2, 12, 0)) end   -- kept for /flag bug
    local key = tostring(where) .. tostring(err)
    if reported[key] then return end
    reported[key] = true
    ns.Print("|cffff5555Error in " .. tostring(where) .. ":|r " .. tostring(err) .. " - type /flag bug to report it.")
end

-- ---------------------------------------------------------------------
--  Key binding labels (the bindings themselves are in Bindings.xml)
-- ---------------------------------------------------------------------
BINDING_HEADER_FOREVERGOLDROUTER = "FLAG"
BINDING_NAME_FGR_POST_NEXT = "Post next item"
BINDING_NAME_FGR_SKIP = "Skip next item"
BINDING_NAME_FGR_TOGGLE = "Open / close window"
BINDING_NAME_FGR_CANCEL_UNDERCUT = "Cancel next undercut auction"

-- ---------------------------------------------------------------------
--  Slash commands:  /fgr
-- ---------------------------------------------------------------------
SLASH_FOREVERGOLDROUTER1 = "/fgr"
SLASH_FOREVERGOLDROUTER2 = "/goldrouter"
SLASH_FOREVERGOLDROUTER3 = "/flag"
SLASH_FOREVERGOLDROUTER4 = "/bagwise"
SlashCmdList.FOREVERGOLDROUTER = function(input)
    local cmd, arg = strsplit(" ", strtrim(input or ""):lower(), 2)
    if cmd == "" then
        ns.Fire("TOGGLE_UI")
    elseif cmd == "profit" and tonumber(arg) then
        local v = math.min(100, math.max(5, floor(tonumber(arg))))
        ns.SetOption("minProfitPct", v)
        ns.Fire("SETTINGS_CHANGED")
        ns.Print("Minimum profit over vendor set to " .. v .. "%.")
    elseif cmd == "post" or cmd == "queue" then
        ns.Fire("SHOW_TAB", 1)
    elseif cmd == "vendor" then
        ns.Fire("SHOW_TAB", 2)
    elseif cmd == "market" then
        ns.Fire("SHOW_TAB", 3)
    elseif cmd == "farm" or cmd == "farming" then
        ns.Fire("SHOW_TAB", 4)
    elseif cmd == "unlock" or cmd == "lock" or cmd == "move" then
        if ns.SetXPEditMode then
            local on = (cmd ~= "lock") and not ns.xpEditMode
            ns.SetXPEditMode(on)
            ns.Print(on and "XP bar unlocked: drag to move, drag the corner to resize. Type /fgr lock when done."
                or "XP bar locked.")
        end
    elseif cmd == "scale" and tonumber(arg) then
        ns.UI.SetWindowScale(tonumber(arg))
        ns.Print(format("Window size set to %d%%.", floor(ns.db.windowScale * 100 + 0.5)))
    elseif cmd == "resetwindow" then
        ns.UI.ResetWindow()
        ns.Print("Window size and position reset.")
    elseif cmd == "banner" then
        if ns.TestBanners then ns.TestBanners() end
    elseif cmd == "melee" then
        if ns.MeleeRangeMove then ns.MeleeRangeMove() end
    elseif cmd == "minpost" and tonumber(arg) then
        ns.SetOption("minPostValue", math.floor(tonumber(arg) * 100))   -- silver -> copper
        ns.Print("Only suggesting AH posts worth at least " .. ns.Money(ns.db.minPostValue) .. ".")
    elseif cmd == "live" then
        local on = (arg == "on")
        if arg ~= "on" and arg ~= "off" then on = not ns.db.liveCheck end
        ns.SetOption("liveCheck", on)
        if not on and ns.StopLiveCheck then ns.StopLiveCheck() end
        ns.Print(on and "Live AH price checks ON (searches your Post queue when you open the AH)."
            or "Live AH price checks OFF (posting uses the hourly synced prices).")
    elseif cmd == "debugbank" then
        if ns.DebugBank then ns.DebugBank() end
    elseif cmd == "resetblocked" then
        ns.db.notAuctionable = {}
        ns.Print("Items the AH refused can be suggested for posting again.")
        ns.Scan()
    elseif cmd == "restock" then
        if arg == "reset" then
            ns.db.restockOff, ns.db.restockTarget = {}, {}
            ns.Print("Restock: every item is suggested again, with the normal amounts.")
        else
            ns.SetOption("restockReminder", not (ns.db.restockReminder ~= false))
            ns.Print("Restock reminder " .. (ns.db.restockReminder and "on" or "off") .. ".")
        end
    elseif cmd == "tooltip" then
        if arg == "full" or arg == "short" then
            ns.db.tooltipFull = (arg == "full")
        else
            ns.db.tooltipFull = not ns.db.tooltipFull
        end
        ns.Print(ns.db.tooltipFull and "Tooltips: FLAG's full details always (/flag tooltip short for the short version)."
            or "Tooltips: short - hold Shift for FLAG's full details (/flag tooltip full to always show them).")
    elseif cmd == "bags" then
        if not ns.Bags then return end
        if arg == "on" then ns.Bags.SetEnabled(true)
        elseif arg == "off" then ns.Bags.SetEnabled(false)
        elseif not ns.Bags.Toggle() then
            ns.Print("FLAG Bags is off. /flag bags on to use it (/flag bags off for the game's bags).")
        end
    elseif cmd == "keep" then
        if ns.Overlays and ns.Overlays.SetKeepMode then ns.Overlays.SetKeepMode(not ns.Overlays.IsKeepMode()) end
    elseif cmd == "unkeep" then
        ns.db.keep = {}
        ns.Print("All kept items can be listed again.")
        ns.Scan()
    elseif cmd == "minimap" then
        if ns.ToggleMinimapButton then ns.ToggleMinimapButton() end
    elseif cmd == "xp" then
        ns.Fire("SHOW_TAB", 7)
    elseif cmd == "brief" or cmd == "briefing" or cmd == "today" then
        if arg == "on" or arg == "off" then
            ns.SetOption("dailyBriefing", arg == "on")
            ns.Print("Daily briefing at login: " .. arg .. ".")
        else
            ns.ShowBriefing()
        end
    elseif cmd == "owned" then
        ns.SetOption("showOwned", arg ~= "off")
        ns.Print("\"You have\" lines on tooltips: " .. (arg == "off" and "off" or "on") .. ".")
    elseif cmd == "preview" then
        ns.SetOption("preview", arg == "on")
        ns.Print("Preview of upcoming features: " .. (arg == "on" and "on" or "off") .. ". Type /reload.")
    elseif cmd == "notes" or cmd == "patchnotes" or cmd == "news" then
        ns.Fire("SHOW_TAB", 10)
    elseif cmd == "ask" or cmd == "?" then
        -- keep the original text (item links) - only the command word was lowercased
        local raw = (input or ""):gsub("^%s*%S+%s*", "")
        ns.AskPrint(raw)
    elseif cmd == "goal" or cmd == "goals" then
        ns.ShowGoal()
    elseif cmd == "dq" then
        if ns.DungeonQuestWhy then ns.DungeonQuestWhy() end
    elseif cmd == "questrewards" or cmd == "quest" then
        ns.SetOption("questRewards", ns.db.questRewards == false)
        ns.Print("Quest reward picker: " .. (ns.db.questRewards == false and "off" or "on") .. ".")
    elseif cmd == "prof" or cmd == "professions" or cmd == "profession" then
        ns.Fire("SHOW_TAB", 5)
    elseif cmd == "alerts" or cmd == "alert" then
        ns.Fire("SHOW_TAB", 3)
        if ns.UI and ns.UI.SetMarketFilter then ns.UI.SetMarketFilter("alerts") end
    elseif cmd == "mail" then
        if ns.OpenAllAHMail and MailFrame and MailFrame:IsShown() then ns.OpenAllAHMail() else ns.Print("Open your mailbox first.") end
    elseif cmd == "gold" or cmd == "session" then
        ns.Fire("SHOW_TAB", 8)
    elseif cmd == "house" then
        -- what the auction house detection sees
        ns.Print("Auction house: " .. tostring(ns.HouseStatusText and ns.HouseStatusText() or "unknown"))
        print(format("   region %s, realm \"%s\", faction %s", tostring(GetCurrentRegion and GetCurrentRegion()),
            tostring(ns.RealmName and ns.RealmName()), tostring(UnitFactionGroup("player"))))
        print("   candidates: " .. table.concat(ns.HouseCandidates and ns.HouseCandidates() or {}, ", "))
        if ns.atAH and ns.ScoreHouses then
            for _, s in ipairs(ns.ScoreHouses()) do print(format("   house %d: %d exact, %d close", s.id, s.exact, s.near)) end
        else
            print("   (open the AH to see the live comparison)")
        end
    elseif cmd == "spec" then
        -- what the upgrade check thinks your spec is, and why
        local tab = ns.PlayerSpec and ns.PlayerSpec()
        local _, name = ns.UpgradeSpec()
        ns.Print("Spec used for upgrades: " .. tostring(name or "unknown"))
        for _, line in ipairs(ns.specDebug or {}) do print("   " .. line) end
        -- which talent functions does this game version have?
        local have = {}
        for _, n in ipairs({ "GetNumTalentTabs", "GetTalentTabInfo", "GetTalentInfo", "GetSpecialization",
                             "GetPrimaryTalentTree", "GetActiveTalentGroup", "GetUnspentTalentPoints" }) do
            if _G[n] then have[#have + 1] = n end
        end
        for _, n in ipairs({ "C_SpecializationInfo", "C_ClassTalents", "C_Traits", "C_Talent", "C_TalentTree" }) do
            if _G[n] then have[#have + 1] = n end
        end
        print("   talent functions: " .. (#have > 0 and table.concat(have, ", ") or "none"))
        if C_ClassTalents and C_ClassTalents.GetActiveConfigID then
            local ok, id = pcall(C_ClassTalents.GetActiveConfigID)
            print("   C_ClassTalents config: " .. tostring(ok and id))
        end
        if C_SpecializationInfo then
            for k, v in pairs(C_SpecializationInfo) do
                if type(v) == "function" and k:find("Spec") and not k:find("Set") then
                    local ok, r1, r2 = pcall(v)
                    if ok then print(format("   C_SpecializationInfo.%s() = %s %s", k, tostring(r1), tostring(r2))) end
                end
            end
        end
        if not tab then print("   No talent points found - set Config.lua > upgradeSpec to force one.") end
    elseif cmd == "gear" or cmd == "upgrade" or cmd == "compare" then
        ns.Fire("SHOW_TAB", 6)
    elseif cmd == "settings" or cmd == "config" then
        ns.Fire("SHOW_TAB", 9)
    elseif cmd == "reset" then
        ns.ResetSkips()
    elseif cmd == "buffs" then
        if ns.DebugBuffs then ns.DebugBuffs() end
    elseif cmd == "bug" or cmd == "report" or cmd == "bugs" then
        if ns.BugReport and ns.BugReport.Toggle then ns.BugReport.Toggle() end
    elseif cmd == "questitems" or cmd == "quests" or cmd == "toss" then
        ns.QuestItemsReport()
    elseif cmd == "bg" or cmd == "bgs" or cmd == "battlegrounds" or cmd == "pvp" then
        ns.Fire("SHOW_TAB", 11)   -- the Battlegrounds tab
    elseif cmd == "boats" or cmd == "zeppelins" or cmd == "boat" or cmd == "zeppelin" then
        if ns.Transport and ns.Transport.Toggle then ns.Transport.Toggle() end
    elseif cmd == "lotus" then
        if ns.Gather and ns.Gather.LotusReport then ns.Gather.LotusReport() end
    elseif cmd == "gather" or cmd == "herbs" or cmd == "ore" or cmd == "gathered" then
        if ns.Gather then ns.Gather.Report(arg) end
    elseif cmd == "showquests" then
        if ns.ShowHiddenDungeonQuests then ns.ShowHiddenDungeonQuests() end
    elseif cmd == "scan" then
        ns.Scan()
        ns.Print(format("Scan done: %d to post, %d to vendor.", ns.totals.postCount or 0, ns.totals.vendorCount or 0))
    else
        ns.Print("Commands:")
        print("  /fgr  - open / close the window")
        print("  /fgr post | vendor | market | farm | prof | gear | xp | alerts | gold | settings  - jump to a tab")
        print("  /fgr brief  - today's best money moves (/fgr brief off = not at login)")
        print("  /fgr goal  - goal planner: how to get the gold for a mount, a profession...")
        print("  /fgr ask <question>  - e.g. 'what should I sell', 'what will go up', 'price Silk Cloth'")
        print("  /fgr quest  - quest reward picker on/off")
        print("  /fgr profit 25  - set minimum profit over vendor (5-100%)")
        print("  /fgr reset  - clear session skips")
        print("  /fgr scan  - rescan bags now")
        print("  /fgr showquests  - dungeon quests you hid pop up again")
        print("  /fgr boats  - zeppelin & boat timers for every route")
        print("  /fgr bg  - your battleground history: healing, top healer, wins per map")
        print("  /fgr bug  - report a bug: a ready-to-copy report with FLAG's recent errors")
        print("  /fgr buffs  - what the missing-buff reminder sees (if it shows a buff you have)")
        print("  /fgr mail  - open all auction house mail (at a mailbox)")
        print("  /fgr unlock / lock  - move and resize the XP bar (also works in Edit Mode)")
        print("  /fgr minimap  - hide / show the minimap button")
        print("  /fgr keep  - keep mode: click items in your bags to keep / unkeep them")
        print("  /fgr unkeep  - forget all items you marked to keep")
        print("  /fgr minpost 5  - only suggest AH posts worth at least 5 silver")
        print("  /fgr resetblocked  - forget items the AH refused to post")
        print("  /fgr live on / off  - live AH price checks when you open the AH")
        print("  /fgr scale 1.2  - window size (0.7 - 1.6), or drag the window's corner")
        print("  /fgr resetwindow  - normal window size and position")
        print("  /fgr melee  - move the melee range brackets (again to lock)")
        print("  /fgr gather  - what you gathered; /fgr gather show / on / off / icons for the herb & ore map")
        print("  /fgr lotus  - Black Lotus picks by zone: where and when last seen, usual wait, next likely")
    end
end

-- ---------------------------------------------------------------------
--  Diagnostics: if the game blocks something we did, say exactly what
-- ---------------------------------------------------------------------
-- Which values the game's item-click code could read are "tainted" (last
-- written by addon code), and by which addon: the clicked button's own fields,
-- and the game's bag, bank, merchant and split-stack frames. When the game
-- refuses to use an item from FLAG Bags, this says what caused it.
function ns.TaintReport()
    if type(issecurevariable) ~= "function" then return "issecurevariable not available" end
    local out, n = {}, 0
    local function Check(label, t, key)
        local ok, secure, by
        if t == nil then ok, secure, by = pcall(issecurevariable, key)   -- a global
        else ok, secure, by = pcall(issecurevariable, t, key) end
        if ok and not secure and n < 40 then
            n = n + 1
            out[#out + 1] = label .. "=" .. tostring(by or "?")
        end
    end
    local function Fields(label, t)
        if type(t) ~= "table" then return end
        for k in pairs(t) do
            if type(k) == "string" and k:sub(1, 3) ~= "fgr" then Check(label .. "." .. k, t, k) end
        end
    end
    -- the button under the mouse (what was clicked) and its parent
    local focus = GetMouseFoci and GetMouseFoci()
    focus = type(focus) == "table" and focus[1] or (GetMouseFocus and GetMouseFocus())
    if type(focus) == "table" then
        -- which button, made when, and is its click code itself clean?
        local okN, nm = pcall(focus.GetName, focus)
        out[#out + 1] = "clicked=" .. tostring(okN and nm or "?") .. " made " .. tostring(rawget(focus, "fgrMade") or "?")
        for _, k in ipairs({ "OnClick", "GetBagID", "IsExtended" }) do
            local ok, secure, by = pcall(issecurevariable, focus, k)
            if ok and not secure then out[#out + 1] = "button." .. k .. "=" .. tostring(by or "?") .. "(!)" end
        end
        Fields("button", focus)
        if focus.GetParent then Fields("parent", focus:GetParent()) end
    end
    for _, name in ipairs({ "BankFrame", "BankPanel", "MerchantFrame", "StackSplitFrame",
                            "ContainerFrameSettingsManager", "ContainerFrameCombinedBags", "ContainerFrame1" }) do
        Check(name, nil, name)
        Fields(name, _G[name])
    end
    for _, name in ipairs({ "MerchantFrame_ResetRefundItem", "ContainerFrameItemButton_OnClick",
                            "ContainerFrameItemButtonMixin", "IsModifiedClick", "SpellIsTargeting", "CursorHasItem",
                            "C_Container", "ItemLocation", "BankFrame_ShowPanel" }) do
        Check(name, nil, name)
    end
    if type(ContainerFrameItemButtonMixin) == "table" then Fields("Mixin", ContainerFrameItemButtonMixin) end
    return #out == 0 and "nothing tainted found" or table.concat(out, ", ")
end

local blockWatch = CreateFrame("Frame")
blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
blockWatch:SetScript("OnEvent", function(_, event, addon, func)
    if addon ~= ADDON then return end
    local where = InCombatLockdown() and "in combat" or "out of combat"
    local msg = format("%s: %s (%s)", event, tostring(func), where)
    ns.Print("|cffff5555Blocked by the game:|r " .. msg .. " - type /flag bug to report it.")
    if ns.db then
        ns.db.blockedLog = ns.db.blockedLog or {}
        local ok, tainted = pcall(ns.TaintReport)
        table.insert(ns.db.blockedLog, 1, { time = time(), msg = msg, stack = debugstack and debugstack(2, 12, 0) or "",
                                            tainted = ok and tainted or ("report failed: " .. tostring(tainted)) })
        while #ns.db.blockedLog > 10 do table.remove(ns.db.blockedLog) end
    end
end)
