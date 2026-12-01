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
    if not plans then return nil end
    local want = TalentCoachDB and TalentCoachDB.plan
    for _, p in ipairs(plans) do if p.key == want then return p end end
    return plans[1]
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
    local nextStep, firstLevel, planned, dueNow = nil, {}, {}, {}
    local myLevel = UnitLevel("player") or 60
    for _, s in ipairs(steps) do
        local key = s.name:lower()
        planned[key] = math.max(planned[key] or 0, s.want)
        if s.level <= myLevel then dueNow[key] = math.max(dueNow[key] or 0, s.want) end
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
    return { steps = steps, nextStep = nextStep, firstLevel = firstLevel, offPlan = offPlan, split = split,
             planned = planned, dueNow = dueNow }
end

-- Does the plan fit the real tree? names, ranks, columns, row unlocks
function ns.CheckPlan(silent)
    local tree, err = ReadTree()
    local plan = CurrentPlan()
    if not plan then if not silent then Print("No plan for your class yet (preview: druid only).") end return {} end
    if not tree then if not silent then Print("Can't read your talents: " .. tostring(err)) end return {} end
    local problems, seen, spentIn = {}, {}, { 0, 0, 0 }
    local TREE = { "left (Balance)", "middle (Feral)", "right (Restoration)" }
    local TREE_SHORT = { "Balance", "Feral", "Restoration" }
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
                problems[#problems + 1] = format("Level %d: %s needs %d points in %s first - the plan has %d there by then.",
                    s.level, s.name, need, TREE_SHORT[node.col], spentIn[node.col])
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

-- Hints on the talent tree: "off", "next" (only the talent to click now) or
-- "build" (the whole plan: +N points still to add on every talent)
local function OverlayMode()
    local m = TalentCoachDB and TalentCoachDB.overlayMode
    if m == "off" or m == "next" or m == "build" then return m end
    if TalentCoachDB and TalentCoachDB.overlay == false then return "off" end   -- older setting
    return "build"
end

local function Mark(button)
    local m = marks[button]
    if m then return m end
    m = CreateFrame("Frame", nil, button)
    m:SetAllPoints()
    m:SetFrameLevel(button:GetFrameLevel() + 10)
    -- green frame for the NEXT talent only: 4 solid edges around the icon
    m.glow = CreateFrame("Frame", nil, m)
    m.glow:SetPoint("TOPLEFT", -3, 3); m.glow:SetPoint("BOTTOMRIGHT", 3, -3)
    local function Edge(p1, p2, w, h)
        local t = m.glow:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(GREEN[1], GREEN[2], GREEN[3], 1)
        t:SetPoint(p1); t:SetPoint(p2)
        if w then t:SetWidth(w) else t:SetHeight(h) end
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, 3); Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 3)
    Edge("TOPLEFT", "BOTTOMLEFT", 3, nil); Edge("TOPRIGHT", "BOTTOMRIGHT", 3, nil)
    m.tag = m.glow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.tag:SetPoint("BOTTOM", m.glow, "TOP", 0, 1)
    -- "+N" badge in the top-right corner (green = due at your level, grey = later)
    m.badgeBg = m:CreateTexture(nil, "OVERLAY", nil, 6)
    m.badgeBg:SetColorTexture(0, 0, 0, 0.8)
    m.badge = m:CreateFontString(nil, "OVERLAY")
    m.badge:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    m.badge:SetPoint("TOPRIGHT", m, "TOPRIGHT", 5, 6)
    m.badgeBg:SetPoint("TOPLEFT", m.badge, "TOPLEFT", -3, 2)
    m.badgeBg:SetPoint("BOTTOMRIGHT", m.badge, "BOTTOMRIGHT", 3, -2)
    marks[button] = m
    return m
end

local function ClearMarks() for _, m in pairs(marks) do m:Hide() end end

local function DrawOverlay(tree, a, window)
    ClearMarks()
    local mode = OverlayMode()
    if mode == "off" or not (window and window:IsShown()) then return end
    local buttons = FindButtons(window)
    for _, n in ipairs(tree.list) do
        local b = buttons[n.nodeID]
        local key = n.name:lower()
        if b then
            local isNext = a.nextStep and a.nextStep.name:lower() == key
            local needNow = math.max(0, (a.dueNow[key] or 0) - n.rank)
            local needAll = math.max(0, (a.planned[key] or 0) - n.rank)
            local showBadge = mode == "build" and needAll > 0
            if isNext or showBadge then
                local m = Mark(b)
                m.glow:SetShown(isNext)
                m.tag:SetText(isNext and "|cff4cd964NEXT|r" or "")
                if showBadge then
                    local c = needNow > 0 and "|cff4cd964" or "|cffaaaaaa"
                    m.badge:SetText(c .. "+" .. (needNow > 0 and needNow or needAll) .. "|r")
                    m.badge:Show(); m.badgeBg:Show()
                else
                    m.badge:Hide(); m.badgeBg:Hide()
                end
                m:Show()
            end
        end
    end
end

-- Off / Next / Build switch at the top right of the talent window
local switch
local function UpdateSwitch()
    if not switch then return end
    local mode = OverlayMode()
    for _, btn in ipairs(switch.buttons) do
        local on = btn.mode == mode
        btn:SetBackdropColor(on and 0.18 or 0.08, on and 0.42 or 0.09, on and 0.24 or 0.11, 0.95)
        btn:SetBackdropBorderColor(on and GREEN[1] or 0.3, on and GREEN[2] or 0.32, on and GREEN[3] or 0.38, 1)
        btn.text:SetTextColor(on and 1 or 0.7, on and 1 or 0.72, on and 1 or 0.78)
    end
end
local function BuildSwitch(window)
    if switch then
        switch:SetParent(window); switch:ClearAllPoints(); switch:SetPoint("TOPRIGHT", window, "TOPRIGHT", -34, -30)
        return
    end
    switch = CreateFrame("Frame", nil, window)
    switch:SetSize(170, 22)
    switch:SetPoint("TOPRIGHT", window, "TOPRIGHT", -34, -30)
    switch:SetFrameStrata("HIGH")
    local label = switch:CreateFontString(nil, "OVERLAY")
    label:SetFont(STANDARD_TEXT_FONT, 11, "")
    label:SetTextColor(0.7, 0.72, 0.78)
    label:SetPoint("RIGHT", switch, "LEFT", -6, 0)
    label:SetText("Coach hints")
    switch.buttons = {}
    local MODES = { { "off", "Off" }, { "next", "Next" }, { "build", "Build" } }
    for i, m in ipairs(MODES) do
        local btn = CreateFrame("Button", nil, switch, BackdropTemplateMixin and "BackdropTemplate" or nil)
        btn:SetSize(54, 22)
        btn:SetPoint("LEFT", (i - 1) * 58, 0)
        btn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        btn.text = btn:CreateFontString(nil, "OVERLAY")
        btn.text:SetFont(STANDARD_TEXT_FONT, 11, "")
        btn.text:SetPoint("CENTER")
        btn.text:SetText(m[2])
        btn.mode = m[1]
        btn:SetScript("OnClick", function()
            TalentCoachDB = TalentCoachDB or {}
            TalentCoachDB.overlayMode = m[1]
            UpdateSwitch(); ns.Refresh()
        end)
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(m[2], 1, 1, 1)
            GameTooltip:AddLine(({ off = "No hints on the talent tree.",
                next = "Only the talent to pick now.",
                build = "The whole build: +points still to add on each talent (green = due at your level, grey = later)." })[m[1]], 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        switch.buttons[i] = btn
    end
    UpdateSwitch()
end
ns.BuildSwitch, ns.UpdateSwitch = BuildSwitch, UpdateSwitch

-- ---------------------------------------------------------------------
--  Coach tab - clean, sectioned panel
--  [title bar] [build picker] NEXT POINT / COMING UP / NOTES / PLAN CHECK
--  [footer: plan at 60, sources, overlay toggle]  - scrolls if needed
-- ---------------------------------------------------------------------
local C = {
    bg = { 0.067, 0.075, 0.098 }, panel = { 0.105, 0.115, 0.145 }, border = { 0.24, 0.26, 0.31 },
    text = { 0.92, 0.92, 0.94 }, muted = { 0.58, 0.61, 0.68 }, green = GREEN,
    amber = { 1.00, 0.78, 0.25 }, red = { 1.00, 0.42, 0.36 }, accent = { 1.00, 0.78, 0.25 },
}
local W, PAD = 280, 12
local BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }

local function Skin(f, bg, border, alpha)
    f:SetBackdrop(BACKDROP)
    f:SetBackdropColor(bg[1], bg[2], bg[3], alpha or 1)
    f:SetBackdropBorderColor(border[1], border[2], border[3], 1)
end
local function Text(parent, size, color, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, size, flags or "")
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end
local function Hex(c) return format("|cff%02x%02x%02x", floor(c[1] * 255), floor(c[2] * 255), floor(c[3] * 255)) end
local function SpellIcon(spellID)
    if not spellID then return 134400 end   -- question mark
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, spellID)
        if ok and t then return t end
    end
    if GetSpellTexture then
        local ok, t = pcall(GetSpellTexture, spellID)
        if ok and t then return t end
    end
    return 134400
end

local tab = CreateFrame("Frame", "TalentCoachTab", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
tab:SetSize(W, 520)
Skin(tab, C.bg, C.border, 0.97)
tab:SetFrameStrata("HIGH")
tab:EnableMouse(true)
tab:Hide()

-- title bar
local bar = CreateFrame("Frame", nil, tab, BackdropTemplateMixin and "BackdropTemplate" or nil)
bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(38)
Skin(bar, C.panel, C.panel)
local barIcon = bar:CreateTexture(nil, "ARTWORK")
barIcon:SetSize(22, 22); barIcon:SetPoint("LEFT", PAD, 0)
barIcon:SetTexture("Interface\\Icons\\Ability_Druid_CatForm")
local barTitle = Text(bar, 15, C.text); barTitle:SetPoint("LEFT", barIcon, "RIGHT", 8, 0); barTitle:SetText("Talent Coach")
local barTag = Text(bar, 10, C.amber); barTag:SetPoint("LEFT", barTitle, "RIGHT", 6, 0); barTag:SetText("PREVIEW")
local close = CreateFrame("Button", nil, bar, "UIPanelCloseButton"); close:SetPoint("RIGHT", 0, 0)

-- build picker (button + menu)
local picker = CreateFrame("Button", nil, tab, BackdropTemplateMixin and "BackdropTemplate" or nil)
picker:SetPoint("TOPLEFT", PAD, -48); picker:SetPoint("TOPRIGHT", -PAD, -48); picker:SetHeight(30)
Skin(picker, C.panel, C.border)
local pickerLabel = Text(picker, 12, C.text); pickerLabel:SetPoint("LEFT", 10, 0)
local pickerArrow = Text(picker, 12, C.muted); pickerArrow:SetPoint("RIGHT", -10, 0); pickerArrow:SetText("v")
picker:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
picker:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1) end)

local menu = CreateFrame("Frame", nil, tab, BackdropTemplateMixin and "BackdropTemplate" or nil)
menu:SetPoint("TOPLEFT", picker, "BOTTOMLEFT", 0, -2); menu:SetPoint("TOPRIGHT", picker, "BOTTOMRIGHT", 0, -2)
menu:SetFrameStrata("DIALOG"); Skin(menu, C.panel, C.accent); menu:Hide()
-- every druid build; only those with a plan can be picked in the preview
local BUILDS = {
    { key = "feral_leveling_pve", label = "Feral leveling", mode = "PvE" },
    { key = "feral_tank_pve",     label = "Feral tank (bear)", mode = "PvE" },
    { key = "feral_dps_pve",      label = "Feral damage (cat)", mode = "PvE" },
    { key = "balance_pve",        label = "Balance", mode = "PvE" },
    { key = "resto_pve",          label = "Restoration", mode = "PvE" },
    { key = "feral_dps_pvp",      label = "Feral damage (cat)", mode = "PvP" },
    { key = "balance_pvp",        label = "Balance", mode = "PvP" },
    { key = "resto_pvp",          label = "Restoration", mode = "PvP" },
}
local menuRows = {}
local function PlanByKey(key)
    for _, p in ipairs(ns.Plans[select(2, UnitClass("player"))] or {}) do if p.key == key then return p end end
end
for i, b in ipairs(BUILDS) do
    local r = CreateFrame("Button", nil, menu)
    r:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 24); r:SetPoint("TOPRIGHT", -1, -1 - (i - 1) * 24); r:SetHeight(24)
    r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
    r.label = Text(r, 12, C.text); r.label:SetPoint("LEFT", 10, 0)
    r.mode = Text(r, 10, C.muted); r.mode:SetPoint("RIGHT", -10, 0)
    r:SetScript("OnEnter", function(self) self.hl:Show() end)
    r:SetScript("OnLeave", function(self) self.hl:Hide() end)
    r:SetScript("OnClick", function()
        if PlanByKey(b.key) then
            TalentCoachDB = TalentCoachDB or {}
            TalentCoachDB.plan = b.key
            menu:Hide(); ns.Refresh()
        end
    end)
    menuRows[i] = r
end
menu:SetHeight(2 + #BUILDS * 24)
picker:SetScript("OnClick", function()
    if menu:IsShown() then menu:Hide(); return end
    for i, b in ipairs(BUILDS) do
        local has = PlanByKey(b.key) ~= nil
        local r = menuRows[i]
        r.label:SetText(b.label)
        r.label:SetTextColor(unpack(has and C.text or C.muted))
        r.mode:SetText(has and b.mode or (b.mode .. "  ·  soon"))
    end
    menu:Show()
end)

-- scrolling content area
local scroll = CreateFrame("ScrollFrame", nil, tab)
scroll:SetPoint("TOPLEFT", 0, -88); scroll:SetPoint("BOTTOMRIGHT", 0, 40)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(W, 10)
scroll:SetScrollChild(content)
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, content:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * 40)))
end)

-- footer: overlay toggle
local footer = CreateFrame("Frame", nil, tab)
footer:SetPoint("BOTTOMLEFT", 1, 1); footer:SetPoint("BOTTOMRIGHT", -1, 1); footer:SetHeight(38)
local footLine = footer:CreateTexture(nil, "ARTWORK"); footLine:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
footLine:SetPoint("TOPLEFT"); footLine:SetPoint("TOPRIGHT"); footLine:SetHeight(1)
local overlayToggle = CreateFrame("CheckButton", nil, footer, "UICheckButtonTemplate")
overlayToggle:SetSize(24, 24); overlayToggle:SetPoint("LEFT", 6, 0)
local overlayLabel = Text(footer, 11, C.muted); overlayLabel:SetPoint("LEFT", overlayToggle, "RIGHT", 2, 0)
overlayLabel:SetText("Hints on the talent tree")

-- building blocks inside the scroll area (pooled, re-laid out on refresh)
local pool, used = {}, 0
local function Block(kind)
    used = used + 1
    local b = pool[used]
    if b and b.kind ~= kind then b:Hide(); b = nil end
    if not b then
        b = CreateFrame("Frame", nil, content, BackdropTemplateMixin and "BackdropTemplate" or nil)
        b.kind = kind
        if kind == "heading" then
            b.text = Text(b, 10, C.muted); b.text:SetPoint("LEFT", PAD, 0)
            b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
            b.line:SetPoint("LEFT", b.text, "RIGHT", 8, 0); b.line:SetPoint("RIGHT", -PAD, 0); b.line:SetHeight(1)
        elseif kind == "card" then
            b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(36, 36); b.icon:SetPoint("TOPLEFT", 10, -10)
            b.name = Text(b, 14, C.text); b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 10, 0); b.name:SetPoint("RIGHT", -10, 0)
            b.rank = Text(b, 11, C.muted); b.rank:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -2)
            b.why = Text(b, 12, C.text); b.why:SetPoint("TOPLEFT", b.icon, "BOTTOMLEFT", 0, -8); b.why:SetPoint("RIGHT", -10, 0)
            b.pill = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
            b.pill.text = Text(b.pill, 10, C.green); b.pill.text:SetPoint("CENTER")
            b.pill:SetPoint("TOPLEFT", b.why, "BOTTOMLEFT", 0, -8); b.pill:SetHeight(18)
        elseif kind == "row" then
            b.badge = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
            b.badge:SetSize(30, 18); b.badge:SetPoint("LEFT", PAD, 0); Skin(b.badge, C.panel, C.border)
            b.badge.text = Text(b.badge, 10, C.muted); b.badge.text:SetPoint("CENTER")
            b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(20, 20); b.icon:SetPoint("LEFT", b.badge, "RIGHT", 8, 0)
            b.name = Text(b, 12, C.text); b.name:SetPoint("LEFT", b.icon, "RIGHT", 8, 0); b.name:SetWordWrap(false)
            b.rank = Text(b, 11, C.muted); b.rank:SetPoint("RIGHT", -PAD, 0)
        elseif kind == "note" then
            b.dot = b:CreateTexture(nil, "ARTWORK"); b.dot:SetSize(4, 4); b.dot:SetPoint("TOPLEFT", PAD + 2, -7)
            b.text = Text(b, 11, C.text); b.text:SetPoint("TOPLEFT", PAD + 12, 0); b.text:SetPoint("RIGHT", -PAD, 0)
        end
        pool[used] = b
    end
    b:ClearAllPoints()
    b:Show()
    return b
end

-- vertical stacking helper
local y
local function Place(b, h, gap)
    b:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    b:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    b:SetHeight(h)
    y = y + h + (gap or 0)
end
local function Heading(label)
    local b = Block("heading")
    b.text:SetText(string.upper(label))
    Place(b, 20, 6)
end
local function Note(text, color)
    local b = Block("note")
    b.text:SetWidth(W - PAD * 2 - 12)
    b.text:SetText(text)
    b.text:SetTextColor(unpack(color or C.text))
    b.dot:SetColorTexture((color or C.muted)[1], (color or C.muted)[2], (color or C.muted)[3], 1)
    Place(b, math.max(14, (b.text:GetStringHeight() or 14)) + 2, 6)
end

function ns.Refresh()
    if menu:IsShown() then menu:Hide() end
    local plan = CurrentPlan()
    local tree, err = ReadTree()
    local window = TalentWindow()
    for i = 1, #pool do pool[i]:Hide() end
    used, y = 0, 10
    content:SetWidth(W)
    if not plan then
        pickerLabel:SetText("No builds for your class yet")
        Note("The preview has druid builds only. Your class is coming soon.", C.muted)
        content:SetHeight(y); ClearMarks(); return
    end
    pickerLabel:SetText(format("%s  %s· %s|r", plan.name, Hex(C.muted), plan.mode))
    local a = Analyse(tree, plan)

    if not tree then
        Heading("Problem")
        Note("Can't read your talents: " .. tostring(err), C.red)
    end

    -- NEXT POINT
    Heading("Next point")
    if a.nextStep then
        local node = tree and tree.byName[a.nextStep.name:lower()]
        local b = Block("card")
        Skin(b, C.panel, C.green)
        b.icon:SetTexture(SpellIcon(node and node.spellID))
        b.name:SetText(a.nextStep.name)
        local lvl = a.nextStep.level > UnitLevel("player") and format("  ·  planned for level %d", a.nextStep.level) or ""
        b.rank:SetText(format("Rank %d of %d%s", a.nextStep.want, node and node.max or a.nextStep.entry[2], lvl))
        b.why:SetWidth(W - PAD * 2 - 20)
        b.why:SetText(a.nextStep.entry[5])
        local agree = a.nextStep.entry[4]
        local pc = agree >= 3 and C.green or (agree == 2 and C.amber or C.red)
        b.pill.text:SetText(format("%d of 3 guides", agree))
        b.pill.text:SetTextColor(pc[1], pc[2], pc[3])
        Skin(b.pill, { pc[1] * 0.18, pc[2] * 0.18, pc[3] * 0.18 }, pc)
        b.pill:SetWidth((b.pill.text:GetStringWidth() or 60) + 16)
        local h = 10 + 36 + 8 + (b.why:GetStringHeight() or 14) + 8 + 18 + 10
        b:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -y)
        b:SetPoint("RIGHT", content, "RIGHT", -PAD, 0)
        b:SetHeight(h)
        y = y + h + 14
    else
        Note("Plan complete - every point is spent the way the guides suggest.", C.green)
        y = y + 6
    end

    -- COMING UP
    local rows, after = {}, false
    for _, s in ipairs(a.steps) do
        if s == a.nextStep then after = true
        elseif after and #rows < 5 and s.entry[2] == s.want then rows[#rows + 1] = s end
    end
    if #rows > 0 then
        Heading("Coming up")
        for _, s in ipairs(rows) do
            local node = tree and tree.byName[s.name:lower()]
            local b = Block("row")
            b.badge.text:SetText(tostring(s.level))
            b.icon:SetTexture(SpellIcon(node and node.spellID))
            b.name:SetText(s.name)
            b.name:SetWidth(W - PAD * 2 - 30 - 8 - 20 - 8 - 40)
            b.rank:SetText(s.entry[2] > 1 and (s.want .. "/" .. s.entry[2]) or "")
            Place(b, 26, 2)
        end
        y = y + 10
    end

    -- PLAN CHECK (only when something doesn't fit the real tree)
    local problems = ns.CheckPlan(true)
    if #problems > 0 then
        Heading("Plan check")
        Note(#problems == 1 and "1 step in this plan doesn't fit your real talent tree:"
            or format("%d steps in this plan don't fit your real talent tree:", #problems), C.red)
        for i = 1, math.min(3, #problems) do Note(problems[i], C.red) end
        if #problems > 3 then Note("Type /tc check for the full list.", C.muted) end
        y = y + 4
    end

    -- NOTES
    Heading("Notes")
    for _, n in ipairs(a.offPlan) do
        Note(format("You have %s (%d/%d) - not in this plan.", n.name, n.rank, n.max), C.amber)
    end
    for _, n in ipairs(plan.notes) do Note(n) end
    y = y + 4

    content:SetHeight(y + 10)
    local mode = OverlayMode()
    overlayToggle:SetChecked(mode ~= "off")
    overlayLabel:SetText("Hints on the talent tree: " .. ({ off = "off", next = "next point", build = "whole build" })[mode])
    if ns.UpdateSwitch then ns.UpdateSwitch() end
    if tree then DrawOverlay(tree, a, window) end
end

overlayToggle:SetScript("OnClick", function()
    -- cycles Off -> Next -> Build, same as the switch on the talent window
    TalentCoachDB = TalentCoachDB or {}
    local nextMode = { off = "next", next = "build", build = "off" }
    TalentCoachDB.overlayMode = nextMode[OverlayMode()]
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
            f:HookScript("OnShow", function() Dock(); BuildSwitch(f); tab:Show(); C_Timer.After(0.2, ns.Refresh) end)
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
