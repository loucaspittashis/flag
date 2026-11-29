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
    if s and s.minutes >= 15 and s.perHour > 0 then
        ns.db.goldRate = max(floor((ns.db.goldRate or s.perHour) * 0.7 + s.perHour * 0.3), 1)
        return s.perHour, "this session"
    end
    if ns.db.goldRate then return ns.db.goldRate, "your usual" end
    return nil
end

-- best mob near your level (gold per kill), from the farming data
local function BestFarmSpot()
    local level = UnitLevel("player") or 60
    local best
    for _, s in ipairs(ns.MarketData().farmSpots or {}) do
        if not s.instance and not s.rare and (s.maxLevel or 0) >= level - (C.farmLevelRange or 3)
           and (s.minLevel or 0) <= level + (C.farmLevelRange or 3) then
            local gpk = (ns.MobValue and ns.MobValue(s.npcID, s)) or 0
            if gpk > 0 and (not best or gpk > best.gpk) then
                best = { gpk = gpk, name = s.name or (ns.MobName and ns.MobName(s.npcID)) or "?", zone = s.zoneName or "" }
            end
        end
    end
    return best
end

-- What your bags would make if you sold now (AH net + vendor)
local function SellableNow()
    local t = ns.totals or {}
    return (t.postNet or 0) + (t.vendorTotal or 0), t.postCount or 0, t.vendorCount or 0
end

-- Remaining cost to level a crafting profession to 300 (same as the Professions tab)
local function ProfessionCost(name, skill)
    local route = (ns.MarketData().professions or {})[name]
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

    -- best day: items in your bags that sell best TODAY
    local today, seen = ns.Today(), {}
    for _, e in pairs(ns.results or {}) do
        local m = e.itemID and ns.GetMarket(e.itemID)
        if m and m.bestDay == today and not seen[e.itemID] and not e.inBank and (e.netAH or 0) > 0 then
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

    -- your goal
    local goal = ns.db.goal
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

-- The plan, as text lines
function ns.GoalPlan()
    local goal = ns.db.goal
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
        Add(format("1. Collect %s from the mailbox (sold auctions).", G(w.total)))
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
local function Mark(i, text, color)
    local btn = RewardButton(i)
    if not btn then return end
    local m = marks[btn]
    if not m then
        m = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        m:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -4, 2)
        marks[btn] = m
    end
    m:SetText(text)
    m:SetTextColor(color[1], color[2], color[3])
    m:Show()
end

function ns.PickQuestReward()
    for _, m in pairs(marks) do m:Hide() end
    if ns.db.questRewards == false then return end
    local n = GetNumQuestChoices and GetNumQuestChoices() or 0
    if n < 2 then return end
    local bestUp, bestGold
    for i = 1, n do
        local link = GetQuestItemLink("choice", i)
        if link then
            local _, _, count = GetQuestItemInfo("choice", i)
            local itemID = tonumber(link:match("item:(%d+)"))
            local up = ns.UpgradeInfo and ns.UpgradeInfo(link)
            local sell = select(11, ns.GetItemInfo(link)) or 0
            local gold = max(sell, itemID and ns.ItemValue(itemID) or 0) * max(1, count or 1)
            if up and up.pct > (C.upgradeMinPct or 1) and not up.later and (not bestUp or up.pct > bestUp.pct) then
                bestUp = { i = i, pct = up.pct, link = link }
            end
            if not bestGold or gold > bestGold.gold then bestGold = { i = i, gold = gold, link = link } end
        end
    end
    if bestUp then
        Mark(bestUp.i, format("FLAG: +%d%%", floor(bestUp.pct + 0.5)), T.positive)
    end
    if bestGold and bestGold.gold > 0 and (not bestUp or bestGold.i ~= bestUp.i) then
        Mark(bestGold.i, "FLAG: " .. G(bestGold.gold), T.accent)
    end
    if bestUp then
        ns.Print(format("Quest reward: %s is an upgrade (+%d%% for your spec).%s", bestUp.link, floor(bestUp.pct + 0.5),
            (bestGold and bestGold.i ~= bestUp.i) and format(" Most gold: %s (%s).", bestGold.link, G(bestGold.gold)) or ""))
    elseif bestGold and bestGold.gold > 0 then
        ns.Print(format("Quest reward: no upgrade for you - take %s for the most gold (%s).", bestGold.link, G(bestGold.gold)))
    end
end

local qf = CreateFrame("Frame")
qf:RegisterEvent("QUEST_COMPLETE")
qf:SetScript("OnEvent", function()
    -- the reward buttons are filled in right after the event
    C_Timer.After(0.2, function()
        local ok, err = pcall(ns.PickQuestReward)
        if not ok and ns.ReportError then ns.ReportError("QuestReward", err) end
    end)
end)
