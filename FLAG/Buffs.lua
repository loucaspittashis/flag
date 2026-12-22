-- =====================================================================
--  FLAG - Buffs.lua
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
-- also = group versions that count as having it (never suggested: reagents).
-- dur / alsoDur = how long the buff lasts (seconds; 0 = until cancelled):
-- where the game hides your buffs from addons (battlegrounds), FLAG counts
-- down from your last cast of it instead.
local CLASS_BUFFS = {
    MAGE    = { { any = { 1459 }, also = { 23028 }, dur = 1800, alsoDur = 3600 },   -- Arcane Intellect (or Arcane Brilliance)
                { any = { 6117, 7302, 168 }, dur = 1800 } },                         -- Mage / Ice / Frost Armor
    PRIEST  = { { any = { 1243 }, also = { 21562 }, dur = 1800, alsoDur = 3600 },   -- Power Word: Fortitude (or Prayer of Fortitude)
                { any = { 588 }, dur = 600 } },                                      -- Inner Fire
    DRUID   = { { any = { 1126 }, also = { 21849 }, dur = 1800, alsoDur = 3600 },   -- Mark of the Wild (or Gift of the Wild)
                { any = { 467 }, dur = 600 } },                                      -- Thorns
    WARLOCK = { { any = { 706, 687 }, dur = 1800 } },                               -- Demon Armor / Demon Skin
    PALADIN = { { any = { 19740, 19742, 20217, 1038, 19977, 20911,       -- any Blessing
                          25782, 25894, 25898, 25895, 25890, 25899 }, dur = 300 },  -- or Greater Blessing
                { any = { 465, 7294, 19746, 19876, 19888, 19891, 20218 }, dur = 0 } }, -- any Aura
    HUNTER  = { { any = { 13165, 13163, 20043, 13159, 5118, 13161 }, dur = 0,  -- any Aspect
                  travel = { 5118, 13159 } } },                      -- Cheetah/Pack: never suggested
    SHAMAN  = { { any = { 324 }, dur = 600 },                         -- Lightning Shield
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

-- Every buff on you by name (one pass over your auras): a second way to find
-- a buff when the look-up by name misses it (seen with group buffs such as
-- Gift of the Wild). Rebuilt for each check.
local auraScan, auraHidden, auraRefused
-- [reminder number] = when the buff runs out (GetTime, math.huge = no timer):
-- what FLAG last saw, or your own cast - for where buffs can't be read
local remembered = {}
local function ScanAuras()
    local map = {}
    auraHidden = false
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local count = 0
        for i = 1, 60 do
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then auraHidden, auraRefused = true, true; break end   -- the game refused to say (battlegrounds)
            if not a then break end
            count = count + 1
            if not ns.IsSecret(a) and a.name and not ns.IsSecret(a.name) then map[a.name] = a
            elseif not ns.IsSecret(a) and a.spellId and not ns.IsSecret(a.spellId) and SpellName(a.spellId) then
                map[SpellName(a.spellId)] = a          -- name hidden, but the spell (any rank) is known
            else auraHidden = true end      -- a buff the game won't name (battlegrounds, dungeons, fights)
        end
        -- no buffs at all read inside a battleground or dungeon: the game hides
        -- them there rather than you having none
        if count == 0 and IsInInstance then
            local inside, kind = IsInInstance()
            if inside and (kind == "pvp" or kind == "arena" or kind == "party" or kind == "raid") then auraRefused = true end
        end
    elseif UnitBuff then
        for i = 1, 60 do
            local name, _, _, _, _, expires = UnitBuff("player", i)
            if not name then break end
            map[name] = { name = name, expirationTime = expires }
        end
    end
    return map
end
ns.ScanPlayerAuras = ScanAuras

-- Remaining seconds of a buff on you (nil = you don't have it). By spell ID
-- first: in battlegrounds and dungeons the game can hide buff NAMES from
-- addons, so a look-up by name misses buffs you have. A buff the game hides
-- completely counts as there (math.huge): unknown is never "missing".
local function BuffLeft(name, id)
    local aura
    if id and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
        if ok and a then aura = a end
    end
    if not aura and C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
        if ok then aura = a end
    elseif AuraUtil and AuraUtil.FindAuraByName then
        local _, _, _, _, _, expires = AuraUtil.FindAuraByName(name, "player", "HELPFUL")
        if expires then aura = { expirationTime = expires } end
    end
    if not aura then
        auraScan = auraScan or ScanAuras()
        aura = auraScan[name]
        if not aura and (auraHidden or auraRefused) then return nil, true end   -- hidden: not known (second value)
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
    auraScan = nil                 -- read your buffs afresh for this check
    auraRefused = false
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
            local unknown = false
            for _, id in ipairs(b.any) do
                local name = SpellName(id)
                if name then
                    if Knows(id) then knownNames[#knownNames + 1] = name end
                    local t, unk = BuffLeft(name, id)
                    if unk then unknown = true end
                    if t and (not left or t > left) then active, left = name, t end
                end
            end
            -- a group version on you (e.g. Arcane Brilliance from another mage) counts too
            for _, id in ipairs(b.also or {}) do
                local name = SpellName(id)
                local t = name and BuffLeft(name, id)
                if t and t > EXPIRE_SOON and (not left or left <= EXPIRE_SOON) then
                    active, left = nil, t
                end
            end
            -- The game won't show your buffs here (battlegrounds): go by what
            -- FLAG saw last and your own casts since. Otherwise remember it.
            local blind = false
            if not left and (auraRefused or unknown) then
                blind = true
                local exp = remembered[i]
                left = exp and (exp - GetTime()) or nil
                active = nil
            elseif left then
                remembered[i] = left == math.huge and math.huge or (GetTime() + left)
            else
                remembered[i] = nil
            end
            if #knownNames > 0 then
                if left and left > EXPIRE_SOON then
                    if active then
                        -- remember which one you use (e.g. Aspect of the Hawk) for the click,
                        -- but not travel aspects
                        local travel = false
                        for _, id in ipairs(b.travel or {}) do if SpellName(id) == active then travel = true end end
                        if ns.db and not travel then ns.db.buffChoice = ns.db.buffChoice or {}; ns.db.buffChoice[i] = active end
                    end
                else
                    local pick = active or remember[i]
                    local ok = false
                    for _, n in ipairs(knownNames) do if n == pick then ok = true end end
                    if not ok then pick = knownNames[1] end
                    for _, id in ipairs(b.travel or {}) do
                        if SpellName(id) == pick and knownNames[1] ~= pick then pick = knownNames[1] end
                    end
                    local names = {}
                    for _, id in ipairs(b.any) do local n = SpellName(id); if n then names[n] = true end end
                    for _, id in ipairs(b.also or {}) do local n = SpellName(id); if n then names[n] = true end end
                    out[#out + 1] = { name = pick, icon = SpellIcon(pick), cast = pick, names = names,
                        why = blind and format("The game hides your buffs from addons here, so FLAG goes by your last %s: %s.", pick,
                                left and format("it ran out (or runs out in %d sec)", math.max(0, math.floor(left))) or "none since you died or came in without it")
                              or active and format("%s runs out in %d sec.", pick, math.max(0, math.floor(left)))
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
        GameTooltip:AddLine("Shift-drag to move. Turn off in FLAG > Settings.", 0.6, 0.6, 0.6)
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

-- In combat the secure buttons can't be shown, hidden or changed, but they
-- CAN be faded: an icon whose buff you got (cast or given to you mid-fight)
-- fades out at once, and the full update follows when combat ends.
local function FadeInCombat()
    local ok, res = pcall(ns.MissingBuffs)
    if not ok then return end
    local still = {}
    for _, m in ipairs(res) do still[m.name] = true end
    local any = false
    for _, b in ipairs(buttons) do
        if b:IsShown() and b.info then
            local on = still[b.info.name] and not b.castDone and true or false
            -- done ones stay faintly visible: secure buttons can't be hidden or
            -- made unclickable in combat, so nothing clickable is invisible
            b:SetAlpha(on and 1 or 0.3)
            any = true
        end
    end
    holder:SetAlpha(any and 0.5 or 0)
end

-- In combat the game hides buff data from addons, so a buff you HAVE can read
-- as missing. Never add icons while you're in combat (also the moment before
-- the combat lock starts, when UnitAffectingCombat is already true); only
-- fade ones that were already shown before the fight.
local function InFight()
    return InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player")) and true or false
end

local pending = false
local function Update()
    -- Secure buttons can't be changed in combat: fade what's done, finish after.
    if InFight() then pending = true; FadeInCombat(); return end
    pending = false
    -- out of the fight: fully visible again (a fade that landed just after the
    -- fight ended used to leave the row invisible until the next fight)
    holder:SetAlpha(1)
    -- battlegrounds: off (the game hides your buffs from addons there)
    local inside, kind = false, nil
    if IsInInstance then inside, kind = IsInInstance() end
    local enabled = ns.db and ns.db.buffReminder and not (inside and (kind == "pvp" or kind == "arena"))
    local dead = UnitIsDeadOrGhost("player") or UnitOnTaxi("player")
    local missing = {}
    if enabled and not dead then
        local ok, res = pcall(ns.MissingBuffs)
        if ok then missing = res else ns.ReportError("buff reminder", res) end
    end
    for i, b in ipairs(buttons) do
        local info = missing[i]
        b.info = info
        b.castDone = nil
        b:SetAlpha(1)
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

-- /flag buffs: what the reminder sees - each buff group and every buff on you
function ns.DebugBuffs()
    local _, class = UnitClass("player")
    ns.Print(format("Buff check for %s (in combat: %s):", tostring(class), InFight() and "yes - buff data may be hidden" or "no"))
    auraScan = nil
    for i, b in ipairs(CLASS_BUFFS[class] or {}) do
        local parts = {}
        for _, id in ipairs(b.any or b.know or {}) do
            local n = SpellName(id)
            local t = n and BuffLeft(n)
            parts[#parts + 1] = format("%s[%d]%s%s", n or "?", id, Knows(id) and " known" or "", t and format(" ON %ds", math.min(99999, math.floor(t))) or "")
        end
        for _, id in ipairs(b.also or {}) do
            local n = SpellName(id)
            local t = n and BuffLeft(n)
            parts[#parts + 1] = format("group: %s[%d]%s", n or "?", id, t and format(" ON %ds", math.min(99999, math.floor(t))) or "")
        end
        print(format("  %d. %s", i, table.concat(parts, ", ")))
    end
    local all = {}
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 60 do
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then all[#all + 1] = "(the game refused: " .. tostring(a) .. ")"; break end
            if not a then break end
            if ns.IsSecret(a) then all[#all + 1] = "(hidden)"
            elseif ns.IsSecret(a.name) then
                all[#all + 1] = format("(hidden name)[%s]", ns.IsSecret(a.spellId) and "hidden" or tostring(a.spellId))
            else all[#all + 1] = format("%s[%s]", tostring(a.name), tostring(a.spellId)) end
        end
    end
    local inside, kind = IsInInstance and IsInInstance()
    print("  Buffs on you: " .. (#all > 0 and table.concat(all, ", ") or "none read") .. format("  (instance: %s)", inside and tostring(kind) or "no"))
    local m = ns.MissingBuffs()
    local names = {}
    for _, x in ipairs(m) do names[#names + 1] = x.name end
    print("  Missing: " .. (#names > 0 and table.concat(names, ", ") or "nothing"))
end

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
ev:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
ev:RegisterEvent("PLAYER_DEAD")
-- In combat the game hides buff data from addons, so a buff you cast mid-fight
-- still read as missing. Your own casts are always seen: casting a buff of a
-- shown icon's group (Mark or Gift of the Wild, any Aspect...) fades that icon
-- at once; the full update follows after the fight.
local function OnOwnCast(spellID)
    local name = spellID and SpellName(spellID)
    if not name then return end
    -- remember it for where buffs can't be read (any rank: by name)
    local _, class = UnitClass("player")
    for i, b in ipairs(CLASS_BUFFS[class] or {}) do
        local function Hit(ids, dur)
            for _, id in ipairs(ids or {}) do
                if SpellName(id) == name and dur then
                    remembered[i] = dur == 0 and math.huge or (GetTime() + dur)
                    return true
                end
            end
        end
        if not Hit(b.any, b.dur) then Hit(b.also, b.alsoDur or b.dur) end
    end
    local any = false
    for _, b in ipairs(buttons) do
        if b:IsShown() and b.info then
            if b.info.names and b.info.names[name] then b.castDone = true; b:SetAlpha(0) end
            if not b.castDone then any = true end
        end
    end
    if InFight() then holder:SetAlpha(any and 0.35 or 0) else Request() end
end
ev:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if unit == "player" then OnOwnCast(spellID) end
        return
    end
    if event == "UNIT_AURA" or event == "UNIT_INVENTORY_CHANGED" then
        if unit ~= "player" then return end
    end
    if event == "PLAYER_DEAD" then wipe(remembered) end   -- dying takes your buffs
    if event == "PLAYER_REGEN_DISABLED" then
        holder:SetAlpha(0.35)          -- just fade in combat (alpha is always allowed)
        Request()                      -- a buff that lands during the fight fades its icon
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        holder:SetAlpha(1)
        -- buff data can stay hidden for a moment after the fight: look again shortly after
        C_Timer.After(1.5, Request)
        return
    end
    Request()
end)

-- Buffs with timers can run low without any event: look again every 15 s.
C_Timer.NewTicker(15, function() if not InFight() then Request() end end)

ns.On("READY", function()
    if ns.db.buffReminder == nil then ns.db.buffReminder = true end
    local pos = ns.db.buffPos
    if pos and not InCombatLockdown() then holder:ClearAllPoints(); holder:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end
    Request()
end)
ns.On("SETTINGS_CHANGED", Request)
