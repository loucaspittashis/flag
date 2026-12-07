-- =====================================================================
--  FLAG - Theme.lua
--  Connects FLAG to ThemeKit.lua (the shared window looks):
--  Settings > Window > Theme / Effects, FLAG's colors, buttons, tabs
--  and windows. The choice is shared with Talent Compass and Dungeons.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local UI = ns.UI
local K = ns.ThemeKit

local Theme = {}
ns.Theme = Theme
Theme.LIST, Theme.EFFECTS = K.LIST, K.EFFECTS

local function DB() return ns.db or C.defaults end

-- FLAG's Clean colors, remembered before any theme changes them
local CLEAN = {}
for key, c in pairs(T) do CLEAN[key] = { c[1], c[2], c[3], c[4] } end
-- FLAG color name -> ThemeKit palette name
local MAP = { background = "bg", panel = "panel", panelHover = "panelHover", border = "border",
              accent = "accent", primaryBtn = "primaryBtn", disabled = "disabled", muted = "muted" }

local function SetPalette(pal)
    for key, c in pairs(T) do
        local src = (pal and MAP[key] and pal[MAP[key]]) or CLEAN[key]
        if src then c[1], c[2], c[3], c[4] = src[1], src[2], src[3], src[4] end
    end
end

K.Setup({
    emblem = "Coin",
    get = function()
        local db = DB()
        return db.theme or "clean", db.effects or "subtle", db.windowOpacity or 100
    end,
    save = function(theme, effects)
        if ns.db then ns.db.theme, ns.db.effects = theme, effects end
    end,
    onApply = function(name, pal)
        SetPalette(pal)
        if UI then
            UI.themeArt = name ~= "clean"
            if UI.Reskin then UI.Reskin() end
            if UI.buttons then
                for b in pairs(UI.buttons) do if b.Paint then b:Paint(b:IsMouseOver()) end end
            end
            if UI.PaintTabs then UI.PaintTabs() end
        end
        ns.Fire("THEME_CHANGED", name)
    end,
})

function Theme.Current() return K.Current() end
function Theme.Effects() return K.Effects() end
function Theme.Set(name) K.Set(name, nil) end
function Theme.SetEffects(v) K.Set(nil, v) end
function Theme.Apply() K.Apply() end
Theme.noArt = setmetatable({}, { __mode = "k" })   -- [button] = true: keep it flat

-- the Background slider changed: re-dress the windows
function Theme.Dress()
    for _, w in ipairs(K.windows) do K.Dress(w.win, w.opts) end
end

-- UI.Button's Paint calls this after drawing the flat look
function Theme.PaintButton(b, hover)
    if Theme.noArt[b] then return end
    K.PaintButton(b, {
        enabled = b.enabled, hover = hover, selected = b.selected, kind = b.kind,
        pressed = UI.pressed and UI.pressed[b],
    })
end

-- other FLAG windows register themselves through this (title optional)
function Theme.Register(win, opts) K.Register(win, opts) end

if UI and UI.frame then K.Register(UI.frame, { title = "FLAG", open = true }) end
ns.On("READY", function() K.Apply() end)
