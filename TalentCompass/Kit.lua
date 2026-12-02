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
    return b
end

-- the FLAG spec key for a build: CLASS_tree, or DRUID_2_BEAR for bear builds
local function SpecKey(plan)
    local class = select(2, UnitClass("player"))
    if class == "DRUID" and plan.key and plan.key:find("_tank_") then return "DRUID_2_BEAR" end
    return class .. "_" .. ns.MainTree(plan)
end
local function PlanPoints(plan)
    local n = 0
    for _, p in ipairs(plan.points or {}) do n = n + (p[2] or 0) end
    return n
end

-- ---------------------------------------------------------------------
--  The window
-- ---------------------------------------------------------------------
local win = CreateFrame("Frame", "TalentCompassKit", UIParent, BT)
win:SetSize(W, 470)
win:SetPoint("CENTER", 0, 40)
Skin(win, C.bg, C.accent)
win:SetFrameStrata("DIALOG")
win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
win:SetClampedToScreen(true)
win:Hide()
table.insert(UISpecialFrames, "TalentCompassKit")

local title = Text(win, 15, C.accent); title:SetPoint("TOPLEFT", PAD, -12); title:SetText("Second spec kit")
local close = CreateFrame("Button", nil, win, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 0, 0)

-- build picker: < name >
local prev = SmallButton(win, "<", 24, function() ns.KitStep(-1) end)
prev:SetPoint("TOPLEFT", PAD, -40)
local buildName = Text(win, 13, C.text); buildName:SetPoint("LEFT", prev, "RIGHT", 10, 0); buildName:SetWidth(W - PAD * 2 - 70)
local nextB = SmallButton(win, ">", 24, function() ns.KitStep(1) end)
nextB:SetPoint("TOPRIGHT", -PAD, -40)
local talents = Text(win, 11, C.muted); talents:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -8); talents:SetWidth(W - PAD * 2)

-- column heads
local function Head(text, x)
    local h = Text(win, 10, C.muted); h:SetPoint("TOPLEFT", PAD + x, -96); h:SetText(text)
end
Head("SLOT", 0); Head("YOU HAVE", 80); Head("UPGRADE ON YOUR AH", 340)
local line = win:CreateTexture(nil, "ARTWORK"); line:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
line:SetPoint("TOPLEFT", PAD, -110); line:SetPoint("TOPRIGHT", -PAD, -110); line:SetHeight(1)

local rows = {}
for i = 1, ROWS do
    local r = CreateFrame("Button", nil, win)
    r:SetSize(W - PAD * 2, ROW_H)
    r:SetPoint("TOPLEFT", PAD, -114 - (i - 1) * ROW_H)
    r.slot = Text(r, 11, C.muted); r.slot:SetPoint("LEFT", 0, 0); r.slot:SetWidth(76)
    r.have = Text(r, 11, C.text); r.have:SetPoint("LEFT", 80, 0); r.have:SetWidth(250)
    r.buy = Text(r, 11, C.text); r.buy:SetPoint("LEFT", 340, 0); r.buy:SetWidth(W - PAD * 2 - 340)
    -- hover a piece for its tooltip
    r:SetScript("OnEnter", function(self)
        local link = self.buyLink or self.haveLink
        if not link then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = r
end

local summary = Text(win, 12, C.text); summary:SetPoint("BOTTOMLEFT", PAD, 40); summary:SetWidth(W - PAD * 2)
local status = Text(win, 11, C.muted); status:SetPoint("BOTTOMLEFT", PAD, 22); status:SetWidth(W - PAD * 2); status:SetWordWrap(true)

-- ---------------------------------------------------------------------
--  Filling it
-- ---------------------------------------------------------------------
local function Plans() return ns.AllPlans and ns.AllPlans() or {} end

-- the chosen second spec build (default: the first build in another tree than your current one)
local function SecondPlan()
    local plans = Plans()
    local want = TalentCompassDB and TalentCompassDB.secondPlan
    for _, p in ipairs(plans) do if p.key == want then return p end end
    local cur = ns.CurrentPlan and ns.CurrentPlan()
    local curTree = cur and ns.MainTree(cur)
    for _, p in ipairs(plans) do if ns.MainTree(p) ~= curTree then return p end end
    return plans[1]
end

local function UseForFlag(plan)
    if plan and FLAG_SetSecondSpec then FLAG_SetSecondSpec(SpecKey(plan)) end
end

function ns.KitStep(dir)
    local plans = Plans()
    if #plans == 0 then return end
    local cur = SecondPlan()
    local i = 1
    for n, p in ipairs(plans) do if p == cur then i = n end end
    i = ((i - 1 + dir) % #plans) + 1
    TalentCompassDB = TalentCompassDB or {}
    TalentCompassDB.secondPlan = plans[i].key
    UseForFlag(plans[i])
    ns.KitRefresh()
end

local WHERE = { worn = "worn", bags = "in your bags", bank = "in your bank" }

function ns.KitRefresh()
    if not win:IsShown() then return end
    local plan = SecondPlan()
    for _, r in ipairs(rows) do r:Hide(); r.haveLink, r.buyLink = nil, nil end
    if not plan then
        buildName:SetText("No builds for your class")
        talents:SetText(""); summary:SetText(""); status:SetText("")
        return
    end
    local trees = ns.TreeNames and ns.TreeNames() or {}
    buildName:SetText(plan.name or plan.key)
    talents:SetText(format("Talents: %d points, mostly %s%s", PlanPoints(plan), trees[ns.MainTree(plan)] or "?",
        plan.mode and ("  -  " .. plan.mode) or ""))

    if not FLAG_SecondSpecKit then
        summary:SetText("Install FLAG to see your gear for this spec, what's missing and what it costs.")
        status:SetText("FLAG is free on CurseForge. It also keeps your second spec's gear from being sold.")
        return
    end
    local kit = FLAG_SecondSpecKit(SpecKey(plan))
    if not kit then
        summary:SetText("FLAG doesn't know this spec yet.")
        status:SetText("")
        return
    end
    for i, s in ipairs(kit.slots) do
        local r = rows[i]
        if not r then break end
        r.slot:SetText(s.group)
        if s.owned then
            r.haveLink = s.owned.link
            local _, l = ItemInfo(s.owned.link)
            local where = s.owned.where == "alt" and ("on " .. (s.owned.alt or "an alt")) or WHERE[s.owned.where] or ""
            r.have:SetText((l or s.owned.link) .. "  |cff8c94a3" .. where .. "|r")
        else
            r.have:SetText("|cff8c94a3-|r")
        end
        if s.buy then
            r.buyLink = s.buy.link
            local _, l = ItemInfo(s.buy.link)
            r.buy:SetText((l or s.buy.name or "?") .. "  " .. Money(s.buy.price))
        else
            r.buy:SetText(s.owned and "|cff4cd964ok|r" or "|cff8c94a3nothing on the AH|r")
        end
        r:Show()
    end
    -- what it costs to fill the empty slots, and to take every upgrade
    local fill, empty = 0, 0
    for _, s in ipairs(kit.slots) do
        if not s.owned then
            empty = empty + 1
            if s.buy and s.buy.price then fill = fill + s.buy.price end
        end
    end
    if empty > 0 then
        summary:SetText(format("Ready: %d of %d slots   -   fill the %d empty: %s   -   all upgrades: %s",
            kit.ready, kit.total, empty, Money(fill), Money(kit.cost)))
    else
        summary:SetText(format("Ready: every slot   -   all upgrades on your AH: %s", Money(kit.cost)))
    end
    local bits = {}
    if not kit.scanDone then bits[#bits + 1] = format("Checking your auction house: %d of %d items...", kit.checked or 0, kit.toCheck or 0) end
    if kit.loading then bits[#bits + 1] = "Some of your items are still loading." end
    bits[#bits + 1] = "FLAG keeps the pieces you own for this spec - they're never offered for sale."
    status:SetText(table.concat(bits, "  "))
end

-- refresh while open: the auction house check fills in
local tick = 0
win:SetScript("OnUpdate", function(_, dt)
    tick = tick + dt
    if tick > 1 then tick = 0; ns.KitRefresh() end
end)
win:SetScript("OnShow", function()
    UseForFlag(SecondPlan())
    ns.KitRefresh()
end)

function ns.OpenKit()
    if win:IsShown() then win:Hide() else win:Show() end
end
