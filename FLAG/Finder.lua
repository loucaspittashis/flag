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

local LEVELS_AHEAD = C.upgradeLevelsAhead or 3   -- also items you can wear within this many levels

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

local function Score(link, weights)
    local s = 0
    for k, v in pairs(ns.ShortStats(link)) do s = s + v * (weights[k] or 0) end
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

local function Baselines(weights)
    local best = {}   -- group -> sorted list of { score, link }
    for _, link in ipairs(OwnedLinks()) do
        local _, _, _, _, _, _, _, _, loc, _, _, classID, subID = ItemInfo(link)
        local group = loc and GROUP[loc]
        if group and ns.CanUseGear(classID, subID, loc) then
            local s = Score(link, weights)
            best[group] = best[group] or {}
            table.insert(best[group], { s, link })
            -- a one-hander can also be the off hand of a dual-wielder
            if loc == "INVTYPE_WEAPON" and DUAL_WIELD[select(2, UnitClass("player"))] then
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
    local twoHand = Top("Two-hand")[1]
    local pair = Top("Main hand")[1] + Top("Off hand")[1]
    base["Two-hand"] = twoHand >= pair and Top("Two-hand") or { pair, Top("Main hand")[2] }
    return base
end

-- ---------------------------------------------------------------------
--  Scan your AH's gear for a spec
-- ---------------------------------------------------------------------
-- Item data the game hasn't loaded yet is requested in small batches
-- (the list fills in as it arrives) so we never flood the server.
local REQUEST_BATCH = 60
local requested = {}
function ns.FinderScan(specKey)
    local weights, specName = ns.WeightsForSpec(specKey)
    if not weights then return { results = {}, pending = 0, specName = "?" } end
    local market = ns.MarketData().gearMarket or {}
    local info = FLAGGearInfo or {}
    local level = UnitLevel("player")
    local base = Baselines(weights)
    local results, pending, checked, asked = {}, 0, 0, 0
    for itemID, rows in pairs(market) do
        local gi = info[itemID]
        if gi then
            local classID, subID, inv, req = gi:match("(%d+),(%d+),(%d+),(%d+)")
            classID, subID, req = tonumber(classID), tonumber(subID), tonumber(req)
            local loc = INVTYPE[tonumber(inv)]
            local group = loc and GROUP[loc]
            if group and req <= level + LEVELS_AHEAD and ns.CanUseGear(classID, subID, loc) then
                for price, qty, bonus in rows:gmatch("(%d+):(%d+):([%d%.]*)") do
                    local link = MakeLink(itemID, bonus)
                    checked = checked + 1
                    local name, _, quality = ItemInfo(link)
                    if not name then
                        pending = pending + 1
                        if not requested[itemID] and asked < REQUEST_BATCH and C_Item and C_Item.RequestLoadItemDataByID then
                            requested[itemID] = true
                            asked = asked + 1
                            pcall(C_Item.RequestLoadItemDataByID, itemID)
                        end
                    else
                        local s = Score(link, weights)
                        local b = base[group] or { 0 }
                        local gain = s - b[1]
                        if s > 0 and gain > 0.05 then
                            results[#results + 1] = {
                                itemID = itemID, link = link, name = name, quality = quality, group = group,
                                price = tonumber(price), qty = tonumber(qty), score = s, gain = gain,
                                pct = b[1] > 0 and gain / b[1] * 100 or 100, vs = b[2], req = req,
                            }
                        end
                    end
                end
            end
        end
    end
    return { results = results, pending = pending, checked = checked, specName = specName }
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
