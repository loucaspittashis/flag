-- =====================================================================
--  Talent Coach - Core.lua (PREVIEW)
--  * reads your real talent tree (WoW: Forever: one tree, 3 classic columns)
--  * light overlay on the game's talent buttons: NEXT glow + planned level
--  * a Coach tab docked beside the talent window: next point, coming up,
--    notes, sources, and a check of the plan against the real tree
--  /tc        open the Coach tab        /tc check   check the plan
--  /tc dump   save the whole tree to TalentCoachDB (for verifying guides)
-- =====================================================================
local ADDON, ns = ...
local format, floor = string.format, math.floor
local GREEN = { 0.30, 0.85, 0.45 }

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff4cd964Talent Coach:|r " .. tostring(msg)) end

-- ---------------------------------------------------------------------
--  The real tree
-- ---------------------------------------------------------------------
local function SpellName(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellID)
        if ok and n then return n end
    end
    if GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, spellID)
        if ok and n then return n end
    end
end

local function SpellText(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellDescription then
        local ok, d = pcall(C_Spell.GetSpellDescription, spellID)
        if ok and d and d ~= "" then return d end
    end
    if GetSpellDescription then
        local ok, d = pcall(GetSpellDescription, spellID)
        if ok and d and d ~= "" then return d end
    end
end

-- { byName = { [lower name] = node }, list = { node... } }
-- node = { nodeID, name, spellID, rank, max, x, y, col (1-3), row }
local function ReadTree()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return nil, "no talent API" end
    local okID, configID = pcall(C_ClassTalents.GetActiveConfigID)
    if not okID or not configID then return nil, "no active talent config" end
    local okCfg, cfg = pcall(C_Traits.GetConfigInfo, configID)
    if not okCfg or not cfg or not cfg.treeIDs then return nil, "no talent tree" end
    local list = {}
    for _, treeID in ipairs(cfg.treeIDs) do
        local okN, nodeIDs = pcall(C_Traits.GetTreeNodes, treeID)
        for _, nodeID in ipairs(okN and nodeIDs or {}) do
            local okI, ni = pcall(C_Traits.GetNodeInfo, configID, nodeID)
            if okI and ni and ni.entryIDs and ni.entryIDs[1] then
                local okE, entry = pcall(C_Traits.GetEntryInfo, configID, ni.entryIDs[1])
                local defID = okE and entry and entry.definitionID
                local okD, def = pcall(C_Traits.GetDefinitionInfo, defID)
                local spellID = okD and def and (def.spellID or def.overriddenSpellID)
                local name = (okD and def and def.overrideName) or SpellName(spellID)
                if name then
                    list[#list + 1] = { nodeID = nodeID, name = name, spellID = spellID,
                        rank = ni.ranksPurchased or ni.currentRank or ni.activeRank or 0,
                        max = ni.maxRanks or 1, x = ni.posX or 0, y = ni.posY or 0 }
                end
            end
        end
    end
    if #list == 0 then return nil, "tree has no talents" end
    -- 3 classic columns by position; rows by position inside each column
    local minX, maxX = math.huge, -math.huge
    for _, n in ipairs(list) do minX, maxX = math.min(minX, n.x), math.max(maxX, n.x) end
    local rowsOf = { {}, {}, {} }
    for _, n in ipairs(list) do
        n.col = (maxX > minX) and math.min(3, floor((n.x - minX) / (maxX - minX + 1) * 3) + 1) or 1
        rowsOf[n.col][n.y] = true
    end
    for c = 1, 3 do
        local ys = {}
        for y in pairs(rowsOf[c]) do ys[#ys + 1] = y end
        table.sort(ys)
        local rank = {}
        for i, y in ipairs(ys) do rank[y] = i end
        rowsOf[c] = rank
    end
    local byName = {}
    for _, n in ipairs(list) do
        n.row = rowsOf[n.col][n.y] or 1
        byName[n.name:lower()] = n
    end
    return { list = list, byName = byName, configID = configID }
end

-- ---------------------------------------------------------------------
--  The plan vs. your tree
-- ---------------------------------------------------------------------
local function CurrentPlan()
    local class = select(2, UnitClass("player"))
    local plans = ns.Plans[class]
    return plans and plans[1]
end

-- expand the plan into single points: { talent, wantRank, level, entry }
local function Steps(plan)
    local steps, have = {}, {}
    for _, p in ipairs(plan.points) do
        for _ = 1, p[2] do
            have[p[1]] = (have[p[1]] or 0) + 1
            steps[#steps + 1] = { name = p[1], want = have[p[1]], level = 9 + #steps + 1, entry = p }
        end
    end
    return steps
end

-- next point, first level each talent is planned at, off-plan talents
local function Analyse(tree, plan)
    local steps = Steps(plan)
    local nextStep, firstLevel, planned = nil, {}, {}
    for _, s in ipairs(steps) do
        local key = s.name:lower()
        planned[key] = math.max(planned[key] or 0, s.want)
        local node = tree and tree.byName[key]
        local rank = node and node.rank or 0
        if not nextStep and rank < s.want then nextStep = s end
        if rank < s.want and not firstLevel[key] then firstLevel[key] = s.level end
    end
    local offPlan = {}
    for _, n in ipairs(tree and tree.list or {}) do
        if n.rank > 0 and not planned[n.name:lower()] then offPlan[#offPlan + 1] = n end
    end
    -- final split from the plan itself (not from the guide's claim)
    local split = { 0, 0, 0 }
    for _, p in ipairs(plan.points) do
        local node = tree and tree.byName[p[1]:lower()]
        local col = node and node.col or p[3]
        split[col] = split[col] + p[2]
    end
    return { steps = steps, nextStep = nextStep, firstLevel = firstLevel, offPlan = offPlan, split = split }
end

-- Does the plan fit the real tree? names, ranks, columns, row unlocks
function ns.CheckPlan(silent)
    local tree, err = ReadTree()
    local plan = CurrentPlan()
    if not plan then if not silent then Print("No plan for your class yet (preview: druid only).") end return {} end
    if not tree then if not silent then Print("Can't read your talents: " .. tostring(err)) end return {} end
    local problems, seen, spentIn = {}, {}, { 0, 0, 0 }
    local TREE = { "left (Balance)", "middle (Feral)", "right (Restoration)" }
    for _, s in ipairs(Steps(plan)) do
        local node = tree.byName[s.name:lower()]
        if not node then
            if not seen[s.name] then problems[#problems + 1] = format("'%s' isn't in your talent tree.", s.name) end
            seen[s.name] = true
        else
            if s.want > node.max and not seen[s.name .. "rank"] then
                problems[#problems + 1] = format("'%s' has %d ranks, the plan wants %d.", s.name, node.max, s.want)
                seen[s.name .. "rank"] = true
            end
            if node.col ~= s.entry[3] and not seen[s.name .. "col"] then
                problems[#problems + 1] = format("'%s' is in the %s tree, the guide says %s.", s.name, TREE[node.col], TREE[s.entry[3]])
                seen[s.name .. "col"] = true
            end
            -- classic rule: row N needs 5 x (N-1) points in that tree
            local need = 5 * ((node.row or 1) - 1)
            if spentIn[node.col] < need and not seen[s.name .. "row"] then
                problems[#problems + 1] = format("Level %d: '%s' needs %d points in its tree, the plan has %d by then.",
                    s.level, s.name, need, spentIn[node.col])
                seen[s.name .. "row"] = true
            end
            spentIn[node.col] = spentIn[node.col] + 1
        end
    end
    if not silent then
        if #problems == 0 then
            Print(format("Plan '%s' fits your real talent tree: every talent found, ranks and tree positions OK.", plan.name))
        else
            Print(format("Plan '%s': %d problem(s) found:", plan.name, #problems))
            for _, p in ipairs(problems) do DEFAULT_CHAT_FRAME:AddMessage("   - " .. p) end
        end
    end
    return problems
end

-- /tc dump: the whole tree for checking guides against the real game
function ns.DumpTree()
    local tree, err = ReadTree()
    if not tree then Print("Can't read your talents: " .. tostring(err)); return end
    TalentCoachDB = TalentCoachDB or {}
    local class = select(2, UnitClass("player"))
    local out = {}
    for _, n in ipairs(tree.list) do
        out[#out + 1] = { name = n.name, nodeID = n.nodeID, spellID = n.spellID, col = n.col, row = n.row,
                          max = n.max, rank = n.rank, x = n.x, y = n.y, text = SpellText(n.spellID) }
    end
    table.sort(out, function(a, b) if a.col ~= b.col then return a.col < b.col end return a.row < b.row end)
    TalentCoachDB.dump = TalentCoachDB.dump or {}
    TalentCoachDB.dump[class] = { time = time(), level = UnitLevel("player"), talents = out }
    Print(format("Saved %d talents of the %s tree. Type /reload so the game writes the file.", #out, class))
end

-- ---------------------------------------------------------------------
--  Finding the game's talent window and its buttons
-- ---------------------------------------------------------------------
local TALENT_FRAMES = { "PlayerSpellsFrame", "ClassTalentFrame", "PlayerTalentFrame", "TalentFrame" }
local function TalentWindow()
    for _, name in ipairs(TALENT_FRAMES) do
        local f = _G[name]
        if f and f.IsShown then return f end
    end
end

-- talent buttons know their node: collect { [nodeID] = button }
local function FindButtons(root)
    local found, depth = {}, 0
    local function Walk(f, d)
        if d > 8 or not f or not f.GetChildren then return end
        local nodeID = f.nodeID or (f.GetNodeID and select(2, pcall(f.GetNodeID, f)))
        if type(nodeID) == "number" then found[nodeID] = f end
        for _, child in ipairs({ f:GetChildren() }) do Walk(child, d + 1) end
    end
    Walk(root, depth)
    return found
end

-- ---------------------------------------------------------------------
--  Light overlay on the talent buttons
-- ---------------------------------------------------------------------
local marks = {}
local function Mark(button)
    local m = marks[button]
    if m then return m end
    m = CreateFrame("Frame", nil, button, BackdropTemplateMixin and "BackdropTemplate" or nil)
    m:SetPoint("TOPLEFT", -3, 3); m:SetPoint("BOTTOMRIGHT", 3, -3)
    m:SetFrameLevel(button:GetFrameLevel() + 10)
    m:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 3 })
    m:SetBackdropBorderColor(GREEN[1], GREEN[2], GREEN[3], 1)
    m.tag = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.tag:SetPoint("TOP", m, "TOP", 0, 10)
    m.level = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    m.level:SetPoint("TOPRIGHT", m, "TOPRIGHT", 4, 6)
    m.levelBg = m:CreateTexture(nil, "ARTWORK")
    m.levelBg:SetColorTexture(0, 0, 0, 0.75)
    m.levelBg:SetPoint("TOPLEFT", m.level, "TOPLEFT", -2, 1)
    m.levelBg:SetPoint("BOTTOMRIGHT", m.level, "BOTTOMRIGHT", 2, -1)
    marks[button] = m
    return m
end

local function ClearMarks() for _, m in pairs(marks) do m:Hide() end end

local function DrawOverlay(tree, a, window)
    ClearMarks()
    if not (window and window:IsShown()) or (TalentCoachDB and TalentCoachDB.overlay == false) then return end
    local buttons = FindButtons(window)
    for _, n in ipairs(tree.list) do
        local b = buttons[n.nodeID]
        local key = n.name:lower()
        if b then
            local isNext = a.nextStep and a.nextStep.name:lower() == key
            local lvl = a.firstLevel[key]
            if isNext or lvl then
                local m = Mark(b)
                -- the green frame only on the NEXT talent; planned ones just get a level
                m:SetBackdropBorderColor(GREEN[1], GREEN[2], GREEN[3], isNext and 1 or 0)
                m.tag:SetText(isNext and "|cff4cd964NEXT|r" or "")
                m.level:SetText((not isNext and lvl) and tostring(lvl) or "")
                m.levelBg:SetShown(not isNext and lvl ~= nil)
                m:Show()
            end
        end
    end
end

-- ---------------------------------------------------------------------
--  Coach tab
-- ---------------------------------------------------------------------
local tab = CreateFrame("Frame", "TalentCoachTab", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
tab:SetSize(260, 480)
tab:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
tab:SetBackdropColor(0.07, 0.08, 0.11, 0.95)
tab:SetBackdropBorderColor(0.3, 0.32, 0.38, 1)
tab:SetFrameStrata("HIGH")
tab:EnableMouse(true)
tab:Hide()

local function Text(parent, size, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, size, "")
    fs:SetTextColor(r or 0.9, g or 0.9, b or 0.9)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end

local title = Text(tab, 15, 0.30, 0.85, 0.45); title:SetPoint("TOPLEFT", 12, -10); title:SetText("Coach")
local sub = Text(tab, 11, 0.65, 0.68, 0.75); sub:SetPoint("TOPLEFT", 12, -30); sub:SetPoint("RIGHT", -12, 0)
local close = CreateFrame("Button", nil, tab, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 2, 2)
local body = Text(tab, 12); body:SetPoint("TOPLEFT", 12, -52); body:SetPoint("RIGHT", -12, 0)
local overlayToggle = CreateFrame("CheckButton", nil, tab, "UICheckButtonTemplate")
overlayToggle:SetSize(22, 22); overlayToggle:SetPoint("BOTTOMLEFT", 8, 6)
local overlayLabel = Text(tab, 11, 0.75, 0.75, 0.75); overlayLabel:SetPoint("LEFT", overlayToggle, "RIGHT", 2, 0)
overlayLabel:SetText("Show hints on the talent tree")

local function Hex(c) return format("|cff%02x%02x%02x", floor(c[1] * 255), floor(c[2] * 255), floor(c[3] * 255)) end

function ns.Refresh()
    local plan = CurrentPlan()
    local tree, err = ReadTree()
    local window = TalentWindow()
    if not plan then
        sub:SetText("Preview: druid builds only")
        body:SetText("Talent Coach doesn't have builds for your class yet.")
        ClearMarks(); return
    end
    local a = Analyse(tree, plan)
    sub:SetText(format("%s · %s · level %d", plan.name, plan.mode, UnitLevel("player")))
    local L = {}
    local function Add(s) L[#L + 1] = s end
    if not tree then Add("|cffff7755Can't read your talents: " .. tostring(err) .. "|r") end
    if a.nextStep then
        local node = tree and tree.byName[a.nextStep.name:lower()]
        local agree = a.nextStep.entry[4]
        Add(format("%sNext point|r", Hex(GREEN)))
        Add(format("|cffffffff%s %d/%d|r", a.nextStep.name, a.nextStep.want, node and node.max or a.nextStep.entry[2]))
        Add(a.nextStep.entry[5])
        Add(format("%s%d of 3 guides take it|r", agree >= 3 and Hex(GREEN) or "|cffffc840", agree))
        if a.nextStep.level > UnitLevel("player") then
            Add(format("|cff999999(planned for level %d)|r", a.nextStep.level))
        end
    else
        Add(Hex(GREEN) .. "Plan complete!|r")
    end
    Add(" ")
    Add("|cff999999Coming up|r")
    local shown, after = 0, false
    for _, s in ipairs(a.steps) do
        if s == a.nextStep then after = true
        elseif after and shown < 5 and s.entry[2] == s.want then   -- once per talent, at its final rank
            Add(format("%d  ·  %s %s", s.level, s.name, s.entry[2] > 1 and (s.want .. "/" .. s.entry[2]) or ""))
            shown = shown + 1
        end
    end
    Add(" ")
    Add("|cff999999Notes|r")
    for _, n in ipairs(a.offPlan) do
        Add(format("|cffffc840You have %s (%d/%d) - not in this plan.|r", n.name, n.rank, n.max))
    end
    for _, n in ipairs(plan.notes) do Add("- " .. n) end
    Add(" ")
    Add(format("|cff999999Plan at 60: %d/%d/%d  ·  sources:|r", a.split[1], a.split[2], a.split[3]))
    for _, s in ipairs(plan.sources) do Add("|cff999999 " .. s .. "|r") end
    body:SetText(table.concat(L, "\n"))
    overlayToggle:SetChecked(not (TalentCoachDB and TalentCoachDB.overlay == false))
    if tree then DrawOverlay(tree, a, window) end
end

overlayToggle:SetScript("OnClick", function(self)
    TalentCoachDB = TalentCoachDB or {}
    TalentCoachDB.overlay = self:GetChecked() and true or false
    ns.Refresh()
end)

-- dock beside the talent window, or float in the middle with /tc
local function Dock()
    local w = TalentWindow()
    tab:ClearAllPoints()
    if w and w:IsShown() then
        tab:SetPoint("TOPLEFT", w, "TOPRIGHT", 2, 0)
        tab:SetHeight(math.max(360, w:GetHeight() or 480))
    else
        tab:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
        tab:SetHeight(480)
    end
end

local hooked = {}
local function HookWindow()
    for _, name in ipairs(TALENT_FRAMES) do
        local f = _G[name]
        if f and not hooked[f] and f.HookScript then
            hooked[f] = true
            f:HookScript("OnShow", function() Dock(); tab:Show(); C_Timer.After(0.2, ns.Refresh) end)
            f:HookScript("OnHide", function() tab:Hide(); ClearMarks() end)
        end
    end
end

-- ---------------------------------------------------------------------
--  Events and slash commands
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("TRAIT_CONFIG_UPDATED")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:SetScript("OnEvent", function(_, event, arg)
    if event == "ADDON_LOADED" then
        if arg == ADDON then TalentCoachDB = TalentCoachDB or {} end
        HookWindow()       -- the talent UI loads the first time you open it
    elseif event == "PLAYER_LOGIN" then
        HookWindow()
        C_Timer.After(5, function()
            local problems = ns.CheckPlan(true)
            if CurrentPlan() then
                Print(#problems == 0 and "Preview loaded - open your talents (N) to see the Coach tab."
                    or format("Preview loaded - %d plan problem(s) vs your real tree: type /tc check.", #problems))
            end
        end)
    elseif tab:IsShown() then
        C_Timer.After(0.2, ns.Refresh)
    end
end)

SLASH_TALENTCOACH1 = "/tc"
SLASH_TALENTCOACH2 = "/talentcoach"
SlashCmdList.TALENTCOACH = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "check" then ns.CheckPlan()
    elseif msg == "dump" then ns.DumpTree()
    else
        HookWindow(); Dock()
        if tab:IsShown() then tab:Hide() else tab:Show(); ns.Refresh() end
    end
end
