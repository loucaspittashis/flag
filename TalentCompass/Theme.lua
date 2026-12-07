-- =====================================================================
--  Talent Compass - Theme.lua
--  Connects Talent Compass to ThemeKit.lua (the window looks shared with
--  FLAG and FLAG Dungeons): Options > Theme / Effects in the Compass tab,
--  also /tc theme. The compass emblem sits on the title plate.
-- =====================================================================
local ADDON, ns = ...
local K = ns.ThemeKit
if not K then return end

local function DB()
    TalentCompassDB = TalentCompassDB or {}
    return TalentCompassDB
end
-- not chosen here yet: follow FLAG's choice if FLAG is installed
local function Other(key)
    local f = _G.ForeverGoldRouterDB
    return type(f) == "table" and f[key] or nil
end

K.Setup({
    emblem = "Compass",
    get = function()
        local d = TalentCompassDB or {}
        return d.theme or Other("theme") or "clean", d.effects or Other("effects") or "subtle", 100
    end,
    save = function(theme, effects)
        local d = DB()
        d.theme, d.effects = theme, effects
    end,
    onApply = function()
        if TalentCompassTab and TalentCompassTab:IsShown() and ns.Refresh then ns.Refresh() end
    end,
})

local function LabelOf(list, value)
    for _, o in ipairs(list) do if o.value == value then return o.label end end
    return list[1].label
end
local function NextOf(list, value)
    for i, o in ipairs(list) do if o.value == value then return list[i % #list + 1].value end end
    return list[1].value
end
-- ns.ThemeCycle("label"/"next", "theme"/"effects")
function ns.ThemeCycle(what, which)
    local list = which == "effects" and K.EFFECTS or K.LIST
    local value = which == "effects" and K.Effects() or K.Current()
    if what == "label" then return LabelOf(list, value) end
    if which == "effects" then K.Set(nil, NextOf(list, value)) else K.Set(NextOf(list, value), nil) end
end

if TalentCompassTab then
    K.Register(TalentCompassTab, { title = "Talent Compass", size = 0.8, open = true, clearBackdrop = true, solid = true })
end
if TalentCompassKit then
    K.Register(TalentCompassKit, { title = "Respec planner", size = 0.8, open = true, clearBackdrop = true, solid = true })
end
if TalentCompassShare then K.Register(TalentCompassShare, { size = 0.6, noCenter = true }) end
-- "new talent point" reminder: the theme's frame, it glides in with a chime
if TalentCompassNudge then
    K.Register(TalentCompassNudge, { size = 0.45, solid = true, clearBackdrop = true, open = true })
    TalentCompassNudge:HookScript("OnShow", function() if K.Sound then K.Sound("quest") end end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() K.Apply() end)
