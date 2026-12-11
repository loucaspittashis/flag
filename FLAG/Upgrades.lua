-- =====================================================================
--  FLAG - Upgrades.lua
--  Is this item an upgrade for you?
--
--  Each item gets a score: its stats x your class's stat weights
--  (Config.lua > statWeights, change them to fit your spec). The score is
--  compared with what you wear in that slot. Upgrades get a green arrow,
--  a tooltip line, and are never put on the vendor or AH lists.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local format = string.format

-- game stat names -> short names used in Config.statWeights
local STAT_KEYS = {
    ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
    ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI",
    ITEM_MOD_ATTACK_POWER_SHORT = "AP", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RAP",
    ITEM_MOD_SPELL_POWER_SHORT = "SP", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SP",
    ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEAL",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS", RESISTANCE0_NAME = "ARMOR",
    ITEM_MOD_CRIT_RATING_SHORT = "CRIT", ITEM_MOD_HIT_RATING_SHORT = "HIT",
    -- WoW: Forever merged spell and melee crit/hit into one stat each
    ITEM_MOD_CRIT_SPELL_RATING_SHORT = "CRIT", ITEM_MOD_HIT_SPELL_RATING_SHORT = "HIT",
    ITEM_MOD_CRIT_RANGED_RATING_SHORT = "CRIT", ITEM_MOD_HIT_RANGED_RATING_SHORT = "HIT",
    ITEM_MOD_HASTE_RATING_SHORT = "HASTE", ITEM_MOD_HASTE_SPELL_RATING_SHORT = "HASTE",
    ITEM_MOD_EXPERTISE_RATING_SHORT = "EXPERTISE",
    ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "FERALAP",
    ITEM_MOD_MANA_REGENERATION_SHORT = "MP5", ITEM_MOD_POWER_REGEN0_SHORT = "MP5",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEF", ITEM_MOD_DODGE_RATING_SHORT = "DODGE",
    ITEM_MOD_PARRY_RATING_SHORT = "PARRY", ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK",
    ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCKVALUE",
}

-- Talent tree names, in the game's order, for the tooltip ("for your Protection spec")
local TREE_NAMES = {
    WARRIOR = { "Arms", "Fury", "Protection" }, PALADIN = { "Holy", "Protection", "Retribution" },
    HUNTER = { "Beast Mastery", "Marksmanship", "Survival" }, ROGUE = { "Assassination", "Combat", "Subtlety" },
    PRIEST = { "Discipline", "Holy", "Shadow" }, SHAMAN = { "Elemental", "Enhancement", "Restoration" },
    MAGE = { "Arcane", "Fire", "Frost" }, WARLOCK = { "Affliction", "Demonology", "Destruction" },
    DRUID = { "Balance", "Feral", "Restoration" },
}

-- Your spec = the talent tree with the most points. Different game versions
-- report talents differently, so several ways are tried; the details are kept
-- for "/flag spec".
local specCache
local specPoints     -- talent points the detection counted (nil = this client can't count them)
ns.specDebug = {}

local function TreePoints(tab)
    local fromTalents, fromTab = 0, 0
    -- 1) add up the rank of every talent in the tree
    if GetNumTalents and GetTalentInfo then
        for i = 1, GetNumTalents(tab) or 0 do
            local r = { GetTalentInfo(tab, i) }
            -- classic order: name, icon, tier, column, RANK, maxRank ...
            local rank = tonumber(r[5])
            local maxRank = tonumber(r[6])
            if rank and (not maxRank or rank <= maxRank) then fromTalents = fromTalents + rank end
        end
    end
    -- 2) the tree's own "points spent" value (3rd value on Classic, 5th on later clients)
    if GetTalentTabInfo then
        local r = { GetTalentTabInfo(tab) }
        local spent = (type(r[1]) == "string" and tonumber(r[3])) or tonumber(r[5])
        if spent and spent <= 71 then fromTab = spent end
    end
    return math.max(fromTalents, fromTab), fromTalents, fromTab
end

-- WoW: Forever keeps the 3 classic trees but stores them in Blizzard's newer
-- talent system. Count purchased ranks per tree; if the game gives one big tree,
-- split it into left / middle / right thirds (the 3 classic trees side by side).
local function TraitTreePoints()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo) then return nil end
    local okID, configID = pcall(C_ClassTalents.GetActiveConfigID)
    if not okID or not configID then return nil end
    local okCfg, cfg = pcall(C_Traits.GetConfigInfo, configID)
    if not okCfg or not cfg or not cfg.treeIDs then return nil end
    local byTree, order, nodes = {}, {}, {}
    for _, treeID in ipairs(cfg.treeIDs) do
        local okN, nodeIDs = pcall(C_Traits.GetTreeNodes, treeID)
        for _, nodeID in ipairs(okN and nodeIDs or {}) do
            local okI, ni = pcall(C_Traits.GetNodeInfo, configID, nodeID)
            if okI and ni then
                local ranks = ni.ranksPurchased or ni.activeRank or 0
                local group = ni.subTreeID or treeID
                if not byTree[group] then byTree[group] = 0; order[#order + 1] = group end
                byTree[group] = byTree[group] + ranks
                nodes[#nodes + 1] = { x = ni.posX or 0, ranks = ranks }
            end
        end
    end
    table.sort(order)
    local trees = {}
    for _, g in ipairs(order) do trees[#trees + 1] = byTree[g] end
    ns.specDebug[#ns.specDebug + 1] = format("talent system: %d tree(s), points %s", #trees, table.concat(trees, "/"))
    if #trees >= 3 then return trees end
    -- one big tree: split by position into 3 columns
    local minX, maxX
    for _, n in ipairs(nodes) do
        minX = (not minX or n.x < minX) and n.x or minX
        maxX = (not maxX or n.x > maxX) and n.x or maxX
    end
    if not minX or maxX <= minX then return nil end
    local cols = { 0, 0, 0 }
    for _, n in ipairs(nodes) do
        local c = math.min(3, math.floor((n.x - minX) / (maxX - minX + 1) * 3) + 1)
        cols[c] = cols[c] + n.ranks
    end
    ns.specDebug[#ns.specDebug + 1] = format("by position (left/middle/right): %d/%d/%d", cols[1], cols[2], cols[3])
    return cols
end

local function PlayerSpec()
    if specCache then return specCache end
    wipe(ns.specDebug)
    specPoints = nil
    -- Talent points in the new talent system (most reliable on Forever)
    local pts = TraitTreePoints()
    if pts then
        local best, bestPoints = nil, 0
        specPoints = 0
        for i = 1, math.min(3, #pts) do
            specPoints = specPoints + pts[i]
            if pts[i] > bestPoints then best, bestPoints = i, pts[i] end
        end
        if best then specCache = best; return best end
        ns.specDebug[#ns.specDebug + 1] = "no talent points spent yet"
        return nil   -- the caller uses the class default ("no talents yet")
    end
    -- Newer clients: the game tells us the spec directly (several API names)
    local getters = {
        { "GetPrimaryTalentTree", GetPrimaryTalentTree },
        { "C_SpecializationInfo.GetSpecialization", C_SpecializationInfo and C_SpecializationInfo.GetSpecialization },
        { "GetSpecialization", GetSpecialization },
    }
    for _, g in ipairs(getters) do
        if g[2] then
            local ok, idx = pcall(g[2])
            ns.specDebug[#ns.specDebug + 1] = g[1] .. " = " .. tostring(ok and idx or "error")
            if ok and type(idx) == "number" and idx > 0 and idx <= 4 then
                local class = select(2, UnitClass("player"))
                -- druids have 4 specs here: Balance, Feral, Guardian (bear), Restoration
                if class == "DRUID" and g[1] ~= "GetPrimaryTalentTree" then
                    idx = (idx == 3 and "2_BEAR") or (idx == 4 and 3) or idx
                end
                specCache = type(idx) == "number" and math.min(idx, 3) or idx
                return specCache
            end
        end
    end
    ns.specDebug[#ns.specDebug + 1] = format("talent trees found: %s, level %d",
        tostring(GetNumTalentTabs and GetNumTalentTabs()), UnitLevel("player"))
    local best, bestPoints = nil, 0
    local numTabs = (GetNumTalentTabs and GetNumTalentTabs()) or 0
    if numTabs > 0 then specPoints = 0 end
    for tab = 1, numTabs do
        local points, a, b = TreePoints(tab)
        ns.specDebug[#ns.specDebug + 1] = format("tree %d: %d points (talents %d, tree info %d)", tab, points, a, b)
        specPoints = specPoints + points
        if points > bestPoints then best, bestPoints = tab, points end
    end
    specCache = best   -- not cached when nothing found: talents may load a bit later
    return best
end
ns.PlayerSpec = function() specCache = nil; return PlayerSpec() end

-- Which weights to use, and a label for the tooltip
-- Spec picked by hand in the Gear tab (saved per character)
local function ChosenSpec()
    return ns.db and ns.db.specChoice and ns.CharKey and ns.db.specChoice[ns.CharKey()]
end

-- Choices for the Gear tab: nil = automatic, then each spec
function ns.SpecOptions()
    local class = select(2, UnitClass("player"))
    local out = { { key = nil, name = "Automatic" } }
    for i, n in ipairs(TREE_NAMES[class] or {}) do
        out[#out + 1] = { key = class .. "_" .. i, name = (class == "DRUID" and i == 2) and "Feral (cat)" or n }
        if class == "DRUID" and i == 2 then out[#out + 1] = { key = "DRUID_2_BEAR", name = "Guardian (bear)" } end
    end
    return out, ChosenSpec()
end

function ns.SetSpecChoice(key)
    ns.db.specChoice = ns.db.specChoice or {}
    ns.db.specChoice[ns.CharKey()] = key
    if ns.ResetUpgradeCache then ns.ResetUpgradeCache() end
end

-- ---------------------------------------------------------------------
--  Spell school damage ("Increases damage done by Fire spells...") counts
--  as Spell Power x how much of your damage is that school for your spec.
-- ---------------------------------------------------------------------
local SCHOOL_SHARE = {
    MAGE_1 = { ARCANE = 0.7, FROST = 0.5, FIRE = 0.3 },     MAGE_2 = { FIRE = 1, FROST = 0.15, ARCANE = 0.15 },
    MAGE_3 = { FROST = 1, FIRE = 0.15, ARCANE = 0.15 },
    WARLOCK_1 = { SHADOW = 1, FIRE = 0.3 },                  WARLOCK_2 = { SHADOW = 0.9, FIRE = 0.4 },
    WARLOCK_3 = { SHADOW = 0.8, FIRE = 0.6 },
    PRIEST_1 = { HOLY = 0.5, SHADOW = 0.4 },                 PRIEST_2 = { HOLY = 0.6, SHADOW = 0.3 },
    PRIEST_3 = { SHADOW = 1, HOLY = 0.1 },
    SHAMAN_1 = { NATURE = 0.9, FIRE = 0.3, FROST = 0.3 },    SHAMAN_2 = { NATURE = 0.4, FIRE = 0.3, FROST = 0.2 },
    SHAMAN_3 = { NATURE = 0.4, FIRE = 0.2, FROST = 0.2 },
    DRUID_1 = { NATURE = 0.6, ARCANE = 0.6 },                DRUID_3 = { NATURE = 0.3, ARCANE = 0.2 },
    PALADIN_1 = { HOLY = 0.5 },                              PALADIN_3 = { HOLY = 0.3 },
}

-- ---------------------------------------------------------------------
--  Hit you already have (talents + gear) vs. what you need. Past the cap,
--  more hit on gear is worth little. Caps: same-level mobs while leveling,
--  raid bosses at max level (Config.hitCap can change them).
-- ---------------------------------------------------------------------
local HIT_CAP = { leveling = { spell = 3, melee = 5 }, max = { spell = 16, melee = 9 } }

-- hit % from your talents, read from their text ("Chance to hit with all spells increased by 6%")
local function TalentHit(caster, mainSchool)
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return nil end
    local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
    if not ok or not configID then return nil end
    local okC, cfg = pcall(C_Traits.GetConfigInfo, configID)
    if not (okC and cfg and cfg.treeIDs) then return nil end
    local total = 0
    for _, treeID in ipairs(cfg.treeIDs) do
        local okN, nodes = pcall(C_Traits.GetTreeNodes, treeID)
        for _, nodeID in ipairs(okN and nodes or {}) do
            local okI, ni = pcall(C_Traits.GetNodeInfo, configID, nodeID)
            local rank = okI and ni and (ni.ranksPurchased or ni.currentRank or 0) or 0
            if rank > 0 and ni.entryIDs and ni.entryIDs[1] then
                local okE, entry = pcall(C_Traits.GetEntryInfo, configID, ni.entryIDs[1])
                local okD, def = pcall(C_Traits.GetDefinitionInfo, okE and entry and entry.definitionID)
                local spellID = okD and def and (def.spellID or def.overriddenSpellID)
                local okT, text = false, nil
                if spellID and C_Spell and C_Spell.GetSpellDescription then okT, text = pcall(C_Spell.GetSpellDescription, spellID) end
                if not (okT and type(text) == "string") and spellID and GetSpellDescription then okT, text = pcall(GetSpellDescription, spellID) end
                if okT and type(text) == "string" then
                    local low = text:lower()
                    local pct = tonumber(low:match("chance to hit[^%.]-by (%d+%.?%d*)%%") or low:match("hit chance increased by (%d+%.?%d*)%%"))
                    local bad = low:find("off%-hand") or low:find("trap") or low:find("to be hit")
                        or low:find("their chance to hit") or low:find("decreas")
                    if pct and not bad then
                        local school = low:match("with (%a+) spells")
                        local spells = low:find("spell") ~= nil
                        local counts
                        if school and school ~= "all" then counts = caster and mainSchool == school:upper()
                        elseif spells then counts = caster
                        else counts = true end   -- "Improves your chance to hit by 3%"
                        -- the text may describe rank 1 or the full talent; reading it as the full
                        -- talent errs on the safe side (hit keeps more of its value, never less)
                        if counts then total = total + pct * rank / math.max(rank, ni.maxRanks or rank) end
                    end
                end
            end
        end
    end
    return total
end

-- hit % on the gear you wear
-- Second value: true when a worn item's stats aren't loaded yet (the total is
-- then too low; the caller must not remember the result).
local function GearHit()
    local total, incomplete = 0, false
    for slot = 1, 18 do
        local link = GetInventoryItemLink("player", slot)
        if link and ns.ItemStats then
            local stats, complete = ns.ItemStats(link)
            if not complete then incomplete = true end
            total = total + (stats.HIT or 0)
        end
    end
    return total, incomplete
end

-- the last hit numbers the game let us read (in combat and dungeons they can
-- be "secret": an addon may not even compare them, see ns.IsSecret)
local lastGameHit = {}
local function CurrentHit(caster, mainSchool)
    -- the game's own number (talents + gear) when this client has it
    local api, got, hidden = 0, false, false
    local function Add(ok, v)
        if not ok then return end
        if ns.IsSecret(v) then hidden = true; return end
        if type(v) == "number" and v > 0 then api, got = api + v, true end
    end
    local f = caster and GetSpellHitModifier or GetHitModifier
    if f then Add(pcall(f)) end
    if GetCombatRatingBonus then
        local cr = caster and CR_HIT_SPELL or CR_HIT_MELEE
        if cr then Add(pcall(GetCombatRatingBonus, cr)) end
    end
    local side = caster and "spell" or "melee"
    if hidden then
        -- hidden right now: use the last number we could read, else talents + gear
        if lastGameHit[side] then return lastGameHit[side], "game" end
    elseif got then
        lastGameHit[side] = api
        return api, "game"
    end
    -- otherwise: your talents + your gear (not cached while the game's number is
    -- only hidden: it's read again once it's visible)
    local gear, incomplete = GearHit()
    return (TalentHit(caster, mainSchool) or 0) + gear, "talents", incomplete or hidden
end

function ns.HitInfo(weights, key)
    weights = weights or {}
    local caster = (weights.SP or 0) >= 0.5 and (weights.AP or 0) < 0.3
    local mainSchool
    for school, f in pairs(key and SCHOOL_SHARE[key] or {}) do if f >= 0.9 then mainSchool = school end end
    local caps = (C.hitCap or HIT_CAP)[UnitLevel("player") < (C.levelCap or 60) and "leveling" or "max"]
    local cap = caster and caps.spell or caps.melee
    local have, from, incomplete = CurrentHit(caster, mainSchool)
    local left = cap - have
    local factor = left <= 0 and 0.15 or (left < 1 and 0.5 or 1)
    return { have = have, cap = cap, factor = factor, caster = caster, from = from, incomplete = incomplete }
end

-- Ranks you have in a talent, by its name: rank, max ranks (nil = can't read talents)
local function TalentRank(talentName)
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return nil end
    local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
    if not ok or not configID then return nil end
    local okC, cfg = pcall(C_Traits.GetConfigInfo, configID)
    if not (okC and cfg and cfg.treeIDs) then return nil end
    local want = talentName:lower()
    for _, treeID in ipairs(cfg.treeIDs) do
        local okN, nodes = pcall(C_Traits.GetTreeNodes, treeID)
        for _, nodeID in ipairs(okN and nodes or {}) do
            local okI, ni = pcall(C_Traits.GetNodeInfo, configID, nodeID)
            if okI and ni and ni.entryIDs and ni.entryIDs[1] then
                local okE, entry = pcall(C_Traits.GetEntryInfo, configID, ni.entryIDs[1])
                local okD, def = pcall(C_Traits.GetDefinitionInfo, okE and entry and entry.definitionID)
                local spellID = okD and def and (def.spellID or def.overriddenSpellID)
                local name
                if spellID and C_Spell and C_Spell.GetSpellName then local okS, n = pcall(C_Spell.GetSpellName, spellID); name = okS and n end
                if not name and spellID and GetSpellInfo then local okS, n = pcall(GetSpellInfo, spellID); name = okS and n end
                if type(name) == "string" and name:lower() == want then
                    return ni.ranksPurchased or ni.currentRank or 0, ni.maxRanks or 1   -- zero-ok: talent not taken
                end
            end
        end
    end
    -- every talent of your class is in your tree, so not finding it means the
    -- name didn't match: unknown, and the stat keeps its full value
    return nil
end
ns.TalentRank = TalentRank

-- Stats that depend on a talent (Config.talentStatAdjust): e.g. Affliction crit
-- is worth much less without Pandemic (DoT crits only get big with it).
local function TalentStatAdjust(w, key)
    local list = C.talentStatAdjust and C.talentStatAdjust[key]
    if not list then return end
    local base = {}
    for k, v in pairs(w) do base[k] = v end
    local ranks = {}
    for _, t in ipairs(list) do
        if ranks[t.talent] == nil then
            local r, m = TalentRank(t.talent)
            ranks[t.talent] = r and math.min(1, r / math.max(1, m)) or false   -- false: talents can't be read
        end
        local frac = ranks[t.talent]
        if frac then
            if t.without and w[t.stat] then
                w[t.stat] = w[t.stat] * (t.without + (1 - t.without) * frac)
            elseif t.pct and w[t.stat] then
                w[t.stat] = w[t.stat] * (1 + t.pct * frac) / (1 + t.pct)
            elseif t.convert and w[t.convert] then
                local share = 0
                for to, ratio in pairs(t.to) do share = share + ratio * (base[to] or 0) end
                w[t.convert] = math.max(0, w[t.convert] - (1 - frac) * share)
            end
        end
    end
end

local adjCache = {}
local function Adjust(weights, key)
    if not weights then return nil end
    local ck = tostring(key) .. ":" .. tostring(weights)
    if adjCache[ck] then return adjCache[ck].w, adjCache[ck].hit end
    local hit = weights.HIT and ns.HitInfo(weights, key) or nil
    local w = {}
    for k, v in pairs(weights) do w[k] = v end
    if hit and hit.factor < 1 then w.HIT = weights.HIT * hit.factor end
    TalentStatAdjust(w, key)
    -- "chance on hit" procs only count for specs that hit things in melee:
    -- not casters or healers, not hunters (ranged), Feral druids: see below
    -- (Config.feralWeaponProcs)
    local caster = (weights.SP or 0) >= 0.5 and (weights.AP or 0) < 0.3
    local skip = caster or (weights.HEAL or 0) >= 0.5 or tostring(key):find("^HUNTER")
    -- Feral: procs on rings and trinkets fire in cat / bear form; weapon procs
    -- only if Config.feralWeaponProcs says this client fires them in forms
    local feral = tostring(key):find("^DRUID_2") ~= nil
    if not skip then
        local procDPS = w.DPS or ((w.AP or 0) * 14)   -- zero-ok: no melee value at all means procs are worth nothing
        w.PROCDPS = procDPS
        if not feral or C.feralWeaponProcs then w.WPROCDPS = procDPS end
        for _, stat in ipairs({ "STR", "AGI", "STA", "AP", "ARMOR" }) do
            if w[stat] then
                w["PROC_" .. stat] = w[stat]
                if not feral or C.feralWeaponProcs then w["WPROC_" .. stat] = w[stat] end
            end
        end
    end
    local share = key and SCHOOL_SHARE[key]
    if share and weights.SP then
        for school, f in pairs(share) do w["SP_" .. school] = weights.SP * f end
    end
    -- worn gear not loaded yet: the hit total is too low, so work it out again next time
    if not (hit and hit.incomplete) then adjCache[ck] = { w = w, hit = hit } end
    return w, hit
end

function ns.UpgradeSpec()
    local class = select(2, UnitClass("player"))
    local chosen = ChosenSpec()
    local key = C.upgradeSpec or chosen      -- a spec picked in FLAG always wins
    local tab, guessed, coach
    local detected
    if not key then detected = PlayerSpec() end
    -- Talent Compass installed: use the build you picked there, but only while your
    -- own talents don't show a spec yet (under 10 points, or no talent data), or
    -- when it is the same tree your talents show (it can add e.g. bear vs cat).
    -- Your real talents beat an old pick: 31 points in Feral is a Feral druid,
    -- even if you once picked "Restoration PvP" in Talent Compass.
    local getBuild = TalentCompass_GetBuild or TalentCoach_GetBuild
    if not key and getBuild then
        local ok, b = pcall(getBuild)
        if ok and type(b) == "table" and b.picked and tonumber(b.tree) then
            local detectedTree = detected == "2_BEAR" and 2 or detected
            local talentsClear = detected ~= nil and specPoints ~= nil and specPoints >= 10
            if not talentsClear or tonumber(b.tree) == detectedTree then
                key = (class == "DRUID" and b.tank) and "DRUID_2_BEAR" or (class .. "_" .. b.tree)
                coach = b.name
            end
        end
    end
    if not key then
        tab = detected
        if not tab then tab, guessed = C.defaultSpec and C.defaultSpec[class], true end   -- no talents yet
        key = tab and (class .. "_" .. tab)
    else
        tab = key:match("_(%d_BEAR)$") or tonumber(key:match("_(%d)"))
    end
    if tab == "2_BEAR" then tab = 2; key = "DRUID_2_BEAR" end
    -- Under the level cap: the leveling set (more Stamina, armor and mana)
    local leveling = UnitLevel("player") < (C.levelCap or 60) and C.statWeightsLeveling
    local weights = key and ((leveling and leveling[key]) or C.statWeights[key])
    local name = tab and TREE_NAMES[class] and TREE_NAMES[class][tab]
    if key == "DRUID_2_BEAR" then name = "Guardian (bear)" end
    local info = { spec = name, leveling = leveling and true or false, picked = chosen and true or false, guessed = guessed,
                   coach = coach }
    if guessed and name then name = name .. ", no talents yet" end
    if leveling and name then name = name .. ", leveling" end
    if chosen and name then name = name .. " (your pick)" end
    if coach and not chosen and name then name = name .. " (Talent Compass: " .. coach .. ")" end
    local hit
    weights, hit = Adjust(weights, key)
    info.key, info.hit = key, hit
    return weights, name, info
end

-- equip location -> inventory slot(s) it can go in
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
    INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
    -- trinkets, relics, shirts and tabards are skipped: their value isn't in their stats
}

-- What each class can use (vanilla rules). Armor: highest type. Weapons: subclass IDs.
local ARMOR_MAX = { WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3, ROGUE = 2, DRUID = 2,
                    MAGE = 1, PRIEST = 1, WARLOCK = 1 }
local SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local WEAPONS = {
    WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 },
    PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
    HUNTER  = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 },
    ROGUE   = { 2, 3, 4, 7, 13, 15, 16, 18 },
    PRIEST  = { 4, 10, 15, 19 },
    SHAMAN  = { 0, 1, 4, 5, 10, 13, 15 },
    MAGE    = { 7, 10, 15, 19 },
    WARLOCK = { 7, 10, 15, 19 },
    DRUID   = { 4, 5, 10, 13, 15 },
}
local DUAL_WIELD = { WARRIOR = true, ROGUE = true, HUNTER = true }

local function PlayerClass() return select(2, UnitClass("player")) end

local function CanUse(classID, subClassID, equipLoc)
    local class = PlayerClass()
    if classID == 4 then   -- armor
        if equipLoc == "INVTYPE_SHIELD" or subClassID == 6 then return SHIELD[class] or false end
        if subClassID and subClassID >= 1 and subClassID <= 4 then return subClassID <= (ARMOR_MAX[class] or 1) end
        return subClassID == 0   -- rings, necks, misc
    elseif classID == 2 then   -- weapons
        for _, id in ipairs(WEAPONS[class] or {}) do if id == subClassID then return true end end
        return false
    end
    return false
end

local function GetStats(link)
    if C_Item and C_Item.GetItemStats then return C_Item.GetItemStats(link) end
    if GetItemStats then return GetItemStats(link) end
end

-- Readable stat names for the tooltip
local STAT_NAMES = {
    STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit",
    AP = "Attack Power", RAP = "Ranged Attack Power", SP = "Spell Power", HEAL = "Healing",
    DPS = "Weapon DPS", ARMOR = "Armor", CRIT = "% Crit", HIT = "% Hit",
    SPELLCRIT = "% Spell crit", SPELLHIT = "% Spell hit", MP5 = "Mana per 5 sec",
    DEF = "Defense", DODGE = "% Dodge", PARRY = "% Parry", BLOCK = "% Block", BLOCKVALUE = "Block value",
    HASTE = "% Haste", EXPERTISE = "% Expertise", RDPS = "Ranged weapon DPS", WAND = "Wand DPS",
    FERALAP = "Feral Attack Power",
    PROCDPS = "Proc damage per sec (est.)", WPROCDPS = "Proc damage per sec (est.)",
    WPROC_STR = "Strength from proc (avg)", WPROC_AGI = "Agility from proc (avg)", WPROC_STA = "Stamina from proc (avg)",
    WPROC_AP = "Attack Power from proc (avg)", WPROC_ARMOR = "Armor from proc (avg)", PROC_STR = "Strength from proc (avg)", PROC_AGI = "Agility from proc (avg)",
    PROC_STA = "Stamina from proc (avg)", PROC_AP = "Attack Power from proc (avg)", PROC_ARMOR = "Armor from proc (avg)",
    SP_ARCANE = "Arcane spell damage", SP_FIRE = "Fire spell damage", SP_FROST = "Frost spell damage",
    SP_NATURE = "Nature spell damage", SP_SHADOW = "Shadow spell damage", SP_HOLY = "Holy spell damage",
}

-- "Equip:" lines GetItemStats doesn't report (spell school damage and
-- older-style effects) - read from the item's tooltip
local scanTip
local function TooltipLines(link)
    local lines = {}
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
        if ok and data and data.lines then
            for _, l in ipairs(data.lines) do
                if type(l.leftText) == "string" then lines[#lines + 1] = l.leftText end
            end
            return lines
        end
    end
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "FLAGScanTip", nil, "GameTooltipTemplate")
        scanTip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
    end
    scanTip:ClearLines()
    if not pcall(scanTip.SetHyperlink, scanTip, link) then return lines end
    for i = 2, scanTip:NumLines() do
        local fs = _G["FLAGScanTipTextLeft" .. i]
        local t = fs and fs:GetText()
        if type(t) == "string" then lines[#lines + 1] = t end
    end
    return lines
end
ns.TooltipLines = TooltipLines

local EQUIP_PATTERNS = {
    -- (first match per line wins: the specific wordings come before the general ones)
    { "[Aa]ttack [Pp]ower in [Cc]at", "FERALAP_LINE" },   -- "+120 Attack Power in Cat, Bear... forms only": druid forms only
    { "healing done by up to (%d+) and damage done by up to (%d+)", "HEAL_SP" },
    { "damage done by (%a+) spells and effects by up to (%d+)", "SCHOOL" },
    { "damage and healing done by magical spells and effects by up to (%d+)", "SP" },
    { "healing done by spells and effects by up to (%d+)", "HEAL" },
    { "chance to hit with spells by (%d+%.?%d*)%%", "HIT" },
    { "chance to get a critical strike with spells by (%d+%.?%d*)%%", "CRIT" },
    { "chance to hit by (%d+%.?%d*)%%", "HIT" },
    { "chance to get a critical strike by (%d+%.?%d*)%%", "CRIT" },
    { "(%d+) mana per 5 sec", "MP5" },
    { "^Equip: %+(%d+) [Rr]anged [Aa]ttack [Pp]ower", "RAP" },
    { "^Equip: %+(%d+) Attack Power", "AP" },
    { "[Ii]ncreases attack power by (%d+)", "AP" },
    { "[Ii]ncreased [Dd]efense %+(%d+)", "DEF" },
    { "[Ii]ncreases defense rating by (%d+)", "DEF" },
    { "block value of your shield by (%d+)", "BLOCKVALUE" },
    { "chance to dodge an attack by (%d+%.?%d*)%%", "DODGE" },
    { "chance to parry an attack by (%d+%.?%d*)%%", "PARRY" },
    { "chance to block attacks with a shield by (%d+%.?%d*)%%", "BLOCK" },
}
-- "Chance on hit:" effects, as an estimate. Most melee procs of this era fire
-- about once a minute (1 per minute, whatever the weapon speed):
--   damage  -> extra damage per second (PROCDPS)
--   a stat for N sec -> that stat x N/60 on average (PROC_STR, PROC_AGI...)
-- Only specs that melee get credit for them (see Adjust).
local PROC_PER_MIN = 1
local PROC_STAT = { strength = "STR", agility = "AGI", stamina = "STA", ["attack power"] = "AP", armor = "ARMOR" }
local function ProcEffect(line, out, weapon)
    -- weapon procs are kept apart (WPROC...): in cat / bear form the weapon isn't swung
    local pre = weapon and "W" or ""
    local l = line:lower()
    local per, every, dur = l:match("(%d+) [%a ]-damage every ([%d%.]+) sec[%a ]- for (%d+) sec")
    local dmg
    if per then
        dmg = tonumber(per) * (tonumber(dur) / math.max(0.5, tonumber(every)))
    else
        local lo, hi = l:match("(%d+) to (%d+) [%a ]-damage")
        if lo then dmg = (tonumber(lo) + tonumber(hi)) / 2
        else
            local one = l:match("for (%d+) [%a ]-damage") or l:match("deals (%d+) [%a ]-damage") or l:match("(%d+) [%a]+ damage")
            if one then dmg = tonumber(one) end
        end
    end
    if dmg then
        out[pre .. "PROCDPS"] = (out[pre .. "PROCDPS"] or 0) + dmg * PROC_PER_MIN / 60
        return
    end
    -- "increases your Strength by 100 for 10 sec" / "+100 Strength for 10 sec"
    local stat, n, secs = l:match("increases? your ([%a ]-) by (%d+) for (%d+) sec")
    if not stat then n, stat, secs = l:match("%+(%d+) ([%a ]-) for (%d+) sec") end
    local key = stat and PROC_STAT[stat:gsub("%s+$", "")]
    if key then
        local k = pre .. "PROC_" .. key
        out[k] = (out[k] or 0) + tonumber(n) * math.min(1, tonumber(secs) * PROC_PER_MIN / 60)
    end
end

local function EquipEffects(link, out)
    local ok, lines = pcall(TooltipLines, link)
    if not ok then return end
    for _, line in ipairs(lines) do
        if line:find("Chance on hit:") then
            local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
            local okI, _, _, _, _, _, classID = false, nil, nil, nil, nil, nil, nil
            if instant then okI, _, _, _, _, _, classID = pcall(instant, link) end
            pcall(ProcEffect, line, out, okI and classID == 2)
        end
        if line:find("Equip:") then
            for _, p in ipairs(EQUIP_PATTERNS) do
                local a, b = line:match(p[1])
                if a then
                    if p[2] == "SCHOOL" then
                        local key = "SP_" .. a:upper()
                        out[key] = (out[key] or 0) + tonumber(b)
                    elseif p[2] == "FERALAP_LINE" then
                        -- feral attack power: the lookup's FERALAP has it; if not, read it.
                        -- Never plain AP (a warrior can't use it)
                        local n = tonumber(line:match("%+(%d+) [Aa]ttack [Pp]ower"))
                        if n and out.AP == n and not out.FERALAP then out.AP = nil end   -- lookup filed it as plain AP
                        if n and not out.FERALAP then out.FERALAP = n end
                    elseif p[2] == "HEAL_SP" then
                        if not out.HEAL then out.HEAL = tonumber(a) end
                        if not out.SP then out.SP = tonumber(b) end
                    elseif not out[p[2]] then     -- GetItemStats already had it: don't count twice
                        out[p[2]] = tonumber(a)
                    end
                    break
                end
            end
        end
    end
end

-- Every item's stats = the game's stat lookup, cross-checked with the stat lines
-- the player sees in the tooltip. The lookup can miss stats - random suffixes
-- ("of Agility", "of the Monkey"), Forever changes - so any stat it lacks (or
-- shows lower) is taken from the tooltip. Applies to every item, worn or not.
local TOOLTIP_STATS = {
    ["strength"] = "ITEM_MOD_STRENGTH_SHORT", ["agility"] = "ITEM_MOD_AGILITY_SHORT",
    ["stamina"] = "ITEM_MOD_STAMINA_SHORT", ["intellect"] = "ITEM_MOD_INTELLECT_SHORT",
    ["spirit"] = "ITEM_MOD_SPIRIT_SHORT",
    ["critical strike"] = "ITEM_MOD_CRIT_RATING_SHORT", ["critical strike rating"] = "ITEM_MOD_CRIT_RATING_SHORT",
    ["hit"] = "ITEM_MOD_HIT_RATING_SHORT", ["hit rating"] = "ITEM_MOD_HIT_RATING_SHORT",
    ["haste"] = "ITEM_MOD_HASTE_RATING_SHORT", ["haste rating"] = "ITEM_MOD_HASTE_RATING_SHORT",
    ["attack power"] = "ITEM_MOD_ATTACK_POWER_SHORT", ["spell power"] = "ITEM_MOD_SPELL_POWER_SHORT",
    ["defense"] = "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", ["defense rating"] = "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT",
    ["dodge"] = "ITEM_MOD_DODGE_RATING_SHORT", ["dodge rating"] = "ITEM_MOD_DODGE_RATING_SHORT",
    ["parry"] = "ITEM_MOD_PARRY_RATING_SHORT", ["parry rating"] = "ITEM_MOD_PARRY_RATING_SHORT",
    ["block"] = "ITEM_MOD_BLOCK_RATING_SHORT", ["block rating"] = "ITEM_MOD_BLOCK_RATING_SHORT",
    ["mana per 5 sec"] = "ITEM_MOD_MANA_REGENERATION_SHORT",
}
local RatingKinds   -- defined below (needs Clean and TooltipLines)
local function Clean(line)
    return (line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("[%s%.]+$", ""))
end
local function TooltipStats(link)
    local ok, lines = pcall(TooltipLines, link)
    if not ok or type(lines) ~= "table" or #lines == 0 then return nil end
    local out = {}
    for _, raw in ipairs(lines) do
        local line = Clean(raw)
        local n, stat = line:match("^%+(%d+) (.+)$")
        local key = stat and TOOLTIP_STATS[stat:lower()]
        if key then out[key] = (out[key] or 0) + tonumber(n) end
        local armor = line:match("^(%d+) Armor$")
        if armor then out.RESISTANCE0_NAME = tonumber(armor) end
    end
    return out
end
-- Second value: true when the tooltip was read (the stats are complete). False =
-- not loaded yet / no tooltip: only the lookup's numbers, which can be empty.
local function StatsOf(link)
    local raw = GetStats(link)
    local info = ns.GetItemInfo or GetItemInfo
    if not (info and info(link)) then return raw, false end  -- not loaded yet: ask again later
    local tip = TooltipStats(link)
    if not tip then return raw, false end
    local out = {}
    for k, v in pairs(raw or {}) do out[k] = v end
    for k, v in pairs(tip) do
        if type(out[k]) ~= "number" or out[k] < v then out[k] = v end
    end
    return out, true
end

-- Per stat, what the tooltip shows: "percent" ("...by 2%") or "rating" ("+28 Critical Strike").
local PCT_PATTERNS = {
    CRIT = { "critical strike.-%d+%.?%d*%%", "to crit.-%d+%.?%d*%%" }, HIT = { "to hit.-%d+%.?%d*%%" },
    DODGE = { "dodge.-%d+%.?%d*%%" }, PARRY = { "parry.-%d+%.?%d*%%" }, BLOCK = { "block.-%d+%.?%d*%%" },
    HASTE = { "haste.-%d+%.?%d*%%", "attack speed by %d+%.?%d*%%", "casting speed by %d+%.?%d*%%" },
}
local RATING_NAMES = {
    CRIT = "critical strike", HIT = "hit", DODGE = "dodge", PARRY = "parry", BLOCK = "block", HASTE = "haste",
}
function RatingKinds(link)
    local kind, pct = {}, {}
    local ok, lines = pcall(TooltipLines, link)
    if not ok or type(lines) ~= "table" then return kind, pct end
    for _, raw in ipairs(lines) do
        local l = Clean(raw):lower()
        -- percent: only the item's own "Equip:" lines (not set bonuses, Use
        -- effects or procs, which aren't part of the looked-up number)
        local equip = l:find("^equip:") ~= nil
        for stat, pats in pairs(PCT_PATTERNS) do
            if equip and kind[stat] ~= "rating" then
                for _, pat in ipairs(pats) do
                    if l:find(pat) then
                        kind[stat] = "percent"
                        -- the % the line itself states ("by 1%"): on Forever the stat
                        -- lookup can give the RATING for it (14), not the 1
                        -- (decimals too: "by 0.5%" is 0.5, not 5)
                        local NUM = "%d+%.?%d*%%"
                        local n = tonumber(l:match(pat:sub(1, #pat - #NUM) .. "(%d+%.?%d*)%%"))
                        if n then pct[stat] = (pct[stat] or 0) + n end
                        break
                    end
                end
            end
            -- an explicit rating line always wins: the looked-up number is that rating
            local name = RATING_NAMES[stat]
            if l:find("^%+%d+ " .. name .. "$") or l:find("^%+%d+ " .. name .. " rating$")
                or l:find(name .. " rating by %d+") then
                kind[stat] = "rating"
            end
        end
    end
    return kind, pct
end

-- An item's stats as { STR = 10, SP = 12, ... } (only stats we know).
-- Second value: complete (true) or not (item/tooltip not loaded yet). Only
-- complete results are remembered, so "no stats yet" is never cached.
local statCache = {}
local function ShortStats(link)
    if not link then return {}, false end
    if statCache[link] then return statCache[link], true end
    local raw, complete = StatsOf(link)
    if not raw then return {}, false end   -- not loaded yet: don't remember "no stats"
    local out = {}
    for key, value in pairs(raw) do
        local short = STAT_KEYS[key]
        if short and type(value) == "number" then out[short] = (out[short] or 0) + value end
    end
    EquipEffects(link, out)
    -- "+N damage and healing" / "+N Spell Power" heals for N too. The stat
    -- weights (from Pawn) keep damage (SP) and healing (HEAL) apart, so such
    -- an item counts as both; healers otherwise valued it as damage only.
    -- Not for damage-only wordings (one school, "damage done by up to").
    if out.SP and not out.HEAL then
        local heals = raw.ITEM_MOD_SPELL_POWER_SHORT ~= nil
        if not heals then
            local okL, lines = pcall(TooltipLines, link)
            for _, l in ipairs(okL and type(lines) == "table" and lines or {}) do
                local low = Clean(l):lower()
                if low:find("damage and healing") or low:find("^%+%d+ spell power$") then heals = true; break end
            end
        end
        if heals then out.HEAL = out.SP end
    end
    -- The game's lookup uses the same key for "2% crit" (classic items) and
    -- "28 Critical Strike rating" (Forever items). The tooltip says which it
    -- is: a "by N%" line = percent, a "+N Critical Strike" / "rating" line =
    -- rating (converted, however small: +4 Hit rating is 0.4%, not 4%).
    -- Only when the tooltip says neither: small numbers are taken as %.
    local kind, pct = RatingKinds(link)
    -- a "by N%" line the lookup and the wordings above both missed: still counts
    for k, v in pairs(pct) do
        if kind[k] == "percent" and not out[k] and (C.ratingPerPercent or {})[k] then out[k] = v end
    end
    for k, perPct in pairs(C.ratingPerPercent or {}) do
        if out[k] then
            if kind[k] == "rating" or (kind[k] == nil and out[k] > 4) then out[k] = out[k] / perPct
            elseif kind[k] == "percent" and pct[k] then
                -- the tooltip says "by N%": that N is the truth. Replace only the
                -- lookup's part (it can be the rating, e.g. 14 for 1% crit);
                -- procs and other effects counted in out[k] stay.
                local looked = 0
                for key, value in pairs(raw) do
                    if STAT_KEYS[key] == k and type(value) == "number" then looked = looked + value end
                end
                out[k] = out[k] - looked + (looked > 0 and pct[k] or 0)
                if out[k] < pct[k] then out[k] = pct[k] end
            end
        end
    end
    -- Weapon DPS: ranged weapons and wands are their own stats
    if out.DPS then
        local _, _, _, _, _, _, _, _, equipLoc, _, _, _, subClassID = ns.GetItemInfo(link)
        if equipLoc == "INVTYPE_RANGED" or equipLoc == "INVTYPE_RANGEDRIGHT" or equipLoc == "INVTYPE_THROWN" then
            out[subClassID == 19 and "WAND" or "RDPS"], out.DPS = out.DPS, nil
        end
    end
    if complete then statCache[link] = out end
    return out, complete
end

-- Score of one item for your spec (nil = can't tell). Gear with no stats found
-- and no tooltip to check is unknown, not 0 ("+100%" vs a worn cloak).
local scoreCache = {}
function ns.ItemScore(link)
    if not link then return nil end
    if scoreCache[link] then return scoreCache[link] end
    local weights = C.statWeights and ns.UpgradeSpec()
    if not weights or not StatsOf(link) then return nil end
    -- not loaded yet: the stat lookup alone can miss stats (random suffixes)
    -- that only the tooltip shows, so the score would be too low
    local info = ns.GetItemInfo or GetItemInfo
    if not (info and info(link)) then return nil end
    local stats, complete = ShortStats(link)
    if not complete and next(stats) == nil then return nil end
    local score = 0
    for short, value in pairs(stats) do
        if weights[short] then score = score + value * weights[short] end
    end
    if complete then scoreCache[link] = score end
    return score
end

-- Why: stat differences between this item and what it replaces, with the
-- score each difference adds or removes. Sorted biggest effect first.
local function StatDiff(link, replaced)
    local weights = ns.UpgradeSpec() or {}
    local new, old = ShortStats(link), {}
    for _, eq in ipairs(replaced) do
        for k, v in pairs(ShortStats(eq)) do old[k] = (old[k] or 0) + v end
    end
    local diff = {}
    local seen = {}
    for _, t in ipairs({ new, old }) do
        for k in pairs(t) do
            if not seen[k] then
                seen[k] = true
                local d = (new[k] or 0) - (old[k] or 0)
                if d ~= 0 then
                    diff[#diff + 1] = { stat = k, name = STAT_NAMES[k] or k, change = d,
                                        points = d * (weights[k] or 0), counts = (weights[k] or 0) > 0 }
                end
            end
        end
    end
    table.sort(diff, function(a, b) return math.abs(a.points) > math.abs(b.points) end)
    return diff
end

-- Where an item goes ("INVTYPE_WEAPON"...). GetItemInfoInstant always knows,
-- even before the item's data is loaded; nil only when no API can tell.
local function EquipLocOf(link)
    if not link then return nil end
    local instant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    if instant then
        local ok, _, _, _, loc = pcall(instant, link)
        if ok and loc and loc ~= "" then return loc end
    end
    return (select(9, ns.GetItemInfo(link)))
end

-- A weapon's score in one slot: in the off hand its damage counts half
-- (off-hand hits do 50% in vanilla, more with Dual Wield Specialization).
-- Without this two 1-handers always beat a 2-hander of the same level.
local function SlotScore(link, slot, base)
    if slot ~= 17 or not base or not link then return base end
    local w = ns.UpgradeSpec()
    local dps = ShortStats(link).DPS
    if not (w and w.DPS and dps) then return base end
    return base - dps * w.DPS * (1 - (C.offHandDamage or 0.5))
end

-- Is this item an upgrade? Returns a table or nil (second value true = nil
-- only because item data isn't loaded yet: ask again, don't decide):
--   { pct = +12, score, vs = equipped link or nil, levelReq, later = true if you need more levels }
local upgradeCache = {}
function ns.UpgradeInfo(link)
    if not (link and ns.db and ns.db.checkUpgrades ~= false) then return nil end
    if upgradeCache[link] ~= nil then return upgradeCache[link] or nil end
    local result = false
    local itemName, _, _, _, reqLevel, _, _, _, equipLoc, _, _, classID, subClassID = ns.GetItemInfo(link)
    if not itemName then return nil, true end   -- not loaded yet: ask again later, don't cache
    local slots = equipLoc and SLOTS[equipLoc]
    if slots and CanUse(classID, subClassID, equipLoc) then
        local score = ns.ItemScore(link)
        -- stats not loaded yet: don't cache (no weights at all is not "loading")
        if not score then return nil, ns.UpgradeSpec() ~= nil end
        if score > 0 then
            local class = PlayerClass()
            local candidates = slots
            local mainHand = GetInventoryItemLink("player", 16)
            local mainLoc = mainHand and EquipLocOf(mainHand)
            -- a worn weapon we can't place yet: the guards below need it, ask again later
            if mainHand and not mainLoc then return nil, true end
            if equipLoc == "INVTYPE_WEAPON" then
                local offHand = GetInventoryItemLink("player", 17)
                local offLoc = offHand and EquipLocOf(offHand)
                if offHand and not offLoc then return nil, true end
                -- the off-hand slot only counts for a dual-wielder whose off hand is empty or a weapon
                -- (not a shield/held item), and never while a two-hander is worn
                local offOK = DUAL_WIELD[class] and mainLoc ~= "INVTYPE_2HWEAPON"
                    and (not offHand or offLoc == "INVTYPE_WEAPON" or offLoc == "INVTYPE_WEAPONOFFHAND")
                candidates = offOK and { 16, 17 } or { 16 }
            end
            local eqScore, vs
            local replaced = {}
            local others = {}    -- rings / trinkets / dual wield: the other slot too ({ vs, pct })
            if equipLoc == "INVTYPE_2HWEAPON" then
                -- a two-hander replaces main hand AND off hand
                local offHand = GetInventoryItemLink("player", 17)
                local mScore, oScore = 0, 0
                if mainHand then mScore = ns.ItemScore(mainHand) end
                if offHand then oScore = SlotScore(offHand, 17, ns.ItemScore(offHand)) end
                if mScore == nil or oScore == nil then return nil, true end   -- a worn weapon isn't loaded yet: ask again
                eqScore = mScore + oScore
                vs = mainHand
                replaced = { mainHand, offHand }
            elseif candidates[1] == 17 and mainLoc == "INVTYPE_2HWEAPON" then
                eqScore = nil   -- off-hand vs a two-hander: can't compare fairly
            else
                -- the slot where it gains the most (rings: the weakest one; dual
                -- wield: an off-hand weapon's damage only counts half there)
                local best, newScore
                local each = {}
                for _, slot in ipairs(candidates) do
                    local eq = GetInventoryItemLink("player", slot)
                    local s = 0
                    if eq then
                        s = SlotScore(eq, slot, ns.ItemScore(eq))
                        if s == nil then return nil, true end   -- worn item not loaded yet: don't cache, ask again
                    end
                    local n = SlotScore(link, slot, score)
                    each[#each + 1] = { eq = eq, s = s, n = n }
                    if not best or n - s > best then best, eqScore, vs, newScore = n - s, s, eq, n end
                end
                score = newScore or score
                replaced = { vs }
                for _, e in ipairs(each) do
                    if e.eq and e.eq ~= vs and e.s > 0 then
                        others[#others + 1] = { vs = e.eq, pct = (e.n - e.s) / e.s * 100 }
                    end
                end
            end
            if eqScore then
                local pct = eqScore > 0 and (score - eqScore) / eqScore * 100 or 100
                local level = UnitLevel("player")
                result = { pct = pct, score = score, eqScore = eqScore, vs = vs, levelReq = reqLevel,
                           later = (reqLevel or 0) > level, diff = StatDiff(link, replaced), replaced = replaced,
                           others = others }
            end
        end
    end
    upgradeCache[link] = result
    return result or nil
end

-- For the Gear tab
ns.ShortStats, ns.StatNames = ShortStats, STAT_NAMES
ns.ItemStats = ShortStats
ns.CanUseGear, ns.GearSlots = CanUse, SLOTS

-- Stat order for a spec, best first, as "value of 1 point on gear" (the Gear >
-- Stat values list). Hit already covered by your talents/gear drops down.
-- Global so Talent Compass shows the same order: FLAG_StatOrder("DRUID_2", true)
local ORDER_LABEL = { STR = "Strength", AGI = "Agility", STA = "Stamina", INT = "Intellect", SPI = "Spirit",
    SP = "Spell Power", HEAL = "Healing Power", AP = "Attack Power", CRIT = "Critical Strike", HIT = "Hit",
    HASTE = "Haste", MP5 = "Mana per 5", DEF = "Defense", DODGE = "Dodge", PARRY = "Parry", BLOCK = "Block",
    BLOCKVALUE = "Block Value", ARMOR = "Armor" }
function FLAG_StatOrder(key, leveling, count)
    if type(key) ~= "string" then return nil end
    local base = (leveling and C.statWeightsLeveling and C.statWeightsLeveling[key]) or (C.statWeights and C.statWeights[key])
    if not base then return nil end
    local w = Adjust(base, key)
    local rating, list = C.ratingPerPercent or {}, {}
    for k, v in pairs(w) do
        if ORDER_LABEL[k] and v > 0 then list[#list + 1] = { name = ORDER_LABEL[k], v = rating[k] and v / rating[k] or v } end
    end
    table.sort(list, function(a, b) return a.v > b.v end)
    local out = {}
    for i = 1, math.min(count or 6, #list) do out[i] = list[i].name end
    return out
end

-- Weights for any spec of your class (the AH upgrade finder can look at a spec
-- you don't play yet). key = "DRUID_3" etc.; nil = your current spec.
function ns.WeightsForSpec(key)
    if not key then
        local w, name = ns.UpgradeSpec()
        return w, name
    end
    local class = select(2, UnitClass("player"))
    local leveling = UnitLevel("player") < (C.levelCap or 60) and C.statWeightsLeveling
    local w = Adjust((leveling and leveling[key]) or C.statWeights[key], key)
    local tab = tonumber(key:match("_(%d)"))
    local name = key == "DRUID_2_BEAR" and "Guardian (bear)" or (tab and TREE_NAMES[class] and TREE_NAMES[class][tab])
    return w, name
end
function ns.CanUseItem(link)
    local _, _, _, _, _, _, _, _, equipLoc, _, _, classID, subClassID = ns.GetItemInfo(link)
    return CanUse(classID, subClassID, equipLoc), equipLoc and SLOTS[equipLoc] ~= nil
end
function ns.EquippedFor(link)   -- what this item would replace (list of links)
    local u = ns.UpgradeInfo(link)
    if u and u.replaced and #u.replaced > 0 then return u.replaced end
    -- no upgrade info (setting off, can't use it, no score...): just what's worn in its slot(s)
    local equipLoc = select(9, ns.GetItemInfo(link))
    local out = {}
    for _, slot in ipairs(equipLoc and SLOTS[equipLoc] or {}) do
        local worn = GetInventoryItemLink("player", slot)
        if worn then out[#out + 1] = worn; break end
    end
    if equipLoc == "INVTYPE_2HWEAPON" then
        local off = GetInventoryItemLink("player", 17)
        if off then out[#out + 1] = off end
    end
    return out
end

-- Upgrade you can use now (or within a few levels): keep it out of sale lists
-- Third value: true when we can't tell yet (item or worn gear not loaded).
function ns.IsUpgrade(link)
    local u, pending = ns.UpgradeInfo(link)
    if not u then return false, nil, pending end
    if u.pct <= (C.upgradeMinPct or 1) then return false end
    return (u.levelReq or 0) <= UnitLevel("player") + (C.upgradeLevelsAhead or 3), u
end

-- Settings toggle / gear changed / level up / new talents: recalculate
function ns.ResetUpgradeCache()
    specCache = nil
    wipe(scoreCache); wipe(statCache); wipe(upgradeCache); wipe(adjCache)
    if ns.RequestScan then ns.RequestScan() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED",
                     "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_ENTERING_WORLD" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function()
    specCache = nil          -- talents may have changed
    wipe(adjCache)           -- hit from gear/talents may have changed
    wipe(scoreCache)
    wipe(statCache)
    wipe(upgradeCache)
    if ns.RequestScan then ns.RequestScan() end
end)

-- ---------------------------------------------------------------------
--  Tooltip line
-- ---------------------------------------------------------------------
local function AddUpgradeLine(tooltip)
    if not (ns.db and ns.db.checkUpgrades ~= false) then return end
    local _, link = tooltip:GetItem()
    local u = link and ns.UpgradeInfo(link)
    if not u then return end
    local vsName = u.vs and (ns.GetItemInfo(u.vs)) or "empty slot"
    local text, r, g, b
    if u.eqScore == 0 and not u.vs then
        text, r, g, b = "Upgrade - that slot is empty", 0.2, 1, 0.4
    elseif u.eqScore == 0 then
        text, r, g, b = format("Upgrade - your %s has nothing for this spec", vsName), 0.2, 1, 0.4
    elseif u.pct > (C.upgradeMinPct or 1) then
        text, r, g, b = format("Upgrade +%d%% vs %s", math.floor(u.pct + 0.5), vsName), 0.2, 1, 0.4
    elseif u.pct < -(C.upgradeMinPct or 1) then
        text, r, g, b = format("Not an upgrade (%d%% vs %s)", math.floor(u.pct + 0.5), vsName), 0.7, 0.7, 0.7
    else
        text, r, g, b = "About the same as " .. vsName, 0.8, 0.8, 0.5
    end
    if u.later and u.pct > 0 then text = text .. format(" - at level %d", u.levelReq) end
    local _, specName = ns.UpgradeSpec()
    if specName then text = text .. "  |cff888888(" .. specName .. ")|r" end
    tooltip:AddLine(" ")
    tooltip:AddLine(text, r, g, b)
    -- your other ring / trinket / weapon: how it does against that one too
    for _, o in ipairs(u.others or {}) do
        local oName = ns.GetItemInfo(o.vs) or "your other one"
        local p = math.floor(o.pct + 0.5)
        local word = p > (C.upgradeMinPct or 1) and format("+%d%%", p) or p < -(C.upgradeMinPct or 1) and format("%d%%", p) or "about the same"
        tooltip:AddLine(format("  %s vs %s", word, oName), 0.7, 0.7, 0.7)
    end
    if ns.TooltipFull and not ns.TooltipFull() then return end   -- short tooltip: the verdict only (Shift for why)
    -- How much: score for your spec, this item vs what you wear
    if u.eqScore > 0 then
        tooltip:AddDoubleLine("  Score for your spec", format("%.0f vs %.0f now  (%+.0f)", u.score, u.eqScore, u.score - u.eqScore),
            0.7, 0.7, 0.7, 1, 1, 1)
    end
    -- Why: the stat changes that matter most for your spec
    local shown = 0
    for _, d in ipairs(u.diff or {}) do
        if shown >= (C.upgradeReasonLines or 5) then break end
        if d.counts then
            shown = shown + 1
            local val = format("%+g", d.change)
            local good = d.points > 0
            tooltip:AddDoubleLine(format("    %s %s", val, d.name), format("%+.1f", d.points),
                good and 0.4 or 1, good and 0.95 or 0.45, good and 0.5 or 0.4, good and 0.4 or 1, good and 0.95 or 0.45, good and 0.5 or 0.4)
        end
    end
    -- stats your spec doesn't use, so the player knows they were ignored
    local ignored = {}
    for _, d in ipairs(u.diff or {}) do
        if not d.counts and d.change > 0 then ignored[#ignored + 1] = d.name end
    end
    if #ignored > 0 then
        tooltip:AddLine("    Not useful for you: " .. table.concat(ignored, ", "), 0.5, 0.5, 0.5, true)
    end
end

-- Shift pressed or released over an item: redraw the tooltip (short <-> full)
local shiftWatch = CreateFrame("Frame")
pcall(shiftWatch.RegisterEvent, shiftWatch, "MODIFIER_STATE_CHANGED")
shiftWatch:SetScript("OnEvent", function(_, key)
    if ns.db and ns.db.tooltipFull then return end
    if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
    for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tip and tip:IsShown() and tip.GetItem and select(2, tip:GetItem()) then
            if tip.RefreshData then
                pcall(tip.RefreshData, tip)
            else
                local owner = tip:GetOwner()
                local onEnter = owner and owner.GetScript and owner:GetScript("OnEnter")
                if onEnter then pcall(onEnter, owner) end
            end
        end
    end
end)

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        local ok, err = pcall(AddUpgradeLine, tooltip)
        if not ok and ns.ReportError then ns.ReportError("upgrade tooltip", err) end
    end)
end
