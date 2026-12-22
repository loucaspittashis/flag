-- =====================================================================
--  FLAG - DungeonQuestAlert.lua
--  "Dungeon quest here": when you walk near someone (or something) that
--  gives a dungeon quest - or a quest earlier in a dungeon's chain - that
--  you can take right now, FLAG tells you, so you don't ride past it and
--  have to come back later.
--
--  Data: DungeonQuests.lua (from QuestieDB). A quest counts when you
--  haven't done it, don't have it, meet its level / race / class, and have
--  done the quests before it. Not quests more than 5 levels below you.
--  Shown once per quest per session; never in combat, instances or taxis.
-- =====================================================================
local ADDON, ns = ...
local format, floor, sqrt = string.format, math.floor, math.sqrt

local RANGE = 70          -- yards: about the distance you'd see the quest "!" over a head
local CHECK_EVERY = 2     -- seconds
-- Quests you can pick up now, unless they're more than 5 levels below you
-- (they give little and their dungeon is too easy). Higher ones are shown:
-- if the game lets you take it, FLAG tells you (with its level, e.g. "level 59").
local BELOW = 5

local told = {}           -- [questID] = true: already shown this session
local candidates          -- quests you could take now (rebuilt when quests / level change)
local worldCache = {}     -- [spot] = { continent, x, y }

-- Done = the game says so, OR FLAG saw you hand it in, OR DungeonJournal (if
-- installed) knows it's done: on Forever the game's "completed" flag isn't
-- always set (e.g. a Tiara of the Deep done before still popped up).
local function MyDone()
    if not (ns.db and ns.CharKey) then return nil end
    ns.db.questsDone = ns.db.questsDone or {}
    local k = ns.CharKey()
    ns.db.questsDone[k] = ns.db.questsDone[k] or {}
    return ns.db.questsDone[k]
end
local function Done(qid)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, qid)
        if ok and v == true then return true end
    end
    local mine = MyDone()
    if mine and mine[qid] then return true end
    local FDJ = _G.ForeverDungeonJournal_NS
    if FDJ and type(FDJ.IsQuestFinished) == "function" then
        local ok, v = pcall(FDJ.IsQuestFinished, qid)
        if ok and v == true then return true end
    end
    return false
end
ns.DungeonQuestDone = Done   -- (tests)

-- Quests you hid with the card's "Hide quest" button: never shown again on
-- this character (until /flag showquests).
local function Hidden()
    if not (ns.db and ns.CharKey) then return {} end
    ns.db.dungeonQuestHidden = ns.db.dungeonQuestHidden or {}
    local k = ns.CharKey()
    ns.db.dungeonQuestHidden[k] = ns.db.dungeonQuestHidden[k] or {}
    return ns.db.dungeonQuestHidden[k]
end
-- Your quest log: IDs and titles, read once per rebuild. A quest counts as
-- "you have it" by ID, or by its NAME - on Forever a quest can sit in your log
-- under a different ID than the quest data's (so ID lookups alone missed it).
local logIDs, logNames = {}, {}
local function ReadLog()
    wipe(logIDs); wipe(logNames)
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        for i = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do   -- zero-ok: an empty quest log
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader then
                if info.questID and not ns.IsSecret(info.questID) then logIDs[info.questID] = true end
                if info.title and not ns.IsSecret(info.title) then logNames[info.title:lower()] = true end
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogTitle then
        for i = 1, GetNumQuestLogEntries() or 0 do   -- zero-ok: an empty quest log
            local title, _, _, isHeader, _, _, _, id = GetQuestLogTitle(i)
            if not isHeader then
                if id then logIDs[id] = true end
                if title then logNames[title:lower()] = true end
            end
        end
    end
end
local function InLog(qid, name)
    if logIDs[qid] then return true end
    if name and logNames[name:lower()] then return true end
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, qid)
        if ok and i and i ~= 0 then return true end
    end
    if C_QuestLog and C_QuestLog.IsOnQuest then
        local ok, on = pcall(C_QuestLog.IsOnQuest, qid)
        if ok and on == true then return true end
    end
    return false
end
ns.DungeonQuestInLog = function(qid, name) ReadLog(); return InLog(qid, name) end   -- (tests)

local function MaskOK(mask, id)
    if not mask or mask == 0 or not id then return true end
    if bit and bit.band then return bit.band(mask, 2 ^ (id - 1)) ~= 0 end
    return floor(mask / 2 ^ (id - 1)) % 2 == 1
end

-- can you take this quest right now?
-- ---------------------------------------------------------------------
--  Which quest list: DungeonJournal's (if installed) or FLAG's own
-- ---------------------------------------------------------------------
-- DungeonJournal (another addon) keeps a hand-checked list of WoW: Forever's
-- dungeon quests, their chains and "go and speak with" lead-ins. When it's
-- installed FLAG reads that list in game (it's not copied into FLAG); where
-- the journal has no map position for a quest giver, FLAG's own data (from
-- QuestieDB) fills it in. Without DungeonJournal: FLAG's own list.
local RAIDS = { ["Molten Core"] = true, ["Blackwing Lair"] = true, ["Naxxramas"] = true, ["Zul'Gurub"] = true,
    ["Onyxia's Lair"] = true, ["Temple of Ahn'Qiraj"] = true, ["Ruins of Ahn'Qiraj"] = true }

local function FromJournal()
    local FDJ = _G.ForeverDungeonJournal_NS
    if not (FDJ and type(FDJ.DB) == "table") then return nil end
    local own = ns.DungeonQuests or {}
    local maps = type(FDJ.QUEST_START_MAPS) == "table" and FDJ.QUEST_START_MAPS or {}
    local chains = type(FDJ.QUEST_PREREQ_CHAINS) == "table" and FDJ.QUEST_PREREQ_CHAINS or {}
    local crumbs = type(FDJ.QUEST_BREADCRUMBS) == "table" and FDJ.QUEST_BREADCRUMBS or {}
    local out, n = {}, 0

    local details = type(FDJ.QUEST_PREREQ_DETAILS) == "table" and FDJ.QUEST_PREREQ_DETAILS or {}
    local function Where(id)
        local m = maps[id]
        -- chain steps: the journal keeps their giver in its step details
        -- (WoW: Forever names, e.g. Velarok Windblade, not Classic's Kalaran)
        if type(m) ~= "table" and type(details[id]) == "table" then m = details[id].map end
        if type(m) == "table" and type(m.mapID) == "number" and type(m.x) == "number" and type(m.y) == "number" then
            local who = m.targetName or (type(m.label) == "string" and m.label:gsub("%s+[—%-]+%s.*$", "")) or "Quest giver"
            -- the journal doesn't say when the "giver" is a thing (a chest, a
            -- board): FLAG's own data does - then no Target button
            local thing = false
            for _, s in ipairs(own[id] and own[id].at or {}) do
                if s[5] and (s[4] == who or #own[id].at == 1) then thing = true end
            end
            -- the same giver in FLAG's own data, on the same map: FLAG's spot
            -- wins. Its spots are checked against Wowhead's WoW: Forever NPC
            -- pages; the journal's can be a whole camp off (Light's Hope:
            -- every giver ~2% east, so the pin and "here" were wrong).
            for _, s in ipairs(own[id] and own[id].at or {}) do
                if s[1] == m.mapID and s[4] == who then return { s } end
            end
            return { { m.mapID, m.x * 100, m.y * 100, who, thing or nil } }
        end
        return own[id] and own[id].at or nil
    end

    -- step: a quest earlier in the chain; lvl/req fall back to the dungeon quest's
    local function Add(id, name, dungeon, step, lvl, req, factionMask, pre)
        if out[id] or type(id) ~= "number" then return end
        local at = Where(id)
        if not at then return end
        local base = own[id]
        -- the journal's own entry for this step: its level, the level it
        -- needs, its faction and class. A step used to take the dungeon
        -- quest's level instead, so FLAG showed steps you couldn't pick up yet
        -- (e.g. A Reliquary of Purity, needs 56).
        local d = type(details[id]) == "table" and details[id] or nil
        if d and type(FDJ.QuestCountsForCharacter) == "function" then
            local ok, v = pcall(FDJ.QuestCountsForCharacter, d)
            if ok and v == false then return end     -- another class's (or profession's) step
        end
        local dReq = d and tonumber(d.requires) or 0   -- zero-ok: no journal level = no extra requirement (max with the others)
        local dFaction = d and ((d.faction == "Alliance" and 77) or (d.faction == "Horde" and 178)) or nil
        out[id] = {
            n = name or (base and base.n) or ("Quest " .. id), d = dungeon, step = step,
            -- the highest level anyone says it needs: you can't take it before that
            req = math.max((base and base.req) or 0, dReq, req or 0),
            lvl = (base and base.lvl) or (d and tonumber(d.level)) or lvl or 0, max = base and base.max or 0,
            r = (base and base.r ~= 0 and base.r) or dFaction or factionMask or 0, c = base and base.c or 0,
            pre = (base and base.pre and #base.pre > 0 and base.pre) or pre or {}, preAll = base and base.preAll or {},
            at = at,
        }
        n = n + 1
    end

    for dname, page in pairs(FDJ.DB) do
        if type(dname) == "string" and not RAIDS[dname] and type(page) == "table" and type(page.quests) == "table" then
            for _, q in ipairs(page.quests) do
                if type(q) == "table" and type(q.id) == "number" then
                    local counts = true
                    if type(FDJ.QuestCountsForCharacter) == "function" then
                        local ok, v = pcall(FDJ.QuestCountsForCharacter, q)
                        counts = not ok or v ~= false
                    end
                    if counts then
                        local fm = (q.faction == "Alliance" and 77) or (q.faction == "Horde" and 178) or 0
                        local lvl = tonumber(q.level) or 0
                        local req = tonumber(q.requires) or 0
                        local prev
                        for _, st in ipairs(type(chains[q.id]) == "table" and chains[q.id] or {}) do
                            if type(st) == "table" and type(st.id) == "number" then
                                Add(st.id, st.name, dname, true, req, 0, fm, prev and { prev } or nil)
                                prev = st.id
                            end
                        end
                        Add(q.id, q.name, dname, false, lvl, req, fm, prev and { prev } or nil)
                        -- "go and speak with" lead-ins: pointless once you have or did the quest
                        for _, c in ipairs(type(crumbs[q.id]) == "table" and crumbs[q.id] or {}) do
                            if type(c) == "table" and type(c.id) == "number" then
                                Add(c.id, c.name, dname, true, req, 0, fm, nil)
                                if out[c.id] then out[c.id].crumbFor = q.id end
                            end
                        end
                    end
                end
            end
        end
    end
    return n > 0 and out or nil
end

local active, source
local function Data()
    if active == nil then
        local ok, fromJ = pcall(FromJournal)
        if ok and fromJ then active, source = fromJ, "DungeonJournal"
        else active, source = ns.DungeonQuests or false, "FLAG" end
    end
    return active or nil
end
ns.DungeonQuestSource = function() Data(); return source end   -- (tests, /flag)
ns.ResetDungeonQuestSource = function() active, source = nil, nil end   -- (tests)
ns.DungeonQuestData = function() return Data() end   -- (tests)

local function Available(qid, q, level, race, class)
    if Hidden()[qid] or Done(qid) or InLog(qid, q.n) then return false end
    -- a lead-in to a quest you already have or did
    if q.crumbFor and (Done(q.crumbFor) or InLog(q.crumbFor)) then return false end
    if level < (q.req or 0) then return false end
    if q.max and q.max > 0 and level > q.max then return false end
    if q.lvl and q.lvl > 0 and level - q.lvl > BELOW then return false end
    if not MaskOK(q.r, race) or not MaskOK(q.c, class) then return false end
    for _, p in ipairs(q.preAll or {}) do if not Done(p) then return false end end
    if q.pre and #q.pre > 0 then
        local any = false
        for _, p in ipairs(q.pre) do if Done(p) then any = true; break end end
        if not any then return false end
    end
    return true
end

local function Rebuild()
    candidates = {}
    ReadLog()
    local data = Data()
    if not data then return end
    local level = UnitLevel("player") or 1
    local race = select(3, UnitRace("player"))
    local class = select(3, UnitClass("player"))
    for qid, q in pairs(data) do
        if not told[qid] and Available(qid, q, level, race, class) then
            candidates[#candidates + 1] = qid
        end
    end
end
ns.DungeonQuestCandidates = function() if not candidates then Rebuild() end return candidates end   -- (tests)
ns.ResetDungeonQuestCandidates = function() candidates = nil end   -- (tests)

-- hide quests for good on this character / bring them all back
function ns.HideDungeonQuests(ids)
    local h = Hidden()
    for _, qid in ipairs(ids) do h[qid] = true end
    candidates = nil
end
function ns.ShowHiddenDungeonQuests()
    local h, n = Hidden(), 0
    for qid in pairs(h) do h[qid] = nil; n = n + 1 end
    candidates = nil
    wipe(told)
    ns.Print(n > 0 and format("%d hidden dungeon quest(s) will pop up again.", n) or "No hidden dungeon quests.")
end

local function WorldPos(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if not ok or not cont or not pos or ns.IsSecret(cont) or ns.IsSecret(pos) then return nil end
    local px, py
    if pos.GetXY then px, py = pos:GetXY() else px, py = pos.x, pos.y end
    if not px or ns.IsSecret(px) then return nil end
    return cont, px, py
end

local function SpotPos(s)
    local c = worldCache[s]
    if c == nil then
        local cont, x, y = WorldPos(s[1], s[2] / 100, s[3] / 100)
        c = cont and { cont, x, y } or false
        worldCache[s] = c
    end
    return c or nil
end

local function PlayerPos()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not map or ns.IsSecret(map) then return nil end
    local ok, p = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or not p or ns.IsSecret(p) then return nil end
    local x, y = p:GetXY()
    if not x or ns.IsSecret(x) or (x == 0 and y == 0) then return nil end
    return WorldPos(map, x, y)
end

-- ---------------------------------------------------------------------
--  DungeonJournal (another addon): open the quest there, if it's installed
-- ---------------------------------------------------------------------
-- The journal page and quest number for a quest; a quest earlier in a chain
-- opens the dungeon quest the chain leads to.
local function JournalTarget(qid)
    local FDJ = _G.ForeverDungeonJournal_NS
    if not (FDJ and type(FDJ.DB) == "table") then return nil end
    local function Find(id)
        for name, page in pairs(FDJ.DB) do
            if type(page) == "table" and type(page.quests) == "table" then
                for i, q in ipairs(page.quests) do
                    if type(q) == "table" and q.id == id then return name, i end
                end
            end
        end
    end
    local name, i = Find(qid)
    if name then return name, i end
    for final, steps in pairs(FDJ.QUEST_PREREQ_CHAINS or {}) do
        if type(steps) == "table" then
            for _, st in ipairs(steps) do
                if type(st) == "table" and st.id == qid then
                    name, i = Find(final)
                    if name then return name, i end
                end
            end
        end
    end
end
ns.DungeonJournalTarget = JournalTarget   -- (tests)

local function OpenInJournal(qid)
    local FDJ = _G.ForeverDungeonJournal_NS
    local name, i = JournalTarget(qid)
    if not (name and FDJ) then return false end
    local f = _G.ForeverDungeonJournalFrame
    if f then f:Show() elseif FDJ.ToggleJournal then pcall(FDJ.ToggleJournal) end
    if FDJ.OpenSearchResult then
        pcall(FDJ.OpenSearchResult, { kind = "quest", mode = "quests", dungeonName = name, questIndex = i })
    end
    return true
end

-- ---------------------------------------------------------------------
--  The card
-- ---------------------------------------------------------------------
local card, lastSpot, lastQuest
local function Card()
    if card then return card end
    local T = ns.Config.colors
    card = CreateFrame("Frame", "FLAGDungeonQuestCard", UIParent, "BackdropTemplate")
    if ns.Theme then ns.Theme.Register(card, { noCenter = true, size = 0.55 }) end
    card:SetSize(420, 86)   -- wide enough that most quest lines fit on one row
    card:SetPoint("TOP", UIParent, "TOP", 0, -190)
    card:SetFrameStrata("HIGH")
    card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
    card:SetBackdropColor(0.05, 0.06, 0.08, 0.94)
    card:SetBackdropBorderColor(1, 0.82, 0.1, 1)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(34, 34); card.icon:SetPoint("TOPLEFT", 12, -12)
    card.icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
    card.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    card.title:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 10, 0); card.title:SetPoint("RIGHT", -84, 0)
    card.title:SetJustifyH("LEFT")
    card.text = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.text:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4); card.text:SetPoint("RIGHT", -14, 0)
    card.text:SetJustifyH("LEFT"); card.text:SetJustifyV("TOP")
    local close = CreateFrame("Button", nil, card, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() card.Close() end)
    local pin = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    pin:SetSize(90, 20); pin:SetPoint("BOTTOMRIGHT", -10, 8); pin:SetText("Map pin")
    -- open the quest in DungeonJournal (only shown when that addon knows the quest)
    card.journal = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    card.journal:SetSize(120, 20); card.journal:SetPoint("RIGHT", pin, "LEFT", -6, 0)
    card.journal:SetText("Dungeon Journal")
    card.journal:SetScript("OnClick", function() if lastQuest then OpenInJournal(lastQuest) end end)
    -- Target the quest giver: a secure "/targetexact Name" button (the only way an
    -- addon may target on click). Secure buttons can't change in combat, so
    -- the card is only filled out of combat and hidden after it.
    card.target = CreateFrame("Button", "FLAGDungeonQuestTarget", card, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    card.target:SetSize(80, 20); card.target:SetPoint("BOTTOMLEFT", 10, 8)
    card.target:SetText("Target")
    card.target:RegisterForClicks("AnyUp", "AnyDown")
    card.target:SetAttribute("type", "macro")
    card.target:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Target " .. (self.who or "the quest giver"), 1, 1, 1)
        GameTooltip:AddLine("Puts a star over their head (when you may mark: solo, in a party, or raid leader / assist). Works when they're close enough to see.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    card.target:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- The star is part of the same secure macro ("/tm 1"): SetRaidTarget from
    -- addon code is blocked on Forever. Only added when you're allowed to mark
    -- (in a raid without lead/assist the game answers "You can't do that right
    -- now"), and not when they already have the star ("/tm 1" toggles).
    local function MayMark()
        if not (IsInRaid and IsInRaid()) then return true end   -- solo or a party: anyone may
        return (UnitIsGroupLeader and UnitIsGroupLeader("player")) or (UnitIsGroupAssistant and UnitIsGroupAssistant("player")) or false
    end
    card.target:SetScript("PreClick", function(self)
        if InCombatLockdown() or not self.who then return end
        local starred = false
        if UnitExists and UnitExists("target") then
            local name = UnitName("target")
            local mark = GetRaidTargetIndex and GetRaidTargetIndex("target")
            starred = not ns.IsSecret(name) and not ns.IsSecret(mark) and name == self.who and mark == 1
        end
        local star = MayMark() and not starred
        -- not found (too far, behind a wall, not spawned): /stopmacro so the
        -- star doesn't land on nothing ("You can't do that right now") or on
        -- whoever you had targeted before
        -- "/stopmacro [combat]": in a fight the button does nothing (a card
        -- closed mid-fight can only be made invisible, and a stray click on
        -- that spot must not clear or change your target)
        self:SetAttribute("macrotext", "/stopmacro [combat]\n" .. (starred and "" or "/cleartarget\n") .. "/targetexact " .. self.who
            .. (star and "\n/stopmacro [noexists]\n/tm 1" or ""))
    end)
    -- didn't find them: say why instead of leaving you guessing
    local toldFar = {}   -- [giver] = true: "can't target" said once this session
    card.target:SetScript("PostClick", function(self)
        if not self.who then return end
        local name = UnitExists and UnitExists("target") and UnitName("target")
        if ns.IsSecret(name) then return end
        if name ~= self.who then
            -- once per giver per session (not on every click)
            if not toldFar[self.who] then
                toldFar[self.who] = true
                ns.Print(format("Can't target %s from here - get closer (they must be in view). Map pin shows where they stand.", self.who))
            end
            return
        end
        -- targeted, but some NPCs can't get a raid star: the game shows a red
        -- "You can't do that right now" - the target worked, so clear it
        local mark = GetRaidTargetIndex and GetRaidTargetIndex("target")
        if not ns.IsSecret(mark) and mark ~= 1 and UIErrorsFrame and UIErrorsFrame.Clear then
            UIErrorsFrame:Clear()
        end
    end)
    -- the card holds a secure button: hiding it in combat is blocked, so wait
    local waitHide = CreateFrame("Frame")
    waitHide:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        card:SetAlpha(1); card:Hide()
    end)
    function card.Close()
        if InCombatLockdown() then
            card:SetAlpha(0)
            waitHide:RegisterEvent("PLAYER_REGEN_ENABLED")
        else
            card:Hide()
        end
    end
    -- Hide quest: the quests on this card never pop up again on this character
    card.hide = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    card.hide:SetSize(92, 20); card.hide:SetPoint("BOTTOMLEFT", 96, 8)
    card.hide:SetText("Hide quest")
    card.hide:SetScript("OnClick", function()
        local ids, names = {}, {}
        for _, e in ipairs(card.entries or {}) do
            ids[#ids + 1] = e.qid
            local q = Data() and Data()[e.qid]
            names[#names + 1] = q and q.n or ("quest " .. e.qid)
        end
        ns.HideDungeonQuests(ids)
        card.Close()
        ns.Print("Won't show again: " .. table.concat(names, ", ") .. ". Bring hidden quests back with /flag showquests.")
    end)
    card.hide:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(#(card.entries or {}) > 1 and "Hide these quests" or "Hide this quest", 1, 1, 1)
        GameTooltip:AddLine("They won't pop up again on this character. /flag showquests brings them back.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    card.hide:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Turn off: no more dungeon quest cards (same as the switch in Settings)
    card.off = CreateFrame("Button", nil, card)
    card.off:SetSize(54, 16); card.off:SetPoint("TOPRIGHT", -26, -6)
    local offText = card.off:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    offText:SetAllPoints(); offText:SetText("Turn off"); offText:SetJustifyH("RIGHT")
    card.off:SetScript("OnEnter", function(self)
        offText:SetFontObject("GameFontHighlightSmall")
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Turn off dungeon quest pop-ups", 1, 1, 1)
        GameTooltip:AddLine("Turn them back on in FLAG Settings > Helpers > Dungeon quests nearby.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    card.off:SetScript("OnLeave", function() offText:SetFontObject("GameFontDisableSmall"); GameTooltip:Hide() end)
    card.off:SetScript("OnClick", function()
        ns.db.dungeonQuestAlert = false
        if ns.Fire then ns.Fire("SETTINGS_CHANGED") end
        card.Close()
        ns.Print("Dungeon quest pop-ups are off. Turn them back on in Settings > Leveling & quests.")
    end)
    pin:SetScript("OnClick", function()
        local s = lastSpot
        if s and ns.SetWaypoint then ns.SetWaypoint(s[4], s[1], s[2], s[3], C_Map.GetMapInfo and (C_Map.GetMapInfo(s[1]) or {}).name) end
    end)
    card:Hide()
    return card
end

-- hits = quest IDs; spot = the giver to pin / target; zoneName = set for the
-- "quests in this town / zone" card (givers further away: no Target button)
local zoneTold = {}   -- [questID] = true: already on a town / zone card this session

local function Sound(soft)
    if not PlaySound then return end
    if soft then   -- picked one up: a quiet tick, on to the next
        pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_SELECT) or 875, "SFX")
        return
    end
    -- a sound you notice while riding (Master channel: heard even with effects turned down)
    local id = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
    pcall(PlaySound, id, "Master")
end

local function Lead(q)
    -- a quest above your level says so: you can take it now and keep it for later
    local me = UnitLevel and UnitLevel("player")
    local lvl = (me and q.lvl and q.lvl > me + 2) and format(", level %d", q.lvl) or ""
    return format("|cff8c94a3(%s%s%s)|r", q.step and "leads to " or "", q.d, lvl)
end

-- Point the card's buttons at one giver: Target (people only, not chests or
-- signs), Map pin and Dungeon Journal. Only called out of combat (secure button).
local function Aim(c, spot, qid, canTarget)
    lastSpot, lastQuest = spot, qid
    c.journal:SetShown(JournalTarget(qid) ~= nil)
    local npc = canTarget and not spot[5]
    c.target.who = spot[4]
    c.target:SetAttribute("macrotext", npc and ("/stopmacro [combat]\n/targetexact " .. spot[4]) or nil)
    c.target:SetShown(npc)
    c.hide:ClearAllPoints(); c.hide:SetPoint("BOTTOMLEFT", npc and 96 or 10, 8)
end

-- The card's lines. Town / zone card: one line per quest with its giver; the
-- giver you're standing next to (c.here) is lit up green.
local function NearTitle(c)
    local givers, first, thing = {}, nil, false
    for _, e in ipairs(c.entries) do
        if not givers[e.spot[4]] then
            givers[e.spot[4]] = true
            if not first then first, thing = e.spot[4], e.spot[5] and true or false end
        end
    end
    -- a chest / board / object: you click it, nobody to target
    if thing and first then first = "click the " .. first end
    local n = 0
    for _ in pairs(givers) do n = n + 1 end
    local count = #c.entries > 1 and format("  |cffffffff%d to pick up|r", #c.entries) or ""
    c.title:SetText(n > 1 and format("|cffffd100Dungeon quests here:|r %d givers%s", n, count)
        or format("|cffffd100Dungeon quest here:|r %s%s", first or "?", count))
end
local function Title(c)
    if c.mode == "zone" then
        c.title:SetText(format("|cffffd100Dungeon quests in %s:|r |cffffffff%d to pick up|r", c.zoneName or "this zone", #c.entries))
    else
        NearTitle(c)
    end
end

local function Render(c)
    Title(c)
    c.hide:SetText(#c.entries > 1 and "Hide these" or "Hide quest")
    local givers = {}
    for _, e in ipairs(c.entries) do givers[e.spot[4]] = true end
    local nGivers = 0
    for _ in pairs(givers) do nGivers = nGivers + 1 end
    local listGivers = c.mode == "zone" or nGivers > 1      -- a line per quest says who gives it
    -- every quest on its own line (a busy town like Kargath has 8+)
    local lines, MAXL = {}, 12
    for i, e in ipairs(c.entries) do
        if i <= MAXL then
            local q = Data()[e.qid]
            if listGivers then
                local here = c.here and e.spot[4] == c.here
                lines[#lines + 1] = here
                    and format("|cff4cd964> %s - %s (here)|r %s", q.n, e.spot[4], Lead(q))
                    or format("%s |cff8c94a3- %s|r %s", q.n, e.spot[4], Lead(q))
            else
                lines[#lines + 1] = format("%s %s", q.n, Lead(q))
            end
        end
    end
    if #c.entries > MAXL then lines[#lines + 1] = format("|cff8c94a3and %d more|r", #c.entries - MAXL) end
    c.text:SetText(table.concat(lines, "\n"))
    -- size to the real text: long lines wrap onto two rows (the buttons sit
    -- below, 36 px; title + gaps above)
    local th = c.text.GetStringHeight and c.text:GetStringHeight() or (#lines * 13)
    if not th or ns.IsSecret(th) or th < #lines * 12 then th = #lines * 13 end
    c:SetHeight(math.max(86, math.ceil(12 + 16 + 4 + th + 8 + 36)))
end

-- Town / zone card: shown when you arrive, closes after 20 seconds (or when you leave).
local function ShowZone(hits, spots, zoneName, map)
    local c = Card()
    c.mode, c.map, c.here, c.entries, c.zoneName = "zone", map, nil, {}, zoneName
    for i, qid in ipairs(hits) do c.entries[i] = { qid = qid, spot = spots[i] } end
    Aim(c, spots[1], hits[1], false)   -- too far to target yet
    Render(c)
    c:SetAlpha(1); c:Show()
    -- stays until you've picked them all up, leave the zone, or close it
    Sound()
    for i, qid in ipairs(hits) do
        local q, who = Data()[qid], spots[i]
        ns.Print(format("|cffffd100Dungeon quest in %s:|r %s from %s (%.0f, %.0f) %s", zoneName, q.n, who[4], who[2], who[3], Lead(q)), "detail")   -- (the card shows it)
    end
end

-- You're within 70 yards of givers: one close-up card for all of them (a
-- line per quest with its giver), Target on the nearest. Givers who come in
-- range later join the same card; only a giver new to the card plays the
-- sound.
-- The card no longer closes on a timer: it stays while you pick the quests
-- up (each one you take comes off, the next giver gets Target), and closes
-- when you walk away from the givers or leave the town.
local function CloseLater(c) end
local function ShowNear(found, bestSpot, bestQid)
    local c = Card()
    local fresh = not (c:IsShown() and c.mode == "near")
    if fresh then c.mode, c.map, c.entries = "near", nil, {} end
    local onCard, giversOnCard = {}, {}
    for _, e in ipairs(c.entries) do onCard[e.qid] = true; giversOnCard[e.spot[4]] = true end
    local newGiver = false
    for _, f in ipairs(found) do
        if not onCard[f.qid] then
            c.entries[#c.entries + 1] = { qid = f.qid, spot = f.spot }
            if not giversOnCard[f.spot[4]] then newGiver = true; giversOnCard[f.spot[4]] = true end
            local q = Data()[f.qid]
            ns.Print(format("|cffffd100Dungeon quest nearby:|r %s from %s %s", q.n, f.spot[4], Lead(q)), "detail")
        end
    end
    c.here = bestSpot[4]
    NearTitle(c)
    Aim(c, bestSpot, bestQid, true)
    Render(c)
    c:SetAlpha(1); c:Show()
    CloseLater(c)
    if fresh or newGiver then Sound() end
end

-- ---------------------------------------------------------------------
--  The check
-- ---------------------------------------------------------------------
-- Arriving in a town or zone (a new map): the quests whose givers are on this
-- map - e.g. someone deep in Undercity's Apothecarium you'd never pass within
-- 70 yards of. Once per quest per session.
local lastMap = nil
local function CheckZone()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not map or ns.IsSecret(map) or map == lastMap then return false end
    lastMap = map
    -- left the town / zone of the open card: it closes
    if card and card:IsShown() and card.mode == "zone" and card.map ~= map then card.Close() end
    local hits, at = {}, {}
    for _, qid in ipairs(candidates) do
        if not told[qid] and not zoneTold[qid] then
            for _, s in ipairs(Data()[qid].at) do
                if s[1] == map then hits[#hits + 1] = qid; at[#at + 1] = s; break end
            end
        end
    end
    if #hits == 0 then return false end
    for _, qid in ipairs(hits) do zoneTold[qid] = true end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    ShowZone(hits, at, info and info.name or "this zone", map)
    return true
end

-- distance (yards) from you to a giver spot on your continent, or nil
local function Dist(s, cont, px, py)
    local w = SpotPos(s)
    if not (w and w[1] == cont) then return nil end
    local dx, dy = w[2] - px, w[3] - py
    return sqrt(dx * dx + dy * dy)
end

local function Check()
    if not (ns.db and ns.db.dungeonQuestAlert) or not Data() then return end
    if InCombatLockdown() or (UnitOnTaxi and UnitOnTaxi("player")) or UnitIsDeadOrGhost("player") then return end
    if IsInInstance and IsInInstance() then return end
    if not candidates then Rebuild() end
    if #candidates == 0 then return end
    if CheckZone() then return end
    local cont, px, py = PlayerPos()
    if not cont then return end
    -- every quest not shown yet whose giver is within range (its nearest spot)
    local found, bestSpot, bestD, bestQid = {}, nil, nil, nil
    for _, qid in ipairs(candidates) do
        if not told[qid] then
            local qs, qd
            for _, s in ipairs(Data()[qid].at) do
                local d = Dist(s, cont, px, py)
                if d and d <= RANGE and (not qd or d < qd) then qs, qd = s, d end
            end
            if qs then
                found[#found + 1] = { qid = qid, spot = qs }
                if not bestD or qd < bestD then bestSpot, bestD, bestQid = qs, qd, qid end
            end
        end
    end
    local c = card
    -- walked away from every giver on the near card: it closes
    if c and c:IsShown() and c.mode == "near" and c.entries and #c.entries > 0 then
        local close = false
        for _, e in ipairs(c.entries) do
            local d = Dist(e.spot, cont, px, py)
            if d and d <= RANGE * 1.6 then close = true; break end
        end
        if not close then c.Close() end
    end
    -- a card already open: Target follows the nearest giver on it as you walk
    if c and c:IsShown() and (c.mode == "near" or c.mode == "zone") and c.entries then
        for _, e in ipairs(c.entries) do
            local d = Dist(e.spot, cont, px, py)
            if d and d <= RANGE and (not bestD or d < bestD) then bestSpot, bestD, bestQid = e.spot, d, e.qid end
        end
    end
    if #found == 0 then
        -- nothing new: just keep the open card's Target on the nearest giver
        if c and c:IsShown() and bestSpot and c.here ~= bestSpot[4] then
            c.here = bestSpot[4]
            if c.mode == "near" then NearTitle(c) end
            Aim(c, bestSpot, bestQid, true)
            Render(c)
        end
        return
    end
    for _, f in ipairs(found) do told[f.qid] = true end
    -- the town card of this map is open and names these quests: light the
    -- giver up there (Target on), no second card
    if c and c:IsShown() and c.mode == "zone" then
        local onCard = {}
        for _, e in ipairs(c.entries) do onCard[e.qid] = true end
        local all = true
        for _, f in ipairs(found) do if not onCard[f.qid] then all = false end end
        if all then
            c.here = bestSpot[4]
            Aim(c, bestSpot, bestQid, true)
            Render(c)
            return
        end
    end
    ShowNear(found, bestSpot, bestQid)
end
ns.CheckDungeonQuests = Check   -- (tests)

-- /flag dq: every dungeon quest with a giver in this zone, and why it does
-- or doesn't pop up (for bug reports: "no card in Azshara")
function ns.DungeonQuestWhy()
    local data = Data()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not data or not map or ns.IsSecret(map) then ns.Print("Dungeon quests: no quest list or no map right now."); return end
    ReadLog()
    local level = UnitLevel("player") or 1
    local race = select(3, UnitRace("player"))
    local class = select(3, UnitClass("player"))
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    ns.Print(format("Dungeon quests in %s (map %d, list from %s, alert %s, last map %s, %d to show):", info and info.name or "?", map,
        tostring(source), ns.db.dungeonQuestAlert and "on" or "off", tostring(lastMap), candidates and #candidates or -1))
    local n = 0
    for qid, q in pairs(data) do
        local here
        for _, s in ipairs(q.at or {}) do if s[1] == map then here = s; break end end
        if here then
            n = n + 1
            local why
            if Hidden()[qid] then why = "hidden (Hide quest)"
            elseif Done(qid) then why = "done"
            elseif InLog(qid, q.n) then why = "in your quest log"
            elseif q.crumbFor and (Done(q.crumbFor) or InLog(q.crumbFor)) then why = "lead-in to a quest you have/did"
            elseif level < (q.req or 0) then why = "needs level " .. q.req
            elseif q.max and q.max > 0 and level > q.max then why = "max level " .. q.max
            elseif q.lvl and q.lvl > 0 and level - q.lvl > BELOW then why = "too low (level " .. q.lvl .. ")"
            elseif not MaskOK(q.r, race) then why = "other faction/race"
            elseif not MaskOK(q.c, class) then why = "other class"
            else
                for _, p in ipairs(q.preAll or {}) do if not Done(p) then why = "needs quest " .. p .. " first" end end
                if not why and q.pre and #q.pre > 0 then
                    local any = false
                    for _, p in ipairs(q.pre) do if Done(p) then any = true end end
                    if not any then why = "needs quest " .. table.concat(q.pre, " or ") .. " first" end
                end
            end
            why = why or ((told[qid] and "shown (close-up) this session") or (zoneTold[qid] and "shown (zone card) this session") or "will show")
            ns.Print(format("  %d %s - %s (%.1f, %.1f): %s", qid, q.n or "?", here[4] or "?", here[2], here[3], why))
        end
    end
    if n == 0 then ns.Print("  none with a giver on this map.") end
end

-- You took a quest that's on the card: it comes off, a quiet tick, and
-- Target moves to the next giver. All taken: the card says so and closes.
local function TitleOf(qid)
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, t = pcall(C_QuestLog.GetTitleForQuestID, qid)
        if ok and type(t) == "string" and not ns.IsSecret(t) then return t:lower() end
    end
end
local function OnAccepted(qid)
    local c = card
    if not (c and c:IsShown() and c.entries and #c.entries > 0) then return end
    local title = TitleOf(qid)
    local left, removed = {}, false
    for _, e in ipairs(c.entries) do
        local q = Data()[e.qid]
        if e.qid == qid or (title and q and q.n and q.n:lower() == title) then removed = true
        else left[#left + 1] = e end
    end
    if not removed then return end
    told[qid] = true
    c.entries = left
    if #left == 0 then
        c.title:SetText("|cff4cd964All dungeon quests here picked up|r")
        c.text:SetText("")
        C_Timer.After(3, function() if c.entries == left then c.Close() end end)
        Sound(true)
        return
    end
    -- the next one: same giver if they have more, else the next on the list
    local nextE = left[1]
    for _, e in ipairs(left) do if c.here and e.spot[4] == c.here then nextE = e; break end end
    c.here = nextE.spot[4]
    if not InCombatLockdown() then Aim(c, nextE.spot, nextE.qid, c.mode == "near") end
    Render(c)
    Sound(true)
end
ns.DungeonQuestAccepted = OnAccepted   -- (tests)

local ev = CreateFrame("Frame")
ev:RegisterEvent("QUEST_ACCEPTED")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:RegisterEvent("QUEST_REMOVED")
-- the quest log loads a moment AFTER login: re-read it when it updates
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:SetScript("OnEvent", function(_, event, qid, qid2)
    if event == "QUEST_ACCEPTED" then
        -- (questID) or, in older clients, (logIndex, questID)
        local id = type(qid2) == "number" and qid2 or qid
        if type(id) == "number" and not ns.IsSecret(id) then OnAccepted(id) end
    end
    -- remember every quest you hand in (the game's own flag can be missing)
    if event == "QUEST_TURNED_IN" and type(qid) == "number" and not ns.IsSecret(qid) then
        local mine = MyDone()
        if mine then mine[qid] = true end
    end
    candidates = nil   -- rebuilt on the next check
    if event ~= "QUEST_LOG_UPDATE" then lastMap = nil end
end)

ns.On("READY", function()
    if ns.db.dungeonQuestAlert == nil then ns.db.dungeonQuestAlert = true end
    C_Timer.NewTicker(CHECK_EVERY, function()
        local ok, err = pcall(Check)
        if not ok and ns.ReportError then ns.ReportError("dungeon quest alert", err) end
    end)
end)
