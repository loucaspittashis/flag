-- =====================================================================
--  Bagwise - Buffs.lua
--  Missing-buff reminder for your class's own self-buffs.
--
--  A small row of icons shows each self-buff you know but don't have (or
--  that has under a minute left). Click an icon to cast it on yourself.
--
--  The icons are Blizzard "secure" buttons (the only allowed way for an
--  addon to cast on click). Secure buttons may not be changed during
--  combat, so the row only updates out of combat - that keeps the game's
--  "blocked action" popup away.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local format = string.format

local EXPIRE_SOON = 60          -- seconds: "about to run out" counts as missing
local ICON = 36
local MAX_ICONS = 4

-- Each entry is one reminder. "any" = any one of these spells counts
-- (e.g. any Aspect). Spell IDs are rank 1; the game gives us the name
-- in your client's language. weapon = a weapon enchant (poison/imbue).
local CLASS_BUFFS = {
    MAGE    = { { any = { 1459 } },                                  -- Arcane Intellect
                { any = { 6117, 7302, 168 } } },                     -- Mage / Ice / Frost Armor
    PRIEST  = { { any = { 1243 } },                                  -- Power Word: Fortitude
                { any = { 588 } } },                                 -- Inner Fire
    DRUID   = { { any = { 1126 } },                                  -- Mark of the Wild
                { any = { 467 } } },                                 -- Thorns
    WARLOCK = { { any = { 706, 687 } } },                            -- Demon Armor / Demon Skin
    PALADIN = { { any = { 19740, 19742, 20217, 1038, 19977, 20911,       -- any Blessing
                          25782, 25894, 25898, 25895, 25890, 25899 } },  -- or Greater Blessing
                { any = { 465, 7294, 19746, 19876, 19888, 19891, 20218 } } }, -- any Aura
    HUNTER  = { { any = { 13165, 13163, 20043, 13159, 5118, 13161 },  -- any Aspect
                  travel = { 5118, 13159 } } },                      -- Cheetah/Pack: never suggested
    SHAMAN  = { { any = { 324 } },                                   -- Lightning Shield
                { weapon = "main", know = { 8017, 8024, 8232, 8033 }, label = "Weapon imbue" } },
    ROGUE   = { { weapon = "both", know = { 2842 }, label = "Poisons" } },  -- needs the Poisons skill
}

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return (GetSpellInfo(id))
end

local function SpellIcon(name)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(name) end
    return select(3, GetSpellInfo(name))
end

-- Do you know this spell (any rank)? Looking a spell up by NAME only works
-- for spells in your spellbook, which is exactly the test we want.
local function Knows(id)
    local name = SpellName(id)
    if not name then return false end
    if C_Spell and C_Spell.GetSpellInfo then return C_Spell.GetSpellInfo(name) ~= nil end
    return GetSpellInfo(name) ~= nil
end

-- Remaining seconds of a buff on you (nil = you don't have it)
local function BuffLeft(name)
    local aura
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        aura = C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL")
    elseif AuraUtil and AuraUtil.FindAuraByName then
        local _, _, _, _, _, expires = AuraUtil.FindAuraByName(name, "player", "HELPFUL")
        if expires then aura = { expirationTime = expires } end
    end
    if not aura then return nil end
    if ns.IsSecret(aura) or ns.IsSecret(aura.expirationTime) then return math.huge end   -- hidden: assume it's fine
    if not aura.expirationTime or aura.expirationTime == 0 then return math.huge end   -- no timer (auras)
    return aura.expirationTime - GetTime()
end

local function HasWeaponInSlot(slot)
    local id = GetInventoryItemID("player", slot)
    if not id then return false end
    local classID = select(12, ns.GetItemInfo(id))
    return classID == 2   -- weapon
end

-- ---------------------------------------------------------------------
--  Which buffs are missing right now?
--  Returns a list of { name, icon, cast = spell name or nil, why }
-- ---------------------------------------------------------------------
function ns.MissingBuffs()
    local out = {}
    local _, class = UnitClass("player")
    local list = CLASS_BUFFS[class]
    if not list then return out end
    local remember = ns.db and ns.db.buffChoice or {}
    for i, b in ipairs(list) do
        if b.weapon then
            local known = false
            for _, id in ipairs(b.know) do if Knows(id) then known = true; break end end
            if known and GetWeaponEnchantInfo then
                local hasMain, mainMs, _, _, hasOff, offMs = GetWeaponEnchantInfo()
                local soon = EXPIRE_SOON * 1000
                local missing = HasWeaponInSlot(16) and (not hasMain or (mainMs or 0) < soon)
                if b.weapon == "both" and HasWeaponInSlot(17) and (not hasOff or (offMs or 0) < soon) then missing = true end
                if missing then
                    local icon = SpellIcon(SpellName(b.know[1]) or "") or 136242
                    out[#out + 1] = { name = b.label, icon = icon, why = "Your weapon has no " .. b.label:lower() .. " (or under 1 min left)." }
                end
            end
        else
            -- Is ANY buff of this group on you - also one you don't know yourself
            -- (e.g. another paladin's Blessing of Kings)? Then nothing is missing.
            local knownNames, active, left = {}, nil, nil
            for _, id in ipairs(b.any) do
                local name = SpellName(id)
                if name then
                    if Knows(id) then knownNames[#knownNames + 1] = name end
                    local t = BuffLeft(name)
                    if t and (not left or t > left) then active, left = name, t end
                end
            end
            if #knownNames > 0 then
                if active and left > EXPIRE_SOON then
                    -- remember which one you use (e.g. Aspect of the Hawk) for the click,
                    -- but not travel aspects
                    local travel = false
                    for _, id in ipairs(b.travel or {}) do if SpellName(id) == active then travel = true end end
                    if ns.db and not travel then ns.db.buffChoice = ns.db.buffChoice or {}; ns.db.buffChoice[i] = active end
                else
                    local pick = active or remember[i]
                    local ok = false
                    for _, n in ipairs(knownNames) do if n == pick then ok = true end end
                    if not ok then pick = knownNames[1] end
                    for _, id in ipairs(b.travel or {}) do
                        if SpellName(id) == pick and knownNames[1] ~= pick then pick = knownNames[1] end
                    end
                    out[#out + 1] = { name = pick, icon = SpellIcon(pick), cast = pick,
                        why = active and format("%s runs out in %d sec.", pick, math.max(0, math.floor(left)))
                              or (#knownNames > 1 and format("None of these is on you: %s.", table.concat(knownNames, ", "))
                              or (pick .. " is not on you.")) }
                end
            end
        end
    end
    return out
end

-- ---------------------------------------------------------------------
--  The icon row
-- ---------------------------------------------------------------------
local holder = CreateFrame("Frame", "ForeverGoldRouterBuffs", UIParent)
holder:SetSize(MAX_ICONS * (ICON + 6), ICON + 18)
holder:SetPoint("TOP", UIParent, "TOP", 0, -140)
holder:SetMovable(true)
holder:SetClampedToScreen(true)
holder:Hide()

local title = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("BOTTOM", holder, "TOP", 0, -2)
title:SetText("|cffffc840Missing buffs|r")

local buttons = {}
for i = 1, MAX_ICONS do
    local b = CreateFrame("Button", "ForeverGoldRouterBuff" .. i, holder, "SecureActionButtonTemplate")
    b:SetSize(ICON, ICON)
    b:SetPoint("LEFT", holder, "LEFT", (i - 1) * (ICON + 6), 0)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("shift-type1", "")   -- Shift is for moving the row, not casting
    b:RegisterForDrag("LeftButton")
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.glow = b:CreateTexture(nil, "OVERLAY")
    b.glow:SetPoint("TOPLEFT", -2, 2); b.glow:SetPoint("BOTTOMRIGHT", 2, -2)
    b.glow:SetColorTexture(1, 0.3, 0.2, 0.35)
    b.glow:SetDrawLayer("BACKGROUND")
    b:SetScript("OnEnter", function(self)
        if not self.info then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.info.name, 1, 0.82, 0.25)
        GameTooltip:AddLine(self.info.why, 0.9, 0.9, 0.9, true)
        GameTooltip:AddLine(self.info.cast and "Click to cast it on yourself." or "Apply it yourself (can't be clicked).", 0.5, 0.85, 0.5)
        GameTooltip:AddLine("Shift-drag to move. Turn off in Bagwise > Settings.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart", function() if IsShiftKeyDown() and not InCombatLockdown() then holder:StartMoving() end end)
    b:SetScript("OnDragStop", function()
        holder:StopMovingOrSizing()
        if ns.db then
            local p, _, rp, x, y = holder:GetPoint()
            ns.db.buffPos = { p, rp, x, y }
        end
    end)
    b:Hide()
    buttons[i] = b
end

local pending = false
local function Update()
    -- Secure buttons can't be changed in combat: try again when it ends.
    if InCombatLockdown() then pending = true; return end
    pending = false
    local enabled = ns.db and ns.db.buffReminder
    local dead = UnitIsDeadOrGhost("player") or UnitOnTaxi("player")
    local missing = {}
    if enabled and not dead then
        local ok, res = pcall(ns.MissingBuffs)
        if ok then missing = res else ns.ReportError("buff reminder", res) end
    end
    for i, b in ipairs(buttons) do
        local info = missing[i]
        b.info = info
        if info then
            b.tex:SetTexture(info.icon or 134400)
            b:SetAttribute("type", info.cast and "spell" or nil)
            b:SetAttribute("spell", info.cast)
            b:SetAttribute("unit", "player")
            b:Show()
        else
            b:SetAttribute("type", nil)
            b:Hide()
        end
    end
    if #missing > 0 then
        holder:SetWidth(math.min(#missing, MAX_ICONS) * (ICON + 6) - 6)
        holder:Show()
    else
        holder:Hide()
    end
end
ns.UpdateBuffReminder = Update

-- Checks are cheap, but auras change often: group bursts into one update.
local queued = false
local function Request()
    if queued then return end
    queued = true
    C_Timer.After(0.5, function() queued = false; Update() end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("UNIT_AURA")
ev:RegisterEvent("UNIT_INVENTORY_CHANGED")
ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("PLAYER_UNGHOST")
ev:RegisterEvent("PLAYER_ALIVE")
ev:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_AURA" or event == "UNIT_INVENTORY_CHANGED" then
        if unit ~= "player" then return end
    end
    if event == "PLAYER_REGEN_DISABLED" then
        holder:SetAlpha(0.35)          -- just fade in combat (alpha is always allowed)
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then holder:SetAlpha(1) end
    Request()
end)

-- Buffs with timers can run low without any event: look again every 15 s.
C_Timer.NewTicker(15, function() if not InCombatLockdown() then Request() end end)

ns.On("READY", function()
    if ns.db.buffReminder == nil then ns.db.buffReminder = true end
    local pos = ns.db.buffPos
    if pos and not InCombatLockdown() then holder:ClearAllPoints(); holder:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end
    Request()
end)
ns.On("SETTINGS_CHANGED", Request)
