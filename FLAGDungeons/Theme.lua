-- =====================================================================
--  FLAG Dungeons - Theme.lua
--  Connects FLAG Dungeons to ThemeKit.lua (the window looks shared with
--  FLAG and Talent Compass). /fd theme switches, /fd effects too; with
--  FLAG installed its Settings > Window > Theme changes this as well.
--  The key emblem sits on the title plate.
-- =====================================================================
local ADDON, ns = ...
local K = ns.ThemeKit
if not K then return end

-- not chosen here yet: follow FLAG's (or Talent Compass's) choice
local function Other(key)
    for _, db in ipairs({ _G.ForeverGoldRouterDB, _G.TalentCompassDB }) do
        if type(db) == "table" and db[key] then return db[key] end
    end
end

-- the Clean colors, remembered before any theme changes them
local CLEAN = {}
local MAP = { bg = "bg", panel = "panel", hover = "panelHover", border = "border", accent = "accent", muted = "muted" }
local function SetPalette(pal)
    local C = ns.colors
    if not C then return end
    for key, c in pairs(C) do
        if not CLEAN[key] then CLEAN[key] = { c[1], c[2], c[3], c[4] } end
        local src = (pal and MAP[key] and pal[MAP[key]]) or CLEAN[key]
        c[1], c[2], c[3], c[4] = src[1], src[2], src[3], src[4]
    end
end

K.Setup({
    emblem = "Key",
    get = function()
        local d = FLAGDungeonsDB or {}
        return d.theme or Other("theme") or "clean", d.effects or Other("effects") or "subtle", 100
    end,
    save = function(theme, effects)
        FLAGDungeonsDB = FLAGDungeonsDB or {}
        FLAGDungeonsDB.theme, FLAGDungeonsDB.effects = theme, effects
    end,
    onApply = function(_, pal)
        SetPalette(pal)
        if ns.Rerender then ns.Rerender() end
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

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() K.Apply() end)
