-- =====================================================================
--  MeleeRange.lua - melee range brackets (Settings > Display, off by default)
--
--  In combat only: two see-through brackets with IN / OUT written between
--  them - they close in when your target is in melee range and spread out
--  when it isn't. The color and word change at once; only the slide is
--  animated (and not at all with Effects: Off). /flag melee = move it.
--  Range comes from one of your own melee spells (Heroic Strike, Sinister
--  Strike, Raptor Strike...). If the game can't tell, no brackets.
-- =====================================================================
local ADDON, ns = ...

local WHITE = "Interface\\Buttons\\WHITE8X8"
local IN_X, OUT_X = 30, 58          -- bracket distance from the center
local H, THICK, TICK = 46, 2, 9     -- bracket height, line width, end length
local DEFAULT_POS = { "CENTER", "CENTER", 210, 150 }   -- up and right of your character
local COLOR_IN  = { 0.35, 1.00, 0.45, 0.50 }
local COLOR_OUT = { 1.00, 0.32, 0.25, 0.38 }

-- melee spells by class, first one you know answers (rank 1 ids, looked up by name)
local SPELLS = {
    WARRIOR     = { 78, 772, 1715 },        -- Heroic Strike, Rend, Hamstring
    ROGUE       = { 1752, 53 },             -- Sinister Strike, Backstab
    HUNTER      = { 2973, 2974 },           -- Raptor Strike, Wing Clip
    DRUID       = { 1082, 6807, 5221 },     -- Claw, Maul, Shred
    PALADIN     = { 35395 },                -- Crusader Strike
    SHAMAN      = { 17364, 73899 },         -- Stormstrike, Primal Strike
    DEATHKNIGHT = { 45462, 49998 },         -- Plague Strike, Death Strike
    MONK        = { 100780 },               -- Tiger Palm
    DEMONHUNTER = { 162794 },               -- Chaos Strike
}

local function On() return ns.db and ns.db.meleeRange == true end

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end

-- true = in range, false = out of range, nil = can't tell
local function InRange()
    local _, class = UnitClass("player")
    for _, id in ipairs(SPELLS[class] or {}) do
        local name = SpellName(id)
        if name and not ns.IsSecret(name) then
            local r
            if C_Spell and C_Spell.IsSpellInRange then
                r = C_Spell.IsSpellInRange(name, "target")
            elseif IsSpellInRange then
                r = IsSpellInRange(name, "target")
            end
            if r ~= nil and not ns.IsSecret(r) then
                return r == true or r == 1
            end
        end
    end
    return nil
end
ns._MeleeInRange = InRange   -- (tests)

-- ---------------------------------------------------------------------
--  The brackets
-- ---------------------------------------------------------------------
local f = CreateFrame("Frame", "FLAGMeleeRange", UIParent)
f:SetSize(OUT_X * 2 + 20, H + 10)
f:SetFrameStrata("MEDIUM")
f:SetMovable(true)
f:SetClampedToScreen(true)
f:EnableMouse(false)   -- clicks go through, except while moving it
f:Hide()

local function Restore()
    local p = (ns.db and type(ns.db.meleePos) == "table") and ns.db.meleePos or DEFAULT_POS
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end
Restore()

local parts = {}
local function Bracket(side)   -- side = -1 left "[", 1 right "]"
    local b = CreateFrame("Frame", nil, f)
    b:SetSize(TICK, H)
    local function Line()
        local t = b:CreateTexture(nil, "OVERLAY")
        t:SetTexture(WHITE)
        parts[#parts + 1] = t
        return t
    end
    local edge = side < 0 and "LEFT" or "RIGHT"
    local bar = Line()
    bar:SetPoint("TOP" .. edge); bar:SetPoint("BOTTOM" .. edge); bar:SetWidth(THICK)
    local top = Line()
    top:SetPoint("TOP" .. edge); top:SetSize(TICK, THICK)
    local bottom = Line()
    bottom:SetPoint("BOTTOM" .. edge); bottom:SetSize(TICK, THICK)
    return b
end
local left, right = Bracket(-1), Bracket(1)

local word = f:CreateFontString(nil, "OVERLAY")
word:SetFont(ns.Config and ns.Config.font or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
word:SetPoint("CENTER")

-- while moving: a see-through box and a hint
local moveBg = f:CreateTexture(nil, "BACKGROUND")
moveBg:SetTexture(WHITE)
moveBg:SetAllPoints()
moveBg:SetVertexColor(0, 0, 0, 0.45)
moveBg:Hide()
local moveHint = f:CreateFontString(nil, "OVERLAY")
moveHint:SetFont(ns.Config and ns.Config.font or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
moveHint:SetPoint("TOP", f, "BOTTOM", 0, -2)
moveHint:SetText("Drag to move - right-click or /flag melee to lock")
moveHint:Hide()

local x = OUT_X        -- where the brackets are now
local goal = OUT_X     -- where they're going
local function Place()
    left:ClearAllPoints();  left:SetPoint("RIGHT", f, "CENTER", -x, 0)
    right:ClearAllPoints(); right:SetPoint("LEFT", f, "CENTER", x, 0)
end
local function Paint(inRange)
    local c = inRange and COLOR_IN or COLOR_OUT
    for _, t in ipairs(parts) do t:SetVertexColor(c[1], c[2], c[3], c[4]) end
    word:SetText(inRange and "IN" or "OUT")
    word:SetTextColor(c[1], c[2], c[3], 0.85)
end
Place()

local inCombat = false
local moving = false
local function Wanted()
    return On() and inCombat and UnitExists("target") and UnitCanAttack("player", "target")
        and not UnitIsDeadOrGhost("target")
end

local acc = 0
f:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc >= 0.1 then
        acc = 0
        local r
        if moving then
            r = (GetTime and math.floor(GetTime()) % 2 == 0)   -- preview: shows both looks
        else
            r = InRange()
        end
        if r == nil then left:Hide(); right:Hide(); word:Hide() return end
        left:Show(); right:Show(); word:Show()
        Paint(r)   -- the answer shows at once
        goal = r and IN_X or OUT_X
    end
    if x ~= goal then
        local fx = ns.ThemeKit and ns.ThemeKit.Effects and ns.ThemeKit.Effects() or "subtle"
        if fx == "off" or math.abs(goal - x) < 0.5 then
            x = goal
        else
            x = x + (goal - x) * math.min(1, elapsed * 14)
        end
        Place()
    end
end)

local function Update()
    if moving or Wanted() then
        if not f:IsShown() then
            acc = 1   -- check right away
            local r = (not moving) and InRange()
            x = (r and IN_X) or OUT_X
            goal = x
            Place()
            f:Show()
        end
    else
        f:Hide()
    end
end
ns.MeleeRangeUpdate = Update   -- (tests)

-- /flag melee: unlock to drag it where you want, again to lock
local function SetMoving(on)
    moving = on and true or false
    f:EnableMouse(moving)
    moveBg:SetShown(moving)
    moveHint:SetShown(moving)
    if moving then f:RegisterForDrag("LeftButton") end
    f:Hide()   -- re-show fresh
    Update()
end
function ns.MeleeRangeMove()
    SetMoving(not moving)
    if ns.Print then
        ns.Print(moving and "Melee range: drag it where you want it. Right-click or /flag melee to lock."
            or "Melee range: locked. It shows in combat when Settings > Display > Melee range brackets is on.")
    end
end
f:SetScript("OnDragStart", function(self) if moving then self:StartMoving() end end)
f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, px, py = self:GetPoint()
    if ns.db then ns.db.meleePos = { point, relPoint, px, py } end
end)
f:SetScript("OnMouseUp", function(_, button)
    if moving and button == "RightButton" then ns.MeleeRangeMove() end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_TARGET_CHANGED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
if ev.RegisterUnitEvent then ev:RegisterUnitEvent("UNIT_HEALTH", "target") else ev:RegisterEvent("UNIT_HEALTH") end
ev:RegisterEvent("PLAYER_REGEN_DISABLED")   -- combat starts
ev:RegisterEvent("PLAYER_REGEN_ENABLED")    -- combat ends
ev:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_HEALTH" and unit ~= "target" then return end
    if event == "PLAYER_REGEN_DISABLED" then inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then inCombat = false
    elseif event == "PLAYER_ENTERING_WORLD" then
        inCombat = InCombatLockdown and InCombatLockdown() or false
        Restore()   -- saved spot (settings are loaded by now)
    end
    Update()
end)
if ns.On then ns.On("SETTINGS_CHANGED", Update) end
