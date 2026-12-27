-- =====================================================================
--  FLAG Healing Party Raid Frames - healer bars made for battlegrounds.
--  * The game's own secure group frames (SecureGroupHeaderTemplate):
--    players join and leave in combat without breaking anything.
--  * Hover a bar and press your heal keys (mouseover); left-click
--    targets, right-click opens the player's menu. Click-casting is an
--    option (off by default): /fh clicks.
--  * Near enough to heal = bright with a glowing frame; too far = dark,
--    grey and "40+ yd" (or the exact yards where the game tells us).
--  * Health as a number, %, or what's missing. Buffs and debuffs: pick
--    which to show. Size per group: party, 10, 15, 40 - each adjustable.
--  In battlegrounds the game hides some numbers from addons ("secret"
--  values). They go straight to the game's bars, text and alpha, which
--  accept them; FLAG Healing Party Raid Frames never does maths on them.
-- =====================================================================
local ADDON, ns = ...
local K = ns.ThemeKit   -- FLAG's themes (Forsaken, Classic, Ironforged, Clean), shared with FLAG
local FH = {}
_G.FLAGHeal = FH

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = STANDARD_TEXT_FONT
local GOLD = "|cffffc840"
local format, floor, max, min = string.format, math.floor, math.max, math.min

local function IsSecret(v) return issecretvalue ~= nil and v ~= nil and issecretvalue(v) or false end
local function Say(msg) print(GOLD .. "FLAG Healing Party Raid Frames|r: " .. msg) end

-- ---------------------------------------------------------------------
--  Settings (FLAGHealDB)
-- ---------------------------------------------------------------------
local SIZES = {   -- one layout per group size; each can be changed in /fh
    { key = "party", max = 5,  label = "Party",  long = "Party (5)",                w = 150, h = 46, perCol = 5, cols = 1 },
    { key = "10",    max = 10, label = "10",     long = "10 players - Warsong Gulch", w = 128, h = 42, perCol = 5, cols = 2 },
    { key = "15",    max = 15, label = "15",     long = "15 players - Arathi Basin",  w = 112, h = 38, perCol = 5, cols = 3 },
    { key = "40",    max = 40, label = "40",     long = "40 players - Alterac Valley", w = 84, h = 30, perCol = 5, cols = 8 },
}
local DEFAULTS = {
    locked = false, scale = 1,
    hpText = "pct",          -- none / pct / num / missing
    farAlpha = 0.25,         -- how much far players fade
    rangeText = true,        -- "40+ yd" on players too far to heal
    incoming = "all",        -- incoming heals: all (yours bright, others darker) / mine / off
    debuffBarBorder = false, -- a red frame around the whole bar too (off: only the icon is framed)
    debuffIcons = true,      -- debuffs: their icons and the red border (false = just the border)
    barStyle = "class",      -- class: bar in class colour / dark: dark bar, missing health in class colour
    texture = "smooth",      -- flat / smooth / glossy
    smooth = true,           -- bars glide to a new value
    lowHealth = 0,           -- red pulse under this % (0 = off)
    raidMarks = true,        -- skull, star... on the bars
    gap = 3,                 -- space between bars
    groupTitles = true,      -- "Group 1" above each raid group
    classIcons = true,       -- a small class icon before the name
    roleIcons = true,        -- tank / healer / damage icon at the top right
    shields = true,          -- absorbs (Power Word: Shield...) as a striped strip
    themeFrame = true,       -- (old setting, kept for older saves)
    themeOn = "both",        -- where the theme shows: both / bars / options (the /fh window)
    power = "all",           -- mana/energy/rage strip: all / mana (healers and casters) / off
    powerH = 5,
    buffs = "hots",          -- hots (your heals over time) / mine (all yours) / all / none
    debuffs = "dispel",      -- dispel / all / none
    maxBuffs = 5, maxDebuffs = 2, iconSize = 18, debuffSize = 20,
    hideBlizzard = false,    -- hide the game's own party and raid frames while the bars are on
    rangeWhisper = false,    -- whisper a group member who runs out of your healing range mid-fight
    clickCast = false,       -- optional click-casting (off: hover + your keys, left-click targets, right-click menu)
}
local function DB()
    FLAGHealDB = FLAGHealDB or {}
    local d = FLAGHealDB
    -- the bars are off until a player turns them on (/fh). Anyone who already
    -- used FLAG Healing Party Raid Frames (settings saved before this) keeps them on.
    if d.enabled == nil then d.enabled = (d.v ~= nil) end
    for k, v in pairs(DEFAULTS) do if d[k] == nil then d[k] = v end end
    if (d.v or 0) < 2 then d.v = 2; d.iconSize = max(d.iconSize, 18); d.maxBuffs = max(d.maxBuffs, 5) end   -- bigger icons
    if (d.v or 0) < 3 then d.v = 3; d.debuffIcons = true end   -- debuff icons back on
    if (d.v or 0) < 4 then d.v = 4; d.debuffBarBorder = false end   -- red on the icon, not the bar
    if (d.v or 0) < 5 then d.v = 5; if d.buffs == "mine" then d.buffs = "hots" end end   -- HoTs only
    if (d.v or 0) < 6 then d.v = 6; d.power = "all" end   -- energy and rage strips too
    if (d.v or 0) < 7 then d.v = 7; if d.themeFrame == false then d.themeOn = "options" end end
    d.sizes = d.sizes or {}
    if type(d.clicks) ~= "table" then d.clicks = {} end   -- click-casting: slot ("shift-1") -> spell
    -- buffs never shown on the bars (by name): /fh hide <name>, /fh unhide <name>
    if not d.hiddenBuffs then d.hiddenBuffs = { ["poised"] = true } end
    for _, s in ipairs(SIZES) do
        local o = d.sizes[s.key] or {}
        o.w, o.h, o.cols = o.w or s.w, o.h or s.h, o.cols or s.cols
        o.growth = o.growth or "down"   -- down: a group is a column; right: a group is a row
        d.sizes[s.key] = o
    end
    return d
end
-- a buff you chose never to see on the bars (/fh hide)
local function Hidden(name)
    return type(name) == "string" and not IsSecret(name) and DB().hiddenBuffs[name:lower()] or false
end

local function SizeFor(n)
    for _, s in ipairs(SIZES) do if n <= s.max then return s end end
    return SIZES[#SIZES]
end
local function LayoutOf(s)
    local o = DB().sizes[s.key]
    return { w = o.w, h = o.h, cols = o.cols, perCol = s.perCol, label = s.long, key = s.key, growth = o.growth }
end

-- ---------------------------------------------------------------------
--  The holder: drag the handle (when unlocked) to move all bars
-- ---------------------------------------------------------------------
local holder = CreateFrame("Frame", "FLAGHealHolder", UIParent)
-- the theme's frame goes around this: sized to the bars on screen
local block = CreateFrame("Frame", "FLAGHealBlock", holder)
block:SetFrameLevel(1)
block:Hide()
holder:SetSize(170, 18)
holder:SetMovable(true)
holder:SetClampedToScreen(true)
local handle = CreateFrame("Button", nil, holder)
handle:SetAllPoints()
handle.bg = handle:CreateTexture(nil, "BACKGROUND")
handle.bg:SetAllPoints(); handle.bg:SetColorTexture(0.08, 0.08, 0.1, 0.85)
handle.text = handle:CreateFontString(nil, "OVERLAY")
handle.text:SetFont(FONT, 11, "OUTLINE"); handle.text:SetPoint("CENTER")
handle.text:SetText(GOLD .. "FLAG|r Heal  -  drag  |  click: options")
handle:RegisterForDrag("LeftButton")
handle:SetScript("OnDragStart", function() if not InCombatLockdown() then holder:StartMoving() end end)
-- each group size has its own place on screen (Warsong here, Alterac there)
local function ShownKey()
    if FH.testShown and FH.testSize then return SizeFor(FH.testSize).key end
    return FH.layout and FH.layout.key or "party"
end
function FH.PlaceHolder(key)
    if InCombatLockdown() then return end
    local d = DB()
    local pos = (d.sizes[key] and d.sizes[key].pos) or d.pos
    holder:ClearAllPoints()
    if pos then holder:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else holder:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 30, -220) end
end
handle:SetScript("OnDragStop", function()
    holder:StopMovingOrSizing()
    local p, _, rp, x, y = holder:GetPoint()
    local d = DB()
    d.sizes[ShownKey()].pos = { p, rp, x, y }   -- saved for the size you're looking at
    d.pos = d.pos or { p, rp, x, y }             -- first place for sizes not placed yet
end)
handle:SetScript("OnClick", function() FH.ToggleOptions() end)

-- ---------------------------------------------------------------------
--  The secure group headers (the game makes and fills the buttons):
--  one per raid group, each its own column like the game's raid frames,
--  and one for a party (not in a raid).
-- ---------------------------------------------------------------------
-- Optional click-casting (off by default): each click slot is a modifier
-- (none, Shift, Ctrl, Alt) and a mouse button (left, right, middle). A slot
-- without a spell keeps what it always did: left targets, right opens the
-- menu, middle does nothing.
local CLICK_MODS = { { p = "", label = "Click" }, { p = "shift-", label = "Shift" }, { p = "ctrl-", label = "Ctrl" }, { p = "alt-", label = "Alt" } }
local CLICK_BTNS = { { n = 1, label = "Left", def = "target" }, { n = 2, label = "Right", def = "togglemenu" }, { n = 3, label = "Middle" } }
-- the header keeps the current bindings as "fhc-..." attributes, so bars the
-- game makes in combat (players joining a battleground) get them too
local INIT_CLICKS = {}
for _, m in ipairs(CLICK_MODS) do
    for _, c in ipairs(CLICK_BTNS) do
        for _, kind in ipairs({ "type", "spell" }) do
            local key = m.p .. kind .. c.n
            INIT_CLICKS[#INIT_CLICKS + 1] = format('    self:SetAttribute("%s", h:GetAttribute("fhc-%s"))', key, key)
        end
    end
end
local INIT = [[
    local h = self:GetParent()
    self:SetWidth(h:GetAttribute("fhW"))
    self:SetHeight(h:GetAttribute("fhH"))
    self:SetAttribute("*type1", "target")
    self:SetAttribute("*type2", "togglemenu")
]] .. table.concat(INIT_CLICKS, "\n") .. "\n"
local function NewHeader(name, raidGroup)
    local h = CreateFrame("Frame", name, holder, "SecureGroupHeaderTemplate")
    h:SetAttribute("template", "SecureUnitButtonTemplate")
    if raidGroup then
        h:SetAttribute("showRaid", true)
        h:SetAttribute("showParty", false)
        h:SetAttribute("groupFilter", tostring(raidGroup))
    else
        h:SetAttribute("showRaid", false)
        h:SetAttribute("showParty", true)
        h:SetAttribute("showPlayer", true)
    end
    h:SetAttribute("showSolo", false)
    h:SetAttribute("point", "TOP")
    h:SetAttribute("yOffset", -3)
    h:SetAttribute("unitsPerColumn", 5)
    h:SetAttribute("maxColumns", 1)
    h:SetAttribute("fhW", 150)
    h:SetAttribute("fhH", 46)
    for _, m in ipairs(CLICK_MODS) do   -- no click-casting until the saved settings say so
        for _, c in ipairs(CLICK_BTNS) do h:SetAttribute("fhc-" .. m.p .. "type" .. c.n, c.def) end
    end
    h:SetAttribute("initialConfigFunction", INIT)
    return h
end
local headers = { NewHeader("FLAGHealParty") }
for g = 1, 8 do
    local h = NewHeader("FLAGHealGroup" .. g, g)
    h.title = h:CreateFontString(nil, "OVERLAY")
    h.title:SetFont(FONT, 10, "OUTLINE")
    h.title:SetTextColor(1, 0.82, 0.3)
    h.title:SetPoint("BOTTOMLEFT", h, "TOPLEFT", 2, 2)
    h.title:SetText("Group " .. g)
    headers[#headers + 1] = h
end
headers[1]:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -3)
-- raid group g goes in column (g-1) % perRow, row floor((g-1) / perRow)
local function PlaceGroups(l)
    for g = 1, 8 do
        local h = headers[g + 1]
        local x, y = FH.GroupSpot(g, l)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", x, -3 - FH.TitleH(l) + y)
    end
end
-- where group g starts. Down: groups side by side ("groups per line"),
-- then a new line below. Right: groups under each other, then a new column.
local function Gap() return DB().gap end
local function TitleH(l) return (DB().groupTitles and l.key ~= "party") and 14 or 0 end
FH.TitleH = TitleH
function FH.GroupSpot(g, l)
    local per, G, T = max(1, l.cols), Gap(), TitleH(l)
    if l.growth == "right" then
        local row, col = (g - 1) % per, floor((g - 1) / per)
        return col * (5 * (l.w + G) + 8), -row * (l.h + 6 + T)
    end
    local col, row = (g - 1) % per, floor((g - 1) / per)
    return col * (l.w + G), -row * (5 * (l.h + G) + 8 + T)
end
-- where player k (0-4) of a group sits inside it
function FH.SlotSpot(k, l)
    local G = Gap()
    if l.growth == "right" then return k * (l.w + G), 0 end
    return 0, -k * (l.h + G)
end
-- the game shows/hides them itself (works in combat): party bars only in a
-- party, group columns only in a raid - never both (they'd overlap)
local ShowHeadersRaw
local function ShowHeaders(on) ShowHeadersRaw(on and FLAGHealDB and FLAGHealDB.enabled) end
ShowHeadersRaw = function(on)
    for i, h in ipairs(headers) do
        if on then
            RegisterAttributeDriver(h, "state-visibility", i == 1 and "[group:raid] hide; [group:party] show; hide" or "[group:raid] show; hide")
        else
            UnregisterAttributeDriver(h, "state-visibility")
            h:Hide()
        end
    end
end

-- ---------------------------------------------------------------------
--  Optional click-casting (setting: clickCast, off by default).
--  Saved per slot in FLAGHealDB.clicks["shift-1"] = { name, rank, id }:
--  rank 0 = always the highest rank you know (cast by name), a number =
--  that rank (cast by its spell ID). The game blocks changing secure
--  buttons in combat, so changes made then wait for PLAYER_REGEN_ENABLED.
-- ---------------------------------------------------------------------
local function ClickOf(p, c)
    local d = FLAGHealDB
    local e = d and d.clickCast and d.clicks and d.clicks[p .. c.n]
    if type(e) == "table" and type(e.name) == "string" and e.name ~= "" then
        if e.rank and e.rank > 0 and e.id then return "spell", e.id end
        return "spell", e.name
    end
    return c.def, nil
end
local function ApplyClicksTo(b)
    if InCombatLockdown() or not (b and b.SetAttribute and b.GetAttribute) then return end
    if b.RegisterForClicks then b:RegisterForClicks("AnyUp") end   -- (bars made in combat missed this)
    for _, m in ipairs(CLICK_MODS) do
        for _, c in ipairs(CLICK_BTNS) do
            local t, s = ClickOf(m.p, c)
            b:SetAttribute(m.p .. "type" .. c.n, t)
            b:SetAttribute(m.p .. "spell" .. c.n, s)
        end
    end
end
-- true = done now; false = waits for the end of combat
function FH.ApplyClicks()
    if InCombatLockdown() then
        FH.clicksAfterCombat = true
        if FH.RefreshClickPanel then FH.RefreshClickPanel() end
        return false
    end
    FH.clicksAfterCombat = false
    for _, h in ipairs(headers) do
        h:SetAttribute("_ignore", true)   -- (the header would re-lay its bars on every attribute)
        for _, m in ipairs(CLICK_MODS) do
            for _, c in ipairs(CLICK_BTNS) do
                local t, s = ClickOf(m.p, c)
                h:SetAttribute("fhc-" .. m.p .. "type" .. c.n, t)
                h:SetAttribute("fhc-" .. m.p .. "spell" .. c.n, s)
            end
        end
        h:SetAttribute("_ignore", nil)
        local i = 1
        while true do
            local b = h:GetAttribute("child" .. i)
            if not b then break end
            ApplyClicksTo(b)
            i = i + 1
        end
    end
    if FH.RefreshClickPanel then FH.RefreshClickPanel() end
    return true
end

local buttons = {}      -- frame -> its art
local byUnit = {}       -- unit -> button
FH.layout = LayoutOf(SIZES[1])

local function ClassColor(unit)
    local ok, _, class = pcall(UnitClass, unit)
    if not ok or IsSecret(class) then return 0.4, 0.75, 0.4 end
    local c = class and (RAID_CLASS_COLORS or {})[class]
    if c then return c.r, c.g, c.b end
    return 0.4, 0.75, 0.4
end

-- ---------------------------------------------------------------------
--  Dressing a button. The look lives on a plain child frame ("art"),
--  so fading it never touches the secure button itself.
-- ---------------------------------------------------------------------
local function Edges(parent, layer, r, g, b, a, size)
    local e = {}
    for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT", "h" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "h" }, { "TOPLEFT", "BOTTOMLEFT", "v" }, { "TOPRIGHT", "BOTTOMRIGHT", "v" } }) do
        local t = parent:CreateTexture(nil, layer)
        t:SetColorTexture(r, g, b, a)
        t:SetPoint(pts[1]); t:SetPoint(pts[2])
        if pts[3] == "h" then t:SetHeight(size) else t:SetWidth(size) end
        e[i] = t
    end
    function e:SetShown(on) for _, t in ipairs(self) do t:SetShown(on) end end
    function e:SetAlpha(v) for _, t in ipairs(self) do t:SetAlpha(v) end end
    function e:FromBoolean(v, yes, no) for _, t in ipairs(self) do if t.SetAlphaFromBoolean then t:SetAlphaFromBoolean(v, yes, no) end end end
    return e
end

local function NewIcon(parent)
    local f = CreateFrame("Frame", nil, parent)
    -- a soft dark shadow and a black frame: the icon stands clear of the bar's colour
    f.shadow = f:CreateTexture(nil, "BACKGROUND")
    f.shadow:SetPoint("TOPLEFT", -3, 3); f.shadow:SetPoint("BOTTOMRIGHT", 3, -3)
    f.shadow:SetColorTexture(0, 0, 0, 0.45)
    f.border = f:CreateTexture(nil, "BORDER")
    f.border:SetPoint("TOPLEFT", -1, 1); f.border:SetPoint("BOTTOMRIGHT", 1, -1)
    f.border:SetColorTexture(0, 0, 0, 1)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints(); f.icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
    f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.cd:SetAllPoints(); f.cd:SetReverse(true); f.cd:SetDrawEdge(false)
    if f.cd.SetHideCountdownNumbers then f.cd:SetHideCountdownNumbers(true) end
    -- a light swipe: the icon stays readable
    if f.cd.SetSwipeColor then f.cd:SetSwipeColor(0, 0, 0, 0.3) end
    -- seconds left, drawn ABOVE the swipe
    f.textFrame = CreateFrame("Frame", nil, f)
    f.textFrame:SetAllPoints()
    f.textFrame:SetFrameLevel(f.cd:GetFrameLevel() + 2)
    f.time = f.textFrame:CreateFontString(nil, "OVERLAY")
    f.time:SetFont(FONT, 12, "OUTLINE")
    f.time:SetPoint("CENTER", 1, 0)
    f.time:SetTextColor(1, 1, 1)
    f.time:SetShadowColor(0, 0, 0, 1); f.time:SetShadowOffset(1, -1)
    -- counts down by itself: f.exp = when it ends (nil = no timer)
    f.tick = 0
    f:SetScript("OnUpdate", function(self, el)
        self.tick = self.tick + el
        if self.tick < 0.2 then return end
        self.tick = 0
        local exp = self.exp
        if not exp then self.time:SetText(""); return end
        local left = exp - GetTime()
        if left <= 0 then self.time:SetText("")
        elseif left >= 60 then self.time:SetFormattedText("%dm", left / 60)
        else self.time:SetFormattedText("%d", left) end
    end)
    f:Hide()
    return f
end

local TEXTURES = {
    flat = WHITE,
    smooth = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
    glossy = "Interface\\TargetingFrame\\UI-StatusBar",
}
-- a bar's new value: gliding there (when the game supports it and it's on)
local function SetBar(bar, v)
    if DB().smooth and Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut then
        if pcall(bar.SetValue, bar, v, Enum.StatusBarInterpolation.ExponentialEaseOut) then return end
    end
    bar:SetValue(v)
end
FH.SetBar = SetBar
-- class colour on the bar, or (dark mode) a dark bar with the missing part coloured
local function ColorBar(a, r, g, b)
    if DB().barStyle == "health" then
        a.hpbg:SetColorTexture(0.13, 0.13, 0.15, 1)
        return
    end
    if DB().barStyle == "dark" then
        a.hp:SetStatusBarColor(0.16, 0.16, 0.18)
        a.hpbg:SetColorTexture(r * 0.75, g * 0.75, b * 0.75, 1)
    else
        a.hp:SetStatusBarColor(r * 0.9, g * 0.9, b * 0.9)
        a.hpbg:SetColorTexture(0.13, 0.13, 0.15, 1)
    end
end
FH.ColorBar = ColorBar
-- the low-health pulse: the game's curve says 1 under the % and 0 above
local lowCurve, lowAt
local function LowCurve()
    local pct = DB().lowHealth / 100
    if lowCurve and lowAt == pct then return lowCurve end
    if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType) then return nil end
    lowCurve = C_CurveUtil.CreateCurve()
    lowCurve:SetType(Enum.LuaCurveType.Linear)
    lowCurve:AddPoint(0, 1); lowCurve:AddPoint(pct, 1); lowCurve:AddPoint(math.min(1, pct + 0.001), 0); lowCurve:AddPoint(1, 0)
    lowAt = pct
    return lowCurve
end

-- green -> yellow -> red by health (the "By health" bar style)
local colorCurve
local function HealthColorCurve()
    if colorCurve or not (C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor) then return colorCurve end
    colorCurve = C_CurveUtil.CreateColorCurve()
    colorCurve:SetType(Enum.LuaCurveType.Linear)
    colorCurve:AddPoint(0, CreateColor(0.9, 0.15, 0.1, 1))
    colorCurve:AddPoint(0.5, CreateColor(0.95, 0.8, 0.1, 1))
    colorCurve:AddPoint(1, CreateColor(0.2, 0.8, 0.3, 1))
    return colorCurve
end
local function HealthColorAt(frac)   -- the same colours, for numbers we can read (preview)
    if frac < 0.5 then local t = frac / 0.5; return 0.9 + 0.05 * t, 0.15 + 0.65 * t, 0.1 end
    local t = (frac - 0.5) / 0.5; return 0.95 - 0.75 * t, 0.8, 0.1 + 0.2 * t
end
FH.HealthColorAt = HealthColorAt

local function Dress(b)
    if buttons[b] then return buttons[b] end
    local a = CreateFrame("Frame", nil, b)
    a:SetAllPoints()
    a:EnableMouse(false)
    a.bg = a:CreateTexture(nil, "BACKGROUND")
    a.bg:SetAllPoints(); a.bg:SetColorTexture(0.03, 0.03, 0.05, 0.95)
    a.hp = CreateFrame("StatusBar", nil, a)
    a.hp:SetPoint("TOPLEFT", 2, -2); a.hp:SetPoint("BOTTOMRIGHT", -2, 2)
    -- mana / energy / rage under the health
    a.pw = CreateFrame("StatusBar", nil, a)
    a.pw:SetPoint("BOTTOMLEFT", 2, 2); a.pw:SetPoint("BOTTOMRIGHT", -2, 2)
    a.pw:SetHeight(5)
    a.pw:SetStatusBarTexture(WHITE)
    a.pw:SetMinMaxValues(0, 1); a.pw:SetValue(1)
    a.pw.bg = a.pw:CreateTexture(nil, "BACKGROUND")
    a.pw.bg:SetAllPoints(); a.pw.bg:SetColorTexture(0.06, 0.06, 0.08, 1)
    a.pw:Hide()
    a.hp:SetStatusBarTexture(WHITE)
    a.hp:SetMinMaxValues(0, 1); a.hp:SetValue(1)
    -- incoming heals: two bars that start where the health ends (the game
    -- moves the health's edge, so no maths on hidden numbers). Others' heals
    -- darker green underneath, yours bright green on top.
    if a.hp.SetClipsChildren then a.hp:SetClipsChildren(true) end
    local fill = a.hp:GetStatusBarTexture()
    local function HealBar(r, g, bl, al, level)
        local hb = CreateFrame("StatusBar", nil, a.hp)
        hb:SetStatusBarTexture(WHITE)
        hb:SetStatusBarColor(r, g, bl, al)
        hb:SetPoint("TOPLEFT", fill, "TOPRIGHT")
        hb:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
        hb:SetWidth(100)
        hb:SetMinMaxValues(0, 1); hb:SetValue(0)
        hb:SetFrameLevel(a.hp:GetFrameLevel() + level)
        return hb
    end
    a.healAll = HealBar(0.15, 0.55, 0.2, 0.85, 1)
    a.healMine = HealBar(0.4, 1, 0.45, 0.95, 2)
    -- shields (absorbs): white stripes from where the health ends
    a.absorb = HealBar(1, 1, 1, 0.85, 3)
    a.absorb:GetStatusBarTexture():SetTexture("Interface\\RaidFrame\\Shield-Fill")
    a.hp:HookScript("OnSizeChanged", function(_, w) if w and w > 0 then a.healAll:SetWidth(w); a.healMine:SetWidth(w) end end)
    a.hpbg = a.hp:CreateTexture(nil, "BACKGROUND")
    a.hpbg:SetAllPoints(); a.hpbg:SetColorTexture(0.13, 0.13, 0.15, 1)
    -- a soft top-to-bottom shade over the bar: depth instead of flat colour
    a.shade = a.hp:CreateTexture(nil, "ARTWORK", nil, 1)
    a.shade:SetAllPoints(); a.shade:SetTexture(WHITE)
    if a.shade.SetGradient and CreateColor then
        pcall(a.shade.SetGradient, a.shade, "VERTICAL", CreateColor(0, 0, 0, 0.28), CreateColor(1, 1, 1, 0.06))
    else a.shade:SetColorTexture(0, 0, 0, 0.1) end
    -- low health: red frame + tint, pulsing (alpha set from the health curve)
    a.low = CreateFrame("Frame", nil, a)
    a.low:SetAllPoints(); a.low:SetFrameLevel(a:GetFrameLevel() + 8)
    a.low.pulse = CreateFrame("Frame", nil, a.low); a.low.pulse:SetAllPoints()
    Edges(a.low.pulse, "OVERLAY", 1, 0.1, 0.1, 1, 2)
    local tint = a.low.pulse:CreateTexture(nil, "ARTWORK"); tint:SetAllPoints(); tint:SetColorTexture(1, 0, 0, 0.18)
    local pg = a.low.pulse:CreateAnimationGroup(); pg:SetLooping("BOUNCE")
    local pa = pg:CreateAnimation("Alpha"); pa:SetFromAlpha(1); pa:SetToAlpha(0.25); pa:SetDuration(0.45)
    pg:Play()
    a.low:SetAlpha(0)
    -- raid mark (skull, star...)
    a.mark = a.hp:CreateTexture(nil, "OVERLAY", nil, 4)
    a.mark:SetSize(16, 16); a.mark:SetPoint("TOP", a.hp, "TOP", 0, 1)
    a.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    a.mark:Hide()
    a.shine = a.hp:CreateTexture(nil, "ARTWORK", nil, 2)
    a.shine:SetPoint("TOPLEFT"); a.shine:SetPoint("TOPRIGHT"); a.shine:SetHeight(1)
    a.shine:SetColorTexture(1, 1, 1, 0.2)
    -- far: a dark grey veil over the bar
    a.veil = a.hp:CreateTexture(nil, "ARTWORK", nil, 3)
    a.veil:SetAllPoints(); a.veil:SetColorTexture(0.08, 0.08, 0.09, 0.75)
    a.veil:SetAlpha(0)
    -- texts on their own frame, above the veil
    a.texts = CreateFrame("Frame", nil, a)
    a.texts:SetAllPoints(); a.texts:SetFrameLevel(a.hp:GetFrameLevel() + 3)
    a.name = a.texts:CreateFontString(nil, "OVERLAY")
    a.name:SetFontObject(GameFontHighlightSmallOutline or GameFontHighlightSmall)   -- every alphabet (Korean, Chinese, Russian...)
    a.name:SetPoint("TOPLEFT", 5, -4); a.name:SetPoint("RIGHT", -5, 0)
    a.cls = a.texts:CreateTexture(nil, "OVERLAY")
    a.cls:SetSize(12, 12); a.cls:SetPoint("TOPLEFT", 4, -4)
    a.cls:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
    a.cls:Hide()
    a.role = a.texts:CreateTexture(nil, "OVERLAY")
    a.role:SetSize(12, 12); a.role:SetPoint("TOPRIGHT", -4, -4)
    a.role:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
    a.role:Hide()
    a.res = a.texts:CreateTexture(nil, "OVERLAY")
    a.res:SetSize(22, 22); a.res:SetPoint("CENTER", 0, 8)
    a.res:SetTexture("Interface\\RaidFrame\\Raid-Icon-Rez")
    a.res:Hide()
    a.name:SetJustifyH("LEFT"); a.name:SetWordWrap(false)
    a.value = a.texts:CreateFontString(nil, "OVERLAY")
    a.value:SetFont(FONT, 12, "OUTLINE")
    a.value:SetPoint("CENTER", 0, -3)   -- in the middle, like the game's raid frames
    a.value:SetTextColor(1, 1, 1)
    a.status = a.texts:CreateFontString(nil, "OVERLAY")
    a.status:SetFont(FONT, 10, "OUTLINE")
    a.status:SetPoint("CENTER", 0, -3)
    a.status:SetTextColor(0.75, 0.75, 0.75)
    -- far: "40+ yd" in the middle
    a.range = a.texts:CreateFontString(nil, "OVERLAY")
    a.range:SetFont(FONT, 12, "OUTLINE")
    a.range:SetPoint("CENTER", 0, -3)   -- in place of the health number (you can't heal them anyway)
    a.range:SetTextColor(1, 0.45, 0.35)
    a.range:SetAlpha(0)
    -- near: a bright green-white glow frame; target: gold; dispel: purple
    a.near = Edges(a, "OVERLAY", 0.55, 1, 0.55, 1, 2)
    a.losFrame = CreateFrame("Frame", nil, b)
    a.losFrame:SetAllPoints(); a.losFrame:SetFrameLevel(a:GetFrameLevel() + 11)
    Edges(a.losFrame, "OVERLAY", 1, 0.55, 0.1, 1, 2)
    -- a dark band behind the words so they read on any bar colour; the words
    -- wrap to two lines on narrow bars ("LINE OF / SIGHT") instead of running over
    a.losBand = a.losFrame:CreateTexture(nil, "ARTWORK")
    a.losBand:SetPoint("LEFT", 2, -2); a.losBand:SetPoint("RIGHT", -2, -2)
    a.losBand:SetHeight(26)
    a.losBand:SetColorTexture(0, 0, 0, 0.7)
    a.losText = a.losFrame:CreateFontString(nil, "OVERLAY")
    a.losText:SetFont(FONT, 10, "OUTLINE")
    a.losText:SetPoint("LEFT", a.losBand, "LEFT", 2, 0); a.losText:SetPoint("RIGHT", a.losBand, "RIGHT", -2, 0)
    a.losText:SetJustifyH("CENTER"); a.losText:SetWordWrap(true)
    if a.losText.SetMaxLines then a.losText:SetMaxLines(2) end
    a.losText:SetTextColor(1, 0.65, 0.2)
    a.losText:SetText("LINE OF SIGHT")
    a.losFrame:SetScript("OnShow", function()
        -- one line when it fits, else two; the band fits the text
        a.losText:SetText("LINE OF SIGHT")
        local w = a.losBand:GetWidth() or 0
        if w > 0 and (a.losText.GetUnboundedStringWidth and a.losText:GetUnboundedStringWidth() or a.losText:GetStringWidth()) > w - 4 then
            a.losText:SetText("LINE OF\nSIGHT")
            a.losBand:SetHeight(26)
        else
            a.losBand:SetHeight(16)
        end
    end)
    a.losFrame:Hide()
    -- your target: a thin, bright white border with a light glow. It sits on
    -- the button itself (not the art), so it stays bright on a faded far player.
    a.tgt = CreateFrame("Frame", nil, b)
    a.tgt:SetPoint("TOPLEFT", -3, 3); a.tgt:SetPoint("BOTTOMRIGHT", 3, -3)
    a.tgt:SetFrameLevel(a:GetFrameLevel() + 12)
    a.tgt.glow = CreateFrame("Frame", nil, a.tgt)
    a.tgt.glow:SetAllPoints()
    -- glowing light (additive): brighter than plain white on any colour
    for _, t in ipairs(Edges(a.tgt.glow, "OVERLAY", 1, 1, 1, 0.9, 3)) do t:SetBlendMode("ADD") end
    local outer = CreateFrame("Frame", nil, a.tgt.glow)
    outer:SetPoint("TOPLEFT", -2, 2); outer:SetPoint("BOTTOMRIGHT", 2, -2)
    for _, t in ipairs(Edges(outer, "OVERLAY", 1, 1, 1, 0.35, 2)) do t:SetBlendMode("ADD") end
    local solid = CreateFrame("Frame", nil, a.tgt)
    solid:SetPoint("TOPLEFT", 2, -2); solid:SetPoint("BOTTOMRIGHT", -2, 2)
    Edges(solid, "OVERLAY", 1, 1, 1, 1, 2)                    -- crisp bright white line
    local boost = CreateFrame("Frame", nil, solid)            -- the same line again, added on top: extra bright
    boost:SetAllPoints()
    for _, t in ipairs(Edges(boost, "OVERLAY", 1, 1, 1, 1, 2)) do t:SetBlendMode("ADD") end
    local inner = CreateFrame("Frame", nil, a.tgt)
    inner:SetPoint("TOPLEFT", 4, -4); inner:SetPoint("BOTTOMRIGHT", -4, 4)
    Edges(inner, "OVERLAY", 0, 0, 0, 1, 1)                    -- thin black: shows on white bars too
    local pulse = a.tgt.glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local al = pulse:CreateAnimation("Alpha")
    al:SetFromAlpha(1); al:SetToAlpha(0.45); al:SetDuration(0.6); al:SetSmoothing("IN_OUT")
    pulse:Play()
    a.tgt:SetAlpha(0)
    -- old name kept for the code that shows/hides it
    a.target = { SetShown = function(_, on) a.tgt:SetAlpha(on and 1 or 0) end,
        SetAlpha = function() end,
        FromBoolean = function(_, v, yes, no) if a.tgt.SetAlphaFromBoolean then a.tgt:SetAlphaFromBoolean(v, yes, no) end end }
    a.dispel = Edges(a.texts, "OVERLAY", 1, 0.12, 0.12, 1, 3); a.dispel:SetShown(false)   -- red: a debuff on them
    a.buffs, a.debuffs = {}, {}
    for i = 1, 6 do
        a.buffs[i] = NewIcon(a.texts)
        a.debuffs[i] = NewIcon(a.texts)
        local db = a.debuffs[i]
        db.border:SetColorTexture(1, 0.1, 0.1, 1)   -- debuff icons framed red (2 px)
        db.border:ClearAllPoints(); db.border:SetPoint("TOPLEFT", -2, 2); db.border:SetPoint("BOTTOMRIGHT", 2, -2)
    end
    buttons[b] = a
    if b.RegisterForClicks and not InCombatLockdown() and b.GetAttribute then
        b:RegisterForClicks("AnyUp")   -- right-click: menu
        -- left-click selects them, with Shift, Ctrl or Alt held too
        b:SetAttribute("*type1", "target"); b:SetAttribute("*type2", "togglemenu")
        ApplyClicksTo(b)   -- (or your spells, with click-casting on)
    end
    b:HookScript("OnAttributeChanged", function(_, key) if key == "unit" then FH.MapSoon() end end)
    if b.GetAttribute then   -- a real bar: remember which one the mouse is on (for your HoTs)
        b:HookScript("OnEnter", function(self) FH.hover = self end)
        b:HookScript("OnLeave", function(self) if FH.hover == self then FH.hover = nil end end)
    end
    FH.StyleArt(a)
    return a
end

-- fonts and icon places follow the bar size
function FH.StyleArt(a)
    local d, l = DB(), FH.layout
    local tex = TEXTURES[d.texture] or WHITE
    for _, bar in ipairs({ a.hp, a.healAll, a.healMine, a.pw }) do
        local t = bar:GetStatusBarTexture()
        if t then t:SetTexture(tex) end   -- same texture object: the heal bars stay anchored to it
    end
    local small = l.h < 36
    a.name:SetFontObject(small and (SystemFont_Outline_Small or GameFontHighlightSmall) or (GameFontHighlightSmallOutline or GameFontHighlightSmall))
    a.value:SetFont(FONT, small and 11 or 14, "OUTLINE")
    a.range:SetFont(FONT, small and 10 or 13, "OUTLINE")
    a.value:SetPoint("CENTER", 0, small and -2 or -4)
    a.range:SetPoint("CENTER", 0, small and -2 or -4)
    a.status:SetPoint("CENTER", 0, small and -2 or -4)
    local s = d.iconSize
    if small then s = min(s, max(8, l.h - 18)) end
    for i, f in ipairs(a.buffs) do
        f:SetSize(s, s); f:ClearAllPoints()
        f.time:SetFont(FONT, max(9, floor(s * 0.62)), "OUTLINE")   -- the number grows with the icon
        f:SetPoint("BOTTOMRIGHT", a.hp, "BOTTOMRIGHT", -3 - (i - 1) * (s + 4), 3)
    end
    local ds = d.debuffSize
    if small then ds = min(ds, max(8, l.h - 16)) end
    for i, f in ipairs(a.debuffs) do
        f:SetSize(ds, ds); f:ClearAllPoints()
        f:SetPoint("TOPRIGHT", a, "TOPRIGHT", -5 - (i - 1) * (ds + 4), -5)
    end
end

-- ---------------------------------------------------------------------
--  Updating one bar
-- ---------------------------------------------------------------------
local function Short(n)
    if n >= 10000 then return format("%.0fk", n / 1000) elseif n >= 1000 then return format("%.1fk", n / 1000) end
    return tostring(n)
end

local function UpdateValue(a, unit)
    local mode = DB().hpText
    a.value:SetText("")
    if mode == "none" then return end
    if mode == "pct" then
        if UnitHealthPercent then
            local scale = CurveConstants and CurveConstants.ScaleTo100
            local ok = pcall(function() a.value:SetFormattedText("%d%%", UnitHealthPercent(unit, true, scale)) end)
            if ok then return end
        end
        local h, m = UnitHealth(unit), UnitHealthMax(unit)
        if not IsSecret(h) and not IsSecret(m) and m and m > 0 then a.value:SetFormattedText("%d%%", floor(h / m * 100 + 0.5)) end
    elseif mode == "num" then
        local h = UnitHealth(unit)
        if IsSecret(h) then
            pcall(a.value.SetText, a.value, h)   -- the full number, like the game's frames
        else a.value:SetText(tostring(h or 0)) end
    elseif mode == "missing" then
        local miss = UnitHealthMissing and UnitHealthMissing(unit)
        if miss == nil then
            local h, m = UnitHealth(unit), UnitHealthMax(unit)
            if not IsSecret(h) and not IsSecret(m) then miss = m - h end
        end
        if IsSecret(miss) then
            pcall(function() a.value:SetFormattedText("-%d", miss) end)
        elseif miss and miss > 0 then
            a.value:SetText("-" .. miss)
        end
    end
end

local function UpdateHealth(b, unit)
    local a = buttons[b]; if not a then return end
    a.hp:SetMinMaxValues(0, UnitHealthMax(unit))   -- secret numbers go straight to the bar
    SetBar(a.hp, UnitHealth(unit))
    local dead, online = UnitIsDeadOrGhost(unit), UnitIsConnected(unit)
    local r, g, bl = ClassColor(unit)
    ColorBar(a, r, g, bl)
    if DB().barStyle == "health" then
        local curve = HealthColorCurve()
        local ok = curve and UnitHealthPercent and pcall(function() a.hp:SetStatusBarColor(UnitHealthPercent(unit, true, curve):GetRGB()) end)
        if not ok then
            local h, m = UnitHealth(unit), UnitHealthMax(unit)
            if not IsSecret(h) and not IsSecret(m) and m and m > 0 then a.hp:SetStatusBarColor(HealthColorAt(h / m)) end
        end
    end
    -- being resurrected by someone
    local okR, rez = pcall(UnitHasIncomingResurrection, unit)
    a.res:SetShown(okR and not IsSecret(rez) and rez and true or false)
    -- low-health pulse (off at 0%)
    local low = DB().lowHealth
    if low <= 0 then a.low:SetAlpha(0)
    else
        local curve = LowCurve()
        local ok = curve and UnitHealthPercent and pcall(function() a.low:SetAlpha(UnitHealthPercent(unit, true, curve)) end)
        if not ok then
            local h, m = UnitHealth(unit), UnitHealthMax(unit)
            if not IsSecret(h) and not IsSecret(m) and m and m > 0 then a.low:SetAlpha(h / m * 100 < low and 1 or 0) else a.low:SetAlpha(0) end
        end
    end
    if IsSecret(dead) or IsSecret(online) then a.status:SetText(""); UpdateValue(a, unit); return end
    if not online or dead then
        a.status:SetText(online and "|TInterface\\TargetingFrame\\UI-TargetingFrame-Skull:14:14:0:0|t Dead" or "Offline")
        a.value:SetText("")
        a.hp:SetStatusBarColor(0.3, 0.3, 0.3); a.hpbg:SetColorTexture(0.13, 0.13, 0.15, 1)
        a.low:SetAlpha(0)
    else
        a.status:SetText("")
        UpdateValue(a, unit)
    end
end

-- tank / healer / damage: the role picked in the group finder or the
-- role check; else a raid's main tank; nil = no role set
local ROLE_TC = { TANK = { 0, 19/64, 22/64, 41/64 }, HEALER = { 20/64, 39/64, 1/64, 20/64 }, DAMAGER = { 20/64, 39/64, 22/64, 41/64 } }
function FH.RoleOf(unit)
    -- battlegrounds: nobody picks a role, the game gives everyone the same one
    if IsInInstance then
        local ok, inside, kind = pcall(IsInInstance)
        if ok and inside and kind == "pvp" then return nil end
    end
    if UnitGroupRolesAssigned then
        local ok, r = pcall(UnitGroupRolesAssigned, unit)
        if ok and r and not IsSecret(r) and ROLE_TC[r] then return r end
    end
    if GetPartyAssignment then
        local ok, mt = pcall(GetPartyAssignment, "MAINTANK", unit)
        if ok and mt and not IsSecret(mt) then return "TANK" end
    end
end
function FH.ShowRole(a, role)
    local tc = DB().roleIcons and role and ROLE_TC[role]
    if tc then a.role:SetTexCoord(unpack(tc)); a.role:Show(); a.name:SetPoint("RIGHT", -18, 0)
    else a.role:Hide(); a.name:SetPoint("RIGHT", -5, 0) end
end

local function UpdateName(b, unit)
    local a = buttons[b]; if not a then return end
    FH.ShowRole(a, FH.RoleOf(unit))
    local okC, _, class = pcall(UnitClass, unit)
    local coords = okC and class and not IsSecret(class) and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if DB().classIcons and coords then
        a.cls:SetTexCoord(unpack(coords)); a.cls:Show()
        a.name:SetPoint("TOPLEFT", 19, -4)
    else
        a.cls:Hide()
        a.name:SetPoint("TOPLEFT", 5, -4)
    end
    local n = UnitName(unit)
    if IsSecret(n) then a.name:SetText(n) else a.name:SetText(n and n:gsub("%-.*", "") or "") end
end

local function SetCooldownFromAura(cd, unit, aura)
    if C_UnitAuras.GetAuraDuration and cd.SetCooldownFromDurationObject and aura.auraInstanceID then
        local ok, d = pcall(C_UnitAuras.GetAuraDuration, unit, aura.auraInstanceID)
        if ok and d then cd:SetCooldownFromDurationObject(d); return end
    end
    local dur, exp = aura.duration, aura.expirationTime
    if not IsSecret(dur) and not IsSecret(exp) and type(dur) == "number" and dur > 0 then
        cd:SetCooldown(exp - dur, dur)
    else
        cd:Clear()
    end
end

-- What FLAG Healing Party Raid Frames could read (/fh auras shows it - for the battleground test)
local stats = { direct = 0, blocked = 0, events = 0, filterOk = 0, filterHidden = 0, idOk = 0, idHidden = 0, linked = 0, dropped = 0 }
FH.auraStats = stats
-- Auras the game told us about in its aura events (works where asking is blocked)
local seen = {}   -- unit -> { [auraInstanceID] = aura }
-- the last battleground on its own (the counts above run from login):
-- what the game's aura events carry in there
local bgs = {}
FH.bgAuraStats = bgs
local function InPvP()
    if not IsInInstance then return false end
    local ok, inside, kind = pcall(IsInInstance)
    return ok and inside and kind == "pvp"
end
local function CountBG(info)
    if not InPvP() then
        if bgs.inside then   -- just left one: keep its counts for /fh auras after a /reload
            local copy = {}
            for key, v in pairs(bgs) do copy[key] = v end
            copy.inside, copy.left = false, time()
            DB().lastBgAuras = copy
        end
        bgs.inside = false
        return
    end
    if not bgs.inside then   -- a new battleground: start over
        wipe(bgs)
        bgs.inside, bgs.events, bgs.full, bgs.addOk, bgs.addHidden, bgs.addUnknown = true, 0, 0, 0, 0, 0
        bgs.remOk, bgs.remHidden, bgs.linked, bgs.dropped, bgs.errors = 0, 0, 0, 0, 0
    end
    bgs.events = bgs.events + 1
    if not info or info.isFullUpdate then bgs.full = bgs.full + 1 end
    if not info then return end
    local added = info.addedAuras
    if added ~= nil then
        local ok = pcall(function()
            for _, a in ipairs(added) do
                local id = type(a) == "table" and a.auraInstanceID
                if id == nil or IsSecret(id) then bgs.addHidden = bgs.addHidden + 1 else bgs.addOk = bgs.addOk + 1 end
            end
        end)
        if not ok then bgs.addUnknown = bgs.addUnknown + 1 end
    elseif info.unreadable then
        bgs.addUnknown = bgs.addUnknown + 1
    end
    local removed = info.removedAuraInstanceIDs
    if removed ~= nil then
        pcall(function()
            for _, id in ipairs(removed) do
                if IsSecret(id) then bgs.remHidden = bgs.remHidden + 1 else bgs.remOk = bgs.remOk + 1 end
            end
        end)
    end
end
-- The game's aura event, copied into plain values: in battlegrounds parts of
-- it can be hidden ("secret"), and even testing a hidden yes/no is an error.
-- A hidden part comes out as unknown (nil); a hidden list as unreadable.
local function PlainList(v)
    if v == nil then return nil end
    if IsSecret(v) or type(v) ~= "table" then return nil, true end
    local out = {}
    local ok = pcall(function() for i, x in ipairs(v) do out[i] = x end end)
    if not ok then return nil, true end
    return out
end
function FH.PlainAuraInfo(info)
    if info == nil then return nil end
    if IsSecret(info) or type(info) ~= "table" then return { isFullUpdate = true, unreadable = true } end
    local p = {}
    local okF, full = pcall(function() return info.isFullUpdate end)
    if okF and full ~= nil and not IsSecret(full) then p.isFullUpdate = full and true or false
    elseif okF and full ~= nil then p.fullHidden = true end
    local function Get(field)
        local ok, v = pcall(function() return info[field] end)
        if not ok then p.unreadable = true; return nil end
        local list, bad = PlainList(v)
        if bad then p.unreadable = true end
        return list
    end
    p.addedAuras = Get("addedAuras")
    p.updatedAuraInstanceIDs = Get("updatedAuraInstanceIDs")
    p.removedAuraInstanceIDs = Get("removedAuraInstanceIDs")
    return p
end
function FH.NoteAuras(unit, info)
    FH.rawAuraEvents = (FH.rawAuraEvents or 0) + 1
    info = FH.PlainAuraInfo(info)
    if info and (info.fullHidden or info.unreadable) then
        stats.hiddenEvents = (stats.hiddenEvents or 0) + 1
        if bgs.inside then bgs.hiddenEvents = (bgs.hiddenEvents or 0) + 1 end
    end
    pcall(CountBG, info)
    if FH.AuraAdded then pcall(FH.AuraAdded, unit, info or { isFullUpdate = true }) end
    if info and FH.AuraLinks then
        local ok, err = pcall(FH.AuraLinks, unit, info)
        if not ok then
            stats.linkError = err
            if bgs.inside then bgs.errors = bgs.errors + 1; bgs.lastError = tostring(err) end
        end
    end
    if not info then return end
    local t = seen[unit] or {}
    seen[unit] = t
    if info.isFullUpdate then wipe(t) end
    for _, aura in ipairs(info.addedAuras or {}) do
        local id = type(aura) == "table" and not IsSecret(aura) and aura.auraInstanceID or nil
        if id ~= nil and not IsSecret(id) then t[id] = aura; stats.events = stats.events + 1 end
    end
    for _, id in ipairs(info.updatedAuraInstanceIDs or {}) do
        if not IsSecret(id) then
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
            if ok and aura then t[id] = aura end
        end
    end
    for _, id in ipairs(info.removedAuraInstanceIDs or {}) do if not IsSecret(id) then t[id] = nil end end
end
-- does this aura match a filter? true / false / nil (the game won't say)
local function Passes(unit, aura, filter)
    if C_UnitAuras.IsAuraFilteredOutByInstanceID then
        local ok, out = pcall(C_UnitAuras.IsAuraFilteredOutByInstanceID, unit, aura.auraInstanceID, filter)
        if ok and not IsSecret(out) then stats.filterOk = stats.filterOk + 1; return not out end
    end
    stats.filterHidden = stats.filterHidden + 1
    return nil
end
-- ---------------------------------------------------------------------
--  Your own HoTs and buffs, remembered from your casts. In battlegrounds
--  the game won't let addons read buffs at all, but FLAG Healing Party Raid Frames sees you cast
--  (UNIT_SPELLCAST_SENT / SUCCEEDED for you) and knows which bar your mouse
--  was on - or your target. Ends early if they die; a recast refreshes it.
-- ---------------------------------------------------------------------
-- Every class's friendly HoTs and buffs on WoW: Forever: how long they last
-- and who they land on ("party" = the target's group, "class" = everyone of
-- the target's class, nil = just the target). English names; the spell IDs
-- also give the names on other game languages. Forever's own spells (Wild
-- Growth, Light's Vigil, Prayer of Mending, Penance...) are from its talent data.
local SPELL_DATA = {
    -- Druid
    { "Rejuvenation", 12, nil, 774 }, { "Regrowth", 21, nil, 8936 }, { "Wild Growth", 7, "party" },
    { "Mark of the Wild", 1800, nil, 1126 }, { "Gift of the Wild", 3600, "party", 21849 }, { "Thorns", 600, nil, 467 },
    { "Abolish Poison", 8, nil, 2893 }, { "Innervate", 20, nil, 29166 },
    -- Priest
    { "Renew", 15, nil, 139 }, { "Power Word: Shield", 30, nil, 17 }, { "Prayer of Mending", 30 },
    { "Power Word: Fortitude", 1800, nil, 1243 }, { "Prayer of Fortitude", 3600, "party", 21562 },
    { "Divine Spirit", 1800, nil, 14752 }, { "Prayer of Spirit", 3600, "party", 27681 },
    { "Shadow Protection", 600, nil, 976 }, { "Prayer of Shadow Protection", 1200, "party", 27683 },
    { "Fear Ward", 600, nil, 6346 }, { "Abolish Disease", 20, nil, 552 }, { "Power Infusion", 15, nil, 10060 },
    -- Paladin
    { "Blessing of Might", 300, nil, 19740 }, { "Blessing of Wisdom", 300, nil, 19742 }, { "Blessing of Kings", 300, nil, 20217 },
    { "Blessing of Salvation", 300, nil, 1038 }, { "Blessing of Light", 300, nil, 19977 }, { "Blessing of Sanctuary", 300, nil, 20911 },
    { "Greater Blessing of Might", 900, "class", 25782 }, { "Greater Blessing of Wisdom", 900, "class", 25894 },
    { "Greater Blessing of Kings", 900, "class", 25898 }, { "Greater Blessing of Salvation", 900, "class", 25895 },
    { "Greater Blessing of Light", 900, "class", 25890 }, { "Greater Blessing of Sanctuary", 900, "class", 25899 },
    { "Blessing of Protection", 10, nil, 1022 }, { "Blessing of Freedom", 10, nil, 1044 }, { "Blessing of Sacrifice", 30, nil, 6940 },
    { "Light's Vigil", 30 },
    -- Mage
    { "Arcane Intellect", 1800, nil, 1459 }, { "Arcane Brilliance", 3600, "party", 23028 },
    { "Amplify Magic", 600, nil, 1008 }, { "Dampen Magic", 600, nil, 604 },
    -- Warlock
    { "Unending Breath", 600, nil, 5697 }, { "Detect Invisibility", 600, nil, 132 },
    -- Shaman
    { "Water Breathing", 600, nil, 131 }, { "Water Walking", 600, nil, 546 },
}
local TRACK = {}      -- spell name -> seconds
local GROUPS = {}     -- spell name -> "party" / "class"
local function BuildTrack()
    for _, sp in ipairs(SPELL_DATA) do
        local en, secs, who, id = sp[1], sp[2], sp[3], sp[4]
        TRACK[en] = secs; GROUPS[en] = who
        local name = id and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
        if type(name) == "string" and not IsSecret(name) then TRACK[name] = secs; GROUPS[name] = who end
    end
end
FH.TRACK, FH.GROUPS = TRACK, GROUPS
local mine = {}       -- guid (or unit) -> { [spell name] = { icon, start, dur } }
local pending = {}    -- castGUID -> key of the player it was cast on
local function KeyOf(unit)
    local ok, g = pcall(UnitGUID, unit)
    if ok and g and not IsSecret(g) then return g end
    return unit
end
local function MyCastsFor(unit) return mine[KeyOf(unit)] end
-- where a cast lands, like the game decides: the player under your mouse
-- (with Mouseover Cast), else your friendly target, else yourself
local function Friendly(unit)
    if not UnitExists(unit) then return false end
    local ok, can = pcall(UnitCanAssist, "player", unit)
    if ok and not IsSecret(can) then return can and true or false end
    return true   -- the game won't say: assume friendly (it's in your group frames)
end
local function GuidOf(unit)
    local ok, g = pcall(UnitGUID, unit)
    if ok and g and not IsSecret(g) then return g end
    -- no GUID here: find which of your group's bars it is
    for u in pairs(FH.byUnit) do
        local ok2, is = pcall(UnitIsUnit, u, unit)
        if ok2 and not IsSecret(is) and is then return KeyOf(u) end
    end
end
function FH.CastSent(castGUID, targetName, spellID)
    if IsSecret(castGUID) then return end
    local key
    -- 1) the game's own target name for this cast, when it shows it: the surest
    if type(targetName) == "string" and not IsSecret(targetName) and targetName ~= "" then
        local want = targetName:gsub("%-.*", "")   -- "Stauder-Realm" -> "Stauder"
        for u in pairs(FH.byUnit) do
            local ok, n = pcall(UnitName, u)
            if ok and not IsSecret(n) and n and (n == targetName or n == want) then key = KeyOf(u); break end
        end
    end
    -- 2) otherwise, like the game decides. The bar or player under the mouse
    --    only counts when the game's Mouseover Cast is on; else your target.
    if not key then
        local ok, mo = pcall(C_CVar.GetCVarBool, "enableMouseoverCast")
        local mouseover = ok and mo
        local b = FH.hover
        local hovered = b and b:GetAttribute("unit")
        if mouseover and hovered then key = KeyOf(hovered)
        elseif mouseover and Friendly("mouseover") then key = GuidOf("mouseover")
        elseif Friendly("target") then key = GuidOf("target")
        else key = GuidOf("player") end
    end
    if key then pending[castGUID] = key end
    FH.lastCastKey, FH.lastCastTime = key, GetTime()
end
-- Line of sight: the game only says so when a cast fails ("Target not in line
-- of sight"). Then that player's bar shows LINE OF SIGHT for a few seconds,
-- or until one of your casts on them lands.
local los = {}   -- key -> time it ends
function FH.LosFailed()
    local key = FH.lastCastKey
    if not key or GetTime() - (FH.lastCastTime or 0) > 5 then return end
    los[key] = GetTime() + 4
    for u, b in pairs(FH.byUnit) do if KeyOf(u) == key then FH.UpdateRangeOf(b, u) end end
end
function FH.LosActive(unit) local t = los[KeyOf(unit)]; return t and GetTime() < t end
-- group spells: players that may have got it, waiting for the game's aura event
local CONFIRM_WINDOW = 1.0   -- seconds between the cast and the buff showing up
local maybe = {}             -- key -> { name, entry, untilT }
local auraAddedAt = {}       -- key -> when the game last showed a new buff on them
local castAt = {}           -- key -> { name, t }: your last cast that landed on them
local recentAdd = {}        -- key -> { id, t }: one readable new buff seen a moment ago
local links = {}            -- key -> { [auraInstanceID] = spell name }
local checkable = {}        -- key -> { [auraInstanceID] = unit }: the game answered "is it still there?" for it
-- is this buff still on them? true / false / nil (the game won't say)
local function StillThere(unit, id)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID) then return nil end
    local ok, a = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
    if not ok or IsSecret(a) then return nil end
    return a ~= nil
end
local function Link(k, unit, id, name)
    links[k] = links[k] or {}
    links[k][id] = name
    if unit and StillThere(unit, id) then
        checkable[k] = checkable[k] or {}
        checkable[k][id] = unit
        stats.checkable = (stats.checkable or 0) + 1
        if bgs.inside then bgs.checkable = (bgs.checkable or 0) + 1 end
    end
end
local function Give(k, name, entry)
    mine[k] = mine[k] or {}
    mine[k][name] = { icon = entry.icon, start = entry.start, dur = entry.dur, inRange = entry.inRange }
    castAt[k] = { name = name, t = GetTime() }
    -- the buff can show up a split second before the cast counts as done
    local r = recentAdd[k]
    if r and GetTime() - r.t <= 1.0 and (r.name == nil or r.name == name) then
        Link(k, r.unit, r.id, name)
        FH.auraStats.linked = FH.auraStats.linked + 1
        if FH.bgAuraStats.inside then FH.bgAuraStats.linked = (FH.bgAuraStats.linked or 0) + 1 end
        recentAdd[k], castAt[k] = nil, nil
    end
    for u, b in pairs(FH.byUnit) do if KeyOf(u) == k then FH.UpdateAurasOf(b, u) end end
end
-- Dispelled (or purged, or cancelled) early: in battlegrounds the game hides
-- buffs, but its aura events may still carry each buff's ID number. The buff
-- that appears on a player right after your cast is yours: FLAG remembers its
-- ID, and when the game says that ID was removed before your timer ran out,
-- the icon goes at once. (When the IDs are hidden too, /fh auras says so and
-- the timer is all there is.)
local LINK_WINDOW = 1.0
function FH.AuraLinks(unit, info)
    local k = KeyOf(unit)
    local now = GetTime()
    if info.isFullUpdate then links[k], checkable[k] = nil, nil end
    local added = type(info.addedAuras) == "table" and info.addedAuras or {}
    local c = castAt[k]
    local fresh = c and now - c.t <= LINK_WINDOW
    local readable, names = {}, {}
    for _, aura in ipairs(added) do
        local id = type(aura) == "table" and aura.auraInstanceID
        if id ~= nil and not IsSecret(id) then
            stats.idOk = stats.idOk + 1
            local nm = aura.name
            if type(nm) == "string" and not IsSecret(nm) then
                if fresh and nm == c.name then readable, names = { id }, { nm }; break end   -- named and it's ours: that one
                if not fresh then readable[#readable + 1] = id; names[#readable] = nm end      -- named: checked when the cast counts
            else
                readable[#readable + 1] = id
            end
        elseif id ~= nil then
            stats.idHidden = stats.idHidden + 1
        end
    end
    if fresh and #readable == 1 then                -- exactly one new buff right after your cast
        Link(k, unit, readable[1], c.name)
        stats.linked = stats.linked + 1
        if bgs.inside then bgs.linked = bgs.linked + 1 end
        castAt[k] = nil
    elseif not fresh and #readable == 1 then
        -- maybe yours: your cast may count in a moment (the buff often shows first)
        recentAdd[k] = { id = readable[1], name = names[1], t = now, unit = unit }
    end
    local removed = type(info.removedAuraInstanceIDs) == "table" and info.removedAuraInstanceIDs or {}
    for _, id in ipairs(removed) do
        if IsSecret(id) then stats.idHidden = stats.idHidden + 1
        else FH.DropLinked(k, id, now) end
    end
end
-- a linked buff of yours is gone: its timer goes (unless you just recast it)
function FH.DropLinked(k, id, now)
    local name = links[k] and links[k][id]
    if not name then return end
    links[k][id] = nil
    if checkable[k] then checkable[k][id] = nil end
    for _, other in pairs(links[k]) do if other == name then return end end   -- your recast is a newer copy of it
    local m = mine[k] and mine[k][name]
    -- (a recast a moment ago can swap the buff: keep the fresh one)
    if m and now - m.start > LINK_WINDOW and now < m.start + m.dur - 0.5 then
        mine[k][name] = nil
        stats.dropped = stats.dropped + 1
        if bgs.inside then bgs.dropped = bgs.dropped + 1 end
        for u, b in pairs(FH.byUnit) do if KeyOf(u) == k then FH.UpdateAurasOf(b, u) end end
    end
end
-- every second: a linked buff the game can look up but no longer finds was
-- removed, even when its removal event came without the ID
function FH.CheckLinked()
    local now = GetTime()
    for k, ids in pairs(checkable) do
        for id, unit in pairs(ids) do
            if KeyOf(unit) ~= k then ids[id] = nil                     -- that bar is someone else now
            elseif StillThere(unit, id) == false then
                stats.lookupGone = (stats.lookupGone or 0) + 1
                if bgs.inside then bgs.lookupGone = (bgs.lookupGone or 0) + 1 end
                FH.DropLinked(k, id, now)
            end
        end
    end
end
-- In battlegrounds the game often sends the aura event with its details
-- hidden (or as a full update), so any aura event on that player right
-- after the cast counts - a player too far away gets none at all. Only a
-- buff the game does name, and names as something else, doesn't count.
function FH.AuraAdded(unit, info)
    local added = info.addedAuras
    local n
    if type(added) == "table" then
        local ok, len = pcall(function() return #added end)
        if ok and type(len) == "number" and not IsSecret(len) then n = len end
    end
    -- nothing added and nothing else said: a buff that only ran out
    if n == 0 and not info.isFullUpdate and not info.updatedAuraInstanceIDs then return end
    if n == nil then added = {} end
    local k = KeyOf(unit)
    local now = GetTime()
    auraAddedAt[k] = now
    local m = maybe[k]
    if not m then return end
    maybe[k] = nil
    if now > m.untilT then return end
    -- when the game names the new buff, it must be the spell we cast
    local named, match = false, false
    for _, aura in ipairs(added or {}) do
        local nm = type(aura) == "table" and aura.name
        if type(nm) == "string" and not IsSecret(nm) then
            named = true
            if nm == m.name then match = true end
        end
    end
    if named and not match then return end
    Give(k, m.name, m.entry)
end
function FH.CastDone(castGUID, spellID)
    if IsSecret(castGUID) then return end
    local key = pending[castGUID]; pending[castGUID] = nil
    if key then los[key] = nil end   -- a cast on them landed: they're in sight
    if not key or IsSecret(spellID) then return end
    local name = C_Spell.GetSpellName(spellID)
    if type(name) ~= "string" or IsSecret(name) then return end
    local secs = TRACK[name] or FH.DurationFromText(spellID)
    if not secs then
        FH.untracked = FH.untracked or {}
        table.insert(FH.untracked, 1, name); FH.untracked[6] = nil
        return
    end
    local entry = { icon = C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID), start = GetTime(), dur = secs }
    -- a spell that hits several players (Wild Growth, Gift of the Wild...): the
    -- target gets it; the rest of their group only when the game shows a new
    -- buff on them right then (someone too far away gets nothing - and the
    -- game hides positions in battlegrounds, so distance alone can't tell)
    local keys = { key }
    local who = GROUPS[name]
    if who == nil and not TRACK[name] and FH.GroupCount(spellID) then who = "party" end   -- unknown spell whose text says "party"
    Give(key, name, entry)
    if who then
        local now = GetTime()
        for _, k in ipairs(FH.GroupTargets(key, who)) do
            if k ~= key then
                if (auraAddedAt[k] or 0) >= now - CONFIRM_WINDOW then Give(k, name, entry)
                else
                    -- in healing range right now? (in battlegrounds a hidden yes/no:
                    -- kept as it is and only used to show or hide the icon)
                    local inRange
                    for u in pairs(FH.byUnit) do
                        if KeyOf(u) == k then
                            local ok, r = pcall(UnitInRange, u)
                            if ok then inRange = r end
                            break
                        end
                    end
                    maybe[k] = { name = name, entry = entry, untilT = now + CONFIRM_WINDOW, inRange = inRange }
                end
            end
        end
        -- the game sends no aura events here at all: fall back to "in range when
        -- you cast" (the icon shows only where the game says yes)
        C_Timer.After(CONFIRM_WINDOW + 0.1, function()
            if (FH.rawAuraEvents or 0) > 0 then return end
            for k, m in pairs(maybe) do
                if m.entry == entry then
                    maybe[k] = nil
                    if m.inRange ~= nil and (IsSecret(m.inRange) or m.inRange) then
                        Give(k, m.name, { icon = entry.icon, start = entry.start, dur = entry.dur, inRange = m.inRange })
                    end
                end
            end
        end)
    end
end

-- "party or raid members", "up to 5 ...": how many players a spell hits (nil = one)
local groupCount = {}
function FH.GroupCount(spellID)
    if groupCount[spellID] ~= nil then return groupCount[spellID] or nil end
    local ok, desc = pcall(C_Spell.GetSpellDescription, spellID)
    local n
    if ok and type(desc) == "string" and not IsSecret(desc) then
        local d = desc:lower()
        if d:find("party or raid member", 1, true) or d:find("party member", 1, true) or d:find("raid member", 1, true)
            or d:find("group member", 1, true) or d:find("all members", 1, true) then
            n = tonumber(d:match("up to (%d+)")) or 5
        end
    end
    groupCount[spellID] = n or false
    return n
end

-- the target first, then the players of the same raid group that are within
-- your reach, then anyone in reach - up to "count"
local function SubGroup(unit)
    local idx = type(unit) == "string" and tonumber(unit:match("^raid(%d+)$"))
    if not idx then return 1 end   -- a party: one group
    local ok, _, _, sub = pcall(GetRaidRosterInfo, idx)
    if ok and sub and not IsSecret(sub) then return sub end
end
function FH.GroupTargets(key, who)
    local out = { key }
    local targetUnit
    for u in pairs(FH.byUnit) do if KeyOf(u) == key then targetUnit = u; break end end
    if not targetUnit then return out end
    local sub = SubGroup(targetUnit)
    local okC, _, tClass = pcall(UnitClass, targetUnit)
    if IsSecret(tClass) then tClass = nil end
    for u in pairs(FH.byUnit) do
        local k = KeyOf(u)
        if k ~= key then
            local take
            if who == "class" then
                local ok, _, c = pcall(UnitClass, u)
                take = ok and tClass and not IsSecret(c) and c == tClass
            else   -- "party": the target's own group (in a raid: their raid group)
                take = sub ~= nil and SubGroup(u) == sub
            end
            if take then
                -- far players (known out of reach) don't get it
                local okR, r = pcall(UnitInRange, u)
                if okR and not IsSecret(r) and r == false then
                    local okM, isMe = pcall(UnitIsUnit, u, "player")
                    if not (okM and not IsSecret(isMe) and isMe) then take = false end
                end
            end
            if take then out[#out + 1] = k end
        end
    end
    return out
end

-- any spell you cast on a friend that lasts: read its length from the
-- game's own spell text ("over 21 sec", "Lasts 10 min", "for 30 min")
local textDur = {}
function FH.DurationFromText(spellID)
    if textDur[spellID] ~= nil then return textDur[spellID] or nil end
    local ok, desc = pcall(C_Spell.GetSpellDescription, spellID)
    local secs
    if ok and type(desc) == "string" and not IsSecret(desc) then
        local d = desc:lower()
        -- "for 37 to 51" (a heal amount) has no "sec"/"min" after it: skipped
        for _, word in ipairs({ "over", "lasts", "for" }) do
            for n, u in d:gmatch(word .. " (%d+%.?%d*) (%a+)") do
                if u:find("^sec") then secs = tonumber(n) elseif u:find("^min") then secs = tonumber(n) * 60 end
                if secs then break end
            end
            if secs then break end
        end
        if secs and (secs < 3 or secs > 7200) then secs = nil end
    end
    textDur[spellID] = secs or false
    return secs
end

local HOT_MAX = 60   -- a heal over time lasts up to a minute; Mark, Thorns... last far longer
local function FillFromCasts(icons, unit, limit, hotsOnly)
    local n, now = 0, GetTime()
    local t = MyCastsFor(unit)
    local dead = UnitIsDeadOrGhost(unit)
    if t and not IsSecret(dead) and dead then wipe(t) end
    for name, c in pairs(t or {}) do
        if now >= c.start + c.dur then t[name] = nil
        elseif n < limit and not Hidden(name) and not (hotsOnly and c.dur > HOT_MAX) then
            n = n + 1
            local f = icons[n]
            f.icon:SetTexture(c.icon or 134400)
            f.cd:SetCooldown(c.start, c.dur)
            f.exp = c.dur <= HOT_MAX and (c.start + c.dur) or nil   -- seconds only on HoTs
            -- a group spell given by range: the game's hidden yes/no shows or hides it
            if c.inRange ~= nil and IsSecret(c.inRange) and f.SetAlphaFromBoolean then f:SetAlphaFromBoolean(c.inRange, 1, 0)
            else f:SetAlpha(1) end
            f:Show()
        end
    end
    for i = n + 1, #icons do icons[i]:Hide() end
    return n
end

local function FillFromEvents(icons, unit, filter, limit)
    local n = 0
    for _, aura in pairs(seen[unit] or {}) do
        if n >= limit then break end
        local p = Passes(unit, aura, filter)
        -- the game won't say whose it is: show buffs anyway, only what we know for debuffs
        if p == true or (p == nil and filter:find("HELPFUL", 1, true)) then
            n = n + 1
            local f = icons[n]
            pcall(f.icon.SetTexture, f.icon, aura.icon)
            pcall(SetCooldownFromAura, f.cd, unit, aura)
            f.exp = nil
            f:SetAlpha(1)
            f:Show()
        end
    end
    for i = n + 1, #icons do icons[i]:Hide() end
    return n
end

-- did you cast this buff? true / false; true when the game won't say
function FH.IsMine(aura)
    local src = aura.sourceUnit
    if src ~= nil and not IsSecret(src) then
        if src == "player" or src == "pet" or src == "vehicle" then return true end
        local ok, is = pcall(UnitIsUnit, src, "player")
        if ok and not IsSecret(is) then return is and true or false end
    end
    local fp = aura.isFromPlayerOrPlayerPet
    if fp ~= nil and not IsSecret(fp) then return fp and true or false end
    if src == nil and fp == nil then return false end   -- no caster at all: not yours
    return true
end

local function FillIcons(icons, unit, filter, limit, hotsOnly)
    local n = 0
    if filter then
        local mineOnly = filter:find("PLAYER", 1, true)
        for i = 1, 40 do
            if n >= limit then break end
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
            if not ok then
                -- asking is blocked here (battlegrounds): your own casts, or the aura events
                stats.blocked = stats.blocked + 1; stats.lastError = aura
                if filter:find("HELPFUL", 1, true) and next(TRACK) then return FillFromCasts(icons, unit, limit, hotsOnly) end
                return FillFromEvents(icons, unit, filter, limit)
            end
            if not aura then break end
            stats.direct = stats.direct + 1
            -- "Mine": the game's PLAYER filter lets others' buffs through on Forever
            local dur = aura.duration
            local long = not IsSecret(dur) and type(dur) == "number" and (dur == 0 or dur > HOT_MAX)
            if (not mineOnly or FH.IsMine(aura)) and not Hidden(aura.name) and not (hotsOnly and long) then
                n = n + 1
                local f = icons[n]
                f.icon:SetTexture(aura.icon)
                pcall(SetCooldownFromAura, f.cd, unit, aura)
                local exp, dur = aura.expirationTime, aura.duration
                f.exp = (not long and not IsSecret(exp) and not IsSecret(dur) and type(exp) == "number" and type(dur) == "number" and dur > 0) and exp or nil
                f:SetAlpha(1)
                f:Show()
            end
        end
    end
    for i = n + 1, #icons do icons[i]:Hide() end
    return n
end

local BUFF_FILTERS = { hots = "HELPFUL|PLAYER", mine = "HELPFUL|PLAYER", all = "HELPFUL" }
local DEBUFF_FILTERS = { dispel = "HARMFUL|RAID", all = "HARMFUL" }
local function UpdateAuras(b, unit)
    local a = buttons[b]; if not a or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return end
    local d = DB()
    FillIcons(a.buffs, unit, BUFF_FILTERS[d.buffs], d.maxBuffs, d.buffs == "hots")
    local nd = FillIcons(a.debuffs, unit, DEBUFF_FILTERS[d.debuffs], d.maxDebuffs)
    if not d.debuffIcons then for _, f in ipairs(a.debuffs) do f:Hide() end end   -- border only
    -- red frame: a debuff on them (the ones you chose to see), or one you can remove
    local ok, deb = pcall(C_UnitAuras.GetAuraDataByIndex, unit, 1, "HARMFUL|RAID")
    a.dispel:SetShown(d.debuffBarBorder and d.debuffs ~= "none" and ((nd or 0) > 0 or (ok and deb)) and true or false)
end

-- the strip shows or not: the health bar makes room for it
local function SetPowerShown(a, on)
    local h = DB().powerH
    a.pw:SetShown(on)
    a.pw:SetHeight(h)
    a.hp:SetPoint("BOTTOMRIGHT", -2, on and (2 + h + 1) or 2)
    a.hp:SetPoint("TOPLEFT", 2, -2)
end
FH.SetPowerShown = SetPowerShown
local MANA_BLUE = { 0.2, 0.45, 1 }
local function UpdatePower(b, unit)
    local a = buttons[b]; if not a then return end
    local mode = DB().power
    if mode == "off" then SetPowerShown(a, false); return end
    local ptype, token = UnitPowerType(unit)
    local known = not IsSecret(ptype) and not IsSecret(token)
    if mode == "mana" and known and ptype ~= 0 then SetPowerShown(a, false); return end
    local c = known and token and PowerBarColor and PowerBarColor[token]
    if c and c.r then a.pw:SetStatusBarColor(c.r, c.g, c.b) else a.pw:SetStatusBarColor(unpack(MANA_BLUE)) end
    if c and token == "MANA" then a.pw:SetStatusBarColor(unpack(MANA_BLUE)) end   -- a clearer blue than the game's
    a.pw:SetMinMaxValues(0, UnitPowerMax(unit))   -- hidden numbers go straight to the bar
    SetBar(a.pw, UnitPower(unit))
    SetPowerShown(a, true)
end

local function UpdateShield(a, unit)
    if not DB().shields or not UnitGetTotalAbsorbs then a.absorb:SetValue(0); return end
    a.absorb:SetMinMaxValues(0, UnitHealthMax(unit))
    a.absorb:SetValue(UnitGetTotalAbsorbs(unit) or 0)
end

local function UpdateHeals(b, unit)
    local a = buttons[b]; if not a or not UnitGetIncomingHeals then return end
    pcall(UpdateShield, a, unit)
    local mode = DB().incoming
    local maxHp = UnitHealthMax(unit)
    a.healAll:SetMinMaxValues(0, maxHp); a.healMine:SetMinMaxValues(0, maxHp)
    if mode == "off" then a.healAll:SetValue(0); a.healMine:SetValue(0); return end
    a.healMine:SetValue(UnitGetIncomingHeals(unit, "player") or 0)
    a.healAll:SetValue(mode == "all" and (UnitGetIncomingHeals(unit) or 0) or 0)
end

local function UpdateMark(b, unit)
    local a = buttons[b]; if not a then return end
    if not DB().raidMarks then a.mark:Hide(); return end
    local i = GetRaidTargetIndex(unit)
    if i == nil then a.mark:Hide(); return end
    if IsSecret(i) then a.mark:Hide(); return end
    SetRaidTargetIconTexture(a.mark, i)
    a.mark:Show()
end

local function UpdateTarget(b, unit)
    local a = buttons[b]; if not a then return end
    local is = UnitIsUnit(unit, "target")
    if IsSecret(is) then a.target:SetShown(true); a.target:FromBoolean(is, 1, 0)
    else a.target:SetShown(is and true or false); a.target:SetAlpha(1) end
end

-- exact yards, where the game gives positions (open world; not in battlegrounds)
local function Yards(unit)
    if not UnitPosition then return nil end
    local ok1, y1, x1, _, m1 = pcall(UnitPosition, "player")
    local ok2, y2, x2, _, m2 = pcall(UnitPosition, unit)
    if not (ok1 and ok2) then return nil end
    for _, v in ipairs({ y1, x1, m1, y2, x2, m2 }) do if v == nil or IsSecret(v) then return nil end end
    if m1 ~= m2 then return nil end
    return floor(math.sqrt((y2 - y1) ^ 2 + (x2 - x1) ^ 2) + 0.5)
end

-- How far past 40 yards: the game answers "within reach of this item?"
-- (bandages, nets, wands... with known ranges) even where positions are hidden.
-- Smallest range that says yes = the band ("40-45 yd"). Checked once a second.
local FAR_ITEMS = { { 45, 32698 }, { 50, 116139 }, { 60, 32825 }, { 70, 41265 }, { 80, 35278 }, { 90, 133925 }, { 100, 33119 }, { 150, 46954 } }
local bandCache = {}   -- unit -> { text, time }
local function FarBand(unit)
    local c = bandCache[unit]
    if c and GetTime() - c.t < 1 then return c.text end
    local text
    if C_Item and C_Item.IsItemInRange then
        local prev, answered = 40, false
        for _, it in ipairs(FAR_ITEMS) do
            local ok, r = pcall(C_Item.IsItemInRange, it[2], unit)
            if ok and r ~= nil and not IsSecret(r) then
                answered = true
                if r then text = format("%d-%d yd", prev, it[1]); break end
                prev = it[1]
            end
        end
        if not text and answered then text = prev .. "+ yd" end
    end
    bandCache[unit] = { text = text, t = GetTime() }
    return text
end
FH.FarBand = FarBand

-- near enough to heal: bright, glowing frame. Too far: dark, grey, "40+ yd".
local function Look(a, near)
    local far = DB().farAlpha
    a:SetAlpha(near and 1 or far + (1 - far) * 0.35)
    a.veil:SetAlpha(near and 0 or 1)
    a.near:SetAlpha(near and 0.9 or 0)
    local showRange = not near and DB().rangeText
    a.range:SetAlpha(showRange and 1 or 0)
    a.value:SetAlpha(showRange and 0 or 1)
end
local UpdateRangeInner
local function UpdateRange(b, unit)
    UpdateRangeInner(b, unit)
    local a = buttons[b]; if not a then return end
    local on = FH.LosActive and FH.LosActive(unit) or false
    a.losFrame:SetShown(on)
    if on then a.value:SetAlpha(0); a.range:SetAlpha(0) end
end
UpdateRangeInner = function(b, unit)
    local a = buttons[b]; if not a then return end
    local okMe, isMe = pcall(UnitIsUnit, unit, "player")
    if okMe and not IsSecret(isMe) and isMe then Look(a, true); return end
    local inRange, checked = UnitInRange(unit)
    if IsSecret(inRange) then
        local far = DB().farAlpha
        if a.SetAlphaFromBoolean then a:SetAlphaFromBoolean(inRange, 1, far + (1 - far) * 0.35) end
        if a.veil.SetAlphaFromBoolean then a.veil:SetAlphaFromBoolean(inRange, 0, 1) end
        a.near:FromBoolean(inRange, 0.9, 0)
        a.range:SetText(FarBand(unit) or "40+ yd")
        if a.range.SetAlphaFromBoolean then a.range:SetAlphaFromBoolean(inRange, 0, DB().rangeText and 1 or 0) end
        if a.value.SetAlphaFromBoolean then a.value:SetAlphaFromBoolean(inRange, 1, DB().rangeText and 0 or 1) end
        return
    end
    local near = (inRange == true) or (checked == false)   -- not checked (e.g. not grouped) = treat as near
    if not near then
        local y = Yards(unit)
        a.range:SetText(y and (y .. " yd") or FarBand(unit) or "40+ yd")
    end
    Look(a, near)
end

local function UpdateAll(b)
    local unit = b:GetAttribute("unit")
    if not unit or not UnitExists(unit) then return end
    for _, fn in ipairs({ UpdateName, UpdateHealth, UpdatePower, UpdateHeals, UpdateAuras, UpdateTarget, UpdateMark, UpdateRange }) do
        local ok, err = pcall(fn, b, unit)
        if not ok then FH.lastError = err end
    end
end
FH.UpdateAll = UpdateAll
FH.byUnit = byUnit
FH.UpdateAurasOf = function(b, u) pcall(UpdateAuras, b, u) end
FH.UpdateRangeOf = function(b, u) pcall(UpdateRange, b, u) end

-- ---------------------------------------------------------------------
--  Which button shows which unit
-- ---------------------------------------------------------------------
local mapPending = false
function FH.Map()
    mapPending = false
    wipe(byUnit)
    for i = 2, #headers do
        local h = headers[i]
        local first = h:GetAttribute("child1")
        h.title:SetShown(DB().groupTitles and first and first:IsShown() and first:GetAttribute("unit") ~= nil or false)
    end
    for _, h in ipairs(headers) do
        local i = 1
        while true do
            local b = h:GetAttribute("child" .. i)
            if not b then break end
            Dress(b)
            local unit = b:GetAttribute("unit")
            if unit and b:IsShown() then byUnit[unit] = b; UpdateAll(b) end
            i = i + 1
        end
    end
end
function FH.MapSoon()
    if mapPending then return end
    mapPending = true
    C_Timer.After(0.1, function() FH.Map(); FH.UpdateBlock() end)
end
-- Does any bar show a different player than FLAG thinks? Entering a
-- battleground, the game fills the raid in steps and makes new bars after
-- FLAG mapped them - those bars then never updated until a /reload.
function FH.MapStale()
    local seen = 0
    for _, h in ipairs(headers) do
        local i = 1
        while true do
            local b = h:GetAttribute("child" .. i)
            if not b then break end
            local unit = b:GetAttribute("unit")
            if unit and b:IsShown() then
                seen = seen + 1
                if byUnit[unit] ~= b or not buttons[b] then return true end
            end
            i = i + 1
        end
    end
    local mapped = 0
    for _ in pairs(byUnit) do mapped = mapped + 1 end
    return mapped ~= seen
end
for _, h in ipairs(headers) do h:HookScript("OnShow", function() FH.MapSoon() end) end
C_Timer.NewTicker(1, function()
    if FLAGHealDB and FLAGHealDB.enabled and not FH.testShown then
        local ok, stale = pcall(FH.MapStale)
        if ok and stale then FH.MapSoon() end
    end
end)

-- fit the theme frame around the bars that are showing (real or preview)
function FH.UpdateBlock()
    local d = DB()
    local themed = K and K.Name and K.Name() ~= nil
    if not (themed and d.themeOn ~= "options" and holder:IsShown()) then block:Hide(); return end
    local hl, hb = holder:GetLeft(), holder:GetBottom()
    if not (hl and hb) then block:Hide(); return end
    local minX, maxX, maxY, minY
    local function Take(f)
        if not (f and f:IsVisible()) then return end
        local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
        if not (l and r and t and b) then return end
        minX = minX and min(minX, l) or l; maxX = maxX and max(maxX, r) or r
        maxY = maxY and max(maxY, t) or t; minY = minY and min(minY, b) or b
    end
    if FH.testShown and FH.testBars then for _, f in ipairs(FH.testBars) do Take(f) end
    else for _, b in pairs(byUnit) do Take(b) end end
    if not minX then block:Hide(); return end
    local pad, top = 6, (FH.layout and FH.TitleH(FH.layout) or 0)
    block:ClearAllPoints()
    block:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", minX - hl - pad, maxY - hb + pad + top)
    block:SetSize(maxX - minX + pad * 2, maxY - minY + pad * 2 + top)
    block:Show()
    if K and K.Dress then K.Dress(block, {}) end
end
function FH.RefreshAll()
    for _, a in pairs(buttons) do FH.StyleArt(a) end
    for _, b in pairs(byUnit) do UpdateAll(b) end
    if FH.testShown then FH.ShowTest(FH.testSize) end
end

-- ---------------------------------------------------------------------
--  Size for the group (only changed out of combat)
-- ---------------------------------------------------------------------
local wantLayout = false
function FH.ApplyLayout()
    if InCombatLockdown() then wantLayout = true; return end
    wantLayout = false
    local n = max(1, GetNumGroupMembers() or 1)
    local l = LayoutOf(SizeFor(n))
    FH.layout = l
    if not FH.testShown then FH.PlaceHolder(l.key) end
    for _, h in ipairs(headers) do
        h:SetAttribute("fhW", l.w); h:SetAttribute("fhH", l.h)
        if l.growth == "right" then
            h:SetAttribute("point", "LEFT"); h:SetAttribute("xOffset", Gap()); h:SetAttribute("yOffset", 0)
        else
            h:SetAttribute("point", "TOP"); h:SetAttribute("xOffset", 0); h:SetAttribute("yOffset", -Gap())
        end
        local i = 1
        while true do
            local b = h:GetAttribute("child" .. i)
            if not b then break end
            b:SetSize(l.w, l.h)
            i = i + 1
        end
    end
    PlaceGroups(l)
    holder:SetScale(DB().scale)
    for _, a in pairs(buttons) do FH.StyleArt(a) end
    FH.MapSoon()
end

-- ---------------------------------------------------------------------
--  Test bars: see the look and a size without a group
-- ---------------------------------------------------------------------
local test
function FH.ShowTest(size)
    size = tonumber(size) or 10
    if not test then
        test = CreateFrame("Frame", nil, holder)
        test:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -3)
        test:SetSize(1, 1)
        test.bars = {}
        -- say clearly these are not your group
        test.banner = test:CreateFontString(nil, "OVERLAY")
        test.banner:SetFont(FONT, 12, "OUTLINE")
        test.banner:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, 4)
        test.banner:SetTextColor(1, 0.78, 0.25)
    end
    if InCombatLockdown() then Say("no preview in combat."); return end
    ShowHeaders(false)   -- the preview takes the real bars' place; they come back when it closes
    FH.testShown, FH.testSize = true, size
    FH.PlaceHolder(SizeFor(size).key)
    test.banner:SetText(format("PREVIEW  -  %s  -  sample players, not your group", LayoutOf(SizeFor(size)).label))
    local keep = FH.layout
    FH.layout = LayoutOf(SizeFor(size))
    local l = FH.layout
    local classes = { "DRUID", "WARRIOR", "PRIEST", "ROGUE", "MAGE", "WARLOCK", "HUNTER", "SHAMAN", "PALADIN" }
    local names = { "Cerdin", "Thrall", "Varok", "Zuljin", "Rokhan", "Nazgrel", "Gazlowe", "Drekthar", "Saurfang", "Garona" }
    local d = DB()
    for _, t in pairs(test.titles or {}) do t:Hide() end
    for i = 1, 40 do
        local f = test.bars[i]
        if not f then f = CreateFrame("Frame", nil, test); Dress(f); test.bars[i] = f end
        local a = buttons[f]
        FH.StyleArt(a)
        if i <= size then
            local gx, gy = FH.GroupSpot(floor((i - 1) / 5) + 1, l)
            local sx, sy = FH.SlotSpot((i - 1) % 5, l)
            f:SetSize(l.w, l.h)
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", gx + sx, gy + sy - FH.TitleH(l))
            -- "Group N" titles, like the real raid bars
            local g = floor((i - 1) / 5) + 1
            test.titles = test.titles or {}
            local t = test.titles[g]
            if not t then
                t = test:CreateFontString(nil, "OVERLAY"); t:SetFont(FONT, 10, "OUTLINE"); t:SetTextColor(1, 0.82, 0.3)
                t:SetText("Group " .. g); test.titles[g] = t
            end
            if (i - 1) % 5 == 0 then
                t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", test, "TOPLEFT", gx + 2, gy - FH.TitleH(l) + 2)
                t:SetShown(FH.TitleH(l) > 0)
            end
            local c = RAID_CLASS_COLORS[classes[(i - 1) % #classes + 1]]
            ColorBar(a, c.r, c.g, c.b)
            local frac = ({ 1, 0.35, 0.8, 0.6, 1, 0.15, 0.9 })[(i - 1) % 7 + 1]
            if d.barStyle == "health" then a.hp:SetStatusBarColor(FH.HealthColorAt(frac)) end
            local cls0 = classes[(i - 1) % #classes + 1]
            if d.classIcons and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cls0] then
                a.cls:SetTexCoord(unpack(CLASS_ICON_TCOORDS[cls0])); a.cls:Show(); a.name:SetPoint("TOPLEFT", 19, -4)
            else a.cls:Hide(); a.name:SetPoint("TOPLEFT", 5, -4) end
            FH.ShowRole(a, ({ "TANK", "HEALER", "DAMAGER", "DAMAGER", "DAMAGER" })[(i - 1) % 5 + 1])
            a.absorb:SetMinMaxValues(0, 1); a.absorb:SetValue((d.shields and i % 3 == 0 and frac < 1) and 0.12 or 0)
            a.res:SetShown(false)
            a.hp:SetMinMaxValues(0, 1); a.hp:SetValue(frac)
            a.low:SetAlpha((d.lowHealth > 0 and frac * 100 < d.lowHealth) and 1 or 0)
            if d.raidMarks and (i == 1 or i == 5) then SetRaidTargetIconTexture(a.mark, i == 1 and 8 or 1); a.mark:Show() else a.mark:Hide() end
            local cls = classes[(i - 1) % #classes + 1]
            local isMana = not (cls == "WARRIOR" or cls == "ROGUE")
            if d.power == "off" or (d.power == "mana" and not isMana) then SetPowerShown(a, false)
            else
                local pc = isMana and MANA_BLUE or (cls == "ROGUE" and { 1, 0.9, 0.2 } or { 0.9, 0.2, 0.2 })
                a.pw:SetStatusBarColor(unpack(pc)); a.pw:SetMinMaxValues(0, 1); a.pw:SetValue(({ 0.9, 0.4, 0.7, 0.2 })[(i - 1) % 4 + 1])
                SetPowerShown(a, true)
            end
            a.healAll:SetMinMaxValues(0, 1); a.healMine:SetMinMaxValues(0, 1)
            local inc = (frac < 1 and d.incoming ~= "off") and (i % 2 == 0) and 0.22 or 0
            a.healAll:SetValue(d.incoming == "all" and inc or 0); a.healMine:SetValue(inc * 0.5)
            a.name:SetText(names[(i - 1) % #names + 1])
            a.status:SetText("")
            local maxHp = 5200
            a.value:SetText(d.hpText == "pct" and format("%d%%", frac * 100) or d.hpText == "num" and tostring(floor(maxHp * frac))
                or (d.hpText == "missing" and frac < 1) and ("-" .. floor(maxHp * (1 - frac))) or "")
            local near = (i % 4) ~= 0
            a.range:SetText(i % 8 == 0 and "52 yd" or "40+ yd")
            Look(a, near)
            a.target:SetShown(i == 2)
            local hasDebuff = i == 3 or i == 6
            a.dispel:SetShown(hasDebuff and d.debuffs ~= "none" and d.debuffBarBorder)
            local hots = { 136081, 136085, 136078, 136104, 135932, 136090 }
            local nb = d.buffs == "none" and 0 or min(d.maxBuffs, d.buffs == "all" and 6 or ((i % 3) + 1))
            for k, bf in ipairs(a.buffs) do
                if k <= nb then bf.icon:SetTexture(hots[k]); bf.cd:SetCooldown(GetTime() - k * 3, 12); bf.exp = GetTime() + 12 - k * 3; bf:Show() else bf:Hide() end
            end
            local nd = (hasDebuff and d.debuffs ~= "none" and d.debuffIcons) and min(d.maxDebuffs, d.debuffs == "all" and 2 or 1) or 0
            for k, df in ipairs(a.debuffs) do
                if k <= nd then df.icon:SetTexture(k == 1 and 136127 or 136130); df.cd:Clear(); df:Show() else df:Hide() end
            end
            f:Show()
        else
            f:Hide()
        end
    end
    test:Show()
    FH.testBars = test.bars
    FH.layout = keep
    C_Timer.After(0.05, function() FH.UpdateBlock() end)
end
function FH.HideTest()
    C_Timer.After(0.15, function() FH.UpdateBlock() end)
    local was = FH.testShown
    FH.testShown = false
    if was and FH.layout then FH.PlaceHolder(FH.layout.key) end
    if test then test:Hide() end
    if InCombatLockdown() then FH.showHeaderAfterCombat = true else ShowHeaders(true); FH.MapSoon(); FH.ApplyEnabled() end
end

-- ---------------------------------------------------------------------
--  Options window (/fh, or click the handle)
-- ---------------------------------------------------------------------
local opt
local function Text(parent, size, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size or 12, "")
    fs:SetTextColor(r or 1, g or 1, b or 1)
    return fs
end

local function Button(parent, label, w, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(w, 22)
    btn.bg = btn:CreateTexture(nil, "BACKGROUND"); btn.bg:SetAllPoints()
    btn.text = Text(btn, 11); btn.text:SetPoint("CENTER")
    btn.label = label
    function btn:SetPicked(on)
        self.picked = on
        self.bg:SetColorTexture(on and 0.42 or 0.14, on and 0.33 or 0.14, on and 0.08 or 0.17, 1)
        self.text:SetText(on and ("|TInterface\\Buttons\\UI-CheckBox-Check:12:12|t" .. self.label) or self.label)
        self.text:SetTextColor(on and 1 or 0.7, on and 0.85 or 0.7, on and 0.35 or 0.72)
    end
    btn:SetScript("OnEnter", function(self) if not self.picked then self.bg:SetColorTexture(0.22, 0.22, 0.26, 1) end end)
    btn:SetScript("OnLeave", function(self) self:SetPicked(self.picked) end)
    btn:SetScript("OnClick", onClick)
    btn:SetPicked(false)
    return btn
end

local OX = 16   -- left edge of the options column being filled
local function Choice(parent, y, label, options, get, set)
    local t = Text(parent, 12, 1, 0.82, 0.3); t:SetPoint("TOPLEFT", OX, y); t:SetText(label)
    local btns = {}
    local function Refresh() for _, bt in ipairs(btns) do bt:SetPicked(get() == bt.value) end end
    local x = OX
    for i, o in ipairs(options) do
        local bt = Button(parent, o.label, o.w or 86, function(self) set(self.value); Refresh(); FH.RefreshAll() end)
        bt.value = o.value
        bt:SetPoint("TOPLEFT", x, y - 18)
        x = x + (o.w or 86) + 4
        btns[i] = bt
    end
    Refresh()
    return Refresh
end

local function Slider(parent, y, label, lo, hi, step, get, set, fmt)
    local t = Text(parent, 12, 1, 0.82, 0.3); t:SetPoint("TOPLEFT", OX, y)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(220, 14)
    s:SetPoint("TOPLEFT", OX, y - 20)
    s:SetMinMaxValues(lo, hi); s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s.track = s:CreateTexture(nil, "BACKGROUND")
    s.track:SetPoint("LEFT"); s.track:SetPoint("RIGHT"); s.track:SetHeight(4)
    s.track:SetColorTexture(0.2, 0.2, 0.24, 1)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 16); thumb:SetColorTexture(1, 0.78, 0.25, 1)
    s:SetThumbTexture(thumb)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta) self:SetValue(self:GetValue() + delta * step) end)
    local function Label(v) t:SetText(label .. ":  |cffffffff" .. (fmt and fmt(v) or tostring(v)) .. "|r") end
    s:SetScript("OnValueChanged", function(self, v)
        v = floor(v / step + 0.5) * step
        Label(v)
        if self.ready then set(v) end
    end)
    local function Refresh() s.ready = false; s:SetValue(get()); Label(get()); s.ready = true end
    Refresh()
    return Refresh
end

local function Check(parent, y, label, get, set)
    local bt = CreateFrame("CheckButton", nil, parent)
    bt:SetSize(18, 18); bt:SetPoint("TOPLEFT", OX, y)
    bt:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    bt:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    bt:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
    local t = Text(bt, 12); t:SetPoint("LEFT", bt, "RIGHT", 4, 0); t:SetText(label)
    bt:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); FH.RefreshAll() end)
    local function Refresh() bt:SetChecked(get() and true or false) end
    Refresh()
    return Refresh
end

-- the theme on the /fh window: on (its art, see-through background) or off (plain)
function FH.ApplyOptTheme()
    local opt = _G.FLAGHealOptions
    if not (opt and opt.skin) then return end
    local on = K and K.Name and K.Name() ~= nil and DB().themeOn ~= "bars"
    opt.skin:SetShown(on and true or false)
    if opt.SetBackdropColor then
        if on then opt:SetBackdropColor(0, 0, 0, 0); opt:SetBackdropBorderColor(0, 0, 0, 0)
        else opt:SetBackdropColor(0.05, 0.05, 0.07, 0.96); opt:SetBackdropBorderColor(0.85, 0.65, 0.2, 1) end
    end
end

local function BuildOptions()
    OX = 16
    opt = CreateFrame("Frame", "FLAGHealOptions", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    opt:SetSize(780, 750)
    opt:SetPoint("CENTER", 220, 0)
    opt:SetFrameStrata("DIALOG")
    opt:EnableMouse(true); opt:SetMovable(true); opt:RegisterForDrag("LeftButton")
    opt:SetScript("OnDragStart", opt.StartMoving); opt:SetScript("OnDragStop", opt.StopMovingOrSizing)
    -- the theme's frame for this window lives on its own layer, so it can be
    -- switched off here while the bars keep theirs (and the other way round)
    opt.skin = CreateFrame("Frame", nil, opt)
    opt.skin:SetAllPoints(); opt.skin:SetFrameLevel(opt:GetFrameLevel())
    if K and K.Register then K.Register(opt.skin, { title = "FLAG Healing Party Raid Frames" }) end
    if opt.SetBackdrop then
        opt:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        opt:SetBackdropColor(0.05, 0.05, 0.07, 0.96)
        opt:SetBackdropBorderColor(0.85, 0.65, 0.2, 1)
    end
    tinsert(UISpecialFrames, "FLAGHealOptions")   -- Esc closes it
    local title = Text(opt, 16, 1, 0.78, 0.25); title:SetPoint("TOPLEFT", 16, -12); title:SetText("FLAG Healing Party Raid Frames")
    local sub = Text(opt, 11, 0.7, 0.7, 0.75); sub:SetPoint("TOPLEFT", 16, -32)
    sub:SetText("Changes show at once on the preview bars.")
    local power = Button(opt, "", 110, function() FH.SetEnabled(not DB().enabled) end)
    power:SetPoint("TOPRIGHT", -40, -10)
    local function PaintPower()
        local on = DB().enabled
        power.label = on and "Bars: ON" or "Bars: OFF"
        power:SetPicked(on)
    end
    FH.RefreshOptions = PaintPower
    PaintPower()
    local close = Button(opt, "X", 24, function() opt:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)
    local refreshers = {}
    local function Add(r) refreshers[#refreshers + 1] = r end
    local d = DB()

    -- which group size you're editing (the preview shows it)
    opt.editing = SizeFor(max(1, GetNumGroupMembers() or 1)).key
    local function Editing() for _, s in ipairs(SIZES) do if s.key == opt.editing then return s end end end
    local function E() return DB().sizes[opt.editing] end
    -- your own group's size: change the real bars live. Another size (or
    -- solo): sample bars, clearly labelled.
    local function CurrentKey() local n = GetNumGroupMembers() or 0; return n > 0 and SizeFor(n).key or nil end
    local function Preview()
        -- bars off, or another size: sample bars; your own size with bars on: the real ones
        if DB().enabled and opt.editing == CurrentKey() then FH.HideTest() else FH.ShowTest(Editing().max) end
    end
    opt.Preview = Preview
    local function Changed() FH.ApplyLayout(); Preview() end
    local y = -56
    Add(Choice(opt, y, "Bars for", (function()
        local o = {} for _, s in ipairs(SIZES) do o[#o + 1] = { label = s.label == "Party" and "Party" or (s.label .. " players"), value = s.key, w = 84 } end return o
    end)(), function() return opt.editing end, function(v)
        opt.editing = v
        for _, r in ipairs(refreshers) do r() end
        Preview()
    end))
    y = y - 52
    Add(Choice(opt, y, "Growth", { { label = "Down (groups side by side)", value = "down", w = 170 }, { label = "Right (groups stacked)", value = "right", w = 150 } },
        function() return E().growth end, function(v) E().growth = v; Changed() end))
    y = y - 52
    Add(Slider(opt, y, "Bar width", 50, 260, 2, function() return E().w end, function(v) E().w = v; Changed() end))
    y = y - 44
    Add(Slider(opt, y, "Bar height", 18, 80, 1, function() return E().h end, function(v) E().h = v; Changed() end))
    y = y - 44
    Add(Slider(opt, y, "Groups per line", 1, 8, 1, function() return E().cols end, function(v) E().cols = v; Changed() end))
    y = y - 44
    Add(Slider(opt, y, "Space between bars", 0, 12, 1, function() return d.gap end, function(v) d.gap = v; Changed() end))
    y = y - 44
    Add(Slider(opt, y, "Overall size", 0.5, 2, 0.05, function() return d.scale end,
        function(v) d.scale = v; if not InCombatLockdown() then holder:SetScale(v) end end, function(v) return format("%d%%", v * 100) end))
    y = y - 58
    local lock = Button(opt, "", 150, function(self)
        d.locked = not d.locked
        handle:SetShown(not d.locked)
        self.label = d.locked and "Unlock (move bars)" or "Lock in place"; self:SetPicked(false)
    end)
    lock.label = d.locked and "Unlock (move bars)" or "Lock in place"; lock:SetPicked(false)
    lock:SetPoint("TOPLEFT", OX, y)
    local reset = Button(opt, "Reset this size", 130, function()
        DB().sizes[opt.editing] = nil; DB()
        for _, r in ipairs(refreshers) do r() end
        Changed()
    end)
    reset:SetPoint("LEFT", lock, "RIGHT", 8, 0)
    -- the look
    y = y - 40
    Add(Choice(opt, y, "Bar style", { { label = "Class colour", value = "class", w = 100 }, { label = "Dark", value = "dark", w = 60 },
        { label = "By health (green to red)", value = "health", w = 170 } },
        function() return d.barStyle end, function(v) d.barStyle = v end))
    y = y - 50
    Add(Choice(opt, y, "Bar texture", { { label = "Flat", value = "flat", w = 70 }, { label = "Smooth", value = "smooth", w = 80 }, { label = "Glossy", value = "glossy", w = 80 } },
        function() return d.texture end, function(v) d.texture = v end))
    y = y - 50
    Add(Slider(opt, y, "Red pulse under (0 = off)", 0, 60, 5, function() return d.lowHealth end,
        function(v) d.lowHealth = v; FH.RefreshAll() end, function(v) return v == 0 and "off" or (v .. "% health") end))
    y = y - 46
    Add(Check(opt, y, "Smooth bars", function() return d.smooth end, function(v) d.smooth = v end))
    OX = OX + 190
    Add(Check(opt, y, "Raid marks", function() return d.raidMarks end, function(v) d.raidMarks = v end))
    OX = OX - 190; y = y - 24
    Add(Check(opt, y, "Class icons", function() return d.classIcons end, function(v) d.classIcons = v end))
    OX = OX + 190
    Add(Check(opt, y, "Group titles", function() return d.groupTitles end, function(v) d.groupTitles = v; FH.ApplyLayout() end))
    OX = OX - 190; y = y - 24
    Add(Check(opt, y, "Shields (absorbs)", function() return d.shields end, function(v) d.shields = v end))
    y = y - 24
    Add(Check(opt, y, "Hide the game's own party and raid frames", function() return d.hideBlizzard end,
        function(v) d.hideBlizzard = v; FH.ApplyBlizzard(); if InCombatLockdown() then Say("done after combat.") end end))
    y = y - 24
    Add(Check(opt, y, "Role icons (tank, healer, damage)", function() return d.roleIcons end,
        function(v) d.roleIcons = v; for u, b in pairs(byUnit) do pcall(UpdateName, b, u) end end))
    y = y - 24
    Add(Check(opt, y, "Whisper my group when they run out of my range", function() return d.rangeWhisper end,
        function(v) d.rangeWhisper = v; Say(v and "a group member who was fighting near you and runs out of your healing range gets one whisper (then not again for 3 minutes). /fh whisper test shows what they get."
            or "range whispers off.") end))
    y = y + 72
    local THEME_ON = { both = "Both", bars = "Bars only", options = "Settings only" }
    local NEXT_ON = { both = "bars", bars = "options", options = "both" }
    local themeBtn = Button(opt, "", 170, function(self)
        d.themeOn = NEXT_ON[d.themeOn] or "both"
        self.label = "Theme on: " .. THEME_ON[d.themeOn]; self:SetPicked(false)
        FH.UpdateBlock(); FH.ApplyOptTheme()
    end)
    themeBtn:SetPoint("TOPLEFT", OX + 190, y + 2)
    Add(function() themeBtn.label = "Theme on: " .. (THEME_ON[d.themeOn] or "Both"); themeBtn:SetPicked(false) end)
    -- right column: what each bar shows
    OX, y = 400, -56
    Add(Choice(opt, y, "Health text", { { label = "%", value = "pct", w = 60 }, { label = "Number", value = "num", w = 80 },
        { label = "Missing", value = "missing", w = 80 }, { label = "None", value = "none", w = 70 } },
        function() return d.hpText end, function(v) d.hpText = v end))
    y = y - 50
    Add(Choice(opt, y, "Incoming heals", { { label = "Mine + others", value = "all", w = 110 }, { label = "Only mine", value = "mine", w = 90 },
        { label = "Off", value = "off", w = 60 } }, function() return d.incoming end, function(v) d.incoming = v end))
    y = y - 50
    Add(Choice(opt, y, "Mana / energy / rage", { { label = "All", value = "all", w = 60 }, { label = "Mana only (casters)", value = "mana", w = 140 },
        { label = "Off", value = "off", w = 60 } }, function() return d.power end, function(v) d.power = v end))
    y = y - 50
    Add(Slider(opt, y, "Mana strip height", 2, 12, 1, function() return d.powerH end, function(v) d.powerH = v; FH.RefreshAll() end))
    y = y - 44
    Add(Slider(opt, y, "Far players fade to", 0.05, 0.8, 0.05, function() return d.farAlpha end,
        function(v) d.farAlpha = v; FH.RefreshAll() end, function(v) return format("%d%%", v * 100) end))
    y = y - 40
    Add(Check(opt, y, "Show distance on far players (40+ yd)", function() return d.rangeText end, function(v) d.rangeText = v end))
    y = y - 30
    Add(Choice(opt, y, "Buffs on each player", { { label = "HoTs only", value = "hots", w = 84 }, { label = "All mine", value = "mine", w = 78 },
        { label = "All", value = "all", w = 50 }, { label = "None", value = "none", w = 56 } }, function() return d.buffs end, function(v) d.buffs = v end))
    y = y - 50
    Add(Choice(opt, y, "Debuffs", { { label = "I can remove", value = "dispel", w = 110 }, { label = "All", value = "all", w = 60 },
        { label = "None", value = "none", w = 60 } }, function() return d.debuffs end, function(v) d.debuffs = v end))
    y = y - 50
    Add(Check(opt, y + 4, "Show debuff icons (red-framed)", function() return d.debuffIcons end, function(v) d.debuffIcons = v end))
    y = y - 24
    Add(Check(opt, y + 4, "Also a red frame around the whole bar", function() return d.debuffBarBorder end, function(v) d.debuffBarBorder = v end))
    y = y - 26
    Add(Slider(opt, y, "HoT / buff icon size", 8, 32, 1, function() return d.iconSize end, function(v) d.iconSize = v; FH.RefreshAll() end))
    y = y - 44
    Add(Slider(opt, y, "Debuff icon size", 8, 32, 1, function() return d.debuffSize end, function(v) d.debuffSize = v; FH.RefreshAll() end))
    y = y - 50
    if K and K.LIST then
        Add(Choice(opt, y, "Theme (shared with FLAG)", (function()
            local o = {} for _, t in ipairs(K.LIST) do o[#o + 1] = { label = t.label, value = t.value, w = 86 } end return o
        end)(), function() return K.Current() end, function(v) K.Set(v) end))
        y = y - 50
    end
    -- optional click-casting: its own small window
    local clickBtn = Button(opt, "", 250, function() FH.ToggleClickPanel() end)
    clickBtn:SetPoint("TOPLEFT", OX, y)
    local function PaintClick()
        clickBtn.label = "Click-casting (optional): " .. (DB().clickCast and "ON" or "OFF") .. "  ..."
        clickBtn:SetPicked(false)
    end
    PaintClick()
    Add(PaintClick)
    FH.RefreshClickButton = PaintClick
    opt:SetScript("OnShow", function()
        opt.editing = SizeFor(max(1, GetNumGroupMembers() or 1)).key
        for _, r in ipairs(refreshers) do r() end
        holder:Show()
        PaintPower()
        FH.ApplyOptTheme()
        if not DB().enabled then FH.ShowTest(Editing().max) else Preview() end
    end)
    opt:SetScript("OnHide", function() FH.HideTest(); FH.ApplyEnabled() end)
end
-- ---------------------------------------------------------------------
--  Click-casting panel (/fh > "Click-casting (optional)", or /fh clicks)
-- ---------------------------------------------------------------------
-- "Rank 5" -> 5 (from the spellbook, or the spell's own subtext)
local function SpellRank(sub, id)
    if type(sub) == "string" and not IsSecret(sub) then
        local n = tonumber(sub:match("(%d+)"))
        if n then return n end
    end
    local text
    if C_Spell and C_Spell.GetSpellSubtext then local ok, t = pcall(C_Spell.GetSpellSubtext, id); if ok then text = t end end
    if not text and GetSpellSubtext then local ok, t = pcall(GetSpellSubtext, id); if ok then text = t end end
    if type(text) == "string" and not IsSecret(text) then return tonumber(text:match("(%d+)")) end
end
local function Helpful(id, name)
    local ok, r
    if C_Spell and C_Spell.IsSpellHelpful then ok, r = pcall(C_Spell.IsSpellHelpful, id)
    elseif IsHelpfulSpell then ok, r = pcall(IsHelpfulSpell, name) end
    if ok and r ~= nil and not IsSecret(r) then return r and true or false end
    return true   -- can't tell: list it
end
-- your spellbook's spells you can cast on a friend, each with the ranks you know
function FH.HealSpells()
    local list, byName = {}, {}
    local function Add(name, sub, id, passive, all)
        if type(name) ~= "string" or IsSecret(name) or name == "" or passive then return end
        if type(id) ~= "number" or IsSecret(id) then return end
        if not all and not Helpful(id, name) then return end
        local e = byName[name]
        if not e then e = { name = name, ranks = {} }; byName[name] = e; list[#list + 1] = e end
        for _, r in ipairs(e.ranks) do if r.id == id then return end end
        e.ranks[#e.ranks + 1] = { id = id, rank = SpellRank(sub, id) or 0 }
    end
    local function Scan(all)
        if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemInfo then
            local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
            local spellType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
            for i = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
                local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
                if line and not line.shouldHide then
                    local first = line.itemIndexOffset or 0
                    for j = first + 1, first + (line.numSpellBookItems or 0) do
                        local ok, it = pcall(C_SpellBook.GetSpellBookItemInfo, j, bank)
                        if ok and it and (spellType == nil or it.itemType == spellType) and not it.isOffSpec then
                            Add(it.name, it.subName, it.spellID or it.actionID, it.isPassive, all)
                        end
                    end
                end
            end
        elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
            local book = BOOKTYPE_SPELL or "spell"
            for t = 1, GetNumSpellTabs() or 0 do
                local _, _, offset, num = GetSpellTabInfo(t)
                for j = (offset or 0) + 1, (offset or 0) + (num or 0) do
                    local name, sub, id = GetSpellBookItemName(j, book)
                    local kind, id2
                    if GetSpellBookItemInfo then kind, id2 = GetSpellBookItemInfo(j, book) end
                    if kind == nil or kind == "SPELL" then
                        Add(name, sub, id or id2, IsPassiveSpell and IsPassiveSpell(j, book), all)
                    end
                end
            end
        end
    end
    pcall(Scan, false)
    if #list == 0 then pcall(Scan, true) end   -- the game wouldn't say which help: list them all
    table.sort(list, function(a, b) return a.name < b.name end)
    for _, e in ipairs(list) do table.sort(e.ranks, function(a, b) return a.rank < b.rank end) end
    return list
end

local function ClickLabel(e, c)
    if type(e) == "table" and type(e.name) == "string" then
        return e.name .. ((e.rank and e.rank > 0) and (" |cffb0b0b0(Rank " .. e.rank .. ")|r") or " |cff8fd08f(max)|r")
    end
    return "|cff808080" .. (c.def == "target" and "target" or c.def == "togglemenu" and "menu" or "-") .. "|r"
end

local clickPanel
local function BuildClickPanel()
    local d = DB()
    local p = CreateFrame("Frame", "FLAGHealClickCast", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    clickPanel = p
    p:SetSize(580, 340)
    p:SetPoint("CENTER", 0, 80)
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    p:EnableMouse(true); p:SetMovable(true); p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", p.StartMoving); p:SetScript("OnDragStop", p.StopMovingOrSizing)
    if p.SetBackdrop then
        p:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        p:SetBackdropColor(0.05, 0.05, 0.07, 0.97)
        p:SetBackdropBorderColor(0.85, 0.65, 0.2, 1)
    end
    tinsert(UISpecialFrames, "FLAGHealClickCast")   -- Esc closes it
    local title = Text(p, 15, 1, 0.78, 0.25); title:SetPoint("TOPLEFT", 16, -12); title:SetText("Click-casting (optional)")
    local close = Button(p, "X", 24, function() p:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)
    local intro = Text(p, 11, 0.8, 0.8, 0.82); intro:SetPoint("TOPLEFT", 16, -34); intro:SetWidth(548); intro:SetJustifyH("LEFT")
    intro:SetText("Off by default: hover a bar and press your usual keys (Mouseover Cast). Turn this on to cast by clicking a bar. "
        .. "Left-click still targets and right-click still opens the menu unless you put a spell on them.")
    local savedOX = OX
    OX = 16
    local refreshCheck = Check(p, -72, "Click-casting on", function() return DB().clickCast end,
        function(v) DB().clickCast = v; FH.ApplyClicks() end)
    OX = savedOX

    -- the picker: your spells, then the rank
    local pick = CreateFrame("Frame", nil, p, BackdropTemplateMixin and "BackdropTemplate" or nil)
    pick:SetFrameLevel(p:GetFrameLevel() + 20)
    pick:EnableMouse(true)
    pick:SetClampedToScreen(true)
    if pick.SetBackdrop then
        pick:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        pick:SetBackdropColor(0.07, 0.07, 0.09, 1)
        pick:SetBackdropBorderColor(0.85, 0.65, 0.2, 1)
    end
    pick:Hide()
    local ROW, PER_COL, SPELL_W, RANK_W = 20, 15, 176, 170
    local spellRows, rankRows = {}, {}
    local function Row(pool, i, w)
        local r = pool[i]
        if not r then
            r = Button(pick, "", w, function(self) if self.onPick then self.onPick() end end)
            r:SetHeight(ROW - 2)
            pool[i] = r
        end
        r:Show()
        return r
    end
    local cells = {}
    local function Set(key, entry)
        DB().clicks[key] = entry
        pick:Hide()
        FH.ApplyClicks()
        if FH.RefreshClickPanel then FH.RefreshClickPanel() end
    end
    local spellCols = 1
    local function Size(nSpell, nRank)
        spellCols = max(1, math.ceil(nSpell / PER_COL))
        local rows = max(min(nSpell, PER_COL), nRank)
        pick:SetSize(12 + spellCols * (SPELL_W + 4) + (nRank > 0 and (RANK_W + 8) or 0), 12 + rows * ROW)
    end
    local function ShowRanks(key, e, cur, nSpell)
        for _, r in ipairs(rankRows) do r:Hide() end
        local x = 8 + spellCols * (SPELL_W + 4) + 4
        local items = { { label = "Max rank (always your highest)", entry = { name = e.name, rank = 0 } } }
        for _, rk in ipairs(e.ranks) do
            if rk.rank > 0 then items[#items + 1] = { label = "Rank " .. rk.rank, entry = { name = e.name, rank = rk.rank, id = rk.id } } end
        end
        for i, it in ipairs(items) do
            local r = Row(rankRows, i, RANK_W)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", x, -6 - (i - 1) * ROW)
            r.label = it.label
            r:SetPicked(type(cur) == "table" and cur.name == e.name and (cur.rank or 0) == it.entry.rank)
            r.onPick = function() Set(key, it.entry) end
        end
        Size(nSpell, #items)
    end
    function pick:Open(cell)
        if self:IsShown() and self.cell == cell then self:Hide(); return end
        self.cell = cell
        for _, r in ipairs(spellRows) do r:Hide() end
        for _, r in ipairs(rankRows) do r:Hide() end
        local key, c = cell.key, cell.c
        local cur = DB().clicks[key]
        local spells = FH.HealSpells()
        local items = { { label = "|cff808080None: " .. (c.def == "target" and "target" or c.def == "togglemenu" and "menu" or "nothing") .. "|r" } }
        for _, e in ipairs(spells) do items[#items + 1] = { label = e.name, e = e } end
        spellCols = max(1, math.ceil(#items / PER_COL))
        for i, it in ipairs(items) do
            local r = Row(spellRows, i, SPELL_W)
            local col, row = floor((i - 1) / PER_COL), (i - 1) % PER_COL
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6 + col * (SPELL_W + 4), -6 - row * ROW)
            r.label = it.label
            if it.e then
                r:SetPicked(type(cur) == "table" and cur.name == it.e.name)
                r.onPick = function()
                    for _, o in ipairs(spellRows) do if o:IsShown() then o:SetPicked(o == r) end end
                    ShowRanks(key, it.e, cur, #items)
                end
            else
                r:SetPicked(cur == nil)
                r.onPick = function() Set(key, nil) end
            end
        end
        Size(#items, 0)
        if #spells == 0 then
            local r = Row(rankRows, 1, RANK_W)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", 8 + spellCols * (SPELL_W + 4) + 4, -6)
            r.label = "|cffff8040No spells found|r"; r:SetPicked(false); r.onPick = nil
            Size(#items, 1)
        elseif type(cur) == "table" then
            for _, e in ipairs(spells) do if e.name == cur.name then ShowRanks(key, e, cur, #items) end end
        end
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", cell, "BOTTOMLEFT", 0, -2)
        self:Show()
    end

    -- the grid: Click / Shift / Ctrl / Alt  x  Left / Right / Middle
    local GX, GY, CW, RH = 70, -104, 164, 28
    for i, c in ipairs(CLICK_BTNS) do
        local t = Text(p, 12, 1, 0.82, 0.3); t:SetPoint("TOPLEFT", GX + (i - 1) * (CW + 6) + 4, GY); t:SetText(c.label)
    end
    for r, m in ipairs(CLICK_MODS) do
        local y = GY - 18 - (r - 1) * RH
        local t = Text(p, 12, 1, 0.82, 0.3); t:SetPoint("TOPLEFT", 16, y - 4); t:SetText(m.label)
        for i, c in ipairs(CLICK_BTNS) do
            local cell = Button(p, "", CW, function(self) pick:Open(self) end)
            cell:SetPoint("TOPLEFT", GX + (i - 1) * (CW + 6), y)
            cell.key, cell.c = m.p .. c.n, c
            cells[#cells + 1] = cell
        end
    end
    local status = Text(p, 12); status:SetPoint("TOPLEFT", 16, GY - 18 - 4 * RH - 10); status:SetWidth(548); status:SetJustifyH("LEFT")
    local note = Text(p, 11, 0.7, 0.7, 0.75); note:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -8); note:SetWidth(548); note:SetJustifyH("LEFT")
    note:SetText("Max rank = always the highest rank you know, also after you learn a new one. A lower rank costs less mana. "
        .. "The game doesn't let addons change click bindings in combat: changes made in combat apply as soon as it ends. "
        .. "Your usual keys on a hovered bar work as before.")

    function FH.RefreshClickPanel()
        if FH.RefreshClickButton then FH.RefreshClickButton() end
        if not p:IsShown() then return end
        local dd = DB()
        refreshCheck()
        for _, cell in ipairs(cells) do
            local e = dd.clicks[cell.key]
            cell.label = ClickLabel(e, cell.c)
            cell:SetPicked(false)
            cell.text:SetAlpha((dd.clickCast or e == nil) and 1 or 0.5)
        end
        if FH.clicksAfterCombat then
            status:SetText("|cffff9040In combat - your changes apply when combat ends.|r")
        elseif InCombatLockdown() then
            status:SetText("|cffff9040In combat - changes you make now apply when combat ends.|r")
        elseif dd.clickCast then
            status:SetText("|cff7fdc7fClick-casting is on.|r Hover a bar and click (with Shift, Ctrl or Alt for the other spells).")
        else
            status:SetText("|cffb0b0b0Click-casting is off|r: left-click targets, right-click opens the menu. The spells you set here are kept.")
        end
    end
    p:SetScript("OnShow", function() FH.RefreshClickPanel() end)
    p:SetScript("OnHide", function() pick:Hide() end)
end
function FH.ToggleClickPanel()
    if not clickPanel then BuildClickPanel() end
    if clickPanel:IsShown() then clickPanel:Hide() else clickPanel:Show() end
end

function FH.ToggleOptions()
    if not opt then BuildOptions() end
    if opt:IsShown() then opt:Hide() else opt:Show() end
end

-- The game's own party and raid frames: hidden while the bars are on (an
-- option). They are moved under a hidden frame, never closed or changed,
-- so turning it off puts them back without a /reload. Out of combat only.
local BLIZZ_FRAMES = { "PartyFrame", "PartyMemberBackground", "CompactPartyFrame", "CompactRaidFrameManager", "CompactRaidFrameContainer" }
for i = 1, 4 do BLIZZ_FRAMES[#BLIZZ_FRAMES + 1] = "PartyMemberFrame" .. i end
local blizzHider = CreateFrame("Frame")
blizzHider:Hide()
local blizzParent = {}   -- frame -> the parent it had, to put it back
function FH.ApplyBlizzard()
    if InCombatLockdown() then FH.blizzAfterCombat = true; return end
    FH.blizzAfterCombat = false
    local d = DB()
    local hide = d.enabled and d.hideBlizzard
    for _, name in ipairs(BLIZZ_FRAMES) do
        local f = _G[name]
        if type(f) == "table" and f.SetParent and f.GetParent then
            if hide then
                if f:GetParent() ~= blizzHider then
                    blizzParent[f] = f:GetParent() or UIParent
                    pcall(f.SetParent, f, blizzHider)
                end
            elseif blizzParent[f] then
                if f:GetParent() == blizzHider then pcall(f.SetParent, f, blizzParent[f]) end
                blizzParent[f] = nil
            end
        end
    end
end

-- on/off: off hides the bars and the handle (the options preview still works)
function FH.ApplyEnabled()
    if InCombatLockdown() then FH.showHeaderAfterCombat = true; return end
    FH.ApplyBlizzard()
    local on = DB().enabled
    local optOpen = FLAGHealOptions and FLAGHealOptions:IsShown()
    holder:SetShown(on or optOpen)
    if not FH.testShown then ShowHeaders(true) end
end
function FH.SetEnabled(on)
    if InCombatLockdown() then Say("not in combat."); return end
    DB().enabled = on and true or false
    FH.ApplyEnabled()
    Say(on and "bars on." or "bars off (/fh on to turn them back on).")
    if FH.RefreshOptions then FH.RefreshOptions() end
end

-- ---------------------------------------------------------------------
--  Events
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, unit, info)
    if event == "ADDON_LOADED" then
        -- the game's raid frames load on their own, sometimes after us
        if type(unit) == "string" and not IsSecret(unit) and unit:find("^Blizzard_Compact") and FLAGHealDB then FH.ApplyBlizzard() end
        return
    end
    if event == "PLAYER_LOGIN" then
        BuildTrack()
        if K then
            -- the theme is shared with FLAG, Talent Compass and FLAG Dungeons
            local function Other(key)
                for _, db in ipairs({ _G.ForeverGoldRouterDB, _G.FLAGDungeonsDB, _G.TalentCompassDB }) do
                    if type(db) == "table" and db[key] then return db[key] end
                end
            end
            K.Setup({
                get = function()
                    local dd = FLAGHealDB or {}
                    return dd.theme or Other("theme") or "clean", dd.effects or Other("effects") or "subtle", 100
                end,
                save = function(theme, effects) FLAGHealDB = FLAGHealDB or {}; FLAGHealDB.theme, FLAGHealDB.effects = theme, effects end,
                onApply = function() C_Timer.After(0.05, function() FH.UpdateBlock(); FH.ApplyOptTheme() end) end,
            })
            K.Register(block, {})
            K.Apply()
        end
        local casts = CreateFrame("Frame")
        casts:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
        casts:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        casts:RegisterEvent("UI_ERROR_MESSAGE")
        casts:SetScript("OnEvent", function(_, e, _, a2, a3, a4)
            if e == "UI_ERROR_MESSAGE" then   -- errorType, message
                local msg = a2
                if type(msg) == "string" and not IsSecret(msg) and (msg == SPELL_FAILED_LINE_OF_SIGHT or msg == ERR_SPELL_FAILED_LINE_OF_SIGHT
                    or msg:lower():find("line of sight", 1, true)) then pcall(FH.LosFailed) end
                return
            end
            if e == "UNIT_SPELLCAST_SENT" then pcall(FH.CastSent, a3, a2, a4)   -- unit, target, castGUID, spellID
            else pcall(FH.CastDone, a2, a3) end                            -- unit, castGUID, spellID
        end)
        -- timers run out without an event: redraw your HoTs every second
        C_Timer.NewTicker(1, function()
            pcall(FH.CheckLinked)
            for u, b in pairs(byUnit) do if MyCastsFor(u) then pcall(UpdateAuras, b, u) end end
        end)
        local d = DB()
        FH.PlaceHolder(SizeFor(max(1, GetNumGroupMembers() or 1)).key)
        handle:SetShown(not d.locked)
        for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "UNIT_HEALTH", "UNIT_MAXHEALTH",
            "UNIT_AURA", "UNIT_CONNECTION", "UNIT_NAME_UPDATE", "UNIT_HEAL_PREDICTION", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "PLAYER_ENTERING_WORLD", "UNIT_FLAGS", "PLAYER_REGEN_DISABLED", "RAID_TARGET_UPDATE", "UNIT_ABSORB_AMOUNT_CHANGED", "INCOMING_RESURRECT_CHANGED", "PLAYER_ROLES_ASSIGNED" }) do
            pcall(ev.RegisterEvent, ev, e)   -- (an event this client lacks is skipped)
        end
        ShowHeaders(true)
        FH.ApplyLayout()
        FH.ApplyClicks()
        FH.ApplyEnabled()
        if not d.enabled and not d.toldOff then
            d.toldOff = true
            Say("installed - the bars are off. Type /fh to turn them on and set them up.")
        end
        -- range changes without an event: check a few times a second
        C_Timer.NewTicker(0.2, function()
            for u, b in pairs(byUnit) do if UnitExists(u) then pcall(UpdateRange, b, u) end end
        end)
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        if FH.testShown then FH.HideTest() end
        if FH.RefreshClickPanel then pcall(FH.RefreshClickPanel) end
        return
    end
    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        FH.ApplyLayout(); FH.MapSoon(); FH.ApplyBlizzard()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if wantLayout then FH.ApplyLayout() end
        if FH.blizzAfterCombat then FH.ApplyBlizzard() end
        FH.ApplyClicks()   -- changes made in combat, and bars the game made in combat
        if FH.showHeaderAfterCombat and not FH.testShown then FH.showHeaderAfterCombat = false; ShowHeaders(true); FH.MapSoon(); FH.ApplyEnabled() end
    elseif event == "PLAYER_ROLES_ASSIGNED" then
        for u, b in pairs(byUnit) do pcall(UpdateName, b, u) end
    elseif event == "RAID_TARGET_UPDATE" then
        for u, b in pairs(byUnit) do pcall(UpdateMark, b, u) end
    elseif event == "PLAYER_TARGET_CHANGED" then
        for u, b in pairs(byUnit) do pcall(UpdateTarget, b, u) end
    else
        local b = unit and byUnit[unit]
        if not b then return end
        if event == "UNIT_AURA" then pcall(FH.NoteAuras, unit, info); pcall(UpdateAuras, b, unit)
        elseif event == "UNIT_HEAL_PREDICTION" or event == "UNIT_ABSORB_AMOUNT_CHANGED" then pcall(UpdateHeals, b, unit)
        elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then pcall(UpdatePower, b, unit)
        elseif event == "UNIT_NAME_UPDATE" then pcall(UpdateName, b, unit)
        else pcall(UpdateHealth, b, unit); pcall(UpdateHeals, b, unit) end
    end
end)

-- ---------------------------------------------------------------------
--  "Out of my range" whisper (setting: rangeWhisper, off by default)
--  Only your own group (party1-4: in a battleground that's your raid
--  group). A player who was fighting near you a moment ago and then stays
--  out of your healing range for a few seconds gets ONE whisper; then that
--  player is left alone for a few minutes. Nothing when you're dead or out
--  of combat, and never more than one whisper every 20 seconds in all.
--  In battlegrounds the game hides "in range?" from addons, so FLAG asks
--  "within 45 yards?" (an item check the game still answers) instead.
-- ---------------------------------------------------------------------
local RW = { RECENT = 10, FAR_FOR = 4, PER_PLAYER = 180, ANY = 20 }
FH.RW = RW
local rwSeen, rwFarSince, rwSent, rwLastAny = {}, {}, {}, 0

-- true = too far to heal, false = near, nil = can't tell (then never whisper)
function FH.TooFar(unit)
    local ok, r, checked = pcall(UnitInRange, unit)
    if ok and r ~= nil and not IsSecret(r) and not IsSecret(checked) and checked then return not r end
    if C_Item and C_Item.IsItemInRange then
        local ok2, near = pcall(C_Item.IsItemInRange, FAR_ITEMS[1][2], unit)   -- 45 yards
        if ok2 and near ~= nil and not IsSecret(near) then return not near end
    end
end

local function Readable(v) return v ~= nil and not IsSecret(v) end
local function Fighting(unit)
    local ok, c = pcall(UnitAffectingCombat, unit)
    if ok and Readable(c) then return c and true or false end
    return true   -- hidden here: a group member near you while you fight counts
end
local function NameOf(unit)
    local ok, n, realm = pcall(UnitName, unit)
    if not ok or not Readable(n) or n == "" or n == UNKNOWNOBJECT then return nil end
    if Readable(realm) and realm and realm ~= "" then return n .. "-" .. realm end
    -- same realm: still add it ("Name-Realm"); Forever refused a whisper to a bare name
    local okR, mine = pcall(GetNormalizedRealmName)
    if okR and Readable(mine) and mine and mine ~= "" then return n .. "-" .. mine end
    return n
end

function FH.RangeWhisperMessage()
    return "Healer here - you're out of my healing range. Pull back toward me so I can heal you!"
end

function FH.RangeWhisperTick(now)
    now = now or GetTime()
    local d = DB()
    if not d.rangeWhisper or not IsInGroup() then return end
    local okDead, dead = pcall(UnitIsDeadOrGhost, "player")
    if okDead and Readable(dead) and dead then wipe(rwSeen); wipe(rwFarSince); return end
    local okC, meFighting = pcall(UnitAffectingCombat, "player")
    meFighting = okC and Readable(meFighting) and meFighting or false
    for i = 1, 4 do
        local unit = "party" .. i
        local name = UnitExists(unit) and NameOf(unit)
        if name then
            local okD, deadU = pcall(UnitIsDeadOrGhost, unit)
            local okCn, online = pcall(UnitIsConnected, unit)
            local gone = (okD and Readable(deadU) and deadU) or (okCn and Readable(online) and not online)
            local far = not gone and FH.TooFar(unit)
            if far == false and meFighting and Fighting(unit) then
                rwSeen[name] = now          -- fighting together, near you
                rwFarSince[name] = nil
            elseif far == true then
                rwFarSince[name] = rwFarSince[name] or now
                local together = rwSeen[name] and now - rwSeen[name] <= RW.RECENT
                if together and meFighting and now - rwFarSince[name] >= RW.FAR_FOR
                    and now - (rwSent[name] or -1e9) >= RW.PER_PLAYER and now - rwLastAny >= RW.ANY then
                    local ok = pcall(SendChatMessage, FH.RangeWhisperMessage(), "WHISPER", nil, name)
                    FH.SendRangeAlert(name)   -- players with this addon also get it on screen, with a sound
                    rwSent[name], rwLastAny, rwSeen[name] = now, now, nil
                    if ok then FH.lastWhisper = name end
                end
            else
                rwFarSince[name] = nil      -- dead, offline or can't tell: start over
            end
        end
    end
end
-- On-screen warning + sound for the player you whispered, when they have
-- FLAG Healing Party Raid Frames too (an addon message - nothing in chat).
-- A plain whisper can't put anything on someone else's screen.
local ALERT_PREFIX = "FLAGHealRange"
local alertOK = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and pcall(C_ChatInfo.RegisterAddonMessagePrefix, ALERT_PREFIX) or false
function FH.SendRangeAlert(name)
    if not (alertOK and C_ChatInfo and C_ChatInfo.SendAddonMessage and name) then return end
    pcall(C_ChatInfo.SendAddonMessage, ALERT_PREFIX, "FAR", "WHISPER", name)
end
local lastAlert = -1e9
function FH.ShowRangeAlert(healer, now, force)
    now = now or GetTime()
    if not force then
        if now - lastAlert < 20 then return false end   -- once, not a flood
        lastAlert = now
    end
    local who = (type(healer) == "string" and not IsSecret(healer) and healer ~= "") and healer:match("^([^-]+)") or "Your healer"
    local text = format("OUT OF HEALER RANGE - %s can't reach you. Pull back!", who)
    if RaidNotice_AddMessage and RaidWarningFrame then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.3, b = 0.1 })
    elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage(text, 1, 0.3, 0.1)
    end
    if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master") end
    return true
end
do
    local rx = CreateFrame("Frame")
    pcall(rx.RegisterEvent, rx, "CHAT_MSG_ADDON")
    rx:SetScript("OnEvent", function(_, _, prefix, msg, _, sender)
        if IsSecret(prefix) or prefix ~= ALERT_PREFIX or IsSecret(msg) or msg ~= "FAR" then return end
        pcall(FH.ShowRangeAlert, sender)
    end)
end

if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(1, function() local ok, err = pcall(FH.RangeWhisperTick); if not ok then FH.lastError = err end end)
end

-- ---------------------------------------------------------------------
--  Minimap button: left-click options, right-click bars on/off,
--  drag to move it around the minimap. /fh minimap hides or shows it.
-- ---------------------------------------------------------------------
do
    local atan2 = math.atan2 or math.atan
    local btn = CreateFrame("Button", "FLAGHealMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    btn:Hide()
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20); bg:SetPoint("TOPLEFT", 7, -5)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18); icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexture("Interface\\AddOns\\FLAGHeal\\Media\\icon")
    if icon.SetMask then pcall(icon.SetMask, icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53); border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local function MM()
        local d = DB()
        d.minimap = d.minimap or { angle = 210, hide = false }
        return d.minimap
    end
    local function Place()
        local a = math.rad(MM().angle or 210)
        local r = (Minimap:GetWidth() or 140) / 2 + 10
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
    end
    local function Follow()
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local sc = Minimap:GetEffectiveScale()
        if not (mx and cx and sc) then return end
        MM().angle = math.deg(atan2(cy / sc - my, cx / sc - mx))
        Place()
    end
    btn:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", Follow) end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnClick", function(_, button)
        GameTooltip:Hide()
        if button == "RightButton" then FH.SetEnabled(not DB().enabled) else FH.ToggleOptions() end
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("|cffffc840FLAG|r |cff4cd964Healing Party Raid Frames|r")
        local on = DB().enabled
        GameTooltip:AddLine(on and "Bars on" or "Bars off", on and 0.3 or 1, on and 0.85 or 0.4, on and 0.35 or 0.4)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Left-click: options", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Right-click: bars on / off", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Drag: move around the minimap", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("/fh minimap: hide this button", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    function FH.ToggleMinimapButton()
        local m = MM()
        m.hide = not m.hide
        btn:SetShown(not m.hide)
        Say(m.hide and "minimap button hidden (/fh minimap shows it again)." or "minimap button shown.")
    end

    local mev = CreateFrame("Frame")
    mev:RegisterEvent("PLAYER_LOGIN")
    mev:SetScript("OnEvent", function()
        Place()
        btn:SetShown(not MM().hide)
    end)
end

-- ---------------------------------------------------------------------
--  /fh
-- ---------------------------------------------------------------------
SLASH_FLAGHEAL1, SLASH_FLAGHEAL2 = "/fh", "/flagheal"
SlashCmdList.FLAGHEAL = function(msg)
    local cmd, arg = strsplit(" ", strtrim((msg or ""):lower()), 2)
    local d = DB()
    if cmd == "on" or cmd == "off" then
        FH.SetEnabled(cmd == "on")
    elseif cmd == "blizzard" then
        d.hideBlizzard = not d.hideBlizzard
        FH.ApplyBlizzard()
        Say(d.hideBlizzard and "the game's party and raid frames are hidden while the bars are on (/fh blizzard shows them again)."
            or "the game's party and raid frames are shown again.")
        if InCombatLockdown() then Say("done after combat.") end
    elseif cmd == "lock" then
        d.locked = not d.locked
        handle:SetShown(not d.locked)
        Say(d.locked and "locked (/fh lock to move again)." or "unlocked - drag the handle to move.")
    elseif cmd == "test" then
        if FH.testShown and FH.testSize == (tonumber(arg) or 10) then FH.HideTest(); Say("test bars hidden.")
        else FH.ShowTest(arg); Say("test bars. Faded with a distance = too far to heal. /fh test again hides them.") end
    elseif cmd == "reset" then
        if InCombatLockdown() then Say("not in combat."); return end
        d.pos, d.scale = nil, 1
        for _, o in pairs(d.sizes) do o.pos = nil end
        holder:ClearAllPoints(); holder:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 30, -220); holder:SetScale(1)
    elseif cmd == "hide" or cmd == "unhide" then
        local name = strtrim(arg or "")
        if name == "" then
            local list = {}
            for k in pairs(d.hiddenBuffs) do list[#list + 1] = k end
            Say("hidden buffs: " .. (#list > 0 and table.concat(list, ", ") or "none") .. ".  /fh hide <name>  /fh unhide <name>")
            return
        end
        d.hiddenBuffs[name:lower()] = (cmd == "hide") or nil
        Say(format("%s is %s on the bars.", name, cmd == "hide" and "now hidden" or "shown again"))
        FH.RefreshAll()
    elseif cmd == "range" then
        if not UnitExists("target") then Say("target someone first."); return end
        local out = {}
        for _, it in ipairs(FAR_ITEMS) do
            local ok, r = pcall(C_Item.IsItemInRange, it[2], "target")
            out[#out + 1] = format("%d yd: %s", it[1], not ok and "blocked" or r == nil and "no answer" or IsSecret(r) and "hidden" or (r and "yes" or "no"))
        end
        Say("distance checks on your target - " .. table.concat(out, ", "))
        print("  FLAG Healing Party Raid Frames shows: " .. (FarBand("target") or "40+ yd (no band available here)"))
    elseif cmd == "whisper" then
        if arg == "test" then
            -- (no whisper to yourself: the game refuses it) - show what the group gets
            local me = UnitName("player")
            Say("this is what a group member who runs out of your range gets:")
            print("  whisper from " .. (me or "you") .. ": |cffff80ff" .. FH.RangeWhisperMessage() .. "|r")
            print("  and, if they have FLAG Healing Party Raid Frames too, this warning on screen with a sound:")
            FH.ShowRangeAlert(me, nil, true)   -- (the test always shows)
            print("  whispering as: " .. (UnitExists("party1") and (NameOf("party1") or "?") or "(no group member to check)"))
            if UnitExists("target") then
                local far = FH.TooFar("target")
                print("  your target right now: " .. (far == nil and "can't tell here" or far and "too far to heal" or "in range"))
            end
        else
            d.rangeWhisper = not d.rangeWhisper
            Say(d.rangeWhisper and "range whispers on: a group member who was fighting near you and runs out of your healing range gets one whisper (then not again for 3 minutes)."
                or "range whispers off.")
        end
    elseif cmd == "mine" then
        local t = UnitExists("target") and mine[KeyOf("target")]
        local list = {}
        for name, c in pairs(t or {}) do list[#list + 1] = format("%s (%ds left)", name, c.start + c.dur - GetTime()) end
        Say("on your target: " .. (#list > 0 and table.concat(list, ", ") or "nothing tracked"))
        if FH.untracked and #FH.untracked > 0 then print("  cast but not tracked (no duration found): " .. table.concat(FH.untracked, ", ")) end
    elseif cmd == "auras" then
        local st = FH.auraStats
        Say(format("buffs read directly: %d, blocked: %d, from aura events: %d, filter answered: %d, filter hidden: %d, aura events received: %d",
            st.direct, st.blocked, st.events, st.filterOk, st.filterHidden, FH.rawAuraEvents or 0))
        print(format("  dispel check: buff IDs readable %d, hidden %d - your HoTs matched %d, removed early (dispelled) %d",
            st.idOk, st.idHidden, st.linked, st.dropped))
        if st.idOk == 0 and st.idHidden > 0 then print("  The game hides buff IDs here: a dispelled HoT stays until its timer ends.") end
        print(format("  still-there lookups: %d of your HoTs could be looked up, %d found gone that way", st.checkable or 0, st.lookupGone or 0))
        local b = FH.bgAuraStats
        if not b.events and DB().lastBgAuras then b = DB().lastBgAuras end
        if b.events then
            print(format("  last battleground%s: aura events %d (full refresh %d), new buffs with ID %d / hidden %d / unreadable list %d, removed with ID %d / hidden %d - your HoTs matched %d, dispelled %d, errors %d",
                b.inside and " (now)" or "", b.events, b.full, b.addOk, b.addHidden, b.addUnknown, b.remOk, b.remHidden, b.linked, b.dropped, b.errors))
            print(format("    of those: lookups possible %d, found gone by lookup %d, events with hidden parts %d", b.checkable or 0, b.lookupGone or 0, b.hiddenEvents or 0))
            if b.lastError then print("    last problem there: " .. b.lastError) end
        else
            print("  last battleground: none since login")
        end
        if st.linkError then print("  dispel check problem: " .. tostring(st.linkError)) end
        if st.lastError then print("  blocked because: " .. tostring(st.lastError)) end
        if UnitExists("target") then
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "target", 1, "HELPFUL|PLAYER")
            print("  your target, your first buff: " .. (ok and (aura and "readable" or "none") or ("blocked - " .. tostring(aura))))
        end
    elseif cmd == "minimap" then
        FH.ToggleMinimapButton()
    elseif cmd == "clicks" or cmd == "click" or cmd == "clickcast" then
        FH.ToggleClickPanel()
    elseif cmd == "help" then
        Say("healer bars for battlegrounds.")
        print("  Hover a bar and press your heal keys (Options > Combat > Mouseover Cast). Left-click: target. Right-click: menu.")
        print("  /fh - options   /fh test 10|15|40 - preview   /fh lock   /fh reset   /fh blizzard - hide/show the game's group frames")
        print("  /fh whisper - whisper your group when they run out of your range (on/off)   /fh whisper test - see the message")
        print("  /fh minimap - hide or show the minimap button   /fh clicks - optional click-casting (off by default)")
        if FH.lastError then print("  last problem: " .. tostring(FH.lastError)) end
    else
        FH.ToggleOptions()
    end
end
