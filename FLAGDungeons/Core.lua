-- =====================================================================
--  FLAG Dungeons & Attunements - Core.lua
--  Which dungeon you're in, its bosses (ticked off as you kill them), your
--  quests for it, and where you are in every attunement / key chain.
--  WoW: Forever hides some values from addons inside dungeons and fights
--  ("secret" values): everything read from the game is checked first.
-- =====================================================================
local ADDON, ns = ...
local format = string.format

ns.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON, "Version") or "?"

function ns.IsSecret(v)
    return issecretvalue ~= nil and v ~= nil and issecretvalue(v) == true
end
local function Known(v) return v ~= nil and not ns.IsSecret(v) end

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffc840FLAG|r |cff4cd964Dungeons:|r " .. msg)
end

-- ---------------------------------------------------------------------
--  Saved data (per character where it's about the character)
-- ---------------------------------------------------------------------
local DEFAULTS = { autoShow = true, suggestions = true }
function ns.CharKey()
    local name, realm = UnitName("player"), GetRealmName and GetRealmName() or ""
    return (name or "?") .. "-" .. (realm or "")
end
function ns.Char()
    local db = ns.db
    local k = ns.CharKey()
    db.chars[k] = db.chars[k] or { done = {}, kills = {}, hidden = {} }
    local c = db.chars[k]
    c.done, c.kills, c.hidden = c.done or {}, c.kills or {}, c.hidden or {}
    return c
end
local function InitDB()
    FLAGDungeonsDB = FLAGDungeonsDB or {}
    ns.db = FLAGDungeonsDB
    for k, v in pairs(DEFAULTS) do if ns.db[k] == nil then ns.db[k] = v end end
    ns.db.chars = ns.db.chars or {}
end

-- 1 Alliance, 2 Horde
function ns.MySide()
    local f = UnitFactionGroup("player")
    return f == "Horde" and 2 or 1
end
function ns.ForMe(side) return side == nil or side == 3 or side == 0 or side == ns.MySide() end

-- ---------------------------------------------------------------------
--  Quests
-- ---------------------------------------------------------------------
-- Done = the game says so, or we saw you hand it in (on Forever the game's
-- "completed" flag isn't always set).
function ns.Done(qid)
    if not qid then return false end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, qid)
        if ok and v == true then return true end
    end
    return ns.db and ns.Char().done[qid] == true or false
end

function ns.InLog(qid)
    if not qid or not (C_QuestLog and C_QuestLog.GetLogIndexForQuestID) then return false end
    local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, qid)
    return ok and Known(i) and i ~= 0 or false
end

-- How to do a dungeon quest (Data.lua ns.QuestHow): text, or nil.
-- Notes not confirmed on Wowhead's Forever pages say so.
function ns.HowTo(qid)
    local e = qid and ns.QuestHow and ns.QuestHow[qid]
    if not e then return nil end
    return e[1] .. (e.unsure and " (not confirmed for WoW: Forever)" or "")
end

local asked = {}
function ns.QuestTitle(qid, fallback)
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, t = pcall(C_QuestLog.GetTitleForQuestID, qid)
        if ok and Known(t) and t ~= "" then return t end
    end
    if not asked[qid] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
        asked[qid] = true
        pcall(C_QuestLog.RequestLoadQuestByID, qid)   -- QUEST_DATA_LOAD_RESULT redraws
    end
    local F = _G.ForeverGoldRouter   -- FLAG's quest list has names
    local q = F and type(F.DungeonQuests) == "table" and F.DungeonQuests[qid]
    if type(q) == "table" and type(q.n) == "string" then return q.n end
    return fallback or ("Quest " .. qid)
end

-- { {text=, done=}, ... } or nil
function ns.Objectives(qid)
    if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
    local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
    if not ok or type(objs) ~= "table" then return nil end
    local out = {}
    for _, o in ipairs(objs) do
        if type(o) == "table" and Known(o.text) then
            out[#out + 1] = { text = o.text, done = o.finished == true }
        end
    end
    return out
end

function ns.ReadyToTurnIn(qid)
    if C_QuestLog and C_QuestLog.IsComplete then
        local ok, v = pcall(C_QuestLog.IsComplete, qid)
        if ok and v == true then return true end
    end
    return false
end

-- ---------------------------------------------------------------------
--  Dungeons
-- ---------------------------------------------------------------------
local byName = {}
local function Norm(s) return (s or ""):lower():gsub("^the ", ""):gsub("[^%w]", "") end
local function IndexDungeons()
    wipe(byName)
    for _, d in ipairs(ns.Dungeons or {}) do
        for _, n in ipairs(d.names or { d.name }) do
            local k = Norm(n)
            byName[k] = byName[k] or {}
            table.insert(byName[k], d)
        end
    end
end
function ns.DungeonByName(name)
    for _, d in ipairs(ns.Dungeons or {}) do if d.name == name then return d end end
end

-- The dungeon(s) you're in right now (Blackrock Spire = Lower and Upper), or nil
function ns.CurrentDungeons()
    if not GetInstanceInfo then return nil end
    local name, itype = GetInstanceInfo()
    if not Known(name) or not Known(itype) or (itype ~= "party" and itype ~= "raid") then return nil end
    return byName[Norm(name)], name
end

-- Dungeons that fit your level, closest first
function ns.DungeonsForLevel(level)
    level = level or UnitLevel("player") or 1
    local out = {}
    for _, d in ipairs(ns.Dungeons or {}) do
        if d.min > 0 and level >= d.min - 3 and level <= d.max + 2 then out[#out + 1] = d end
    end
    table.sort(out, function(a, b) return a.min < b.min end)
    return out
end

-- Your quests in the log that belong to this dungeon
function ns.MyQuestsFor(d)
    local out = {}
    for qid, side in pairs(d.quests or {}) do
        if ns.ForMe(side) and ns.InLog(qid) then out[#out + 1] = qid end
    end
    -- FLAG (if installed) knows more dungeon quests and their chains
    local F = _G.ForeverGoldRouter
    if F and type(F.DungeonQuests) == "table" then
        for qid, q in pairs(F.DungeonQuests) do
            if type(q) == "table" and not q.step and (q.d == d.name or Norm(q.d) == Norm(d.name))
                and not (d.quests and d.quests[qid]) and ns.InLog(qid) then
                out[#out + 1] = qid
            end
        end
    end
    table.sort(out)
    return out
end

-- Class quests: only offered to that class
local CLASS_QUESTS = {
    [1654] = "PALADIN", [91858] = "PALADIN", [95036] = "PALADIN",
    [1740] = "WARLOCK",
    [1953] = "MAGE", [1954] = "MAGE", [1955] = "MAGE", [1956] = "MAGE", [7463] = "MAGE",
    [7667] = "SHAMAN", [7668] = "SHAMAN", [8258] = "SHAMAN",
}
function ns.ForMyClass(qid)
    local want = CLASS_QUESTS[qid]
    if not want then return true end
    if not UnitClass then return true end
    local _, mine = UnitClass("player")
    return not Known(mine) or mine == want
end

-- Quests for this dungeon you haven't done or taken (from the guide's list)
function ns.OpenQuestsFor(d)
    local out = {}
    for qid, side in pairs(d.quests or {}) do
        if ns.ForMe(side) and ns.ForMyClass(qid) and not ns.Done(qid) and not ns.InLog(qid) then out[#out + 1] = qid end
    end
    table.sort(out)
    return out
end

-- ---------------------------------------------------------------------
--  Boss kills: one "run" per visit (a new visit = a new run)
-- ---------------------------------------------------------------------
local RUN_GAP = 30 * 60      -- back in the same dungeon within 30 min = same run
local function BaseName(s) return (s or ""):gsub("%s*%b()", ""):lower() end

function ns.Kills(d)
    local k = ns.Char().kills
    k[d.name] = k[d.name] or {}
    return k[d.name]
end
function ns.ToggleKill(d, i)
    local k = ns.Kills(d)
    k[i] = (not k[i]) or nil
    if ns.Refresh then ns.Refresh() end
end
function ns.ResetKills(d)
    local c = ns.Char()
    if d then c.kills[d.name] = {} else c.kills = {} end
    if ns.Refresh then ns.Refresh() end
end

-- Rares, secret bosses and side fights don't have to die for a clear.
-- Blackrock Depths: nobody kills all 22 - it's cleared when the Emperor dies.
local OPTIONAL_NAMES = { ["cookie"] = true, ["the six troll minibosses"] = true }
local FINAL_BOSS = { ["Blackrock Depths"] = "Emperor Dagran Thaurissan" }
function ns.IsOptionalBoss(d, b)
    local raw = (b[2] or ""):lower()
    if raw:find("(rare)", 1, true) or raw:find("(secret", 1, true) then return true end
    if OPTIONAL_NAMES[BaseName(b[2]):gsub("%s+$", "")] then return true end
    local final = FINAL_BOSS[d.name]
    return final ~= nil and b[2] ~= final
end

-- Bosses down / bosses that count, for the whole dungeon or one wing
-- (Scarlet Monastery, Dire Maul, Maraudon, Stratholme: each wing is its own run)
function ns.BossCount(d, wing)
    local kills = ns.Kills(d)
    local k, n = 0, 0
    for i, b in ipairs(d.bosses) do
        if (wing == nil or b[3] == wing) and not ns.IsOptionalBoss(d, b) then
            n = n + 1
            if kills[i] then k = k + 1 end
        end
    end
    return k, n
end

-- The boss list entry for a kill: the exact name first, then a name that
-- contains it ("Sneed" must tick Sneed, not Sneed's Shredder)
local function FindBoss(here, want)
    for _, d in ipairs(here) do
        for i, b in ipairs(d.bosses) do
            if BaseName(b[2]):gsub("%s+$", "") == want then return d, i end
        end
    end
    for _, d in ipairs(here) do
        for i, b in ipairs(d.bosses) do
            local mine = BaseName(b[2]):gsub("%s+$", "")
            if mine ~= "" and (mine:find(want, 1, true) or want:find(mine, 1, true)) then return d, i end
        end
    end
end

local unmatched = {}
local function OnBossDown(name)
    if not Known(name) or type(name) ~= "string" then return end
    local here = ns.CurrentDungeons()
    if not here then return end
    local want = BaseName(name):gsub("%s+$", "")
    if want == "" then return end
    local d, i = FindBoss(here, want)
    if not d then
        -- say it once, so a boss the list doesn't know isn't a silent miss
        if not unmatched[want] then
            unmatched[want] = true
            ns.Print(format("%s is down - it isn't on the boss list here, so nothing was ticked (click a boss to tick it).", name))
        end
        return
    end
    local k = ns.Kills(d)
    local first = not k[i]
    k[i] = true
    ns.Char().picked = d.name        -- Blackrock Spire: you're in this one
    if ns.OnPicked then ns.OnPicked(d) end
    if ns.Refresh then ns.Refresh() end
    if first then ns.BossBanner(d, d.bosses[i]) end
end
ns._OnBossDown = OnBossDown   -- (tests)

-- ---------------------------------------------------------------------
--  Banners (ThemeKit.lua): boss down, dungeon cleared, attunement steps
--  and "Attuned!". /fd banners turns them off.
-- ---------------------------------------------------------------------
local function BannersOn() return ns.ThemeKit and not (ns.db and ns.db.banners == false) end

function ns.BossBanner(d, b)
    if not BannersOn() then return end
    if type(b) ~= "table" then        -- a boss name
        local found
        for _, x in ipairs(d.bosses) do if x[2] == b then found = x end end
        if not found then return end
        b = found
    end
    if ns.IsOptionalBoss(d, b) and not FINAL_BOSS[d.name] then return end
    -- only a full clear (of the dungeon, or of this wing): a banner per boss
    -- would be too much (the window ticks them)
    local wing = b[3]
    local wings = {}
    for _, x in ipairs(d.bosses) do if x[3] then wings[x[3]] = true end end
    local several = next(wings) and next(wings, next(wings)) ~= nil
    local final = FINAL_BOSS[d.name]
    if final then
        if b[2] == final then
            ns.ThemeKit.Banner({ title = "Dungeon cleared!", text = format("%s - %s is down", d.name, final),
                icon = "Interface\\Icons\\INV_Misc_Key_14", big = true })
        end
        return
    end
    local k, n = ns.BossCount(d, several and wing or nil)
    if n > 0 and k >= n then
        ns.ThemeKit.Banner({ title = several and "Wing cleared!" or "Dungeon cleared!",
            text = several and format("%s: %s - all %d bosses down", d.name, wing, n)
                or format("%s - all %d bosses down", d.name, n),
            icon = "Interface\\Icons\\INV_Misc_Key_14", big = true })
    end
end

-- Blackrock Spire is one instance for Lower and Upper: the one you've
-- killed a boss in (or picked), else the first
function ns.PickHere(here)
    if not here then return nil end
    if #here == 1 then return here[1] end
    local c = ns.Char()
    for _, d in ipairs(here) do if c.picked == d.name then return d end end
    local best, bestK = here[1], -1
    for _, d in ipairs(here) do
        local k = 0
        for _ in pairs(ns.Kills(d)) do k = k + 1 end
        if k > bestK then best, bestK = d, k end
    end
    return best
end

-- a quest was handed in: if it's an attunement step, say how far you are
function ns.ChainBanner(qid)
    if not BannersOn() then return end
    for _, c in ipairs(ns.ChainsForMe()) do
        local hit = false
        for _, s in ipairs(c.steps) do
            if s.id == qid then hit = true end
            for _, a in ipairs(s.alt or {}) do if a == qid then hit = true end end
        end
        if hit then
            local done, total = ns.ChainProgress(c)
            -- "Drakefire Amulet (Onyxia's Lair key)" - without the faction ending
            local name = (c.name or "?"):gsub(" %- Alliance$", ""):gsub(" %- Horde$", ""):gsub(" %- both factions$", "")
            if total > 0 and done >= total then
                ns.ThemeKit.Banner({ title = "Attuned!", text = name .. " - every step done",
                    icon = "Interface\\Icons\\INV_Misc_Key_14", big = true })
            else
                ns.ThemeKit.Banner({ title = "Attunement step done", text = format("%s  -  %d of %d", name, done, total),
                    icon = "Interface\\Icons\\INV_Misc_Key_14", sound = "none", duration = 4 })
            end
            return
        end
    end
end

-- A fresh copy of the dungeon: clear its boss ticks now, and make the next
-- visit a new run. d = nil: every dungeon (you changed group).
local function FreshCopy(d)
    local c = ns.Char()
    if d then c.kills[d.name] = {} else c.kills = {}; c.runs = {} end
    c.lastInstance = nil
    if ns.Refresh then ns.Refresh() end
end
ns._FreshCopy = FreshCopy   -- (tests)

-- "Deadmines has been reset." (you or your group leader reset the dungeons)
local RESET_PATTERN
local function OnSystemMessage(msg)
    if not Known(msg) or type(msg) ~= "string" then return end
    if not RESET_PATTERN then
        local s = INSTANCE_RESET_SUCCESS or "%s has been reset."
        RESET_PATTERN = "^" .. s:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
    end
    local name = msg:match(RESET_PATTERN)
    if not name then return end
    local list = byName[Norm(name)]
    if list then
        for _, d in ipairs(list) do FreshCopy(d) end
        ns.Print(name .. " was reset: boss ticks cleared.")
    end
end
ns._OnSystemMessage = OnSystemMessage   -- (tests)

-- Joining someone else's group puts you in THEIR copy of a dungeon, and
-- leaving a group gives you a fresh one of your own. (Starting a group as its
-- leader keeps your copy, so that doesn't count.)
local loginAt = GetTime and GetTime() or 0
local function OnGroupChange(event)
    -- the game can announce your existing group again right after a login or
    -- /reload: that's not a new group
    if GetTime and GetTime() - loginAt < 15 then return end
    if event == "GROUP_LEFT" or not (UnitIsGroupLeader and UnitIsGroupLeader("player")) then
        FreshCopy(nil)
    end
end

local function NewRunCheck()
    local here, iname = ns.CurrentDungeons()
    local c = ns.Char()
    local now = time()
    if here then
        -- one "last seen inside" per dungeon: popping into another dungeon
        -- and coming back within 30 minutes is still the same run
        c.runs = c.runs or {}
        local last = c.runs[iname]
        if not last or last + RUN_GAP < now then
            for _, d in ipairs(here) do c.kills[d.name] = {} end
            if ns.OnNewRun then ns.OnNewRun() end
        end
        if c.lastInstance ~= iname then c.picked = nil end
        c.lastInstance = iname
        c.runs[iname] = now
    end
    return here
end
-- the 30 minutes count from when you left, not from when you came in:
-- keep "last seen inside" fresh while you're in there
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(60, function()
        if not ns.db then return end
        local here, iname = ns.CurrentDungeons()
        local c = ns.Char()
        if here and iname and c.runs then c.runs[iname] = time() end
    end)
end

-- ---------------------------------------------------------------------
--  Chains (attunements, keys, the Cozy Sleeping Bag)
-- ---------------------------------------------------------------------
-- Steps for your faction, each with a state: "done", "active" (in your log),
-- "next" (the first one still to do) or "later".
function ns.ChainSteps(chain)
    local out, prevDone, foundNext, prevActive = {}, true, false, false
    local level = UnitLevel and UnitLevel("player") or 60
    for _, s in ipairs(chain.steps) do
        if ns.ForMe(s.side) then
            local state
            local done = false
            if s.id then
                done = ns.Done(s.id)
                for _, a in ipairs(s.alt or {}) do if ns.Done(a) then done = true end end
            else
                done = prevDone   -- a hand-in step with no quest of its own
            end
            if done then state = "done"
            elseif s.id and ns.InLog(s.id) then state = "active"
            elseif not s.id and prevActive then state = "active"   -- you have the quest: now take it there
            elseif not foundNext and not s.optional then state = "next"
            else state = "later" end
            if state == "active" or state == "next" then foundNext = true end
            if not s.optional then prevDone, prevActive = done, state == "active" end
            out[#out + 1] = { step = s, state = state, low = s.req and level < s.req or nil }
        end
    end
    -- everything after a later "done" step must have been done too (the game
    -- doesn't always flag old quests): fill the gaps
    local lastDone = 0
    for i, e in ipairs(out) do if e.state == "done" then lastDone = i end end
    -- (not a step still in your quest log: some chains run steps side by side,
    -- like Onyxia's four Test of Skulls quests, and handing in one doesn't
    -- mean the others are done)
    for i = 1, lastDone do
        local e = out[i]
        if e.state ~= "done" and e.state ~= "active" and not e.step.optional then e.state = "done" end
    end
    if lastDone > 0 then
        foundNext = false
        for i = lastDone + 1, #out do
            local e = out[i]
            if e.state == "active" then foundNext = true
            elseif e.state ~= "done" and not foundNext and not e.step.optional then e.state = "next"; foundNext = true
            elseif e.state == "next" then e.state = "later" end
        end
    end
    return out
end

function ns.ChainProgress(chain)
    local steps = ns.ChainSteps(chain)
    local done, total = 0, 0
    for _, e in ipairs(steps) do
        if not e.step.optional then
            total = total + 1
            if e.state == "done" then done = done + 1 end
        end
    end
    return done, total, steps
end

function ns.ChainsForMe()
    local out = {}
    for _, c in ipairs(ns.Chains or {}) do
        if ns.ForMe(c.side) then out[#out + 1] = c end
    end
    return out
end

-- Chain steps that happen in this dungeon and are yours to do now
function ns.ChainStepsIn(d)
    local out = {}
    for _, c in ipairs(ns.ChainsForMe()) do
        for _, e in ipairs(ns.ChainSteps(c)) do
            if (e.state == "active" or (e.state == "next" and not e.low)) and e.step.dungeon == d.name then
                out[#out + 1] = { chain = c, step = e.step, state = e.state }
            end
        end
    end
    return out
end

-- ---------------------------------------------------------------------
--  Suggestions (Cozy Sleeping Bag at the right level)
-- ---------------------------------------------------------------------
function ns.Suggestions()
    local out = {}
    if not ns.db.suggestions then return out end
    local level = UnitLevel("player") or 1
    for _, c in ipairs(ns.ChainsForMe()) do
        if c.suggestion and level >= (c.suggestFrom or c.req or 1) and not ns.Char().hidden[c.key] then
            local done, total = ns.ChainProgress(c)
            if done < total then out[#out + 1] = c end
        end
    end
    return out
end
local toldThisSession = {}
local function TellSuggestions()
    for _, c in ipairs(ns.Suggestions()) do
        if not toldThisSession[c.key] then
            toldThisSession[c.key] = true
            ns.Print(format("Worth doing now: |cffffd100%s|r - %s Type |cffffffff/fd|r to see the steps.", c.name,
                c.key == "sleeping_bag" and "an XP bonus you can use all the way to 60." or ""))
        end
    end
end

-- ---------------------------------------------------------------------
--  Waypoints
-- ---------------------------------------------------------------------
function ns.Waypoint(map, x, y, label)
    if not (map and x and y) then return false end
    -- TomTom (if you use it) gets the point too
    local tt = _G.TomTom
    if tt and tt.AddWaypoint then
        -- one FLAG Dungeons arrow at a time: drop the one we set before
        if ns.ttUid and tt.RemoveWaypoint then pcall(tt.RemoveWaypoint, tt, ns.ttUid) end
        local okT, uid = pcall(tt.AddWaypoint, tt, map, x / 100, y / 100, { title = label, from = "FLAG Dungeons" })
        ns.ttUid = okT and uid or nil
    end
    local can = C_Map and C_Map.SetUserWaypoint and UiMapPoint
    if can and C_Map.CanSetUserWaypointOnMap then
        local okC, v = pcall(C_Map.CanSetUserWaypointOnMap, map)
        if okC and v == false then can = false end
    end
    local ok = can and pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100))
    if not ok then
        local mapName = C_Map and C_Map.GetMapInfo and select(2, pcall(C_Map.GetMapInfo, map))
        mapName = type(mapName) == "table" and mapName.name or "the map"
        ns.Print(format("The game can't put a pin there - %s is in %s at %.1f, %.1f.", label or "it", mapName, x, y))
        return false
    end
    if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    if ok then ns.Print(format("Marked on your map: %s (%.1f, %.1f) - follow the arrow.", label or "", x, y)) end
    return ok
end

-- ---------------------------------------------------------------------
--  Routes: how to get to a dungeon, step by step, for your faction
-- ---------------------------------------------------------------------
function ns.RouteForMe(d)
    local out = {}
    for _, s in ipairs(d.route or {}) do
        if ns.ForMe(s.side) then out[#out + 1] = s end
    end
    return out
end

-- the entrance for your faction: the last route step with a place on the map
function ns.Entrance(d)
    local r = ns.RouteForMe(d)
    for i = 1, #r do if r[i].where and r[i].main then return r[i].where end end   -- two doors: the main one
    for i = #r, 1, -1 do if r[i].where then return r[i].where end end
    return d.entrance
end

-- "Guide me": a waypoint on the first step with a place; when you get there,
-- the next one. Checked every 2 seconds, never in a fight.
local ARRIVED = 0.012          -- ~ 40-60 yards on a zone map
local guide                    -- { d = dungeon, steps = {...}, i = index }
local function GuideSet()
    local s = guide.steps[guide.i]
    ns.Waypoint(s.where[1], s.where[2], s.where[3], format("%s - step %d of %d", guide.d.name, guide.i, #guide.steps))
    if ns.Refresh then ns.Refresh() end
end
function ns.Guiding() return guide end
function ns.StopGuide(quiet)
    if guide and not quiet then ns.Print("Route guide stopped.") end
    guide = nil
    if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
    local tt = _G.TomTom
    if ns.ttUid and tt and tt.RemoveWaypoint then pcall(tt.RemoveWaypoint, tt, ns.ttUid) end
    ns.ttUid = nil
    if ns.Refresh then ns.Refresh() end
end
function ns.StartGuide(d)
    local steps = {}
    for _, s in ipairs(ns.RouteForMe(d)) do if s.where then steps[#steps + 1] = s end end
    if #steps == 0 then return false end
    guide = { d = d, steps = steps, i = 1 }
    -- already past some steps? start from the nearest one on your current map
    local best, bestDist = nil, nil
    for i, s in ipairs(steps) do
        local dist = ns.DistTo(s.where)
        if dist and (not bestDist or dist < bestDist) then best, bestDist = i, dist end
    end
    if best then guide.i = best end
    GuideSet()
    return true
end

-- distance (map units) to a { map, x, y } point, or nil when you're not on that map
function ns.DistTo(w)
    if not (C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, w[1], "player")
    if not ok or not pos then return nil end
    local px, py
    if pos.GetXY then px, py = pos:GetXY() else px, py = pos.x, pos.y end
    if not (Known(px) and Known(py)) or (px == 0 and py == 0) then return nil end
    local dx, dy = px - w[2] / 100, py - w[3] / 100
    return math.sqrt(dx * dx + dy * dy)
end

local function GuideTick()
    if not guide or (InCombatLockdown and InCombatLockdown()) then return end
    local s = guide.steps[guide.i]
    local dist = ns.DistTo(s.where)
    if dist and dist < ARRIVED then
        if guide.i >= #guide.steps then
            ns.Print(format("You're at the %s entrance.", guide.d.name))
            ns.StopGuide(true)
        else
            guide.i = guide.i + 1
            ns.Print(format("Step %d of %d: %s", guide.i, #guide.steps, guide.steps[guide.i].text))
            GuideSet()
        end
    end
end
ns._GuideTick = GuideTick   -- (tests)
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(2, GuideTick) end

-- ---------------------------------------------------------------------
--  Events
-- ---------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:RegisterEvent("QUEST_TURNED_IN")
f:RegisterEvent("QUEST_LOG_UPDATE")
f:RegisterEvent("QUEST_ACCEPTED")
f:RegisterEvent("QUEST_DATA_LOAD_RESULT")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("BOSS_KILL")
f:RegisterEvent("ENCOUNTER_END")
f:RegisterEvent("CHAT_MSG_SYSTEM")
f:RegisterEvent("GROUP_JOINED")
f:RegisterEvent("GROUP_LEFT")
f:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
    if event == "ADDON_LOADED" then
        if a1 == ADDON then InitDB(); IndexDungeons() end
        return
    end
    if not ns.db then return end
    if event == "PLAYER_LOGIN" then
        C_Timer.After(8, TellSuggestions)
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        -- a login or /reload: the 15 quiet seconds count from the end of the
        -- loading screen, not from when the addon loaded
        if event == "PLAYER_ENTERING_WORLD" and (a1 or a2) then loginAt = GetTime() end
        local here = NewRunCheck()
        if here and guide then ns.StopGuide(true) end   -- you made it in
        if here and ns.db.autoShow and ns.ShowDungeonCard then ns.ShowDungeonCard(ns.PickHere(here))
        elseif not here and ns.HideDungeonCard then ns.HideDungeonCard() end
        if ns.Refresh then ns.Refresh() end
    elseif event == "QUEST_TURNED_IN" then
        if Known(a1) then
            ns.Char().done[a1] = true
            ns.ChainBanner(a1)
        end
        if ns.Refresh then ns.Refresh() end
    elseif event == "PLAYER_LEVEL_UP" then
        C_Timer.After(2, TellSuggestions)
        if ns.Refresh then ns.Refresh() end
    elseif event == "BOSS_KILL" then
        OnBossDown(a2)
    elseif event == "CHAT_MSG_SYSTEM" then
        OnSystemMessage(a1)
    elseif event == "GROUP_LEFT" then
        OnGroupChange(event)
    elseif event == "GROUP_JOINED" then
        -- right after GROUP_JOINED the game may not know yet that you lead it
        if C_Timer and C_Timer.After then C_Timer.After(1, function() OnGroupChange(event) end) else OnGroupChange(event) end
    elseif event == "ENCOUNTER_END" then
        if Known(a5) and a5 == 1 then OnBossDown(a2) end   -- success
    else
        if ns.RefreshSoon then ns.RefreshSoon() end
    end
end)

-- ---------------------------------------------------------------------
--  Slash command
-- ---------------------------------------------------------------------
SLASH_FLAGDUNGEONS1 = "/fd"
SLASH_FLAGDUNGEONS2 = "/flagdungeons"
SlashCmdList.FLAGDUNGEONS = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "reset" then
        ns.ResetKills(); ns.Print("Boss ticks cleared.")
    elseif msg == "auto" then
        ns.db.autoShow = not ns.db.autoShow
        ns.Print("Open in dungeons: " .. (ns.db.autoShow and "on" or "off"))
    elseif msg == "tips" then
        ns.db.suggestions = not ns.db.suggestions
        ns.Print("Suggestions: " .. (ns.db.suggestions and "on" or "off"))
    elseif msg == "banners" then
        ns.db.banners = ns.db.banners == false
        ns.Print("Banners (dungeon and wing cleared, attunement steps): " .. (ns.db.banners and "on" or "off"))
    elseif msg == "theme" or msg == "effects" then
        if ns.ThemeCycle then
            ns.ThemeCycle("next", msg)
            ns.Print((msg == "theme" and "Theme: " or "Effects: ") .. ns.ThemeCycle("label", msg) .. " (also changes FLAG and Talent Compass)")
        end
    elseif msg == "minimap" then
        if ns.ToggleMinimapButton then ns.ToggleMinimapButton() end
    elseif msg == "help" then
        ns.Print("/fd - open or close.  /fd reset - clear boss ticks.  /fd auto - open by itself in dungeons on/off.  /fd tips - suggestions (Cozy Sleeping Bag) on/off.  /fd theme - next window look.  /fd effects - Full / Subtle / Off.  /fd banners - banners (dungeon cleared, attunement steps) on/off.  /fd minimap - minimap button on/off.")
    else
        if ns.Toggle then ns.Toggle() end
    end
end
