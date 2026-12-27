-- =====================================================================
--  FLAG - XP.lua
--  1) XP tracking: XP per hour, time/kills to level, XP waiting in
--     completed quests, rested XP, time this session / at this level,
--     and how long each level took.
--  2) The XP bar that replaces Blizzard's (colors in Config.xpColors).
--  3) The "XP" tab (tab 5).
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local floor, max, min, format = math.floor, math.max, math.min, string.format

local XC = C.xpColors

-- Big numbers with commas: 45210 -> "45,210"
local function N(v) return BreakUpLargeNumbers and BreakUpLargeNumbers(floor(v)) or tostring(floor(v)) end

-- Seconds -> "1h 25m" / "2d 6h"
local function Duration(sec)
    if not sec or sec < 0 then return "?" end
    sec = floor(sec)
    local d, h, m = floor(sec / 86400), floor(sec % 86400 / 3600), floor(sec % 3600 / 60)
    if d > 0 then return format("%dd %dh", d, h) end
    if h > 0 then return format("%dh %02dm", h, m) end
    return format("%dm", m)
end
ns.Duration = Duration

-- ---------------------------------------------------------------------
--  1. Tracking
-- ---------------------------------------------------------------------
local X = {                  -- this session
    start = time(), xp = 0, killXP = 0, kills = 0, questXP = 0, quests = 0, otherXP = 0,
}
ns.xpSession = X
local lastXP, lastMax, lastLevel
local played = { total = nil, level = nil, at = nil }   -- from /played

local function CharKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?") end

-- Completed quests in your log that you haven't turned in yet: { {title, xp}, ... }
function ns.QuestsReady()
    local list, total = {}, 0
    local function Reward(questID, index)
        local xp
        if GetQuestLogRewardXP then
            xp = select(2, pcall(GetQuestLogRewardXP, questID))
            if (type(xp) ~= "number" or xp == 0) and UnitLevel("player") < (GetMaxPlayerLevel and GetMaxPlayerLevel() or 60)
                and SelectQuestLogEntry and index then
                -- read it via the selected quest, then put your selection back
                local before = GetQuestLogSelection and GetQuestLogSelection()
                pcall(SelectQuestLogEntry, index)
                xp = select(2, pcall(GetQuestLogRewardXP))
                if before and before > 0 then pcall(SelectQuestLogEntry, before) end
            end
        end
        return type(xp) == "number" and xp or 0
    end
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        for i = 1, C_QuestLog.GetNumQuestLogEntries() do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID and C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID) then
                local xp = Reward(info.questID, i)
                list[#list + 1] = { title = info.title, xp = xp }
                total = total + xp
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogTitle then
        for i = 1, GetNumQuestLogEntries() do
            local title, _, _, isHeader, _, isComplete, _, questID = GetQuestLogTitle(i)
            if title and not isHeader and (isComplete == 1 or isComplete == true) then
                local xp = Reward(questID, i)
                list[#list + 1] = { title = title, xp = xp }
                total = total + xp
            end
        end
    end
    table.sort(list, function(a, b) return a.xp > b.xp end)
    return list, total
end

-- All the numbers the bar and the tab show
function ns.XPInfo()
    local cur, maxXP = UnitXP("player") or 0, max(1, UnitXPMax("player") or 1)
    local level = UnitLevel("player") or 1
    local rested = GetXPExhaustion and GetXPExhaustion() or 0   -- zero-ok: the game returns nil when you have no rested XP
    local quests, questXP = ns.QuestsReady()
    local session = time() - X.start
    local perHour = session > 60 and X.xp / (session / 3600) or nil   -- nil = not known yet (first minute)
    local needed = maxXP - cur
    local now = GetTime()
    local levelTime = played.level and (played.level + (now - played.at)) or nil
    local totalTime = played.total and (played.total + (now - played.at)) or nil
    local history = ns.db and ns.db.levelHistory[CharKey()] or {}
    return {
        level = level, cur = cur, max = maxXP, needed = needed, rested = rested or 0,
        quests = quests, questXP = questXP, afterQuests = max(0, needed - questXP),
        perHour = perHour, toLevel = (perHour or 0) > 0 and needed / perHour * 3600 or nil,
        killsToLevel = X.kills > 0 and math.ceil(needed / (X.killXP / X.kills)) or nil,
        sessionTime = session, levelTime = levelTime, totalTime = totalTime,
        lastLevel = history[1],
        maxLevel = (GetMaxPlayerLevel and level >= GetMaxPlayerLevel()),
    }
end

-- "Fang dies, you gain 120 experience. (+60 exp Rested bonus)"
local function OnCombatXP(msg)
    local gained = tonumber((msg or ""):match("(%d+)"))
    if gained and (msg:find(" dies") or msg:find(" slain")) then
        X.kills = X.kills + 1
        X.killXP = X.killXP + gained
    end
end

local function OnXPUpdate()
    local cur, maxXP, level = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
    if lastXP then
        local gained
        if level > lastLevel then gained = (lastMax - lastXP) + cur else gained = cur - lastXP end
        if gained and gained > 0 then
            X.xp = X.xp + gained
            X.otherXP = max(0, X.xp - X.killXP - X.questXP)
        end
    end
    lastXP, lastMax, lastLevel = cur, maxXP, level
end

-- Ask the game for /played (needed for "time at this level"). Blizzard prints
-- the usual "Total time played" line in chat; addons are not allowed to hide it.
local function RequestPlayed()
    if RequestTimePlayed then RequestTimePlayed() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN",
                     "PLAYER_LEVEL_UP", "TIME_PLAYED_MSG", "CHAT_MSG_COMBAT_XP_GAIN" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, a1, a2)
    if e == "PLAYER_XP_UPDATE" then OnXPUpdate()
    elseif e == "CHAT_MSG_COMBAT_XP_GAIN" then
        if not ns.IsSecret(a1) then pcall(OnCombatXP, a1) end
    elseif e == "QUEST_TURNED_IN" then
        X.quests = X.quests + 1
        X.questXP = X.questXP + (tonumber(a2) or 0)
    elseif e == "TIME_PLAYED_MSG" then
        played.total, played.level, played.at = a1, a2, GetTime()
    elseif e == "PLAYER_LEVEL_UP" then
        -- remember how long the level you just finished took
        local now = GetTime()
        if played.level then
            local took = played.level + (now - played.at)
            local h = ns.db.levelHistory[CharKey()] or {}
            table.insert(h, 1, { from = (a1 or 2) - 1, to = a1, seconds = floor(took), date = time() })
            for i = #h, 61, -1 do h[i] = nil end
            ns.db.levelHistory[CharKey()] = h
            played.level, played.at = 0, now
        end
        C_Timer.After(3, RequestPlayed)
    end
    ns.Fire("XP_CHANGED")
end)

ns.On("READY", function()
    ns.db.levelHistory = ns.db.levelHistory or {}
    X.start = time()
    lastXP, lastMax, lastLevel = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
    C_Timer.After(4, RequestPlayed)
end)

-- ---------------------------------------------------------------------
--  2. The XP bar
-- ---------------------------------------------------------------------
local bar = CreateFrame("Button", "ForeverGoldRouterXPBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
ns.xpBar = bar
bar:SetHeight(C.xpBarHeight)
bar:SetFrameStrata("MEDIUM")
bar:EnableMouse(true)
bar:Hide()
ns.UI.Skin(bar, { 0.10, 0.11, 0.14, 0.95 }, { 0.18, 0.20, 0.24, 1 })

local function Fill(color, layer)
    local t = bar:CreateTexture(nil, layer or "ARTWORK")
    t:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    t:SetPoint("TOPLEFT", 1, -1)
    t:SetPoint("BOTTOMLEFT", 1, 1)
    return t
end
local fillCur = Fill(XC.current, "ARTWORK")
local fillQuest = Fill(XC.quests, "ARTWORK")
local fillRested = Fill(XC.rested, "BORDER")

local ticks = {}
for i = 1, 9 do
    local t = bar:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(0, 0, 0, 0.45)
    t:SetWidth(1)
    t:SetPoint("TOP", 0, -1); t:SetPoint("BOTTOM", 0, 1)
    ticks[i] = t
end

-- Text on the bar: left = level, center = XP, right = quests + rested
local function BarText(point, x, justify)
    local fs = bar:CreateFontString(nil, "OVERLAY")
    fs:SetFont(C.font, C.fontSize.small + 1, "OUTLINE")
    fs:SetPoint(point, x, 0)
    fs:SetJustifyH(justify)
    return fs
end
local barLeft = BarText("LEFT", 8, "LEFT")
local barText = BarText("CENTER", 0, "CENTER")
local barRight = BarText("RIGHT", -8, "RIGHT")

local subLeft = bar:CreateFontString(nil, "OVERLAY")
subLeft:SetFont(C.font, C.fontSize.small, "OUTLINE")
subLeft:SetTextColor(0.75, 0.78, 0.84)
subLeft:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 2, 3)
local subRight = bar:CreateFontString(nil, "OVERLAY")
subRight:SetFont(C.font, C.fontSize.small, "OUTLINE")
subRight:SetTextColor(0.75, 0.78, 0.84)
subRight:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", -2, 3)

local function Hex(c) return format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end

function ns.UpdateXPBar()
    if not bar:IsShown() then return end
    local i = ns.XPInfo()
    local width = bar:GetWidth() - 2
    for k, t in ipairs(ticks) do t:ClearAllPoints(); t:SetPoint("TOPLEFT", 1 + width * k / 10, -1); t:SetPoint("BOTTOMLEFT", 1 + width * k / 10, 1) end
    if i.maxLevel then
        fillCur:SetWidth(width); fillQuest:Hide(); fillRested:Hide()
        barLeft:SetText("Level " .. i.level); barText:SetText("Max level"); barRight:SetText("")
        subLeft:SetText(""); subRight:SetText(i.totalTime and ("Total played " .. Duration(i.totalTime)) or "")
        return
    end
    local pCur = i.cur / i.max
    local pQuest = min(1 - pCur, i.questXP / i.max)
    local pRest = min(1 - pCur - pQuest, i.rested / i.max)
    fillCur:SetWidth(max(0.1, width * pCur))
    fillQuest:ClearAllPoints()
    fillQuest:SetPoint("TOPLEFT", fillCur, "TOPRIGHT"); fillQuest:SetPoint("BOTTOMLEFT", fillCur, "BOTTOMRIGHT")
    fillQuest:SetWidth(max(0.1, width * pQuest)); fillQuest:SetShown(pQuest > 0)
    fillRested:ClearAllPoints()
    local restAnchor = pQuest > 0 and fillQuest or fillCur
    fillRested:SetPoint("TOPLEFT", restAnchor, "TOPRIGHT"); fillRested:SetPoint("BOTTOMLEFT", restAnchor, "BOTTOMRIGHT")
    fillRested:SetWidth(max(0.1, width * pRest)); fillRested:SetShown(pRest > 0)

    barLeft:SetText("Level " .. i.level)
    barText:SetText(format("%s / %s  (%.1f%%)", N(i.cur), N(i.max), pCur * 100))
    local right = {}
    if i.questXP > 0 then right[#right + 1] = Hex(XC.quests) .. format("Quests +%.1f%%|r", i.questXP / i.max * 100) end
    if i.rested > 0 then right[#right + 1] = Hex(XC.rested) .. format("Rested +%.1f%%|r", i.rested / i.max * 100) end
    barRight:SetText(table.concat(right, "  -  "))

    -- Above the bar: left = leveling speed, right = time
    local leveling = i.toLevel and ("~" .. Duration(i.toLevel)) or "--"
    local kills = i.killsToLevel and ("  -  ~" .. N(i.killsToLevel) .. " kills") or ""
    subLeft:SetText(format("Leveling in: %s  (%s XP/hour)%s", leveling, i.perHour and N(i.perHour) or "--", kills))
    subRight:SetText(format("%sSession %s", i.levelTime and ("This level " .. Duration(i.levelTime) .. "  -  ") or "", Duration(i.sessionTime)))
end

bar:SetScript("OnEnter", function(self)
    local i = ns.XPInfo()
    local function L(left, right, color)
        color = color or { 1, 1, 1 }
        GameTooltip:AddDoubleLine(left, right, 0.6, 0.62, 0.68, color[1], color[2], color[3])
    end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(format("Level %d -> %d", i.level, i.level + 1), 1, 0.78, 0.25)
    L("XP", N(i.cur) .. " / " .. N(i.max), XC.text)
    L("Needed", N(i.needed))
    L(format("Quests ready (%d)", #i.quests), "+" .. N(i.questXP), XC.quests)
    L("Rested", "+" .. N(i.rested), XC.rested)
    L("After turning in", N(i.afterQuests) .. " left")
    GameTooltip:AddLine(" ")
    L("XP per hour", (i.perHour or 0) > 0 and N(i.perHour) or "-", { 0.3, 0.85, 0.45 })
    L("Level in", (i.toLevel and ("~" .. Duration(i.toLevel)) or "-") .. (i.killsToLevel and ("  -  ~" .. N(i.killsToLevel) .. " kills") or ""))
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Time", 1, 0.78, 0.25)
    L("This session", Duration(i.sessionTime) .. "  -  +" .. N(X.xp) .. " XP")
    L("At this level", i.levelTime and Duration(i.levelTime) or "...")
    L("Last level took", i.lastLevel and Duration(i.lastLevel.seconds) or "-")
    L("Total played", i.totalTime and Duration(i.totalTime) or "...")
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Move or resize it in Edit Mode (or /fgr unlock). Click to open the XP tab.", 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
end)
bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
bar:SetScript("OnClick", function() if not ns.xpEditMode then ns.Fire("SHOW_TAB", 7) end end)
bar:SetMovable(true)
bar:RegisterForDrag("LeftButton")
-- Moving is allowed in Edit Mode (or /fgr unlock), or with Shift held
local function CanEdit() return ns.xpEditMode or IsShiftKeyDown() end
bar:SetScript("OnDragStart", function(self) if CanEdit() then self:StartMoving() end end)
local function SaveBar()
    local p, _, rp, x, y = bar:GetPoint()
    ns.db.xpBarPos = { p, rp, x, y, bar:GetWidth() }
    ns.db.xpBarHeight = bar:GetHeight()
end
bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SaveBar()
    ns.UpdateXPBar()
end)

-- Resize: Shift-drag the bottom-right corner
bar:SetResizable(true)
if bar.SetResizeBounds then bar:SetResizeBounds(200, 8, 2400, 40)
elseif bar.SetMinResize then bar:SetMinResize(200, 8); bar:SetMaxResize(2400, 40) end
local grip = CreateFrame("Button", nil, bar)
grip:SetSize(12, 12)
grip:SetPoint("BOTTOMRIGHT", 0, 0)
grip:SetFrameLevel(bar:GetFrameLevel() + 3)
local gripTex = grip:CreateTexture(nil, "OVERLAY")
gripTex:SetAllPoints()
gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:Hide()   -- only shown in Edit Mode / after /fgr unlock
grip:SetScript("OnMouseDown", function()
    if CanEdit() then
        -- make sure the bar has its own position before sizing it
        if not ns.db.xpBarPos then SaveBar(); ns.ApplyXPBar() end
        bar:StartSizing("BOTTOMRIGHT")
    end
end)
grip:SetScript("OnMouseUp", function()
    bar:StopMovingOrSizing()
    SaveBar()
    ns.UpdateXPBar()
    ns.Fire("XP_CHANGED")
end)

-- ---------------------------------------------------------------------
--  Edit Mode: when Blizzard's Edit Mode is open (or after /fgr unlock),
--  the bar shows a highlight and can be dragged and resized freely.
-- ---------------------------------------------------------------------
local highlight = CreateFrame("Frame", nil, bar, BackdropTemplateMixin and "BackdropTemplate" or nil)
highlight:SetPoint("TOPLEFT", -3, 3)
highlight:SetPoint("BOTTOMRIGHT", 3, -3)
highlight:SetFrameLevel(bar:GetFrameLevel() + 2)
ns.UI.Skin(highlight, { 0.25, 0.55, 1.0, 0.18 }, { 0.35, 0.65, 1.0, 1 })
highlight:EnableMouse(false)
local hlLabel = highlight:CreateFontString(nil, "OVERLAY")
hlLabel:SetFont(C.font, C.fontSize.small + 1, "OUTLINE")
hlLabel:SetPoint("BOTTOM", highlight, "TOP", 0, 2)
hlLabel:SetText("FLAG XP bar  -  drag to move, drag the corner to resize")
highlight:Hide()

function ns.SetXPEditMode(on)
    ns.xpEditMode = on and true or false
    highlight:SetShown(ns.xpEditMode and bar:IsShown())
    grip:SetShown(ns.xpEditMode)
end

-- Follow Blizzard's Edit Mode if this client has it
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter", function() ns.SetXPEditMode(true) end, ns)
    EventRegistry:RegisterCallback("EditMode.Exit", function() ns.SetXPEditMode(false) end, ns)
end
if EditModeManagerFrame and EditModeManagerFrame.HookScript then
    EditModeManagerFrame:HookScript("OnShow", function() ns.SetXPEditMode(true) end)
    EditModeManagerFrame:HookScript("OnHide", function() ns.SetXPEditMode(false) end)
end

-- Set the size from the XP tab sliders
function ns.SetXPBarSize(width, height)
    if not ns.db.xpBarPos then
        -- first resize: detach from Blizzard's bar, keep the same spot
        local x, y = bar:GetCenter()
        ns.db.xpBarPos = { "CENTER", "BOTTOMLEFT", x or UIParent:GetWidth() / 2, y or 10, bar:GetWidth() }
    end
    if width then ns.db.xpBarPos[5] = width end
    if height then ns.db.xpBarHeight = height end
    ns.ApplyXPBar()
end

-- Back to Blizzard's spot and default height
function ns.ResetXPBar()
    ns.db.xpBarPos, ns.db.xpBarHeight = nil, nil
    ns.ApplyXPBar()
end

-- Hide Blizzard's XP bar(s) and put ours in the same place
local function BlizzardBar()
    return _G.MainMenuExpBar or (_G.MainStatusTrackingBarContainer) or (_G.StatusTrackingBarManager)
end

-- Blizzard re-shows its bar after login, level-ups and loading screens.
-- While ours replaces it, hide it again every time Blizzard tries.
local hidingNow = false
local function KeepHidden(frame)
    if not frame or frame.fgrKeepHidden then return end
    frame.fgrKeepHidden = true
    local function Rehide(self)
        if hidingNow or not (ns.db and ns.db.replaceXPBar) or not bar:IsShown() then return end
        hidingNow = true
        self:SetAlpha(0)
        hidingNow = false
    end
    hooksecurefunc(frame, "SetAlpha", function(self, a) if a and a > 0 then Rehide(self) end end)
    if frame.HookScript then frame:HookScript("OnShow", Rehide) end
end

local function AtMaxLevel()
    local lvl, cap = UnitLevel("player"), GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
    return type(lvl) == "number" and type(cap) == "number" and lvl >= cap
end
function ns.ApplyXPBar()
    local enabled = ns.db and ns.db.replaceXPBar and not (ns.db.xpBarHideAtMax ~= false and AtMaxLevel())
    local blizz = BlizzardBar()
    -- Blizzard protects some frames in combat: wait until combat ends
    if InCombatLockdown and InCombatLockdown() then
        ns.xpBarPending = true
        return
    end
    if not enabled then
        bar:Hide()
        if blizz then blizz:SetAlpha(1) end
        return
    end
    bar:ClearAllPoints()
    bar:SetHeight(ns.db.xpBarHeight or C.xpBarHeight)
    local pos = ns.db.xpBarPos
    if pos then
        bar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        bar:SetWidth(pos[5] or C.xpBarWidth)
    elseif blizz and blizz:GetWidth() and blizz:GetWidth() > 100 then
        bar:SetPoint("BOTTOMLEFT", blizz, "BOTTOMLEFT", 0, 0)
        bar:SetPoint("BOTTOMRIGHT", blizz, "BOTTOMRIGHT", 0, 0)
    else
        bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 2)
        bar:SetWidth(C.xpBarWidth)
    end
    if blizz then
        KeepHidden(blizz)
        blizz:SetAlpha(0)   -- only made invisible: no other changes to Blizzard's frame
    end
    bar:Show()
    ns.UpdateXPBar()
end

ns.On("READY", function()
    C_Timer.After(1, ns.ApplyXPBar)
    C_Timer.After(5, ns.ApplyXPBar)    -- again, after Blizzard's own UI has settled
end)
local reapply = CreateFrame("Frame")
reapply:RegisterEvent("PLAYER_ENTERING_WORLD")   -- after every loading screen
reapply:RegisterEvent("PLAYER_REGEN_ENABLED")    -- combat ended: apply anything we had to wait for
reapply:RegisterEvent("PLAYER_LEVEL_UP")         -- reaching max level hides the bar (setting)
reapply:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if ns.xpBarPending and ns.db then ns.xpBarPending = false; ns.ApplyXPBar() end
        return
    end
    C_Timer.After(2, function() if ns.db then ns.ApplyXPBar() end end)
end)
ns.On("XP_CHANGED", function() ns.UpdateXPBar() end)
if C_Timer.NewTicker then C_Timer.NewTicker(30, function() ns.UpdateXPBar() end) end

-- ---------------------------------------------------------------------
--  3. The XP tab
-- ---------------------------------------------------------------------
local UI = ns.UI
local L = UI.Layout
local page = UI.NewPage(7)

-- two rows of four cards
local row1 = UI.StatRow(page, 4)
local row2 = UI.StatRow(page, 4, L.PAD + L.STATS_H + 8)   -- second row (stays there when resizing)

local list = UI.PageList(page, {
    { title = "What" },
    { title = "Details", width = 200, justify = "LEFT" },
    { title = "XP / time", width = 140 },
}, function(row, e)
    row.cols[1]:SetText(e.name or "")
    row.cols[2]:SetText(ns.ColorText(e.detail or "", T.muted))
    row.cols[3]:SetText(e.value and ns.ColorText(e.value, e.color or T.text) or "")
end, "No XP data yet.", 100, nil, L.PAD + L.STATS_H * 2 + 18)

local footer = UI.Footer(page, 100)
local barToggle = UI.Toggle(footer, "Replace Blizzard's XP bar", nil,
    function() return UI.DB().replaceXPBar end,
    function(v) ns.SetOption("replaceXPBar", v); ns.ApplyXPBar() end)
barToggle:SetPoint("TOPLEFT", L.PAD, -10)
local info = UI.Text(footer, C.fontSize.small, T.muted)
info:SetPoint("BOTTOMLEFT", L.PAD, 12)
info:SetPoint("RIGHT", -L.PAD, 0)
info:SetText("Blue = your XP, gold = completed quests not turned in, cyan = rested. Move or resize the bar in Edit Mode (Esc > Edit Mode), or with /fgr unlock.")

-- Bar size: width + height sliders and a reset button
local function SizeSlider(label, minV, maxV, x, get, set)
    local text = UI.Text(footer, C.fontSize.small, T.muted)
    text:SetPoint("TOPLEFT", x, -42)
    local s = UI.Slider(footer, minV, maxV, get, function(v) set(v); text:SetText(label .. ": " .. v) end)
    s:SetPoint("TOPLEFT", x + 90, -40)
    s:SetWidth(160)
    s.label = text
    function s:Refresh() local v = floor(get() + 0.5); self:SetValue(v); text:SetText(label .. ": " .. v) end
    return s
end
local widthSlider = SizeSlider("Width", 200, 2000, L.PAD, function() return floor(bar:GetWidth()) end,
    function(v) ns.SetXPBarSize(v, nil) end)
local heightSlider = SizeSlider("Height", 8, 40, L.PAD + 280, function() return floor(bar:GetHeight()) end,
    function(v) ns.SetXPBarSize(nil, v) end)
local resetBar = UI.Button(footer, "Reset bar", 110, 26, "ghost", function()
    ns.ResetXPBar(); widthSlider:Refresh(); heightSlider:Refresh()
end)
resetBar:SetPoint("TOPRIGHT", -L.PAD, -36)
resetBar.tooltip = "Put the bar back where Blizzard's XP bar was, at the normal height."
info:ClearAllPoints()
info:SetPoint("BOTTOMLEFT", L.PAD, 10)
info:SetPoint("RIGHT", -L.PAD, 0)

local function Header(text, color) return { isHeader = true, text = text, color = color or T.accent } end

function page:Refresh()
    barToggle:Refresh()
    widthSlider:Refresh(); heightSlider:Refresh()
    local i = ns.XPInfo()
    -- arrow: this session against your usual XP per hour (blended at each logout)
    local usual = ns.db and ns.db.xpRate and ns.db.xpRate[CharKey()]
    row1[1]:Set("XP per hour", (i.perHour or 0) > 0 and N(i.perHour) or "-", T.positive, (i.perHour or 0) > 0 and UI.Trend(i.perHour, usual) or nil)
    row1[2]:Set("Level in", i.toLevel and Duration(i.toLevel) or "-")
    row1[3]:Set("Quests ready", "+" .. N(i.questXP), XC.quests)
    row1[4]:Set("Rested", "+" .. N(i.rested), XC.rested)
    row2[1]:Set("This session", Duration(i.sessionTime))
    row2[2]:Set("At this level", i.levelTime and Duration(i.levelTime) or "...")
    row2[3]:Set("Last level took", i.lastLevel and Duration(i.lastLevel.seconds) or "-")
    row2[4]:Set("Total played", i.totalTime and Duration(i.totalTime) or "...")

    local rows = {}
    rows[#rows + 1] = Header("COMPLETED QUESTS  -  turn in for XP", XC.quests)
    if #i.quests == 0 then rows[#rows + 1] = { isHeader = true, text = "     No completed quests waiting.", color = T.muted } end
    for _, q in ipairs(i.quests) do
        rows[#rows + 1] = { name = q.title, value = q.xp > 0 and ("+" .. N(q.xp) .. " XP") or "?", color = XC.quests }
    end
    rows[#rows + 1] = Header("THIS SESSION  -  where your XP came from")
    rows[#rows + 1] = { name = format("Kills (%d)", X.kills), detail = X.kills > 0 and ("~" .. N(X.killXP / X.kills) .. " XP each") or "", value = "+" .. N(X.killXP) .. " XP" }
    rows[#rows + 1] = { name = format("Quests turned in (%d)", X.quests), value = "+" .. N(X.questXP) .. " XP" }
    rows[#rows + 1] = { name = "Exploration and other", value = "+" .. N(X.otherXP) .. " XP" }
    rows[#rows + 1] = Header("LEVEL HISTORY  -  how long each level took")
    local history = ns.db.levelHistory[CharKey()] or {}
    if #history == 0 then rows[#rows + 1] = { isHeader = true, text = "     Fills in each time you level up.", color = T.muted } end
    for _, h in ipairs(history) do
        rows[#rows + 1] = { name = format("Level %d -> %d", h.from, h.to), detail = date("%d %b %Y", h.date), value = Duration(h.seconds) }
    end
    list:SetData(rows)
end

ns.On("XP_CHANGED", function() if page:IsShown() then page:Refresh() end end)
