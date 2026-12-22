-- =====================================================================
--  FLAG - Extras.lua
--    1. Daily briefing  - your best moves today, once a day at login
--    2. Goal planner    - "Epic mount: 680g short -> sell these, farm there"
--                         (presets or your own goal)
--    3. Quest rewards   - marks the best quest reward: an upgrade for your
--                         spec, or the most gold
--  "/flag brief" and "/flag goal" open the windows.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local UI = ns.UI
local FS = C.fontSize
local format, floor, max = string.format, math.floor, math.max

local function G(copper) return ns.Money(copper or 0, true) end
local function Color(text, c) return ns.ColorText(text, c) end

-- ---------------------------------------------------------------------
--  Gold per hour you usually make (this session, or your best saved one)
-- ---------------------------------------------------------------------
local function GoldPerHour()
    local s = ns.SessionSummary and ns.SessionSummary()
    if s and s.minutes >= 15 and (s.perHour or 0) > 0 then   -- zero-ok: unknown rate is skipped
        return s.perHour, "this session"
    end
    if ns.db.goldRate then return ns.db.goldRate, "your usual" end
    return nil
end

-- best mob near your level (gold per kill), from the farming data
local function FarmSpots(n)
    local level = UnitLevel("player") or 60
    local list = {}
    for _, s in ipairs(ns.MarketData().farmSpots or {}) do
        if not s.instance and not s.rare and (s.maxLevel or 0) >= level - (C.farmLevelRange or 3)
           and (s.minLevel or 0) <= level + (C.farmLevelRange or 3) then
            local gpk = (ns.MobValue and ns.MobValue(s.npcID, s)) or 0
            if gpk > 0 then
                list[#list + 1] = { gpk = gpk, name = s.name or (ns.MobName and ns.MobName(s.npcID)) or "?", zone = s.zoneName or "" }
            end
        end
    end
    table.sort(list, function(a, b) return a.gpk > b.gpk end)
    for i = (n or 1) + 1, #list do list[i] = nil end
    return list
end
local function BestFarmSpot() return FarmSpots(1)[1] end

-- What your bags would make if you sold now (AH net + vendor)
local function SellableNow()
    local t = ns.totals or {}
    return (t.postNet or 0) + (t.vendorTotal or 0), t.postCount or 0, t.vendorCount or 0
end

-- Remaining cost to level a crafting profession to 300 (same as the Professions tab)
local function ProfessionCost(name, skill)
    local route = (ns.ProfRoutes and ns.ProfRoutes() or ns.MarketData().professions or {})[name]
    if not route then return nil end
    local total = 0
    for _, st in ipairs(route.steps or {}) do
        local part = skill >= st.to and 0 or (skill <= st.from and 1 or (st.to - skill) / (st.to - st.from))
        if part > 0 then
            total = total + st.cost * part + (skill < st.from and (st.train or 0) or 0)
            if (st.recipeCost or 0) > 0 and not (ns.KnowsRecipe and ns.KnowsRecipe(st.spell)) then total = total + st.recipeCost end
        end
    end
    return total
end

-- ---------------------------------------------------------------------
--  A simple window with a title and lines of text
-- ---------------------------------------------------------------------
local function Window(name, title, w, h)
    local win = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if ns.Theme then ns.Theme.Register(win, { noCenter = true, size = 0.7, open = true }) end
    win:SetSize(w, h)
    win:SetPoint("CENTER", 0, 120)
    win:SetFrameStrata("DIALOG")
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    UI.Skin(win, T.panel, T.accent)
    win:Hide()
    tinsert(UISpecialFrames, name)
    win.title = UI.Text(win, FS.big - 4, T.accent)
    win.title:SetPoint("TOPLEFT", 16, -14)
    win.title:SetText(title)
    win.body = UI.Text(win, FS.normal, T.text)
    win.body:SetPoint("TOPLEFT", 16, -48)
    win.body:SetPoint("RIGHT", -16, 0)
    win.body:SetJustifyH("LEFT")
    win.body:SetJustifyV("TOP")
    win.body:SetWordWrap(true)
    local close = UI.Button(win, "Close", 90, 28, "ghost", function() win:Hide() end)
    close:SetPoint("BOTTOMRIGHT", -14, 12)
    return win
end

-- =====================================================================
--  1. Daily briefing
-- =====================================================================
local brief = Window("FLAGBriefingWindow", "FLAG - your best moves today", 600, 380)

function ns.BriefingLines()
    local lines = {}
    local function Add(text) lines[#lines + 1] = text end

    -- gold waiting in the mailbox
    local w = ns.WaitingGold and ns.WaitingGold()
    if w and (w.total or 0) > 0 then
        Add(format("Collect %s from your mailbox (sold auctions).", Color(G(w.total), T.positive)))
    end

    -- best item to post on the AH
    local post = ns.lists and ns.lists.post or {}
    if post[1] then
        local e = post[1]
        Add(format("Post %s on the AH: %s more than the vendor pays.", e.link or e.name, Color(G(e.extraGold), T.positive)))
    end
    local sellNow, postCount, vendorCount = SellableNow()
    if sellNow > 0 then
        Add(format("Your bags are worth %s right now (%d to post, %d to vendor).", Color(G(sellNow), T.positive), postCount, vendorCount))
    end

    -- bank items whose price is up
    local alert = ns.lists and ns.lists.bankAlerts and ns.lists.bankAlerts[1]
    if alert then
        Add(format("%s in your bank is up %s - a good moment to sell.", alert.link or alert.name, ns.Pct(alert.trendPct or 0, true)))
    end

    -- forecast: the bag item whose price is about to move the most (gold-wise)
    local move
    for _, e in pairs(ns.results or {}) do
        local m = e.itemID and ns.GetMarket(e.itemID)
        if m and m.fc and math.abs(m.fc) >= 15 and not e.inBank and e.netAH and e.netAH > 0 then
            local impact = math.abs(e.netAH * m.fc / 100)
            if not move or impact > move.impact then move = { e = e, fc = m.fc, hit = m.fcHit or 0, impact = impact } end
        end
    end
    if move then
        local name = move.e.link or move.e.name
        if move.fc > 0 then
            Add(format("Hold %s: forecast %s in 24h (right %d%% of the time) - sell tomorrow.", name, Color("+" .. move.fc .. "%", T.positive), move.hit))
        else
            Add(format("Sell %s today: forecast %s in 24h (right %d%% of the time).", name, Color(move.fc .. "%", T.negative), move.hit))
        end
    end

    -- crash / spike on items you own
    local shocks = ns.OwnedShocks and ns.OwnedShocks() or {}
    if shocks[1] then Add(ns.ShockText(shocks[1])) end

    -- best day: items in your bags that sell best TODAY
    local today, seen = ns.Today(), {}
    for _, e in pairs(ns.results or {}) do
        local m = e.itemID and ns.GetMarket(e.itemID)
        if m and m.bestDay == today and not seen[e.itemID] and not e.inBank and e.netAH and e.netAH > 0 then
            seen[e.itemID] = true
            local hour = m.bestHour and format(" (best around %02d:00)", ns.LocalHour(m.bestHour)) or ""
            Add(format("%s sells best on %ss - today%s.", e.link or e.name, ns.DayName(today), hour))
            break
        end
    end

    -- cheapest profession to level
    local cheapest
    for name, p in pairs(ns.GetMyProfessions and ns.GetMyProfessions() or {}) do
        if p.rank < 300 then
            local cost = ProfessionCost(name, p.rank)
            if cost and (not cheapest or cost < cheapest.cost) then cheapest = { name = name, rank = p.rank, cost = cost } end
        end
    end
    if cheapest then
        Add(format("%s %d -> 300 costs about %s at today's prices (Professions tab).", cheapest.name, cheapest.rank, Color(G(cheapest.cost), T.accent)))
    end

    -- your goal (a "<profession> to 300" goal you already reached is cleared)
    local goal = ns.db.goal
    if goal and ns.GoalSkillDone and ns.GoalSkillDone(goal) then
        ns.db.goal = nil
        goal = nil
    end
    if goal and goal.target then
        local short = goal.target - GetMoney()
        if short > 0 then
            Add(format("Goal \"%s\": %s to go (/flag goal for the plan).", goal.name, Color(G(short), T.accent)))
        else
            Add(format("Goal \"%s\": you have enough gold - go get it!", goal.name))
        end
    end

    -- where to farm
    local spot = BestFarmSpot()
    if spot then
        Add(format("Best farming near your level: %s (%s) - %s per kill.", spot.name, spot.zone, G(spot.gpk)))
    end
    return lines
end

function ns.ShowBriefing()
    ns.RequestScan()
    C_Timer.After(0.3, function()
        local lines = ns.BriefingLines()
        local text = {}
        for i, l in ipairs(lines) do text[#text + 1] = format("|cffffc840%d.|r %s", i, l) end
        if #text == 0 then text[1] = "Nothing special today - go have fun!" end
        brief.body:SetText(table.concat(text, "\n\n"))
        brief:SetHeight(max(200, (brief.body:GetStringHeight() or 0) + 110))
        brief:Show()
    end)
end

local briefOff = UI.Button(brief, "Don't show at login", 170, 28, "ghost", function()
    ns.SetOption("dailyBriefing", false); brief:Hide()
    ns.Print("Daily briefing off. Open it any time with /flag brief.")
end)
briefOff:SetPoint("BOTTOMLEFT", 14, 12)

-- once a day per character, a few seconds after login
ns.On("READY", function()
    if ns.db.dailyBriefing == false then return end
    local today = date("%Y-%m-%d")
    ns.db.briefingShown = ns.db.briefingShown or {}
    local key = ns.CharKey()
    if ns.db.briefingShown[key] == today then return end
    C_Timer.After(8, function()
        if InCombatLockdown and InCombatLockdown() then return end
        ns.db.briefingShown[key] = today
        ns.ShowBriefing()
    end)
end)

-- =====================================================================
--  2. Goal planner
-- =====================================================================
local PRESETS = {
    { label = "Mount (lvl 40)", name = "Riding + mount (level 40)", gold = 100 },
    { label = "Epic mount (lvl 60)", name = "Epic riding + mount (level 60)", gold = 1000 },
    { label = "Profession to 300", name = "Profession to 300", profession = true },
    { label = "Custom goal", name = "Custom goal", custom = true },
}
local GOAL_W = 680
local goalWin = Window("FLAGGoalWindow", "FLAG - goal planner", GOAL_W, 470)
goalWin.body:ClearAllPoints()
goalWin.body:SetPoint("TOPLEFT", 16, -170)
goalWin.body:SetPoint("RIGHT", -16, 0)

local presetLabel = UI.Text(goalWin, FS.normal, T.muted)
presetLabel:SetPoint("TOPLEFT", 16, -48)
presetLabel:SetText("Pick a goal (you can change the amount):")

local nameBox, goldBox
local function EditBox(w, numeric)
    local b = CreateFrame("EditBox", nil, goalWin, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(w, 28)
    b:SetAutoFocus(false)
    b:SetFontObject(ChatFontNormal)
    b:SetTextInsets(8, 8, 0, 0)
    if numeric then b:SetNumeric(true) end
    UI.Skin(b, T.background, T.border)
    b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return b
end

local function SaveGoal()
    local gold = tonumber(goldBox:GetText())
    local name = nameBox:GetText()
    if gold and gold > 0 then
        ns.db.goal = { name = (name ~= "" and name or "My goal"), target = gold * 10000 }
    end
    ns.RefreshGoal()
end

-- four equal buttons filling the row
local GAP = 8
local btnW = floor((GOAL_W - 32 - GAP * (#PRESETS - 1)) / #PRESETS)
local x = 16
for _, p in ipairs(PRESETS) do
    local b = UI.Button(goalWin, p.label, btnW, 30, "ghost", function()
        local gold, name = p.gold, p.name
        if p.profession then
            local best
            for pname, info in pairs(ns.GetMyProfessions and ns.GetMyProfessions() or {}) do
                local cost = info.rank < 300 and ProfessionCost(pname, info.rank)
                if cost and (not best or cost > best.cost) then best = { name = pname, cost = cost } end
            end
            if best then gold, name = math.ceil(best.cost / 10000), best.name .. " to 300"
            else ns.Print("No crafting profession to level (or no route data)."); return end
        elseif p.custom then
            gold, name = tonumber(goldBox:GetText()) or 50, (nameBox:GetText() ~= "" and nameBox:GetText() or "My goal")
        end
        nameBox:SetText(name); goldBox:SetText(tostring(gold))
        SaveGoal()
    end)
    b:SetPoint("TOPLEFT", x, -72)
    b.tooltip = p.gold and format("%s: %dg (change the amount if WoW: Forever prices differ)", p.name, p.gold)
        or (p.profession and "Gold to level your most expensive crafting profession to 300, at today's prices")
        or "Type your own goal and its price below"
    x = x + btnW + GAP
end

local nameLabel = UI.Text(goalWin, FS.normal, T.muted)
nameLabel:SetPoint("TOPLEFT", 16, -118)
nameLabel:SetText("Goal:")
nameBox = EditBox(300)
nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 8, 0)
local goldLabel = UI.Text(goalWin, FS.normal, T.muted)
goldLabel:SetPoint("LEFT", nameBox, "RIGHT", 14, 0)
goldLabel:SetText("Gold:")
goldBox = EditBox(90, true)
goldBox:SetPoint("LEFT", goldLabel, "RIGHT", 8, 0)
local setBtn = UI.Button(goalWin, "Set goal", 100, 28, "primary", SaveGoal)
setBtn:SetPoint("LEFT", goldBox, "RIGHT", 10, 0)
nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus(); SaveGoal() end)
goldBox:SetScript("OnEnterPressed", function(self) self:ClearFocus(); SaveGoal() end)

-- A "<profession> to 300" goal (from the preset button) is done once that
-- skill is 300, whatever your gold says.
function ns.GoalSkillDone(goal)
    local prof = goal and goal.name and goal.name:match("^(.-) to 300$")
    if not prof then return false end
    local info = (ns.GetMyProfessions and ns.GetMyProfessions() or {})[prof]
    return info and info.rank and info.rank >= 300 or false
end

-- The plan, as text lines
function ns.GoalPlan()
    local goal = ns.db.goal
    if ns.GoalSkillDone(goal) then
        ns.db.goal = nil
        goal = nil
    end
    if not goal or not goal.target then return { "Pick a preset or type your own goal and its price, then Set goal." } end
    local lines = {}
    local function Add(t) lines[#lines + 1] = t end
    local have = GetMoney()
    local short = goal.target - have
    Add(format("|cffffc840%s|r: %s   -   you have %s", goal.name, G(goal.target), G(have)))
    if short <= 0 then
        Add(Color("You have enough gold. Go get it!", T.positive))
        return lines
    end
    Add(format("Still needed: %s  (%d%% done)", Color(G(short), T.accent), floor(have / goal.target * 100)))
    Add(" ")
    local left = short
    -- 1. gold waiting in the mail
    local w = ns.WaitingGold and ns.WaitingGold()
    if w and (w.total or 0) > 0 then
        Add(format("1. Collect %s from sold auctions (mailbox + mail still on its way).", G(w.total)))
        left = left - w.total
    end
    -- 2. sell what's in your bags
    local sellNow, postCount, vendorCount = SellableNow()
    if sellNow > 0 then
        Add(format("%d. Sell your bags: %s (%d items to post on the AH, %d to vendor).", #lines - 2, G(sellNow), postCount, vendorCount))
        left = left - sellNow
    end
    -- 3. farm the rest
    if left > 0 then
        local rate, how = GoldPerHour()
        local spot = BestFarmSpot()
        local step = #lines - 2
        if rate and rate > 0 then
            Add(format("%d. Farm the rest (%s): about %s at %s/hour (%s).", step, G(left),
                Color(format("%.1f hours", left / rate), T.accent), G(rate), how))
        else
            Add(format("%d. Farm the rest: %s. (Play 15+ minutes and FLAG learns your gold per hour.)", step, G(left)))
        end
        if spot and spot.gpk > 0 then
            Add(format("    Best near your level: %s in %s - %s per kill = about %d kills.", spot.name, spot.zone,
                G(spot.gpk), math.ceil(left / spot.gpk)))
        end
    else
        Add(Color("Selling what you have is enough!", T.positive))
    end
    return lines
end

function ns.RefreshGoal()
    if not goalWin:IsShown() then return end
    local g = ns.db.goal
    if g and not nameBox:HasFocus() and not goldBox:HasFocus() then
        nameBox:SetText(g.name or ""); goldBox:SetText(tostring(floor((g.target or 0) / 10000)))
    end
    goalWin.body:SetText(table.concat(ns.GoalPlan(), "\n"))
end
function ns.ShowGoal()
    ns.RequestScan()
    goalWin:Show()
    C_Timer.After(0.3, ns.RefreshGoal)
end
local clearBtn = UI.Button(goalWin, "Clear goal", 110, 28, "ghost", function()
    ns.db.goal = nil; nameBox:SetText(""); goldBox:SetText(""); ns.RefreshGoal()
end)
clearBtn:SetPoint("BOTTOMLEFT", 14, 12)
ns.On("SCAN_DONE", function() ns.RefreshGoal() end)

-- goal reached: tell once
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_MONEY")
frame:SetScript("OnEvent", function()
    local g = ns.db and ns.db.goal
    if g and g.target and not g.told and GetMoney() >= g.target then
        g.told = true
        ns.Print(format("|cff33ff66Goal reached: %s! You have %s.|r", g.name, G(GetMoney())))
    end
    ns.RefreshGoal()
end)

-- =====================================================================
--  3. Quest reward picker
-- =====================================================================
local marks = {}
local function RewardButton(i)
    return _G["QuestInfoRewardsFrameQuestInfoItem" .. i]
        or (QuestInfoRewardsFrame and QuestInfoRewardsFrame.RewardButtons and QuestInfoRewardsFrame.RewardButtons[i])
end
-- Short gold for the chip on the icon: "7g", "88s", "40c"
local function ShortGold(c)
    if c >= 10000 then return floor(c / 10000) .. "g" end
    if c >= 100 then return floor(c / 100) .. "s" end
    return c .. "c"
end

-- The mark sits ON the reward's icon (a small chip across its top and a
-- coloured frame), never over the item name: long names wrap to two lines
-- and filled the corner where the old text was.
local function Mark(i, text, color)
    local btn = RewardButton(i)
    if not btn then return end
    local icon = rawget(btn, "Icon") or (btn.GetName and btn:GetName() and _G[btn:GetName() .. "IconTexture"]) or btn
    local m = marks[btn]
    if not m then
        m = CreateFrame("Frame", nil, btn)
        m:SetFrameLevel(btn:GetFrameLevel() + 5)
        m:SetPoint("TOPLEFT", icon, "TOPLEFT", -1, 1)
        m:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 1, -1)
        m.edges = {}
        local function Edge(p1, p2, w, h)
            local t = m:CreateTexture(nil, "OVERLAY")
            t:SetPoint(p1); t:SetPoint(p2)
            if w then t:SetWidth(w) else t:SetHeight(h) end
            m.edges[#m.edges + 1] = t
        end
        Edge("TOPLEFT", "TOPRIGHT", nil, 2); Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
        Edge("TOPLEFT", "BOTTOMLEFT", 2, nil); Edge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)
        m.bg = m:CreateTexture(nil, "ARTWORK")
        m.bg:SetColorTexture(0, 0, 0, 0.8)
        m.bg:SetPoint("TOPLEFT", 2, -2); m.bg:SetPoint("TOPRIGHT", -2, -2); m.bg:SetHeight(12)
        m.text = m:CreateFontString(nil, "OVERLAY")
        m.text:SetFont(C.font, 9, "OUTLINE")
        m.text:SetPoint("CENTER", m.bg, "CENTER", 0, 0)
        marks[btn] = m
    end
    m.text:SetText(text)
    m.text:SetTextColor(color[1], color[2], color[3])
    for _, e in ipairs(m.edges) do e:SetColorTexture(color[1], color[2], color[3], 0.95) end
    m:Show()
end

-- Returns true when it's done, false when a choice isn't loaded yet (the
-- caller asks again shortly). With one unknown choice, the "best" pick could
-- be wrong, so nothing is marked or printed until all of them are known.
function ns.PickQuestReward()
    for _, m in pairs(marks) do m:Hide() end
    if ns.db.questRewards == false then return true end
    local n = GetNumQuestChoices and GetNumQuestChoices() or 0   -- zero-ok: no API = no choices to rank
    if n < 2 then return true end
    local bestUp, bestGold
    for i = 1, n do
        local link = GetQuestItemLink("choice", i)
        if not link then return false end            -- reward buttons not filled in yet
        local _, _, count = GetQuestItemInfo("choice", i)
        local itemID = tonumber(link:match("item:(%d+)"))
        local name = ns.GetItemInfo(link)
        if not name then
            if ns.RequestItem then ns.RequestItem(itemID) end
            return false
        end
        local up, pending = nil, false
        if ns.UpgradeInfo then up, pending = ns.UpgradeInfo(link) end
        if pending then return false end             -- its stats / your gear still loading
        -- gold: AH after the cut or vendor, whichever is more; unknown = not ranked
        local value = itemID and ns.ItemValue(itemID, link)   -- the reward's own version (its vendor price)
        local gold = value and value * max(1, count or 1)
        if up and up.pct > (C.upgradeMinPct or 1) and not up.later and (not bestUp or up.pct > bestUp.pct) then
            bestUp = { i = i, pct = up.pct, link = link }
        end
        if gold and (not bestGold or gold > bestGold.gold) then bestGold = { i = i, gold = gold, link = link } end
    end
    if bestUp then
        Mark(bestUp.i, format("+%d%%", floor(bestUp.pct + 0.5)), T.positive)
    end
    if bestGold and bestGold.gold > 0 and (not bestUp or bestGold.i ~= bestUp.i) then
        Mark(bestGold.i, ShortGold(bestGold.gold), T.accent)
    end
    if bestUp then
        ns.Print(format("Quest reward: %s is an upgrade (+%d%% for your spec).%s", bestUp.link, floor(bestUp.pct + 0.5),
            (bestGold and bestGold.i ~= bestUp.i) and format(" Most gold: %s (%s).", bestGold.link, G(bestGold.gold)) or ""))
    elseif bestGold and bestGold.gold > 0 then
        ns.Print(format("Quest reward: no upgrade for you - take %s for the most gold (%s).", bestGold.link, G(bestGold.gold)), "info")
    end
    return true
end

local QUEST_TRIES = 6     -- a choice not loaded yet: ask again every 0.5s, this many times
local questTry = 0        -- bumps on every QUEST_COMPLETE so an old retry stops
local function TryQuestReward(id, tries)
    if id ~= questTry then return end
    local ok, done = pcall(ns.PickQuestReward)
    if not ok then
        if ns.ReportError then ns.ReportError("QuestReward", done) end
    elseif not done and tries < QUEST_TRIES then
        C_Timer.After(0.5, function() TryQuestReward(id, tries + 1) end)
    end
end

local qf = CreateFrame("Frame")
qf:RegisterEvent("QUEST_COMPLETE")
-- the game reuses the same reward buttons when you look at a quest to accept
-- it: a mark left from the last turn-in must not show there
for _, e in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_FINISHED", "QUEST_GREETING", "GOSSIP_SHOW" }) do pcall(qf.RegisterEvent, qf, e) end
qf:SetScript("OnEvent", function(_, event)
    if event ~= "QUEST_COMPLETE" then
        questTry = questTry + 1                 -- stops a retry still waiting
        for _, m in pairs(marks) do m:Hide() end
        return
    end
    -- the reward buttons are filled in right after the event
    questTry = questTry + 1
    local id = questTry
    C_Timer.After(0.2, function() TryQuestReward(id, 0) end)
end)

-- =====================================================================
--  4. Ask FLAG - plain questions answered from FLAG's own data
--     (no internet, no AI service: it understands set kinds of question)
--     /flag ask what should I sell      /flag ask where do I farm
--     /flag ask price Silk Cloth        /flag ask what will go up
-- =====================================================================
local function Minutes(sec)
    sec = floor(sec or 0)
    if sec >= 3600 then return format("%dh %02dm", floor(sec / 3600), floor(sec % 3600 / 60)) end
    return format("%dm", floor(sec / 60))
end

-- item from a link, an ID or (part of) a name on your AH
local function FindItem(text)
    local id = tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%s*(%d+)%s*$"))
    if id then return id end
    local q = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #q < 3 then return nil end
    local best, bestLen
    for itemID, d in pairs(ns.MarketData().items or {}) do
        local n = d.name and d.name:lower()
        if n then
            if n == q then return itemID end
            if n:find(q, 1, true) and (not bestLen or #n < bestLen) then best, bestLen = itemID, #n end
        end
    end
    return best
end

local function ItemText(itemID)
    local name, link = ns.GetItemInfo(itemID)
    local d = (ns.MarketData().items or {})[itemID]
    return link or name or (d and d.name) or ("item " .. itemID)
end

local ANSWERS = {}
local PROF_NAMES = { alchemy = "Alchemy", blacksmithing = "Blacksmithing", enchanting = "Enchanting",
    engineering = "Engineering", leatherworking = "Leatherworking", tailoring = "Tailoring",
    cooking = "Cooking", ["first aid"] = "First Aid" }

function ANSWERS.price(itemID)
    local m = ns.GetMarket(itemID)
    if not m then return { ItemText(itemID) .. ": not on your auction house right now." } end
    local out = { format("%s: %s on your AH (%d listed)", ItemText(itemID), G(m.price), m.qty or 0) }
    if m.sold then out[#out + 1] = format("  Sells ~%d per day. 24h trend: %s", floor(m.sold + 0.5), ns.Pct(m.trend or 0, true)) end
    if m.fc then
        out[#out + 1] = format("  Next 24h: %s%d%% (forecast, right %d%% of the time)", m.fc > 0 and "+" or "", m.fc, m.fcHit or 0)
    end
    if m.bestHour or m.bestDay then
        local when = {}
        if m.bestDay then when[#when + 1] = ns.DayName(m.bestDay) end
        if m.bestHour then when[#when + 1] = format("around %02d:00", ns.LocalHour(m.bestHour)) end
        out[#out + 1] = "  Best time to post: " .. table.concat(when, ", ")
    end
    local vendor = select(11, ns.GetItemInfo(itemID))
    if vendor and vendor > 0 then out[#out + 1] = "  Vendor pays " .. G(vendor) end
    return out
end

function ANSWERS.sell()
    local out = {}
    local post = ns.lists and ns.lists.post or {}
    if #post == 0 then out[1] = "Nothing in your bags is worth more on the AH than at a vendor right now."
    else
        out[1] = format("Post these on the AH (%d item(s) in total):", #post)
        for i = 1, math.min(3, #post) do
            local e = post[i]
            local m = ns.GetMarket(e.itemID) or {}
            local hint = (m.fc or 0) >= 15 and "  - but forecast says WAIT a day (+" .. m.fc .. "%)" or ""
            out[#out + 1] = format("  %s: %s, %s more than a vendor%s", e.link or e.name, G(e.netAH), G(e.extraGold), hint)
        end
    end
    local t = ns.totals or {}
    if (t.vendorCount or 0) > 0 then
        out[#out + 1] = format("Vendor the rest: %d item(s) for %s (Vendor & DE tab).", t.vendorCount, G(t.vendorTotal))
    end
    return out
end

function ANSWERS.forecast()
    local up, down = {}, {}
    for itemID, d in pairs(ns.MarketData().items or {}) do
        -- only real markets: sells daily, enough listed, and ~5g+ of it changes hands per day
        if d.fc and d.price and (d.sold or 0) >= 3 and (d.qty or 0) >= 5 and d.price >= 50
           and d.price * (d.sold or 0) >= 50000 then
            local r = { id = itemID, fc = d.fc, hit = d.fcHit or 0, price = d.price }
            if d.fc > 0 then up[#up + 1] = r else down[#down + 1] = r end
        end
    end
    if #up == 0 and #down == 0 then
        return { "No forecasts yet: they need 2 days of hourly prices (turn on hourly prices in Settings)." }
    end
    local function Key(r) return math.abs(r.fc) * r.hit end
    table.sort(up, function(a, b) return Key(a) > Key(b) end)
    table.sort(down, function(a, b) return Key(a) > Key(b) end)
    local out = { "Likely to RISE in 24h (cheap now - buy or hold):" }
    for i = 1, math.min(5, #up) do
        local r = up[i]
        out[#out + 1] = format("  %s  %s now, +%d%%  (right %d%%)", ItemText(r.id), G(r.price), r.fc, r.hit)
    end
    if #up == 0 then out[#out + 1] = "  (none right now)" end
    out[#out + 1] = "Likely to FALL (sell now if you have them):"
    for i = 1, math.min(3, #down) do
        local r = down[i]
        out[#out + 1] = format("  %s  %s now, %d%%  (right %d%%)", ItemText(r.id), G(r.price), r.fc, r.hit)
    end
    if #down == 0 then out[#out + 1] = "  (none right now)" end
    out[#out + 1] = "Forecasts are learned from your AH's own history - likely, not certain."
    return out
end

function ANSWERS.farm()
    local spots = FarmSpots(3)
    if #spots == 0 then return { "No farming data for your level yet - see the Farming tab." } end
    local out = { format("Best gold per kill near level %d:", UnitLevel("player") or 0) }
    for _, s in ipairs(spots) do out[#out + 1] = format("  %s in %s - %s per kill", s.name, s.zone, G(s.gpk)) end
    out[#out + 1] = "Click a mob in the Farming tab for a map pin."
    return out
end

function ANSWERS.goal(amount)
    if amount then
        local short = amount * 10000 - GetMoney()
        if short <= 0 then return { format("Yes - you have %s, that's enough for %dg.", G(GetMoney()), amount) } end
        local sellNow = SellableNow()
        local rate = GoldPerHour()
        local out = { format("You need %s more for %dg.", G(short), amount) }
        if sellNow > 0 then out[#out + 1] = format("  Selling your bags gets %s of it.", G(math.min(sellNow, short))) end
        local left = short - sellNow
        if left > 0 and rate and rate > 0 then out[#out + 1] = format("  The rest is ~%s of farming at %s/hour.", Minutes(left / rate * 3600), G(rate)) end
        return out
    end
    return ns.GoalPlan()
end

function ANSWERS.prof(name)
    local mine = ns.GetMyProfessions and ns.GetMyProfessions() or {}
    local out = {}
    for pname, p in pairs(mine) do
        if not name or pname:lower() == name then
            local cost = ProfessionCost(pname, p.rank)
            if p.rank >= 300 then out[#out + 1] = format("%s: maxed (300).", pname)
            elseif cost then out[#out + 1] = format("%s %d -> 300: about %s at today's prices (Professions tab has the steps).", pname, p.rank, G(cost))
            else out[#out + 1] = format("%s %d: no route data.", pname, p.rank) end
        end
    end
    if name and #out == 0 then
        local proper = PROF_NAMES[name] or name
        local cost = ProfessionCost(proper, 1)
        out[1] = cost and format("You don't have %s. 1 -> 300 costs about %s at today's prices.", proper, G(cost))
            or format("You don't have %s.", proper)
    end
    if #out == 0 then out[1] = "You have no crafting professions." end
    return out
end

function ANSWERS.gear()
    local out = {}
    local t = ns.totals or {}
    if (t.upgrades or 0) > 0 then out[1] = format("You carry %d upgrade(s) - look for the green arrow in your bags.", t.upgrades) end
    local scan = ns.FinderScan and ns.FinderScan(nil)
    if scan and scan.done and #scan.results > 0 then
        local best = ns.FinderBestPerSlot(scan, true, 1)
        table.sort(best, function(a, b) return a.gain / math.max(1, a.price) > b.gain / math.max(1, b.price) end)
        out[#out + 1] = "Best value upgrades on your AH:"
        for i = 1, math.min(3, #best) do
            local r = best[i]
            out[#out + 1] = format("  %s (%s): %s, +%d%%", r.link, r.group, G(r.price), floor(r.pct + 0.5))
        end
    else
        out[#out + 1] = "Checking the AH for upgrades... ask again in a few seconds, or open Gear > AH finder."
    end
    return out
end

function ANSWERS.gold()
    local out = {}
    local w = ns.WaitingGold and ns.WaitingGold()
    out[1] = format("You have %s.", G(GetMoney()))
    if w and (w.total or 0) > 0 then out[#out + 1] = format("  %s is waiting in your mailbox.", G(w.total)) end
    if w and (w.active or 0) > 0 then out[#out + 1] = format("  %s more if your %d auction(s) sell.", G(w.active), w.activeUnits or 0) end
    local s = ns.SessionSummary and ns.SessionSummary()
    if s and s.minutes > 0 then
        out[#out + 1] = format("  This session: %s earned%s.", G(s.earned + s.lootValue), s.perHour and (", " .. G(s.perHour) .. "/hour") or "")
    end
    return out
end

function ANSWERS.xp()
    local i = ns.XPInfo and ns.XPInfo()
    if not i then return { "No XP data." } end
    local out = { format("Level %d: %d XP to go.", i.level, i.needed) }
    if i.questXP > 0 then out[#out + 1] = format("  Turn in your finished quests: +%d XP.", i.questXP) end
    if i.toLevel then out[#out + 1] = format("  At your pace: level up in ~%s%s.", Minutes(i.toLevel),
        i.killsToLevel and format(" (~%d kills)", i.killsToLevel) or "") end
    return out
end

function ANSWERS.help()
    local lines = {
        "Ask me things like:",
        "  /flag ask what should I sell        /flag ask what will go up",
        "  /flag ask where should I farm       /flag ask can I afford 100g",
        "  /flag ask how much for tailoring    /flag ask any upgrades",
        "  /flag ask price Silk Cloth          (or shift-click an item)",
        "  /flag ask how much gold             /flag ask when do I level",
    }
    if ns.Feature("bestDungeon") then lines[#lines + 1] = "  /flag ask best dungeon" end
    if ns.Feature("marketWarnings") then lines[#lines + 1] = "  /flag ask any market crash" end
    return lines
end

local PROFS = { "alchemy", "blacksmithing", "enchanting", "engineering", "leatherworking", "tailoring", "cooking", "first aid" }   -- keys of PROF_NAMES

-- Which question is it? Returns the answer lines.
function ns.Ask(question)
    local q = (question or ""):lower()
    if q:find("^%s*$") or q:find("help") then return ANSWERS.help() end
    local function Has(...)
        for i = 1, select("#", ...) do if q:find(select(i, ...), 1, true) then return true end end
    end
    if q:find("item:%d+") then return ANSWERS.price(tonumber(q:match("item:(%d+)"))) end
    for _, p in ipairs(PROFS) do if q:find(p, 1, true) then return ANSWERS.prof(p) end end
    if Has("crash", "flood", "bought out", "spike", "market") and ns.Feature("marketWarnings") then
        local list = ns.OwnedShocks and ns.OwnedShocks() or {}
        if #list == 0 then return { "Nothing you own was bought out or flooded in the latest prices." } end
        local out = {}
        for i = 1, math.min(5, #list) do out[#out + 1] = ns.ShockText(list[i]) end
        return out
    end
    if Has("dungeon", "instance", "run ") and ns.Feature("bestDungeon") then
        local rows = ns.DungeonRows and ns.DungeonRows() or {}
        if #rows == 0 then return { "No dungeon data for your level." } end
        local out = { "Best dungeons for you right now:" }
        for i = 1, math.min(3, #rows) do
            local d = rows[i]
            out[#out + 1] = format("  %s (%s): %d upgrade(s), ~%s per run", d.name, d.levelText, #d.upgrades, G(d.value))
        end
        return out
    end
    if Has("forecast", "go up", "rise", "invest", "tomorrow", "will ", "predict") then return ANSWERS.forecast() end
    local amount = tonumber(q:match("(%d+)%s*g%f[%A]") or q:match("afford%D*(%d+)"))
    if Has("afford", "mount", "goal", "save", "saving") then return ANSWERS.goal(amount) end
    if Has("price", "worth", "how much is", "cost of", "value") then
        local name = q:gsub("price", ""):gsub("how much is", ""):gsub("worth", ""):gsub("cost of", ""):gsub("value of", "")
            :gsub("what's", ""):gsub("what is", ""):gsub("[%?%.!]", "")
        local id = FindItem((name))
        if id then return ANSWERS.price(id) end
        return { "Which item? Try: /flag ask price Silk Cloth  (or shift-click the item into the question)" }
    end
    if Has("sell", "post", "vendor", "bags") then return ANSWERS.sell() end
    if Has("farm", "grind", "kill", "where") then return ANSWERS.farm() end
    if Has("profession", "skill", "craft") then return ANSWERS.prof(nil) end
    if Has("upgrade", "gear", "equip", "armor", "weapon") then return ANSWERS.gear() end
    if Has("xp", "level", "ding", "quest") then return ANSWERS.xp() end
    if Has("gold", "money", "mail", "earn", "per hour", "rich") then return ANSWERS.gold() end
    -- last try: is it an item name?
    local plain = q:gsub("[%?%.!]", "")
    local id = FindItem(plain)
    if id then return ANSWERS.price(id) end
    local out = { "I didn't get that one." }
    for _, l in ipairs(ANSWERS.help()) do out[#out + 1] = l end
    return out
end

function ns.AskPrint(question)
    local ok, lines = pcall(ns.Ask, question)
    if not ok then ns.Print("Ask: something went wrong (" .. tostring(lines) .. ")"); return end
    ns.Print(lines[1])
    for i = 2, #lines do print("  " .. lines[i]) end
end

-- "Ask FLAG" box at the bottom of the briefing window
do
    local box = CreateFrame("EditBox", nil, brief, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetHeight(28)
    box:SetPoint("BOTTOMLEFT", 196, 12)
    box:SetPoint("BOTTOMRIGHT", -114, 12)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal)
    box:SetTextInsets(8, 8, 0, 0)
    UI.Skin(box, T.background, T.border)
    local hint = UI.Text(box, FS.small, T.muted)
    hint:SetPoint("LEFT", 10, 0)
    hint:SetText("Ask FLAG: what should I sell?  where to farm?")
    box:SetScript("OnEditFocusGained", function() hint:Hide() end)
    box:SetScript("OnEditFocusLost", function(self) hint:SetShown(self:GetText() == "") end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self)
        local ok, lines = pcall(ns.Ask, self:GetText())
        if not ok then lines = { "Something went wrong: " .. tostring(lines) } end
        brief.body:SetText("|cffffc840" .. self:GetText() .. "|r\n\n" .. table.concat(lines, "\n"))
        brief:SetHeight(max(200, (brief.body:GetStringHeight() or 0) + 110))
        self:SetText(""); self:ClearFocus()
    end)
end

-- "Your usual" gold per hour: blended in once per session, at logout
local rateFrame = CreateFrame("Frame")
rateFrame:RegisterEvent("PLAYER_LOGOUT")
rateFrame:SetScript("OnEvent", function()
    local s = ns.db and ns.SessionSummary and ns.SessionSummary()
    if s and s.minutes >= 15 and (s.perHour or 0) > 0 then   -- zero-ok: unknown rate is skipped
        ns.db.goldRate = max(floor((ns.db.goldRate or s.perHour) * 0.7 + s.perHour * 0.3), 1)
    end
    -- the same for XP per hour, per character (for the XP tab's arrow); not at max level
    local x = ns.db and ns.XPInfo and ns.XPInfo()
    if x and (x.sessionTime or 0) >= 900 and (x.perHour or 0) > 0 then   -- zero-ok: unknown rate is skipped
        local key = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
        ns.db.xpRate = ns.db.xpRate or {}
        local old = ns.db.xpRate[key]
        ns.db.xpRate[key] = max(floor((old or x.perHour) * 0.7 + x.perHour * 0.3), 1)
    end
end)

-- =====================================================================
--  5. Need/Greed roll advisor: NEED if it's an upgrade for your spec,
--     otherwise GREED with what it's worth on your AH - right on the roll
-- =====================================================================
local rollMarks = {}
local function RollFrame(rollID)
    local function Match(f) return f and f.rollID == rollID and f:IsShown() and f end
    for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
        local f = Match(_G["GroupLootFrame" .. i])
        if f then return f end
    end
    local c = _G.GroupLootContainer
    for _, f in ipairs(c and c.rollFrames or {}) do
        if Match(f) then return f end
    end
end

-- bop = binds when picked up (can't go to the AH); canNeed = the game lets you need it
-- Returns verdict, why, color. Verdict "?" = item data not loaded yet (the
-- caller asks again shortly): never "GREED, worth 0c" for gear we can't read.
function ns.RollAdvice(link, count, bop, canNeed)
    if not link then return nil end
    local itemID = tonumber(link:match("item:(%d+)"))
    if not itemID then return nil end
    local name, _, _, _, _, _, _, _, _, _, vendor = ns.GetItemInfo(link)
    if not name then
        if ns.RequestItem then ns.RequestItem(itemID) end
        return "?", "loading item data...", T.muted
    end
    local ok, up, u, pending = pcall(ns.IsUpgrade, link)
    if ok and up and u and canNeed ~= false then
        return "NEED", format("+%d%% upgrade for your spec", floor(u.pct + 0.5)), T.positive
    end
    -- gear whose stats (or what you wear) aren't loaded yet: we can't tell if it's an upgrade
    if ok and pending then return "?", "loading item data...", T.muted end
    local n = max(1, count or 1)
    local de = ns.DisenchantValue and ns.DisenchantValue(itemID)   -- nil = no disenchant / unpriced
    local m = ns.GetMarket(itemID)
    local why
    if bop then
        -- soulbound once looted: only a vendor or disenchanting turns it into gold
        why = (vendor or 0) > 0 and format("binds on pickup: vendor %s", G(vendor * n))
            or "binds on pickup: no vendor price"
        if de and de > (vendor or 0) then why = why .. format(", disenchant %s", G(de)) end
    else
        local value = ns.ItemValue(itemID)   -- nil = no price known
        why = value and format("worth %s on your AH", G(value * n)) or "value unknown (no AH price)"
        if de and de > 0 and (not value or de > value * 1.1) then why = why .. format(" (disenchant %s)", G(de)) end
        if m and m.sold then why = why .. format(", sells ~%d/day", floor(m.sold + 0.5)) end
    end
    return "GREED", why, T.accent
end

local rollFrame = CreateFrame("Frame")
rollFrame:RegisterEvent("START_LOOT_ROLL")
local ROLL_TRIES = 6     -- item data not loaded: ask again every 0.5s, this many times
local function AdviseRoll(rollID, tries)
    local ok, err = pcall(function()
        local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
        if not link then return end   -- roll is over
        local _, _, count, _, bop, canNeed = GetLootRollItemInfo(rollID)
        local verdict, why, color = ns.RollAdvice(link, count, bop, canNeed)
        if not verdict then return end
        if verdict == "?" then
            if tries < ROLL_TRIES then
                C_Timer.After(0.5, function() AdviseRoll(rollID, tries + 1) end)
            else
                why = "couldn't load the item - your call"
            end
        end
        local f = RollFrame(rollID)
        if f then
            local m = rollMarks[f]
            if not m then
                m = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                m:SetPoint("BOTTOM", f, "TOP", 0, 2)
                rollMarks[f] = m
            end
            m:SetText("FLAG: " .. verdict .. " - " .. why)
            m:SetTextColor(color[1], color[2], color[3])
            m:Show()
            -- the frame is reused for the next roll: clear the line when it closes
            if not f.flagHooked and f.HookScript then
                f.flagHooked = true
                f:HookScript("OnHide", function() if rollMarks[f] then rollMarks[f]:Hide() end end)
            end
        end
        -- chat line only for a real verdict (not while it's still loading)
        if verdict ~= "?" then
            ns.Print(format("%s: %s%s|r - %s", link, verdict == "NEED" and "|cff33ff66" or "|cffffc840", verdict, why))
        end
    end)
    if not ok and ns.ReportError then ns.ReportError("RollAdvisor", err) end
end
rollFrame:SetScript("OnEvent", function(_, _, rollID)
    if (ns.db and ns.db.rollAdvisor == false) or not ns.Feature("rollAdvisor") then return end
    C_Timer.After(0.1, function() AdviseRoll(rollID, 0) end)
end)

-- =====================================================================
--  6. Market crash / spike warnings for items YOU own
--     (the hourly sync spots sudden buyouts and floods)
-- =====================================================================
function ns.OwnedShocks()
    local owned, out = {}, {}
    if not ns.Feature("marketWarnings") then return out end
    for _, e in pairs(ns.results or {}) do
        if e.itemID and not e.bound then owned[e.itemID] = (owned[e.itemID] or 0) + (e.count or 1) end
    end
    local bank = ns.db and ns.db.bankCache and ns.db.bankCache[ns.CharKey()]
    for _, it in ipairs(bank and bank.items or {}) do
        if it.itemID and not it.bound then owned[it.itemID] = (owned[it.itemID] or 0) + (it.count or 1) end
    end
    for id, n in pairs(owned) do
        local m = ns.GetMarket(id)
        if m and m.shock and m.price and m.price * n >= 10000 then   -- only when it's worth 1g+ to you
            out[#out + 1] = { itemID = id, count = n, kind = m.shock, usual = m.shockUsual or 0, qty = m.qty or 0,
                              worth = m.price * n }
        end
    end
    table.sort(out, function(a, b) return a.worth > b.worth end)
    return out
end

function ns.ShockText(s)
    if s.kind == "buyout" then
        return format("%s was bought out on your AH (%d listed, usually %d) - price likely going UP, hold yours.",
            ItemText(s.itemID), s.qty, s.usual)
    end
    return format("%s flooded your AH (%d listed, usually %d) - prices dropping, wait before posting.",
        ItemText(s.itemID), s.qty, s.usual)
end

-- once per new price data, a few seconds after the bags are scanned
ns.On("SCAN_DONE", function()
    local md = ns.MarketData()
    local stamp = md.dataTime or md.lastSync
    if not (ns.db and stamp) or ns.db.shockSeen == stamp or ns.db.marketWarnings == false then return end
    local list = ns.OwnedShocks()
    ns.db.shockSeen = stamp
    for i = 1, math.min(3, #list) do ns.Print("|cffff9933Market:|r " .. ns.ShockText(list[i])) end
end)

-- =====================================================================
--  7. Patch notes tab (tab 10) + "FLAG was updated" message
-- =====================================================================
do
    local L = UI.Layout
    local page = UI.NewPage(10)
    local MONTHS = { "January", "February", "March", "April", "May", "June", "July",
                     "August", "September", "October", "November", "December" }
    local function NiceDate(d)
        local y, m, day = (d or ""):match("(%d+)-(%d+)-(%d+)")
        if not y then return d or "" end
        return format("%d %s %s", tonumber(day), MONTHS[tonumber(m)] or m, y)
    end
    local SECTIONS = {
        { key = "new",      title = "NEW",      color = T.positive },
        { key = "improved", title = "IMPROVED", color = T.info or { 0.4, 0.7, 1 } },
        { key = "fixed",    title = "FIXED",    color = T.accent },
    }

    -- scrolls with the mouse wheel
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT", L.PAD, -L.PAD)
    scroll:SetPoint("BOTTOMRIGHT", -L.PAD, L.PAD)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(10, 10)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxScroll, self:GetVerticalScroll() - delta * 60)))
    end)
    local notesBar = UI.ScrollBar(scroll, function() return content:GetHeight() end)

    local cards = {}
    local function Card(i)
        local c = cards[i]
        if c then return c end
        c = UI.Panel(content, T.panel, T.border)
        c.title = UI.Text(c, FS.big - 4, T.accent)
        c.title:SetPoint("TOPLEFT", 16, -14)
        c.date = UI.Text(c, FS.normal, T.muted, "RIGHT")
        c.date:SetPoint("TOPRIGHT", -16, -18)
        c.body = UI.Text(c, FS.normal, T.text)
        c.body:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -10)
        c.body:SetPoint("RIGHT", c, "RIGHT", -16, 0)
        c.body:SetJustifyH("LEFT")
        c.body:SetWordWrap(true)
        cards[i] = c
        return c
    end

    function page:Refresh()
        local notes = ns.VisiblePatchNotes()
        local width = math.max(300, scroll:GetWidth() or 700)
        content:SetWidth(width)
        local y = 0
        for i, n in ipairs(notes) do
            local c = Card(i)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            c:SetWidth(width)
            c.title:SetText(format("%s  -  %s", n.version, n.title or ""))
            c.date:SetText(NiceDate(n.date) .. (i == 1 and "   |cff4cd964LATEST|r" or ""))
            local parts = {}
            for _, sec in ipairs(SECTIONS) do
                local items = n[sec.key]
                if items and #items > 0 then
                    local col = sec.color
                    parts[#parts + 1] = format("|cff%02x%02x%02x%s|r", floor(col[1] * 255), floor(col[2] * 255), floor(col[3] * 255), sec.title)
                    for _, line in ipairs(items) do parts[#parts + 1] = "  -  " .. line end
                    parts[#parts + 1] = " "
                end
            end
            c.body:SetText(table.concat(parts, "\n"))
            local h = 14 + (c.title:GetStringHeight() or 20) + 10 + (c.body:GetStringHeight() or 0) + 10
            c:SetHeight(h)
            c:Show()
            y = y + h + 10
        end
        for i = #notes + 1, #cards do cards[i]:Hide() end
        content:SetHeight(math.max(1, y))
        notesBar.Update()
        -- seen: no more "NEW" badge
        if notes[1] and ns.db then ns.db.notesSeen = notes[1].version end
        UI.SetTabBadge(10, nil)
    end
    page:SetScript("OnShow", function() page:Refresh() end)
    page:SetScript("OnSizeChanged", function() if page:IsShown() then page:Refresh() end end)

    -- after an update: one chat line, and "NEW" on the tab until you look
    ns.On("READY", function()
        local latest = ns.VisiblePatchNotes()[1]
        if not (latest and ns.db) then return end
        if ns.db.notesSeen == nil then ns.db.notesSeen = latest.version; return end   -- first install: nothing to announce
        if ns.db.notesSeen ~= latest.version then
            UI.SetTabBadge(10, "NEW")
            C_Timer.After(6, function()
                ns.Print(format("Updated to %s - %s. See what's new: |cffffffff/flag notes|r", latest.version, latest.title or ""))
            end)
        end
    end)
end
