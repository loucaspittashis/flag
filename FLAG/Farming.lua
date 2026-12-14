-- =====================================================================
--  FLAG - Farming.lua
--  1) Loot recorder: quietly remembers what YOU loot from each mob
--     (kills, coins, items) so drop rates become your real numbers.
--  2) Gold-per-kill math for farming spots.
--  3) The "Farming" tab (tab 4).
--
--  Farming spots + estimated drop rates come from sync_trends.py
--  (MarketTrends.lua -> farmSpots). Estimates are replaced by your own
--  numbers once you have looted a mob Config.minOwnKills times.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local floor, max, format = math.floor, math.max, string.format
local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

-- "[icon] Item name" for the drop columns
local function ItemWithIcon(itemID)
    local icon = itemID and GetIcon(itemID)
    return (icon and ("|T" .. icon .. ":16:16:0:0|t ") or "") .. ns.UI.ItemName({ itemID = itemID })
end

-- ---------------------------------------------------------------------
--  1. Loot recorder
-- ---------------------------------------------------------------------
local MONEY_SLOT = (Enum and Enum.LootSlotType and Enum.LootSlotType.Money) or LOOT_SLOT_MONEY or 2
local recentGUIDs, recentOrder = {}, {}   -- corpses we already counted (skinning, reopening)

local function Remember(guid)
    recentGUIDs[guid] = true
    recentOrder[#recentOrder + 1] = guid
    if #recentOrder > 300 then recentGUIDs[table.remove(recentOrder, 1)] = nil end
end

local function NpcIDFromGUID(guid)
    if ns.IsSecret(guid) then return nil end   -- hidden in dungeons/combat
    local unitType, _, _, _, _, npcID = strsplit("-", guid or "")
    if unitType == "Creature" then return tonumber(npcID) end
end

local function RecordLoot()
    if not ns.db then return end
    local log = ns.db.loot
    local newCorpses = {}  -- guid -> npcID (only corpses not counted before)
    for slot = 1, GetNumLootItems() do
        local slotType = GetLootSlotType(slot)
        local link = GetLootSlotLink(slot)
        local itemID = link and tonumber(link:match("item:(%d+)"))
        local sources = { GetLootSourceInfo(slot) }   -- guid1, qty1, guid2, qty2, ...
        for i = 1, #sources, 2 do
            local guid, qty = sources[i], sources[i + 1] or 1
            local npcID = NpcIDFromGUID(guid)
            if npcID and not recentGUIDs[guid] then
                newCorpses[guid] = npcID
                local rec = log[npcID]
                if not rec then
                    rec = { kills = 0, copper = 0, items = {} }
                    log[npcID] = rec
                end
                if slotType == MONEY_SLOT then
                    rec.copper = rec.copper + (qty or 0)
                elseif itemID then
                    rec.items[itemID] = (rec.items[itemID] or 0) + (qty or 1)
                end
            end
        end
    end
    -- count each new corpse once and remember where it was
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = mapID and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
    for guid, npcID in pairs(newCorpses) do
        local rec = log[npcID]
        rec.kills = rec.kills + 1
        rec.zone = GetZoneText()
        rec.uiMapID = mapID
        if pos then rec.x, rec.y = floor(pos.x * 1000) / 10, floor(pos.y * 1000) / 10 end
        local tg = UnitGUID("target")
        if not ns.IsSecret(tg) and tg == guid then
            local n = UnitName("target")
            if not ns.IsSecret(n) then rec.name = n end
        end
        Remember(guid)
    end
end

local lootFrame = CreateFrame("Frame")
lootFrame:RegisterEvent("LOOT_OPENED")
lootFrame:SetScript("OnEvent", function() pcall(RecordLoot) end)

-- Learn mob names when you target or mouse over them (the loot window doesn't
-- say). The combat log is not used: this game version blocks addons from it.
local function LearnName(unit)
    if not (ns.db and UnitExists(unit)) or UnitIsPlayer(unit) then return end
    local guid, name = UnitGUID(unit), UnitName(unit)
    if ns.IsSecret(guid) or ns.IsSecret(name) then return end   -- hidden in dungeons
    local npcID = NpcIDFromGUID(guid)
    if npcID and name then
        ns.db.npcNames = ns.db.npcNames or {}
        ns.db.npcNames[npcID] = name
        local rec = ns.db.loot[npcID]
        if rec and not rec.name then rec.name = name end
    end
end
local nameFrame = CreateFrame("Frame")
nameFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
nameFrame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
nameFrame:SetScript("OnEvent", function(_, event)
    pcall(LearnName, event == "PLAYER_TARGET_CHANGED" and "target" or "mouseover")
end)

-- Best known name for a mob: your log, names seen dying, then the farm data
function ns.MobName(npcID)
    local rec = ns.db and ns.db.loot[npcID]
    if rec and rec.name then return rec.name end
    local seen = ns.db and ns.db.npcNames and ns.db.npcNames[npcID]
    if seen then return seen end
    for _, s in ipairs(ns.MarketData().farmSpots or {}) do
        if s.npcID == npcID then return s.name end
    end
    return "Mob #" .. npcID
end

-- (mob names are learned on target/mouseover above)

-- ---------------------------------------------------------------------
--  2. Gold-per-kill math
-- ---------------------------------------------------------------------
-- Returns goldPerKill (copper), source ("yours" or "estimate"), yourKills, drops,
-- skinValue, unknownDrops
-- drops = { { itemID, chance (%), value (copper per kill) }, ... } best first
-- Drops without a known price (not loaded / no AH or vendor price) are left out
-- of the total and the list, and counted in unknownDrops: an unknown price is
-- not "worth 0", and guessing would reorder the mobs.
function ns.MobValue(npcID, estimate)
    local rec = ns.db and ns.db.loot[npcID]
    local drops, total, source, unknown = {}, 0, "estimate", 0
    if rec and rec.kills >= C.minOwnKills then
        source = "yours"
        total = rec.copper / rec.kills
        for itemID, count in pairs(rec.items) do
            local chance = count / rec.kills * 100
            local each = ns.ItemValue(itemID)
            if each then
                local v = each * count / rec.kills
                drops[#drops + 1] = { itemID = itemID, chance = chance, value = v }
                total = total + v
            else
                unknown = unknown + 1
            end
        end
    elseif estimate then
        total = estimate.gold or 0
        for _, d in ipairs(estimate.drops or {}) do
            local each = ns.ItemValue(d.itemID)
            if each then
                local v = each * (d.chance or 0) / 100
                drops[#drops + 1] = { itemID = d.itemID, chance = d.chance, value = v }
                total = total + v
            else
                unknown = unknown + 1
            end
        end
    end
    -- Skinning: your own loot log doesn't count skinning, so use the estimate
    local skinValue = 0
    if estimate and estimate.skin and ns.SkinningOn() then
        for _, d in ipairs(estimate.skin) do
            local each = ns.ItemValue(d.itemID)
            if each then
                local v = each * (d.chance or 0) / 100 * (d.avg or 1)
                drops[#drops + 1] = { itemID = d.itemID, chance = d.chance, value = v, skin = true }
                total, skinValue = total + v, skinValue + v
            else
                unknown = unknown + 1
            end
        end
    end
    table.sort(drops, function(a, b) return a.value > b.value end)
    return floor(total), source, rec and rec.kills or 0, drops, floor(skinValue), unknown
end

-- Add skinning value? Only if the setting is on and you have Skinning
-- (if the game doesn't tell us your professions, we trust the setting).
function ns.SkinningOn()
    if not (ns.db and ns.db.addSkinning) then return false end
    local skill = ns.GetProfessionSkill(393, "Skinning")
    return skill == nil or skill > 0
end

-- Put a pin on the world map (and TomTom arrow if installed).
function ns.SetWaypoint(name, uiMapID, x, y, zoneName)
    if not (x and y) then ns.Print("No map location known for " .. (name or "this mob") .. "."); return end
    local placed = false
    if uiMapID and C_Map and C_Map.SetUserWaypoint and UiMapPoint then
        placed = pcall(function()
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(uiMapID, x / 100, y / 100))
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                C_SuperTrack.SetSuperTrackedUserWaypoint(true)
            end
        end)
    end
    if TomTom and TomTom.AddWaypoint and uiMapID then
        pcall(TomTom.AddWaypoint, TomTom, uiMapID, x / 100, y / 100, { title = name })
    end
    ns.Print(format("%s: %s  %.1f, %.1f%s", name or "?", zoneName or "?", x, y,
        placed and "  - map pin set" or ""))
end

-- ---------------------------------------------------------------------
--  3. The Farming tab
-- ---------------------------------------------------------------------
local UI = ns.UI
local L = UI.Layout
local page = UI.NewPage(4)
local filter = "near"

local function MobTooltip(row)
    local e = row.entry
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
    GameTooltip:SetText(e.name or "Unknown mob", 1, 1, 1)
    GameTooltip:AddLine(format("Level %s%s%s", e.levelText, e.elite and "  (Elite)" or "",
        e.rare and "  (Rare spawn - appears every few hours)" or ""), 0.7, 0.7, 0.7)
    if e.zoneName then
        GameTooltip:AddLine(e.zoneName .. (e.x and format("  (%.1f, %.1f)", e.x, e.y) or ""), 0.6, 0.8, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Gold per kill", ns.Money(e.gpk), 0.8, 0.8, 0.8, 1, 0.82, 0.3)
    local src = e.source == "yours" and format("your %d kills", e.kills)
        or (e.kills > 0 and format("estimate (you: %d of %d kills)", e.kills, C.minOwnKills) or "estimate")
    GameTooltip:AddDoubleLine("Based on", src, 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
    if e.coins and e.coins > 0 then
        GameTooltip:AddDoubleLine("Coins", ns.Money(e.coins), 0.8, 0.8, 0.8, 1, 1, 1)
    end
    if (e.skinValue or 0) > 0 then
        GameTooltip:AddDoubleLine("Skinning (included)", ns.Money(e.skinValue), 0.8, 0.8, 0.8, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Drops (chance - worth per kill)", 1, 0.78, 0.25)
    for i, d in ipairs(e.drops) do
        if i > 8 then break end
        GameTooltip:AddDoubleLine(format("%s  %.1f%%%s", UI.ItemName({ itemID = d.itemID }), d.chance or 0,
            d.skin and "  (skinning)" or ""), ns.Money(d.value), 0.9, 0.9, 0.9, 1, 1, 1)
    end
    if (e.unknownDrops or 0) > 0 then
        GameTooltip:AddLine(format("%d drop(s) with no price yet - not counted", e.unknownDrops), 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: put a pin on the map", 0.3, 0.85, 0.45)
    GameTooltip:Show()
end

local function Entry(npcID, info, estimate)
    local gpk, source, kills, drops, skinValue, unknownDrops = ns.MobValue(npcID, estimate)
    local best = drops[1]
    local minL, maxL = info.minLevel or 0, info.maxLevel or info.minLevel or 0
    return {
        npcID = npcID, name = info.name, minLevel = minL, maxLevel = maxL, elite = info.elite, rare = info.rare,
        levelText = (minL == maxL) and tostring(minL) or (minL .. "-" .. maxL),
        zoneName = info.zoneName or info.zone, uiMapID = info.uiMapID, x = info.x, y = info.y,
        gpk = gpk, source = source, kills = kills, drops = drops, skinValue = skinValue, unknownDrops = unknownDrops,
        coins = source == "yours" and (ns.db.loot[npcID].copper / max(1, kills)) or (estimate and estimate.gold),
        tooltip = MobTooltip,
    }
end

local list = UI.PageList(page, {
    { title = "Mob",           sortKey = "name", sortDesc = false },
    { title = "Level",         width = 64, sortKey = "level", sortDesc = false },
    { title = "Zone",          width = 140, justify = "LEFT", sortKey = "zone", sortDesc = false },
    { title = "Gold / kill",   width = 110, sortKey = "gpk", tip = "Average gold you get per kill: coins + each drop's chance x its value (AH after cut, or vendor if that pays more)." },
    { title = "Best drop",     width = 160, justify = "LEFT", tip = "The drop that earns the most per kill, with its drop chance." },
}, function(row, e)
    local mark = e.source == "yours" and ns.ColorText("  (yours)", T.positive) or ""
    if e.rare then mark = mark .. ns.ColorText("  RARE", T.accent) end
    row.cols[1]:SetText((e.name or "?") .. mark)
    row.cols[2]:SetText(e.levelText)
    row.cols[3]:SetText(ns.ColorText(e.zoneName or "?", T.muted))
    row.cols[4]:SetText(ns.ColorText(ns.Money(e.gpk, true), T.accent))
    local best = e.drops[1]
    if best then
        row.cols[5]:SetText(format("%s %s", ItemWithIcon(best.itemID),
            ns.ColorText(format("%.0f%%", best.chance or 0), T.muted)))
    else
        row.cols[5]:SetText("")
    end
end, "No farming data yet. It comes with FLAG's prices - turn on hourly prices to keep it fresh.", nil,
function(e) ns.SetWaypoint(e.name, e.uiMapID, e.x, e.y, e.zoneName) end)
list:SetEmptyAction("Hourly prices", function() if UI.ShowSettings then UI.ShowSettings("hourly") end end, "Interface\\Icons\\INV_Misc_PocketWatch_01")

-- Filter chips
local CHIPS = {
    { label = "My level", value = "near" },
    { label = "All levels", value = "all" },
    { label = "Rare spawns", value = "rare" },
    { label = "Best dungeon", value = "dungeon" },
    { label = "Dungeons", value = "instance" },
    { label = "Mining", value = "mining" },
    { label = "Herbs", value = "herb" },
    { label = "My loot", value = "mine" },
}
local chips = UI.Segmented(page, CHIPS, function() return filter end,
    function(v) filter = v; list.offset = 0; page:Refresh() end, floor((L.W - L.PAD * 2) / #CHIPS) - 6)
chips:SetPoint("TOPLEFT", L.PAD, -L.PAD - 16)
-- "Best dungeon" only once that feature is released (or previewed)
local function LayoutChips()
    chips:Layout(function(v) return v ~= "dungeon" or ns.Feature("bestDungeon") end)
    if filter == "dungeon" and not ns.Feature("bestDungeon") then filter = "near" end
end
LayoutChips()
ns.On("READY", LayoutChips)

list.sortKey, list.sortDesc = "gpk", true
list:UpdateHeaders()
list.onSort = function() page:Refresh() end

local footer = UI.Footer(page)
local skinToggle = UI.Toggle(footer, "Add skinning value", nil,
    function() return UI.DB().addSkinning end,
    function(v) ns.SetOption("addSkinning", v); page:Refresh() end)
skinToggle:SetPoint("TOPLEFT", L.PAD, -10)
local info = UI.Text(footer, C.fontSize.small, T.muted)
info:SetPoint("BOTTOMLEFT", L.PAD, 12)
info:SetPoint("RIGHT", -L.PAD, 0)
info:SetWordWrap(true)

-- ---------------------------------------------------------------------
--  Gathering list (Mining / Herbs chips): a second list in the same place
-- ---------------------------------------------------------------------
local function NodeTooltip(row)
    local g = row.entry
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
    GameTooltip:SetText(g.name, 1, 1, 1)
    local mine = g.mySkill and format("  (you: %d)", g.mySkill) or ""
    GameTooltip:AddLine(format("%s - needs skill %s%s", g.kind == "mining" and "Mining" or "Herbalism",
        g.skill and tostring(g.skill) or "?", mine), 0.7, 0.7, 0.7)
    GameTooltip:AddLine(format("%s  (%.1f, %.1f)", g.zoneName or "?", g.x or 0, g.y or 0), 0.6, 0.8, 1)
    GameTooltip:AddDoubleLine("Spawn points in zone", tostring(g.count), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Worth per node", ns.Money(g.value), 0.8, 0.8, 0.8, 1, 0.82, 0.3)
    if (g.loots or 1) > 1 then
        GameTooltip:AddDoubleLine("Times you can loot one node", format("~%.1f", g.loots), 0.8, 0.8, 0.8, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Gives (per loot: chance x amount)", 1, 0.78, 0.25)
    for _, d in ipairs(g.drops or {}) do
        local each = ns.ItemValue(d.itemID)   -- nil = no price known
        GameTooltip:AddDoubleLine(format("%s  %s%%  x%s", UI.ItemName({ itemID = d.itemID }),
            (d.chance % 1 == 0) and format("%d", d.chance) or format("%.1f", d.chance),
            (d.avg % 1 == 0) and format("%d", d.avg) or format("~%.1f", d.avg)),
            (each and each > 0) and (ns.Money(each) .. " each") or "no price", 0.9, 0.9, 0.9, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Spawn points = places a node can appear, not how many are up at once.", 0.6, 0.6, 0.6, true)
    GameTooltip:AddLine("Click: put a pin on the map", 0.3, 0.85, 0.45)
    GameTooltip:Show()
end

local gatherList = UI.PageList(page, {
    { title = "Node",         sortKey = "name", sortDesc = false },
    { title = "Skill",        width = 54, sortKey = "skill", sortDesc = false, tip = "Mining/Herbalism skill needed. Red = above your skill." },
    { title = "Zone",         width = 140, justify = "LEFT", sortKey = "zone", sortDesc = false },
    { title = "Spawns",       width = 64, sortKey = "count", tip = "How many places in this zone the node can appear. More = easier to farm." },
    { title = "Per node",     width = 96, sortKey = "value", tip = "Average gold one node gives you: every item's chance x amount x its value (AH after cut, or vendor)." },
    { title = "Main item",    width = 150, justify = "LEFT", tip = "The item that earns the most from this node." },
}, function(row, g)
    row.cols[1]:SetText(g.name)
    local tooHigh = g.mySkill and g.skill and g.mySkill < g.skill
    row.cols[2]:SetText(ns.ColorText(g.skill and tostring(g.skill) or "?", tooHigh and T.negative or T.text))
    row.cols[3]:SetText(ns.ColorText(g.zoneName or "?", T.muted))
    row.cols[4]:SetText(tostring(g.count))
    row.cols[5]:SetText(ns.ColorText(ns.Money(g.value, true), T.accent))
    local best = g.drops and g.drops[1]
    row.cols[6]:SetText(best and ItemWithIcon(best.itemID) or "")
end, "No gathering spots yet. They come with FLAG updates.", nil,
function(g) ns.SetWaypoint(g.name, g.uiMapID, g.x, g.y, g.zoneName) end)
gatherList:Hide()
gatherList.sortKey, gatherList.sortDesc = "value", true
gatherList:UpdateHeaders()
gatherList.onSort = function() page:Refresh() end


-- ---------------------------------------------------------------------
--  "Best dungeon" chip: dungeons near your level scored by upgrades for
--  YOUR spec (from every boss's loot table) and gold per run at YOUR AH.
-- ---------------------------------------------------------------------
local requestedLoot = {}

-- All dungeons worth a look at your level, best first
function ns.DungeonRows(level)
    level = level or UnitLevel("player") or 60
    local rows, pending, asked = {}, 0, 0
    for _, d in ipairs(FLAGDungeons or {}) do
        local inRange = d.min <= level + 4 and d.max >= level - 6
        if inRange and (not d.raid or level >= 58) then
            local value, upgrades, drops, unknown = 0, {}, {}, 0
            for _, boss in ipairs(d.bosses) do
                value = value + (boss.gold or 0)
                for id, chance in boss.drops:gmatch("(%d+):([%d%.]+)") do
                    id, chance = tonumber(id), tonumber(chance)
                    local price = ns.ItemValue(id)   -- nil = no price known: not counted
                    if price then
                        local each = price * chance / 100
                        value = value + each
                        drops[#drops + 1] = { itemID = id, chance = chance, value = each, boss = boss.name }
                    else
                        unknown = unknown + 1
                    end
                    if FLAGGearInfo and FLAGGearInfo[id] then
                        local link = "item:" .. id
                        if not ns.GetItemInfo(link) then
                            pending = pending + 1
                            if not requestedLoot[id] and asked < 40 and C_Item and C_Item.RequestLoadItemDataByID then
                                requestedLoot[id], asked = true, asked + 1
                                pcall(C_Item.RequestLoadItemDataByID, id)
                            end
                        else
                            local ok, up, u = pcall(ns.IsUpgrade, link)
                            if ok and up and u then
                                upgrades[#upgrades + 1] = { itemID = id, pct = u.pct, boss = boss.name, chance = chance }
                            end
                        end
                    end
                end
            end
            table.sort(upgrades, function(a, b) return a.pct * a.chance > b.pct * b.chance end)
            table.sort(drops, function(a, b) return a.value > b.value end)
            -- how much better your gear gets per run, on average
            local gearScore = 0
            for _, u in ipairs(upgrades) do gearScore = gearScore + math.min(u.pct, 100) * u.chance / 100 end
            rows[#rows + 1] = {
                name = d.name, levelText = d.min == d.max and tostring(d.min) or (d.min .. "-" .. d.max),
                minLevel = d.min, raid = d.raid, bosses = #d.bosses, value = floor(value),
                upgrades = upgrades, drops = drops, gearScore = gearScore, unknownDrops = unknown,
            }
        end
    end
    table.sort(rows, function(a, b)
        if floor(a.gearScore) ~= floor(b.gearScore) then return a.gearScore > b.gearScore end
        return a.value > b.value
    end)
    return rows, pending
end

local function DungeonTooltip(row)
    local d = row.entry
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
    GameTooltip:SetText(d.name .. (d.raid and "  (raid)" or ""), 1, 1, 1)
    GameTooltip:AddLine(format("Bosses level %s - %d bosses with loot", d.levelText, d.bosses), 0.7, 0.7, 0.7)
    GameTooltip:AddLine(" ")
    if #d.upgrades > 0 then
        GameTooltip:AddLine("Upgrades for your spec", 0.3, 1, 0.45)
        for i = 1, math.min(8, #d.upgrades) do
            local u = d.upgrades[i]
            GameTooltip:AddDoubleLine(format("%s  (%s, %s%%)", UI.ItemName({ itemID = u.itemID }), u.boss,
                (u.chance % 1 == 0) and format("%d", u.chance) or format("%.1f", u.chance)),
                format("+%d%%", floor(u.pct + 0.5)), 0.9, 0.9, 0.9, 0.3, 1, 0.45)
        end
        if #d.upgrades > 8 then GameTooltip:AddLine(format("... and %d more", #d.upgrades - 8), 0.6, 0.6, 0.6) end
    else
        GameTooltip:AddLine("No upgrades for your spec here.", 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Gold per full run (bosses)", ns.Money(d.value), 0.8, 0.8, 0.8, 1, 0.82, 0.3)
    for i = 1, math.min(3, #d.drops) do
        local dr = d.drops[i]
        if dr.value > 0 then
            GameTooltip:AddDoubleLine("  " .. UI.ItemName({ itemID = dr.itemID }) .. "  (" .. dr.boss .. ")",
                ns.Money(dr.value) .. " per run", 0.8, 0.8, 0.8, 1, 1, 1)
        end
    end
    if (d.unknownDrops or 0) > 0 then
        GameTooltip:AddLine(format("  %d drop(s) with no price yet - not counted", d.unknownDrops), 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Coins + each boss drop's chance x its value on your AH.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local dungeonList = UI.PageList(page, {
    { title = "Dungeon" },
    { title = "Level", width = 64 },
    { title = "Upgrades", width = 150, justify = "LEFT", tip = "Boss drops that are better for your spec than what you have (bags, bank and worn)." },
    { title = "Gold / run", width = 110, tip = "Coins from the bosses + each boss drop's chance x its value on your AH." },
    { title = "Best upgrade", width = 170, justify = "LEFT" },
}, function(row, d)
    row.cols[1]:SetText(d.name .. (d.raid and ns.ColorText("  RAID", T.accent) or ""))
    row.cols[2]:SetText(d.levelText)
    local n = #d.upgrades
    row.cols[3]:SetText(n > 0 and ns.ColorText(format("%d  (best +%d%%)", n, floor(d.upgrades[1].pct + 0.5)), T.positive)
        or ns.ColorText("none", T.muted))
    row.cols[4]:SetText(ns.ColorText(ns.Money(d.value, true), T.accent))
    row.cols[5]:SetText(n > 0 and ItemWithIcon(d.upgrades[1].itemID) or "")
end, "No dungeons near your level - check again in a level or two.", nil, nil)
dungeonList:Hide()

-- lets other code (and slash commands) switch the filter
function page.SetFilter(v) filter = v; page:Refresh() end
ns.SetFarmingFilter = page.SetFilter

local function SortRows(rows, theList, Value, tie)
    local desc = theList.sortDesc ~= false
    table.sort(rows, function(a, b)
        local va, vb = Value(a), Value(b)
        if va == vb then return (a[tie] or 0) > (b[tie] or 0) end   -- ties: most gold first
        if desc then return va > vb end
        return va < vb
    end)
end

function page:Refresh()
    skinToggle:Refresh()
    chips:Refresh()
    local gathering = (filter == "mining" or filter == "herb")
    local dungeons = filter == "dungeon"
    list:SetShown(not gathering and not dungeons)
    gatherList:SetShown(gathering)
    dungeonList:SetShown(dungeons)
    if dungeons then
        local rows, pending = ns.DungeonRows()
        for _, d in ipairs(rows) do d.tooltip = DungeonTooltip end
        dungeonList:SetData(rows)
        info:SetText(pending > 0 and format("Loading %d boss items from the server... the list fills in by itself.", pending)
            or format("Dungeons near level %d, best for you first: upgrades for your spec from the bosses' loot, and gold per run at your AH. Hover for details.",
                UnitLevel("player") or 0))
        return
    end
    if gathering then
        local mySkill = filter == "mining" and ns.GetProfessionSkill(186, "Mining") or ns.GetProfessionSkill(182, "Herbalism")
        if mySkill == 0 then mySkill = nil end
        local rows = {}
        for _, g in ipairs(ns.MarketData().gatherSpots or {}) do
            if g.kind == filter then
                g.mySkill = mySkill
                g.tooltip = NodeTooltip
                rows[#rows + 1] = g
            end
        end
        local key = gatherList.sortKey or "value"
        SortRows(rows, gatherList, function(g)
            if key == "name" then return g.name:lower()
            elseif key == "zone" then return (g.zoneName or "zzz"):lower()
            elseif key == "skill" then return g.skill or 0
            elseif key == "count" then return g.count or 0 end
            return g.value or 0
        end, "value")
        gatherList:SetData(rows)
        info:SetText((filter == "mining" and "Mining veins" or "Herbs") .. " by zone, at your AH prices. Click a column to sort; click a row for a map pin.")
        return
    end

    local rows = {}
    local myLevel = UnitLevel("player") or 60
    if filter == "mine" then
        for npcID, rec in pairs(ns.db.loot) do
            if rec.kills > 0 then
                rows[#rows + 1] = Entry(npcID, { name = ns.MobName(npcID), zoneName = rec.zone,
                    uiMapID = rec.uiMapID, x = rec.x, y = rec.y }, nil)
                -- your log always uses your own numbers, even below minOwnKills
                local e = rows[#rows]
                if e.source ~= "yours" then
                    local total, drops, unknown = rec.copper / rec.kills, {}, 0
                    for itemID, count in pairs(rec.items) do
                        local each = ns.ItemValue(itemID)   -- nil = no price known: not counted
                        if each then
                            local v = each * count / rec.kills
                            drops[#drops + 1] = { itemID = itemID, chance = count / rec.kills * 100, value = v }
                            total = total + v
                        else
                            unknown = unknown + 1
                        end
                    end
                    table.sort(drops, function(a, b) return a.value > b.value end)
                    e.gpk, e.drops, e.source, e.coins = floor(total), drops, "yours", rec.copper / rec.kills
                    e.unknownDrops = unknown
                end
                e.levelText = e.kills .. " kills"
            end
        end
        info:SetText("Everything you've looted, per mob. Your own drop rates replace the estimates after "
            .. C.minOwnKills .. " kills of a mob.")
    else
        for _, s in ipairs(ns.MarketData().farmSpots or {}) do
            local keep
            if filter == "instance" then keep = s.instance
            elseif filter == "rare" then keep = s.rare and not s.instance
            elseif filter == "near" then
                keep = not s.instance and not s.rare and (s.maxLevel or 0) >= myLevel - C.farmLevelRange
                    and (s.minLevel or 0) <= myLevel + C.farmLevelRange
            else keep = not s.instance and not s.rare end
            if keep then rows[#rows + 1] = Entry(s.npcID, s, s) end
        end
        if filter == "near" then
            info:SetText(format("Mobs within %d levels of you (%d), best gold per kill first. Click a row for a map pin.", C.farmLevelRange, myLevel))
        elseif filter == "rare" then
            info:SetText("Rare spawns: valuable, but each one appears only every few hours and others hunt them too. Good to kill when you pass by - not to farm.")
        elseif filter == "instance" then
            info:SetText("Total value per kill for the whole group: coins and loot are shared with your party or raid. Hover for drops.")
        else
            info:SetText("Best gold per kill first. Hover a row for all drops; click it for a map pin. Estimates come from open-source loot data.")
        end
    end
    -- Sort by the column you clicked (default: most gold per kill first)
    local key = list.sortKey or "gpk"
    SortRows(rows, list, function(e)
        if key == "name" then return (e.name or ""):lower()
        elseif key == "level" then return e.minLevel or 0
        elseif key == "zone" then return (e.zoneName or "zzz"):lower() end
        return e.gpk or 0
    end, "gpk")
    list:SetData(rows)
end
