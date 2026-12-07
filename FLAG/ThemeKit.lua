-- =====================================================================
--  ThemeKit.lua - the window looks (same file in FLAG, FLAG Talent Compass
--  and FLAG Dungeons & Attunements)
--
--    Clean     - the plain flat look (no art)
--    Forsaken  - thorn frame, skulls with glowing eyes, violet runes
--    Classic   - dark stone and gold knotwork, sapphire corners
--    Ironforged - steel and bronze, glowing amber forge gems
--
--  One family for all three addons: same frame, buttons and colors; each
--  addon has its own emblem on the title plate (coin, compass, key).
--  Choosing a theme in one addon changes it in the others too.
--
--  A frame is 9 pieces drawn just OUTSIDE a window (any size works), the
--  art lives in Media\Themes\<Name>\ (cut by tools/theme_art.py and
--  tools/theme_widgets.py). Effects: Full / Subtle / Off - information
--  shows instantly, effects only decorate and never delay anything.
--
--  Each addon calls K.Setup{...} once with how to read/save its settings,
--  and K.Register(window, {title=...}) for its windows.
-- =====================================================================
local ADDON, ns = ...
local K = {}
ns.ThemeKit = K

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Themes\\"
local PIECES = { "TL", "T", "TR", "L", "C", "R", "BL", "B", "BR" }
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

K.LIST = {
    { label = "Clean",    value = "clean" },
    { label = "Forsaken", value = "forsaken" },
    { label = "Classic",  value = "classic" },
    { label = "Ironforged", value = "alliance" },   -- (saved as "alliance"; art folder Alliance)
}
K.EFFECTS = {
    { label = "Full",   value = "full" },
    { label = "Subtle", value = "subtle" },
    { label = "Off",    value = "off" },
}

-- Colors per theme. Each addon maps these onto its own color names.
K.PALETTES = {
    forsaken = {
        bg         = { 0.050, 0.035, 0.075, 0.96 },
        panel      = { 0.075, 0.055, 0.105, 0.92 },
        panelHover = { 0.140, 0.090, 0.200, 0.95 },
        border     = { 0.300, 0.210, 0.420, 1.00 },
        accent     = { 0.760, 0.520, 1.000, 1.00 },
        primaryBtn = { 0.360, 0.150, 0.560, 1.00 },
        disabled   = { 0.110, 0.090, 0.140, 1.00 },
        muted      = { 0.600, 0.560, 0.680, 1.00 },
    },
    classic = {
        bg         = { 0.075, 0.055, 0.035, 0.96 },
        panel      = { 0.115, 0.085, 0.050, 0.90 },
        panelHover = { 0.180, 0.135, 0.075, 0.95 },
        border     = { 0.480, 0.370, 0.180, 1.00 },
        accent     = { 1.000, 0.800, 0.320, 1.00 },
        primaryBtn = { 0.520, 0.360, 0.090, 1.00 },
        disabled   = { 0.130, 0.110, 0.080, 1.00 },
        muted      = { 0.700, 0.630, 0.520, 1.00 },
    },
    alliance = {
        bg         = { 0.040, 0.065, 0.115, 0.96 },
        panel      = { 0.060, 0.095, 0.160, 0.90 },
        panelHover = { 0.100, 0.150, 0.240, 0.95 },
        border     = { 0.420, 0.470, 0.560, 1.00 },
        accent     = { 1.000, 0.700, 0.260, 1.00 },
        primaryBtn = { 0.170, 0.330, 0.600, 1.00 },
        disabled   = { 0.090, 0.110, 0.150, 1.00 },
        muted      = { 0.600, 0.650, 0.740, 1.00 },
    },
}

-- ---------------------------------------------------------------------
--  Settings (the addon tells us how to read and save them)
-- ---------------------------------------------------------------------
local cfg = {
    get = function() return "clean", "subtle", 100 end,   -- theme, effects, background %
    save = function() end,
    onApply = function() end,                             -- addon repaints its own colors
    emblem = nil,                                         -- "Coin" / "Compass" / "Key"
}
function K.Setup(o) for k, v in pairs(o) do cfg[k] = v end end

function K.Current()
    local t = cfg.get()
    if t ~= "clean" and not (ns.ThemeData and ns.ThemeData[t]) then return "clean" end
    return t or "clean"
end
function K.Effects()
    local _, e = cfg.get()
    return e or "subtle"
end
function K.Name()   -- folder of the current theme's art (nil for Clean)
    local d = ns.ThemeData and ns.ThemeData[K.Current()]
    return d and d.name
end
function K.Palette() return K.PALETTES[K.Current()] end
local function Widgets() return ns.ThemeWidgets and ns.ThemeWidgets[K.Current()] end

-- ---------------------------------------------------------------------
--  The frame: 9 pieces + glowing copies that pulse
-- ---------------------------------------------------------------------
local decor = setmetatable({}, { __mode = "k" })
local GLOW = {   -- low alpha, high alpha, seconds for one fade (nil = still)
    full   = { 0.25, 1.00, 1.4 },
    subtle = { 0.45, 0.85, 2.4 },
    off    = { 0.65, 0.65, nil },
}

local function Build(win)
    local d = { tex = {}, glow = {}, anims = {} }
    for _, n in ipairs(PIECES) do
        local t = win:CreateTexture(nil, "BACKGROUND", nil, n == "C" and -8 or -7)
        d.tex[n] = t
        if n ~= "C" then
            local g = win:CreateTexture(nil, "BACKGROUND", nil, -6)
            g:SetBlendMode("ADD")
            g:SetAllPoints(t)
            d.glow[n] = g
            local ag = g:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Alpha")
            ag.fade, ag.tex = a, g
            d.anims[#d.anims + 1] = ag
        end
    end
    decor[win] = d
    return d
end

-- lay the pieces out around the window; size = 1 normal, smaller for popups
local function Layout(win, d, data, size)
    local s = data.scale * (size or 1)
    local c, k = data.inset, data.thick
    local o = data.out
    local oL, oT, oR, oB = o[1] + k, o[2] + k, o[3] + k, o[4] + k
    local tx = d.tex
    -- the band sits just outside the window, so it never covers the window's own content
    tx.TL:SetSize((o[1] + c) * s, (o[2] + c) * s)
    tx.TL:SetPoint("TOPLEFT", win, "TOPLEFT", -oL * s, oT * s)
    tx.TR:SetSize((o[3] + c) * s, (o[2] + c) * s)
    tx.TR:SetPoint("TOPRIGHT", win, "TOPRIGHT", oR * s, oT * s)
    tx.BL:SetSize((o[1] + c) * s, (o[4] + c) * s)
    tx.BL:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", -oL * s, -oB * s)
    tx.BR:SetSize((o[3] + c) * s, (o[4] + c) * s)
    tx.BR:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", oR * s, -oB * s)
    tx.T:SetPoint("TOPLEFT", tx.TL, "TOPRIGHT");    tx.T:SetPoint("BOTTOMRIGHT", tx.TR, "BOTTOMLEFT")
    tx.B:SetPoint("TOPLEFT", tx.BL, "TOPRIGHT");    tx.B:SetPoint("BOTTOMRIGHT", tx.BR, "BOTTOMLEFT")
    tx.L:SetPoint("TOPLEFT", tx.TL, "BOTTOMLEFT");  tx.L:SetPoint("BOTTOMRIGHT", tx.BL, "TOPRIGHT")
    tx.R:SetPoint("TOPLEFT", tx.TR, "BOTTOMLEFT");  tx.R:SetPoint("BOTTOMRIGHT", tx.BR, "TOPRIGHT")
    tx.C:SetPoint("TOPLEFT", tx.TL, "BOTTOMRIGHT"); tx.C:SetPoint("BOTTOMRIGHT", tx.BR, "TOPLEFT")
end

local function ApplyGlow(d)
    local g = GLOW[K.Effects()] or GLOW.subtle
    for _, ag in ipairs(d.anims) do
        ag:Stop()
        if g[3] then
            ag.fade:SetFromAlpha(g[1]); ag.fade:SetToAlpha(g[2])
            ag.fade:SetDuration(g[3]); ag.fade:SetSmoothing("IN_OUT")
            ag.tex:SetAlpha(g[1])
            ag:Play()
        else
            ag.tex:SetAlpha(g[1])
        end
    end
end

-- ---------------------------------------------------------------------
--  Title plate (with this addon's emblem)
-- ---------------------------------------------------------------------
local ClearBackdrop   -- (below)
local plaques = setmetatable({}, { __mode = "k" })
local function DressTitle(win, opts, data)
    local w = Widgets()
    local p = plaques[win]
    if not (w and data and opts.title) then if p then p:Hide() end return end
    if not p then
        p = CreateFrame("Frame", nil, win)
        p.tex = p:CreateTexture(nil, "ARTWORK")
        p.tex:SetAllPoints()
        p.emblem = p:CreateTexture(nil, "OVERLAY")
        p.text = p:CreateFontString(nil, "OVERLAY")
        plaques[win] = p
    end
    p:SetFrameLevel((win:GetFrameLevel() or 1) + 20)
    local size = opts.size or 1
    local h = 34 * size
    p:SetSize(h * w.title.ratio, h)
    p:ClearAllPoints()
    p:SetPoint("CENTER", win, "TOP", 0, (data.thick * data.scale * size) / 2)
    p.tex:SetTexture(MEDIA .. data.name .. "\\Title")
    local pal = K.Palette()
    p.text:SetFont(FONT, math.floor(15 * size + 0.5), "OUTLINE")
    p.text:SetTextColor(pal.accent[1], pal.accent[2], pal.accent[3])
    p.text:SetText(type(opts.title) == "function" and opts.title() or opts.title)
    p.text:ClearAllPoints()
    if cfg.emblem then
        p.emblem:SetTexture(MEDIA .. data.name .. "\\Emblem_" .. cfg.emblem)
        p.emblem:SetSize(h * 1.25, h * 1.25)
        p.emblem:ClearAllPoints()
        p.emblem:SetPoint("RIGHT", p, "LEFT", h * 0.55, 0)
        p.emblem:Show()
    else
        p.emblem:Hide()
    end
    p.text:SetPoint("CENTER", 0, -1)
    p:Show()
end

-- a window whose own flat background the theme art replaces (remembered for Clean)
local savedBackdrop = setmetatable({}, { __mode = "k" })
ClearBackdrop = function(win, themed)
    if themed then
        if not savedBackdrop[win] then
            local ok, r, g, b, a = pcall(win.GetBackdropColor, win)
            local ok2, r2, g2, b2, a2 = pcall(win.GetBackdropBorderColor, win)
            if ok and type(r) == "number" then
                savedBackdrop[win] = { { r, g, b, a }, ok2 and type(r2) == "number" and { r2, g2, b2, a2 } or nil }
            end
        end
        win:SetBackdropColor(0, 0, 0, 0)
        win:SetBackdropBorderColor(0, 0, 0, 0)
    elseif savedBackdrop[win] then
        local s = savedBackdrop[win]
        win:SetBackdropColor(unpack(s[1]))
        if s[2] then win:SetBackdropBorderColor(unpack(s[2])) end
        savedBackdrop[win] = nil
    end
end

-- dress one window in the current theme (Clean takes the art off)
function K.Dress(win, opts)
    opts = opts or {}
    local data = ns.ThemeData and ns.ThemeData[K.Current()]
    local d = decor[win]
    if opts.clearBackdrop and win.SetBackdropColor then ClearBackdrop(win, data ~= nil) end
    if not data then
        if d then
            for _, t in pairs(d.tex) do t:Hide() end
            for _, g in pairs(d.glow) do g:Hide() end
            for _, ag in ipairs(d.anims) do ag:Stop() end
        end
        DressTitle(win, opts, nil)
        return false
    end
    d = d or Build(win)
    local dir = MEDIA .. data.name .. "\\"
    for _, n in ipairs(PIECES) do
        d.tex[n]:SetTexture(dir .. n)
        d.tex[n]:Show()
        if d.glow[n] then
            d.glow[n]:SetTexture(dir .. n .. "_glow")
            d.glow[n]:Show()
        end
    end
    local _, _, opacity = cfg.get()
    d.tex.C:SetAlpha((opts.solid and 100 or opacity or 100) / 100)
    d.tex.C:SetShown(not opts.noCenter)   -- popups keep their own background
    Layout(win, d, data, opts.size)
    ApplyGlow(d)
    DressTitle(win, opts, data)
    return true
end

-- ---------------------------------------------------------------------
--  Buttons and tabs: the theme's button art in 3 parts (the ends keep
--  their shape, the middle stretches). The glowing art IS the normal
--  look (clearly a button); hover = brighter; pressed = darker;
--  can't use = plain and grey.
-- ---------------------------------------------------------------------
local KIND_TINT = {
    ghost   = { 1, 1, 1 },
    primary = { 0.85, 1.00, 0.85 },
    danger  = { 1.00, 0.55, 0.50 },
}
local buttonArt = setmetatable({}, { __mode = "k" })

-- the button's label (FLAG: b.label; Blizzard-style buttons: GetFontString)
local function Label(b)
    local fs = rawget(b, "label") or (b.GetFontString and b:GetFontString())
    if type(fs) == "table" and fs.GetStringWidth then return fs end
end
-- the label's width at normal size
local shrunk = setmetatable({}, { __mode = "k" })   -- [fontstring] = scale we set
local function LabelWidth(b)
    local fs = Label(b)
    if not fs then return 0 end
    local ok, wdt = pcall(fs.GetStringWidth, fs)
    if not (ok and type(wdt) == "number") then return 0 end
    return wdt / (shrunk[fs] or 1)
end
-- a label too wide for the plain middle gets a little smaller (never under 80%)
local function FitLabel(b, room)
    local fs = Label(b)
    if not (fs and fs.SetTextScale) then return end
    local natural = LabelWidth(b)
    local scale = 1
    if natural > 0 and room > 0 and natural > room then scale = math.max(0.8, room / natural) end
    if (shrunk[fs] or 1) ~= scale then
        pcall(fs.SetTextScale, fs, scale)
        shrunk[fs] = scale ~= 1 and scale or nil
    end
end

-- take the art off (flat look underneath shows again)
function K.ClearButton(b)
    local art = buttonArt[b]
    if art then for _, t in ipairs(art) do t:Hide() end end
    FitLabel(b, math.huge)   -- full-size label again
end

-- state: { enabled, hover, pressed, selected, kind, dim } ; returns true if art is shown
function K.PaintButton(b, state)
    local w = Widgets()
    local h, width = b:GetHeight() or 0, b:GetWidth() or 0
    if not h or h < 1 then h = 24 end
    -- no art on small square buttons (cog, close, icons): the ends would
    -- squash into a blob - they keep the flat look in the theme's colors
    if not w or (width >= 1 and width < h * 2.2) then
        K.ClearButton(b)
        return false
    end
    local art = buttonArt[b]
    if not art then
        art = {}
        for i = 1, 3 do art[i] = b:CreateTexture(nil, "BACKGROUND", nil, 1) end
        for i = 4, 6 do   -- mouse over: a brighter copy on top (added light)
            art[i] = b:CreateTexture(nil, "BACKGROUND", nil, 2)
            art[i]:SetBlendMode("ADD")
            art[i]:SetAllPoints(art[i - 3])
        end
        art[1]:SetPoint("TOPLEFT"); art[1]:SetPoint("BOTTOMLEFT")
        art[3]:SetPoint("TOPRIGHT"); art[3]:SetPoint("BOTTOMRIGHT")
        art[2]:SetPoint("TOPLEFT", art[1], "TOPRIGHT")
        art[2]:SetPoint("BOTTOMRIGHT", art[3], "BOTTOMLEFT")
        buttonArt[b] = art
    end
    local enabled = state.enabled ~= false
    local file = "ButtonHover"
    if not enabled or state.dim then file = "Button"
    elseif state.pressed then file = "ButtonDown" end
    local bright = enabled and (state.hover or state.selected) and not state.pressed
    file = MEDIA .. K.Name() .. "\\" .. file
    local cap = w.button.cap
    local mid = w.button.mid or { 0.47, 0.53 }
    -- the ends keep their shape; the label must stay in the plain middle,
    -- so on a tight button the ends get narrower (never under ~half the height)
    local capW = h * w.button.ratio * cap
    if width >= 1 then
        local room = (width - LabelWidth(b) - 8) / 2
        capW = math.max(math.min(capW, room), h * 0.35)
        capW = math.min(capW, width / 3)
        FitLabel(b, width - capW * 2 - 6)
    end
    art.state = state
    if not art.sized then   -- width known only later (anchored buttons): fit again then
        art.sized = true
        b:HookScript("OnSizeChanged", function(self)
            local a = buttonArt[self]
            if a and a.state and a[1]:IsShown() then K.PaintButton(self, a.state) end
        end)
    end
    local tint = KIND_TINT[state.kind or "ghost"] or KIND_TINT.ghost
    for i, t in ipairs(art) do
        t:SetTexture(file)
        t:SetDesaturated(not enabled)
        if i <= 3 then
            t:SetVertexColor(tint[1], tint[2], tint[3], enabled and 1 or 0.6)
            t:Show()
        else
            t:SetVertexColor(tint[1], tint[2], tint[3], 0.45)
            t:SetShown(bright and true or false)
        end
    end
    art[1]:SetWidth(capW); art[3]:SetWidth(capW)
    for i = 0, 3, 3 do
        art[1 + i]:SetTexCoord(0, cap, 0, 1)
        art[2 + i]:SetTexCoord(mid[1], mid[2], 0, 1)   -- plain center, stretched
        art[3 + i]:SetTexCoord(1 - cap, 1, 0, 1)
    end
    if b.SetBackdropColor then
        b:SetBackdropColor(0, 0, 0, 0)
        b:SetBackdropBorderColor(0, 0, 0, 0)
    end
    return true
end

-- Theme any plain button in one line: it repaints itself on hover / press /
-- enable, and when the theme changes. kind = "ghost" / "primary" / "danger".
local auto = setmetatable({}, { __mode = "k" })
local function AutoPaint(b)
    local st = auto[b]
    if not st then return end
    local enabled = not b.IsEnabled or b:IsEnabled()
    if enabled == nil then enabled = true end
    local shown
    if st.tab then   -- tabs: plain plate, glowing when chosen
        shown = K.PaintTab(b, st.selected, st.hover)
    else
        shown = K.PaintButton(b, { enabled = enabled and true or false, hover = st.hover,
                                   pressed = st.pressed, kind = st.kind, selected = st.selected })
    end
    if not shown and st.restore then st.restore(b) end   -- Clean: give the flat look back
end
K.AutoPaint = AutoPaint
function K.AutoButton(b, kind, restore)
    if auto[b] then auto[b].kind = kind or auto[b].kind; AutoPaint(b); return end
    auto[b] = { kind = kind or "ghost", restore = restore }
    b:HookScript("OnEnter", function(self) auto[self].hover = true; AutoPaint(self) end)
    b:HookScript("OnLeave", function(self) auto[self].hover = nil; auto[self].pressed = nil; AutoPaint(self) end)
    b:HookScript("OnMouseDown", function(self) auto[self].pressed = true; AutoPaint(self) end)
    b:HookScript("OnMouseUp", function(self) auto[self].pressed = nil; AutoPaint(self) end)
    if b.HookScript then
        pcall(b.HookScript, b, "OnEnable", function(self) AutoPaint(self) end)
        pcall(b.HookScript, b, "OnDisable", function(self) AutoPaint(self) end)
    end
    AutoPaint(b)
end
function K.SetSelected(b, on) if auto[b] then auto[b].selected = on; AutoPaint(b) end end
function K.SetTab(b, on) if auto[b] then auto[b].tab = on; AutoPaint(b) end end

-- tabs stay flat in every theme (text + the theme's underline): a row of
-- ornate plates was too busy and the labels didn't fit on them
function K.PaintTab(tab, active, hover)
    K.ClearButton(tab)
    return false
end

-- ---------------------------------------------------------------------
--  Opening a window: a quick fade (tiny grow on Full). 0.12-0.18 s.
-- ---------------------------------------------------------------------
local openAnims = setmetatable({}, { __mode = "k" })
function K.PlayOpen(win)
    local fx = K.Effects()
    if fx == "off" then return end
    local ag = openAnims[win]
    if not ag then
        ag = win:CreateAnimationGroup()
        ag.alpha = ag:CreateAnimation("Alpha")
        ag.alpha:SetFromAlpha(0); ag.alpha:SetToAlpha(1); ag.alpha:SetSmoothing("OUT")
        ag.scale = ag:CreateAnimation("Scale")
        ag.scale:SetOrigin("CENTER", 0, 0); ag.scale:SetSmoothing("OUT")
        openAnims[win] = ag
    end
    ag:Stop()
    local full = fx == "full"
    ag.alpha:SetDuration(full and 0.18 or 0.12)
    ag.scale:SetScaleFrom(full and 0.97 or 1, full and 0.97 or 1)
    ag.scale:SetScaleTo(1, 1)
    ag.scale:SetDuration(full and 0.18 or 0.12)
    ag:Play()
end

-- ---------------------------------------------------------------------
--  Windows of this addon, and applying a change
-- ---------------------------------------------------------------------
local windows = {}
K.windows = windows
-- opts: title = text or function, size = 0.6 for small popups, open = true to fade in,
--       solid = true to ignore the Background slider, noCenter = keep the window's own background,
--       clearBackdrop = hide the window's flat background while a theme is on
function K.Register(win, opts)
    opts = opts or {}
    windows[#windows + 1] = { win = win, opts = opts }
    if opts.open then win:HookScript("OnShow", function(self) K.PlayOpen(self) end) end
    if K.ready then K.Dress(win, opts) end
end

function K.Apply()
    K.ready = true
    local name = K.Current()
    if cfg.onApply then cfg.onApply(name, K.Palette()) end
    for _, w in ipairs(windows) do K.Dress(w.win, w.opts) end
    for b in pairs(auto) do AutoPaint(b) end
end

-- the three addons share the choice: whoever changes it tells the others
local HUB = _G.FLAG_THEME_HUB or { listeners = {} }
_G.FLAG_THEME_HUB = HUB
HUB.listeners[ADDON] = function(theme, effects)
    cfg.save(theme, effects)
    K.Apply()
end

function K.Set(theme, effects)
    local t, e = cfg.get()
    theme, effects = theme or t, effects or e
    for _, fn in pairs(HUB.listeners) do pcall(fn, theme, effects) end
end

-- =====================================================================
--  Banners: short notices that slide down from the top of the screen.
--  The facts are on the banner the moment it appears (effects only
--  decorate), it closes by itself, a click closes it now. ONE at a time
--  (the next waits its turn), none during combat (they wait for the end
--  of the fight) - shared by all three addons so they never pile up.
--
--  K.Banner{ title = "...", text = "...", icon = texture, sound = "coin" /
--            "quest" / "fanfare" / "alert" / "none", big = true (rare
--            moments: bigger, stamped title, fanfare), coins = true (a
--            little coin burst), duration = seconds }
-- =====================================================================
local SOUNDS = {
    coin    = { "LOOT_WINDOW_COIN_SOUND", 120 },
    quest   = { "IG_QUEST_LIST_COMPLETE", 618 },
    fanfare = { "LEVELUPSOUND", 888 },
    alert   = { "UI_BNET_TOAST", 18019 },
}
local function Sound(name)
    if K.Effects() == "off" or not name or name == "none" then return end
    local s = SOUNDS[name]
    if not (s and PlaySound) then return end
    local id = (SOUNDKIT and SOUNDKIT[s[1]]) or s[2]
    pcall(PlaySound, id, "Master")
end
K.Sound = Sound

HUB.stack = HUB.stack or {}
local STACK = HUB.stack
local function Restack()
    local y = -110
    for _, b in ipairs(STACK) do
        b:ClearAllPoints()
        b:SetPoint("TOP", UIParent, "TOP", 0, y)
        y = y - (b:GetHeight() or 60) - 14
    end
end
HUB.restack = HUB.restack or Restack

local pool = {}
local closeTimers = setmetatable({}, { __mode = "k" })   -- [banner] = its auto-close timer
local MORPHEUS = "Fonts\\MORPHEUS.TTF"

local function MakeBanner()
    local b = CreateFrame("Button", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetFrameStrata("DIALOG")
    b:SetClampedToScreen(true)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.title = b:CreateFontString(nil, "OVERLAY")
    b.title:SetJustifyH("LEFT"); b.title:SetWordWrap(false)
    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(true)
    -- light sweeping across (Full effects)
    b.shine = b:CreateTexture(nil, "OVERLAY")
    b.shine:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.shine:SetBlendMode("ADD")
    b.shine:SetVertexColor(1, 1, 1, 0.18)
    b.shineAnim = b.shine:CreateAnimationGroup()
    b.shineMove = b.shineAnim:CreateAnimation("Translation")
    b.shineMove:SetDuration(0.7); b.shineMove:SetSmoothing("IN_OUT")
    b.shineAnim:SetScript("OnFinished", function() b.shine:Hide() end)
    -- in: slide + fade; out: fade
    -- (jump up a little at once, then glide down into place while fading in)
    b.inAnim = b:CreateAnimationGroup()
    b.inPre = b.inAnim:CreateAnimation("Translation"); b.inPre:SetOrder(1); b.inPre:SetDuration(0.001)
    b.inFade = b.inAnim:CreateAnimation("Alpha"); b.inFade:SetOrder(2); b.inFade:SetFromAlpha(0); b.inFade:SetToAlpha(1)
    b.inMove = b.inAnim:CreateAnimation("Translation"); b.inMove:SetOrder(2); b.inMove:SetSmoothing("OUT")
    b.outAnim = b:CreateAnimationGroup()
    local of = b.outAnim:CreateAnimation("Alpha"); of:SetFromAlpha(1); of:SetToAlpha(0); of:SetDuration(0.35)
    b.outAnim:SetScript("OnFinished", function() b:Close(true) end)
    -- title "stamp" for big moments
    b.stampAnim = b.title:CreateAnimationGroup()
    b.stampScale = b.stampAnim:CreateAnimation("Scale")
    b.stampScale:SetScaleFrom(1.8, 1.8); b.stampScale:SetScaleTo(1, 1)
    b.stampScale:SetDuration(0.22); b.stampScale:SetSmoothing("IN")
    -- icon pop
    b.popAnim = b.icon:CreateAnimationGroup()
    b.pop = b.popAnim:CreateAnimation("Scale")
    b.pop:SetScaleFrom(1.5, 1.5); b.pop:SetScaleTo(1, 1); b.pop:SetDuration(0.25); b.pop:SetSmoothing("OUT")
    -- coin burst
    b.coins = {}
    for i = 1, 7 do
        local c = b:CreateTexture(nil, "OVERLAY")
        c:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
        c:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c:SetSize(12, 12)
        local ag = c:CreateAnimationGroup()
        ag.move = ag:CreateAnimation("Translation")
        ag.move:SetSmoothing("OUT")
        ag.fade = ag:CreateAnimation("Alpha")
        ag.fade:SetFromAlpha(1); ag.fade:SetToAlpha(0)
        ag:SetScript("OnFinished", function() c:Hide() end)
        c.ag = ag
        c:Hide()
        b.coins[i] = c
    end
    b:SetScript("OnClick", function(self) self:Close(true) end)
    function b:Close(now)
        if closeTimers[self] then closeTimers[self]:Cancel(); closeTimers[self] = nil end
        if not now and K.Effects() ~= "off" then self.outAnim:Play(); return end
        self.outAnim:Stop()
        self:Hide()
        for i, x in ipairs(STACK) do if x == self then table.remove(STACK, i); break end end
        HUB.restack()
        pool[#pool + 1] = self
        if #STACK == 0 and HUB.nextBanner then HUB.nextBanner() end
    end
    return b
end

local ShowBanner   -- (below)

-- waiting banners (from any of the three addons): one at a time, not in combat
HUB.queue = HUB.queue or {}
local QUEUE = HUB.queue
local function InCombat() return InCombatLockdown and InCombatLockdown() end
function HUB.nextBanner()
    if #STACK > 0 or HUB.pending or InCombat() then return end
    local item = table.remove(QUEUE, 1)
    if not item then return end
    if C_Timer and C_Timer.After then
        HUB.pending = true   -- (all three addons listen for the end of combat: show it once)
        C_Timer.After(0.3, function() HUB.pending = nil; item.show(item.o) end)
    else
        item.show(item.o)
    end
end
local watch = CreateFrame("Frame")
watch:RegisterEvent("PLAYER_REGEN_ENABLED")
watch:SetScript("OnEvent", function() HUB.nextBanner() end)

function K.Banner(o)
    o = o or {}
    if #STACK > 0 or HUB.pending or InCombat() then
        for _, q in ipairs(QUEUE) do   -- the same news twice: once is enough
            if q.o.title == o.title and q.o.text == o.text then return end
        end
        if #QUEUE < 5 then QUEUE[#QUEUE + 1] = { show = ShowBanner, o = o } end
        return
    end
    return ShowBanner(o)
end

ShowBanner = function(o)
    local b = table.remove(pool) or MakeBanner()
    local big = o.big and true or false
    local W, H = big and 420 or 360, big and 78 or 60
    b:SetSize(W, H)
    local pal = K.Palette()
    -- look: the theme's frame (small), or the flat Clean card with a gold edge
    if not b.SetBackdrop then Mixin(b, BackdropTemplateMixin) end
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = big and 2 or 1 })
    local bg = pal and pal.bg or { 0.055, 0.062, 0.078, 0.96 }
    local edge = pal and pal.accent or { 1, 0.78, 0.25, 1 }
    b:SetBackdropColor(bg[1], bg[2], bg[3], 0.95)
    b:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
    K.Dress(b, { size = big and 0.5 or 0.42, solid = true, clearBackdrop = true })
    -- content (shown at once)
    local isz = big and 46 or 36
    b.icon:SetSize(isz, isz)
    b.icon:ClearAllPoints(); b.icon:SetPoint("LEFT", 12, 0)
    b.icon:SetTexture(o.icon or "Interface\\Icons\\INV_Misc_Coin_02")
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.title:SetFont(big and MORPHEUS or FONT, big and 22 or 14, big and "OUTLINE" or "")
    b.title:SetTextColor(edge[1], edge[2], edge[3])
    b.title:ClearAllPoints()
    b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 10, big and 2 or 0); b.title:SetPoint("RIGHT", -12, 0)
    b.title:SetText(o.title or "")
    b.text:SetFont(FONT, big and 13 or 12, "")
    b.text:SetTextColor(0.92, 0.93, 0.95)
    b.text:ClearAllPoints()
    b.text:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3); b.text:SetPoint("RIGHT", -12, 0)
    b.text:SetText(o.text or "")
    b:SetAlpha(1)
    b:Show()
    table.insert(STACK, 1, b)   -- newest on top
    while #STACK > 1 do STACK[#STACK]:Close(true) end
    HUB.restack()
    -- effects
    local fx = K.Effects()
    if fx ~= "off" then
        b.inFade:SetDuration(fx == "full" and 0.22 or 0.15)
        local rise = fx == "full" and 24 or 14
        b.inPre:SetOffset(0, rise)
        b.inMove:SetOffset(0, -rise)
        b.inMove:SetDuration(fx == "full" and 0.22 or 0.15)
        b.inAnim:Stop(); b.inAnim:Play()
        b.popAnim:Stop(); b.popAnim:Play()
        if fx == "full" then
            b.shine:ClearAllPoints()
            b.shine:SetPoint("TOPLEFT", b, "TOPLEFT", -40, 0); b.shine:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", -40, 0)
            b.shine:SetWidth(34)
            b.shineMove:SetOffset(W + 60, 0)
            b.shine:Show(); b.shineAnim:Stop(); b.shineAnim:Play()
        end
        if big then b.stampAnim:Stop(); b.stampAnim:Play() end
        if o.coins then
            local n = fx == "full" and 7 or 4
            for i, c in ipairs(b.coins) do
                if i <= n then
                    c:ClearAllPoints(); c:SetPoint("CENTER", b.icon, "CENTER", 0, 0)
                    c.ag.move:SetOffset(math.cos(i * 0.9) * (30 + i * 4), 26 + (i % 3) * 10)
                    local d = 0.45 + i * 0.05
                    c.ag.move:SetDuration(d); c.ag.fade:SetDuration(d)
                    c:Show(); c.ag:Stop(); c.ag:Play()
                end
            end
        end
    end
    Sound(o.sound or (big and "fanfare") or "none")
    -- closes by itself
    if closeTimers[b] then closeTimers[b]:Cancel() end
    local secs = o.duration or (big and 7 or 5)
    if C_Timer and C_Timer.NewTimer then
        closeTimers[b] = C_Timer.NewTimer(secs, function() closeTimers[b] = nil; b:Close() end)
    elseif C_Timer and C_Timer.After then
        C_Timer.After(secs, function() if b:IsShown() then b:Close() end end)
    end
    return b
end
