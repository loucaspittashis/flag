-- =====================================================================
--  Talent Compass - Kit.lua
--  Second spec kit: pick the build you want as your second spec and see
--  its talents, and - with FLAG installed - the gear you already own for it
--  (worn, bags, bank or an alt), what's missing, the best piece for each
--  missing slot on your auction house and what it all costs.
--  FLAG also keeps the pieces you own for it safe from selling.
--  Open it with the "Second spec kit" button in the Compass tab or /tc kit.
-- =====================================================================
local ADDON, ns = ...

local floor, format = math.floor, string.format
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local C = {
    bg = { 0.067, 0.075, 0.098 }, panel = { 0.105, 0.115, 0.145 }, border = { 0.24, 0.26, 0.31 },
    text = { 0.92, 0.92, 0.94 }, muted = { 0.58, 0.61, 0.68 }, green = { 0.30, 0.85, 0.45 },
    accent = { 1.00, 0.78, 0.25 }, blue = { 0.40, 0.70, 1.00 },
}
local W, PAD, ROW_H, ROWS = 600, 14, 22, 15

local function Skin(f, bg, border)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(bg[1], bg[2], bg[3], 0.98)
    f:SetBackdropBorderColor(border[1], border[2], border[3], 1)
end
local function Text(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, size, "")
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end
-- item name + link: the C_Item version on newer clients, the old global otherwise
local function ItemInfo(link)
    local f = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    if not f then return nil end
    local ok, name, l = pcall(f, link)
    if ok then return name, l end
end
-- 12g 34s 5c with coin colours (the game's coin formatter isn't on every client)
local function Money(c)
    if not c then return "?" end
    c = floor(c + 0.5)
    local g, sv, cp = floor(c / 10000), floor(c % 10000 / 100), c % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. "|cffffd100g|r" end
    if sv > 0 and g < 100 then parts[#parts + 1] = sv .. "|cffc7c7cfs|r" end
    if (cp > 0 and g == 0) or #parts == 0 then parts[#parts + 1] = cp .. "|cffeda55fc|r" end
    return table.concat(parts, " ")
end
local function SmallButton(parent, label, w, onClick)
    local b = CreateFrame("Button", nil, parent, BT)
    b:SetSize(w, 22); Skin(b, C.panel, C.border)
    b.text = Text(b, 11, C.text); b.text:SetPoint("CENTER"); b.text:SetJustifyH("CENTER"); b.text:SetText(label)
    b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1) end)
    b:SetScript("OnClick", onClick)
    if ns.ThemeKit then ns.ThemeKit.AutoButton(b, "ghost", function(self) Skin(self, C.panel, C.border) end) end
    return b
end

-- the FLAG spec key for a build: CLASS_tree, or DRUID_2_BEAR for bear builds
local function SpecKey(plan)
    local class = select(2, UnitClass("player"))
    if class == "DRUID" and plan.key and plan.key:find("_tank_") then return "DRUID_2_BEAR" end
    return class .. "_" .. ns.MainTree(plan)
end
-- "Bear tank PvE", "Restoration PvP": the mode after the name (unless the
-- name already says it, or it's a leveling build)
local function PlanLabel(p)
    if not p then return "?" end
    local name = p.name or p.key or "?"
    if (p.mode == "PvE" or p.mode == "PvP") and not name:find(p.mode, 1, true) and not (p.key or ""):find("leveling") then
        name = name .. " " .. p.mode
    end
    return name
end
local function PlanPoints(plan)
    local n = 0
    for _, p in ipairs(plan.points or {}) do n = n + (p[2] or 0) end
    return n
end

-- ---------------------------------------------------------------------
--  The window
-- ---------------------------------------------------------------------
local KW, ROWH, TOP = 660, 32, 146

-- item icon, name and quality colour (nil until the item has loaded)
local function ItemLook(link)
    local f = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    local name, quality, icon
    if f then
        local ok, n, _, q, _, _, _, _, _, _, tex = pcall(f, link)
        if ok then name, quality, icon = n, q, tex end
    end
    if not icon then
        local id = tonumber(tostring(link):match("item:(%d+)"))
        local byID = (C_Item and C_Item.GetItemIconByID) or _G.GetItemIcon
        if id and byID then local ok, t = pcall(byID, id); if ok then icon = t end end
    end
    local r, g, b = 0.92, 0.92, 0.94
    local qc = quality and ((C_Item and C_Item.GetItemQualityColor) or _G.GetItemQualityColor)
    if qc then local ok, qr, qg, qb = pcall(qc, quality); if ok and qr then r, g, b = qr, qg, qb end end
    return name, icon, r, g, b
end

local win = CreateFrame("Frame", "TalentCompassKit", UIParent, BT)
win:SetSize(KW, 520)
win:SetPoint("CENTER", 0, 40)
Skin(win, C.bg, C.border)
win:SetFrameStrata("DIALOG")
win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
win:SetClampedToScreen(true)
win:Hide()
table.insert(UISpecialFrames, "TalentCompassKit")

-- gold line along the top (the Compass look)
local gold = win:CreateTexture(nil, "ARTWORK")
gold:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
gold:SetPoint("TOPLEFT", 1, -1); gold:SetPoint("TOPRIGHT", -1, -1); gold:SetHeight(2)

local title = Text(win, 15, C.accent); title:SetPoint("TOPLEFT", PAD, -14); title:SetText("Respec planner")
local sub = Text(win, 11, C.muted); sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
sub:SetText("the gear for your other spec, from your bags, bank and auction house")
local close = CreateFrame("Button", nil, win, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 2, 2)

-- header card: MAIN SPEC (your current build, automatic)  ->  RESPEC TO [dropdown]
local card = CreateFrame("Frame", nil, win, BT)
card:SetPoint("TOPLEFT", PAD, -42); card:SetPoint("TOPRIGHT", -PAD, -42); card:SetHeight(64)
Skin(card, C.panel, C.border)
local half = (KW - PAD * 2) / 2
local mainLabel = Text(card, 10, C.muted); mainLabel:SetPoint("TOPLEFT", 14, -9); mainLabel:SetText("MAIN SPEC")
local mainName = Text(card, 14, C.text); mainName:SetPoint("TOPLEFT", mainLabel, "BOTTOMLEFT", 0, -4); mainName:SetWidth(half - 60)
local mainSub = Text(card, 10, C.muted); mainSub:SetPoint("TOPLEFT", mainName, "BOTTOMLEFT", 0, -3); mainSub:SetWidth(half - 60)
local arrow = Text(card, 20, C.accent); arrow:SetPoint("CENTER", card, "LEFT", half - 18, 0); arrow:SetText(">")
local toLabel = Text(card, 10, C.muted); toLabel:SetPoint("TOPLEFT", half + 6, -9); toLabel:SetText("RESPEC TO")
-- the dropdown
local drop = CreateFrame("Button", nil, card, BT)
drop:SetPoint("TOPLEFT", toLabel, "BOTTOMLEFT", -4, -3); drop:SetPoint("RIGHT", card, "RIGHT", -12, 0); drop:SetHeight(24)
Skin(drop, C.bg, C.border)
local buildName = Text(drop, 13, C.text); buildName:SetPoint("LEFT", 8, 0); buildName:SetPoint("RIGHT", -22, 0)
local caret = Text(drop, 11, C.accent); caret:SetPoint("RIGHT", -8, 0); caret:SetText("v")
local talents = Text(card, 10, C.muted); talents:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 4, -3); talents:SetWidth(half - 20)
drop:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
drop:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1) end)

-- the dropdown's list: every build of your class except your main one
local menu = CreateFrame("Frame", nil, win, BT)
menu:SetFrameStrata("FULLSCREEN_DIALOG"); Skin(menu, C.bg, C.accent); menu:Hide()
menu:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 0, -2); menu:SetPoint("TOPRIGHT", drop, "BOTTOMRIGHT", 0, -2)
local menuItems = {}
local function OpenMenu()
    if menu:IsShown() then menu:Hide(); return end
    local main = ns.KitMainSpec and ns.KitMainSpec()
    local n = 0
    for _, p in ipairs(ns.AllPlans and ns.AllPlans() or {}) do
        if p ~= main then
            n = n + 1
            local it = menuItems[n]
            if not it then
                it = CreateFrame("Button", nil, menu)
                it:SetHeight(22)
                it.text = Text(it, 12, C.text); it.text:SetPoint("LEFT", 8, 0); it.text:SetPoint("RIGHT", -8, 0)
                it.hl = it:CreateTexture(nil, "BACKGROUND"); it.hl:SetAllPoints()
                it.hl:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.12); it.hl:Hide()
                it:SetScript("OnEnter", function(self) self.hl:Show() end)
                it:SetScript("OnLeave", function(self) self.hl:Hide() end)
                menuItems[n] = it
            end
            it:ClearAllPoints()
            it:SetPoint("TOPLEFT", 1, -1 - (n - 1) * 22); it:SetPoint("TOPRIGHT", -1, -1 - (n - 1) * 22)
            local trees = ns.TreeNames and ns.TreeNames() or {}
            it.text:SetText(PlanLabel(p) .. "  |cff8c94a3" .. (trees[ns.MainTree(p)] or "") .. "|r")
            it:SetScript("OnClick", function()
                TalentCompassDB = TalentCompassDB or {}
                ns.Char().secondPlan = p.key   -- just shows it: keeping its gear is the switch below
                menu:Hide()
                ns.KitRefresh()
            end)
            it:Show()
        end
    end
    for i = n + 1, #menuItems do menuItems[i]:Hide() end
    menu:SetHeight(n * 22 + 2)
    menu:Show()
end
drop:SetScript("OnClick", OpenMenu)
ns.KitMenu, ns.KitMenuItems = OpenMenu, menuItems   -- (tests)
win:HookScript("OnHide", function() menu:Hide() end)

-- column heads
local function Head(text, x)
    local h = Text(win, 10, C.muted); h:SetPoint("TOPLEFT", PAD + x, -118); h:SetText(text)
end
Head("SLOT", 8); Head("YOU HAVE", 82); Head("UPGRADE ON YOUR AH", 352)

-- gold budget (saved per character): the planner then picks the best set of
-- upgrades you can afford, cheaper pieces included. Empty = no limit.
local budgetBox = CreateFrame("EditBox", nil, win, BT)
budgetBox:SetSize(64, 18); budgetBox:SetPoint("TOPRIGHT", -PAD - 16, -113)
Skin(budgetBox, C.bg, C.border)
budgetBox:SetAutoFocus(false); budgetBox:SetNumeric(true); budgetBox:SetMaxLetters(7)
budgetBox:SetFont(STANDARD_TEXT_FONT, 11, ""); budgetBox:SetTextColor(C.text[1], C.text[2], C.text[3])
budgetBox:SetJustifyH("RIGHT"); budgetBox:SetTextInsets(4, 4, 0, 0)
local budgetG = Text(win, 11, C.accent); budgetG:SetPoint("LEFT", budgetBox, "RIGHT", 4, 0); budgetG:SetText("g")
local budgetLabel = Text(win, 10, C.muted); budgetLabel:SetPoint("RIGHT", budgetBox, "LEFT", -6, 0); budgetLabel:SetText("BUDGET")
local function BudgetGold()
    local v = ns.Char and tonumber(ns.Char().kitBudget)
    return (v and v > 0) and v or nil
end
local function SaveBudget(self)
    local v = tonumber(self:GetText())
    ns.Char().kitBudget = (v and v > 0) and v or nil
    self:SetText(BudgetGold() and tostring(BudgetGold()) or "")
    self:ClearFocus()
    if ns.KitRefresh then ns.KitRefresh() end
end
budgetBox:SetScript("OnEnterPressed", SaveBudget)
budgetBox:SetScript("OnEditFocusLost", function(self)
    local v = tonumber(self:GetText())
    if (v and v > 0 and v or nil) ~= BudgetGold() then SaveBudget(self) end
end)
budgetBox:SetScript("OnEscapePressed", function(self) self:SetText(BudgetGold() and tostring(BudgetGold()) or ""); self:ClearFocus() end)
budgetBox:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Budget")
    GameTooltip:AddLine("How much gold you want to spend. The planner picks the set of upgrades that helps this spec most for that money - cheaper pieces in more slots rather than one expensive one.", 1, 1, 1, true)
    GameTooltip:AddLine("Leave it empty for the best piece in every slot, whatever it costs.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
end)
budgetBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
ns.KitBudgetBox = budgetBox   -- (tests)
local line = win:CreateTexture(nil, "ARTWORK"); line:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
line:SetPoint("TOPLEFT", PAD, -132); line:SetPoint("TOPRIGHT", -PAD, -132); line:SetHeight(1)

-- an icon with a thin quality-coloured frame
local function IconBox(parent, x)
    local box = CreateFrame("Frame", nil, parent, BT)
    box:SetSize(26, 26); box:SetPoint("LEFT", x, 0)
    box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    box:SetBackdropColor(0, 0, 0, 0.6)
    box.icon = box:CreateTexture(nil, "ARTWORK")
    box.icon:SetPoint("TOPLEFT", 1, -1); box.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    box.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    function box:Set(icon, r, g, b)
        self.icon:SetTexture(icon or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        self:SetBackdropBorderColor(r or C.border[1], g or C.border[2], b or C.border[3], 1)
        self:Show()
    end
    return box
end

local rows = {}
for i = 1, ROWS do
    local r = CreateFrame("Button", nil, win)
    r:SetSize(KW - PAD * 2, ROWH)
    r:SetPoint("TOPLEFT", PAD, -(TOP - 8) - (i - 1) * ROWH)
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.025 or 0)
    r.hl = r:CreateTexture(nil, "BACKGROUND", nil, 1); r.hl:SetAllPoints()
    r.hl:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.07); r.hl:Hide()
    r.slot = Text(r, 11, C.muted); r.slot:SetPoint("LEFT", 8, 0); r.slot:SetWidth(70)
    -- what you have
    r.hBox = IconBox(r, 82)
    r.hName = Text(r, 12, C.text); r.hName:SetPoint("TOPLEFT", r.hBox, "TOPRIGHT", 8, 0); r.hName:SetWidth(200)
    r.hWhere = Text(r, 10, C.muted); r.hWhere:SetPoint("TOPLEFT", r.hName, "BOTTOMLEFT", 0, -2)
    r.arrow = Text(r, 14, C.muted); r.arrow:SetPoint("LEFT", 322, 0); r.arrow:SetText(">")
    -- the upgrade
    r.bBox = IconBox(r, 352)
    r.bName = Text(r, 12, C.text); r.bName:SetPoint("TOPLEFT", r.bBox, "TOPRIGHT", 8, 0); r.bName:SetWidth(180)
    r.bWhy = Text(r, 10, C.green); r.bWhy:SetPoint("TOPLEFT", r.bName, "BOTTOMLEFT", 0, -2); r.bWhy:SetWidth(190)
    r.price = Text(r, 12, C.text); r.price:SetPoint("RIGHT", -8, 0); r.price:SetJustifyH("RIGHT")
    -- hover: the item's tooltip (the upgrade on the right half, yours on the left)
    r:SetScript("OnEnter", function(self)
        self.hl:Show()
        local x = GetCursorPosition() / (self:GetEffectiveScale() or 1)
        local left = self:GetLeft() or 0
        local link = (x - left > 340 and self.buyLink) or self.haveLink or self.buyLink
        if not link then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
    rows[i] = r
end

-- summary card: ready / fill the empty slots / all upgrades
local foot = CreateFrame("Frame", nil, win, BT)
foot:SetPoint("BOTTOMLEFT", PAD, 34); foot:SetPoint("BOTTOMRIGHT", -PAD, 34); foot:SetHeight(46)
Skin(foot, C.panel, C.border)
local function Stat(i, label)
    local s = {}
    s.label = Text(foot, 10, C.muted)
    s.value = Text(foot, 14, C.text)
    local x = 14 + (i - 1) * ((KW - PAD * 2) / 3)
    s.label:SetPoint("TOPLEFT", x, -8); s.label:SetText(label)
    s.value:SetPoint("TOPLEFT", s.label, "BOTTOMLEFT", 0, -3)
    return s
end
local statReady, statFill, statAll = Stat(1, "READY"), Stat(2, "FILL THE EMPTY SLOTS"), Stat(3, "ALL UPGRADES ON YOUR AH")
-- "Keep gear for this spec": you opt in. Only then does FLAG keep (never sell)
-- the gear you own for this spec. Choosing a spec in the dropdown only shows it.
local keepBox = CreateFrame("Button", nil, win)
keepBox:SetSize(190, 20); keepBox:SetPoint("BOTTOMRIGHT", -PAD, 9)
keepBox.box = CreateFrame("Frame", nil, keepBox, BT)
keepBox.box:SetSize(14, 14); keepBox.box:SetPoint("LEFT", 0, 0); Skin(keepBox.box, C.panel, C.border)
keepBox.check = keepBox.box:CreateTexture(nil, "OVERLAY")
keepBox.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); keepBox.check:SetPoint("CENTER"); keepBox.check:SetSize(18, 18)
keepBox.label = Text(keepBox, 11, C.text); keepBox.label:SetPoint("LEFT", keepBox.box, "RIGHT", 6, 0)
keepBox.label:SetText("Keep gear for this spec")
local status = Text(win, 10, C.muted); status:SetPoint("BOTTOMLEFT", PAD, 12); status:SetPoint("RIGHT", keepBox, "LEFT", -10, 0)
status:SetWordWrap(true)

-- no FLAG: one card explaining what it adds
local noFlag = Text(win, 12, C.text); noFlag:SetPoint("TOPLEFT", PAD + 8, -(TOP + 4)); noFlag:SetPoint("RIGHT", -PAD - 8, 0)
noFlag:SetWordWrap(true)

-- ---------------------------------------------------------------------
--  Filling it
-- ---------------------------------------------------------------------
local function Plans() return ns.AllPlans and ns.AllPlans() or {} end

-- Your MAIN spec: read from the talents you actually have, not from the build
-- picked in the Compass dropdown (you may be browsing another build there).
-- The tree with most of your points decides the spec; among the builds in
-- that tree, the Compass pick wins if it's one of them, else the build your
-- talents fit best. No talents yet: the Compass pick.
local function MainSpec()
    local picked = ns.CurrentPlan and ns.CurrentPlan()
    local tree = ns.ReadTree and ns.ReadTree()
    if not (tree and tree.list) then return picked end
    local mine, have = { 0, 0, 0 }, {}
    for _, n in ipairs(tree.list) do
        mine[n.col] = mine[n.col] + n.rank
        if n.rank > 0 and n.name then have[n.name:lower()] = n.rank end   -- (a name still loading: not matched yet)
    end
    local spent = mine[1] + mine[2] + mine[3]
    if spent == 0 then return picked end
    local myMain = (mine[2] >= mine[1] and mine[2] >= mine[3]) and 2 or (mine[1] >= mine[3] and 1 or 3)
    if picked and ns.MainTree(picked) == myMain then return picked end
    local atCap = (UnitLevel("player") or 1) >= 60
    local best, bestScore
    for _, p in ipairs(Plans()) do
        if ns.MainTree(p) == myMain then
            local want = {}
            for _, pt in ipairs(p.points or {}) do
                local k = tostring(pt[1]):lower()
                want[k] = (want[k] or 0) + pt[2]
            end
            local fit = 0
            for name, r in pairs(have) do fit = fit + math.min(r, want[name] or 0) end
            -- fit counts most; then leveling vs endgame for your level, then PvE
            local score = fit * 10 + (((p.key or ""):find("leveling") ~= nil) ~= atCap and 5 or 0) + (p.mode == "PvE" and 1 or 0)
            if not bestScore or score > bestScore then best, bestScore = p, score end
        end
    end
    return best or picked
end
ns.KitMainSpec = MainSpec

-- the chosen second spec build (default: the first build in another tree than your current one)
-- cur = your main spec when the caller already has it (saves reading it twice)
local function SecondPlan(cur)
    local plans = Plans()
    local want = ns.Char().secondPlan
    cur = cur or MainSpec()
    for _, p in ipairs(plans) do if p.key == want and p ~= cur then return p end end
    local curTree = cur and ns.MainTree(cur)
    for _, p in ipairs(plans) do if ns.MainTree(p) ~= curTree then return p end end
    for _, p in ipairs(plans) do if p ~= cur then return p end end
    return plans[1]
end

-- Is FLAG keeping this build's gear? (FLAG keeps one spec's gear: its spec key)
local function Keeping(plan)
    return plan and FLAG_GetSecondSpec and FLAG_GetSecondSpec() == SpecKey(plan) or false
end
-- the spec FLAG keeps gear for now, as a name ("Balance", "Feral (bear)"), nil = none
local function KeepingName()
    local key = FLAG_GetSecondSpec and FLAG_GetSecondSpec()
    if not key then return nil end
    if key:find("_BEAR$") then return "Feral (bear)" end
    local t = tonumber(key:match("_(%d)$"))
    local trees = ns.TreeNames and ns.TreeNames() or {}
    return t and trees[t] or key
end
keepBox:SetScript("OnClick", function()
    local plan = SecondPlan()
    if not (plan and FLAG_SetSecondSpec) then return end
    if Keeping(plan) then FLAG_SetSecondSpec(nil) else FLAG_SetSecondSpec(SpecKey(plan)) end
    ns.KitRefresh()
end)
keepBox:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Keep gear for this spec")
    GameTooltip:AddLine("On: FLAG never offers the gear you own for this spec for sale or disenchanting, so you can collect it. One spec at a time.", 1, 1, 1, true)
    GameTooltip:AddLine("Off: picking a spec above only shows it - nothing is kept.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
end)
keepBox:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- "Next build": steps over your main build (picking it as the second spec
-- would make the planner fall back to another one, so the stepping got stuck)
function ns.KitStep(dir)
    local plans = Plans()
    if #plans == 0 then return end
    local main = MainSpec()
    local cur = SecondPlan(main)
    local i = 1
    for n, p in ipairs(plans) do if p == cur then i = n end end
    for _ = 1, #plans do
        i = ((i - 1 + dir) % #plans) + 1
        if plans[i] ~= main then break end
    end
    if plans[i] == main then return end   -- your main build is the only one
    TalentCompassDB = TalentCompassDB or {}
    ns.Char().secondPlan = plans[i].key
    ns.KitRefresh()
end

local WHERE = { worn = "worn", bags = "in your bags", bank = "in your bank" }

function ns.KitRefresh()
    if not win:IsShown() then return end
    local main = MainSpec()
    local plan = SecondPlan(main)
    for _, r in ipairs(rows) do r:Hide(); r.haveLink, r.buyLink = nil, nil end
    noFlag:SetText("")
    -- (hidden only when there's no budget to show: hiding it every refresh -
    -- once a second - took the typing focus away)
    local function NoBudget() budgetBox:ClearFocus(); budgetBox:Hide(); budgetG:Hide(); budgetLabel:Hide() end
    if not plan then
        buildName:SetText("No builds for your class")
        talents:SetText(""); status:SetText("")
        NoBudget()
        foot:Hide(); keepBox:Hide(); win:SetHeight(TOP + 60)
        return
    end
    local trees = ns.TreeNames and ns.TreeNames() or {}
    mainName:SetText(main and PlanLabel(main) or "?")
    mainSub:SetText(main and format("%s%s", trees[ns.MainTree(main)] or "", main.mode and ("  -  " .. main.mode) or "") or "")
    buildName:SetText(PlanLabel(plan))
    talents:SetText(format("%d talent points, mostly %s%s", PlanPoints(plan), trees[ns.MainTree(plan)] or "?",
        plan.mode and ("  -  " .. plan.mode) or ""))

    if not FLAG_SecondSpecKit then
        noFlag:SetText("Install FLAG (free on CurseForge) to see the gear you own for this spec, what's missing, the best upgrades on your auction house and what they cost. FLAG also keeps your second spec's gear from being sold.")
        NoBudget()
        foot:Hide(); keepBox:Hide(); status:SetText("")
        win:SetHeight(TOP + 80)
        return
    end
    local budget = BudgetGold()
    local kit = FLAG_SecondSpecKit(SpecKey(plan), budget and budget * 10000 or nil)
    if not kit then
        noFlag:SetText("FLAG doesn't know this spec yet.")
        NoBudget()
        foot:Hide(); keepBox:Hide(); status:SetText("")
        win:SetHeight(TOP + 60)
        return
    end
    foot:Show(); keepBox:Show()
    -- an older FLAG doesn't know budgets: no box
    local useBudget = kit.budgetSupported and kit.budget ~= nil
    if not kit.budgetSupported then NoBudget()
    else
        budgetBox:Show(); budgetG:Show(); budgetLabel:Show()
        if not budgetBox:HasFocus() then budgetBox:SetText(budget and tostring(budget) or "") end
    end

    local shown = 0
    for i, s in ipairs(kit.slots) do
        local r = rows[i]
        if not r then break end
        shown = i
        r.slot:SetText(s.group)
        -- what you have
        if s.owned then
            r.haveLink = s.owned.link
            local name, icon, qr, qg, qb = ItemLook(s.owned.link)
            r.hBox:Set(icon, qr, qg, qb)
            r.hName:SetText(name or "Loading...")
            r.hName:SetTextColor(qr, qg, qb)
            r.hWhere:SetText(s.owned.where == "alt" and ("on " .. (s.owned.alt or "an alt")) or WHERE[s.owned.where] or "")
        else
            r.hBox:Set(nil)
            r.hName:SetText("Empty"); r.hName:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
            r.hWhere:SetText("nothing for this spec yet")
        end
        -- the upgrade
        if s.buy then
            r.buyLink = s.buy.link
            local name, icon, qr, qg, qb = ItemLook(s.buy.link)
            r.bBox:Set(icon, qr, qg, qb)
            r.bBox.icon:SetDesaturated(false)
            r.bName:SetText(name or s.buy.name or "?"); r.bName:SetTextColor(qr, qg, qb)
            -- two ring slots: FLAG compares with your WEAKER ring (the one it
            -- replaces), not the best one shown on the left
            local ring = s.group == "Ring" and s.owned
            if not s.owned then r.bWhy:SetText("fills the empty slot")
            elseif ring and s.buy.vs == nil and s.buy.pct then r.bWhy:SetText("fills your 2nd ring slot")
            elseif ring and s.buy.vs ~= s.owned.link and s.buy.pct then
                local vsName = ItemLook(s.buy.vs)
                r.bWhy:SetText(format("+%d%% over %s", floor(s.buy.pct + 0.5), vsName or "your other ring"))
            elseif s.buy.pct then r.bWhy:SetText(format("+%d%% for this spec", floor(s.buy.pct + 0.5)))
            else r.bWhy:SetText("upgrade for this spec") end
            r.bWhy:SetTextColor(C.green[1], C.green[2], C.green[3])
            r.price:SetText(Money(s.buy.price)); r.price:SetTextColor(C.text[1], C.text[2], C.text[3])
            r.arrow:SetText(">"); r.arrow:Show()
        elseif useBudget and s.best then
            -- there is an upgrade, but the set you can afford skips this slot
            r.buyLink = s.best.link
            local name, icon = ItemLook(s.best.link)
            r.bBox:Set(icon); r.bBox.icon:SetDesaturated(true)
            r.bName:SetText(name or s.best.name or "?"); r.bName:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            r.bWhy:SetText("over your budget"); r.bWhy:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            r.price:SetText(Money(s.best.price)); r.price:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            r.arrow:Hide()
        else
            r.bBox:Hide(); r.price:SetText("")
            if s.owned then
                r.bName:SetText("Best you can get"); r.bName:SetTextColor(C.green[1], C.green[2], C.green[3])
                r.bWhy:SetText("nothing better on your AH")
            else
                r.bName:SetText("Nothing on your AH"); r.bName:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
                r.bWhy:SetText("")
            end
            r.bWhy:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            r.arrow:Hide()
        end
        r:Show()
    end

    -- ready / fill the empty slots / all upgrades
    -- A price nobody knows yet is "?", never 0: "?" when no price is known,
    -- "12g + ?" when only some are (the auction house check still running)
    local fill, priced, unpriced, empty, overBudget, anyUnpriced = 0, 0, 0, 0, 0, false
    for _, s in ipairs(kit.slots) do
        if (s.buy and not s.buy.price) or (s.best and not s.best.price) then anyUnpriced = true end
        if not s.owned then
            empty = empty + 1
            if s.buy and s.buy.price then fill = fill + s.buy.price; priced = priced + 1
            elseif s.buy or not kit.scanDone then unpriced = unpriced + 1
            elseif useBudget and s.best then overBudget = overBudget + 1 end
        end
    end
    if not kit.scanDone then anyUnpriced = true end
    -- a total that leaves out prices nobody knows yet is "at least": "12g + ?"
    local function Total(c)
        if anyUnpriced then return (c and c > 0) and (Money(c) .. " + ?") or "?" end
        return Money(c)
    end
    statReady.value:SetText(format("%d / %d", kit.ready, kit.total))
    statReady.value:SetTextColor(unpack(kit.ready == kit.total and C.green or C.text))
    local fillText
    if empty == 0 then fillText = "|cff4cd964none empty|r"
    elseif priced == 0 and unpriced == 0 and overBudget > 0 then fillText = "|cff8c94a3over your budget|r"
    elseif priced == 0 and unpriced == 0 then fillText = "|cff8c94a3nothing on your AH|r"
    elseif priced == 0 then fillText = "?"
    elseif unpriced > 0 then fillText = Money(fill) .. " + ?"
    else fillText = Money(fill) end
    statFill.value:SetText(fillText)
    if useBudget then
        statAll.label:SetText("YOUR BUDGET")
        statAll.value:SetText(format("%s  |cff8c94a3of %s|r", Total(kit.spent), Money(kit.budget)))
    else
        statAll.label:SetText("ALL UPGRADES ON YOUR AH")
        statAll.value:SetText(Total(kit.cost))
    end

    local bits = {}
    if not kit.scanDone then bits[#bits + 1] = format("Checking your auction house: %d of %d...", kit.checked or 0, kit.toCheck or 0) end
    if kit.loading then bits[#bits + 1] = "Some items are still loading." end
    local keeping = Keeping(plan)
    keepBox.check:SetShown(keeping)
    if keeping then
        bits[#bits + 1] = "FLAG keeps the gear you own for this spec - it's never offered for sale."
    else
        local other = KeepingName()
        bits[#bits + 1] = other and ("FLAG keeps " .. other .. " gear now. Tick the box to keep this spec's gear instead.")
            or "Tick the box to collect gear for this spec: FLAG then never sells it."
    end
    status:SetText(table.concat(bits, "   "))
    win:SetHeight(TOP + shown * ROWH + 96)
end

-- refresh while open: the auction house check fills in
local tick = 0
win:SetScript("OnUpdate", function(_, dt)
    tick = tick + dt
    if tick > 1 then tick = 0; ns.KitRefresh() end
end)
win:SetScript("OnShow", function() ns.KitRefresh() end)

function ns.OpenKit()
    if win:IsShown() then win:Hide() else win:Show() end
end

-- 1.2.0: keeping a spec's gear is now opt-in (the box in the planner). Before,
-- just looking at a spec in the dropdown made FLAG keep its gear, so that
-- automatic choice is cleared once; tick the box to keep a spec's gear again.
local optIn = CreateFrame("Frame")
optIn:RegisterEvent("PLAYER_LOGIN")
optIn:SetScript("OnEvent", function()
    TalentCompassDB = TalentCompassDB or {}
    if not TalentCompassDB.keepOptIn then
        TalentCompassDB.keepOptIn = true
        if FLAG_GetSecondSpec and FLAG_GetSecondSpec() and FLAG_SetSecondSpec then FLAG_SetSecondSpec(nil) end
    end
end)
